import 'dart:async';
import 'dart:convert';
import 'dart:io' show HandshakeException, Platform, SocketException;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:google_sign_in/google_sign_in.dart';

import 'local_store.dart';

import 'progress_merge.dart';
import 'referral_logic.dart';
import 'subscription_logic.dart';

class SubscriptionInfo {
  final String plan; // free | pro
  final String status;
  final String? package; // monthly | yearly
  final DateTime? startedAt;
  final DateTime? expiresAt;
  final List<ActivationRecord> history;

  const SubscriptionInfo({
    this.plan = 'free',
    this.status = 'inactive',
    this.package,
    this.startedAt,
    this.expiresAt,
    this.history = const [],
  });

  bool get isPro =>
      plan == 'pro' &&
      status == 'active' &&
      (expiresAt == null || expiresAt!.isAfter(DateTime.now()));
}

/// Outcome of redeeming a one-time activation code. On failure nothing
/// is written (single atomic transaction) and [errorAr] says exactly why.
/// Why a redemption failed. Only [invalidCode] counts toward the
/// local attempt lockout; network/sign-in problems must not punish
/// an honest user who typed a correct code.
enum RedeemFailureKind { invalidCode, unavailable, other }

class RedeemResult {
  final bool success;
  final SubscriptionInfo? subscription;
  final String? errorAr;
  final RedeemFailureKind? failureKind;

  const RedeemResult({
    required this.success,
    this.subscription,
    this.errorAr,
    this.failureKind,
  });
}

class AuthResult {
  final bool success;
  final bool needsEmailConfirmation;
  final String? errorAr;

  /// Honest note about the referral code entered at sign-up (accepted
  /// as pending, or rejected and why). Null when no code was entered.
  final String? referralNoteAr;

  const AuthResult({
    required this.success,
    this.needsEmailConfirmation = false,
    this.errorAr,
    this.referralNoteAr,
  });
}

/// Outcome of claiming a referral reward. [rewarded] is true only
/// when this call actually granted the 3 days (idempotent: repeat
/// calls after the reward landed report success without re-granting).
/// [definitive] failures (invalid code, self-referral, cap reached,
/// device already used) clear the locally stored pending code;
/// transient failures keep it for the next sign-in.
class ReferralResult {
  final bool success;
  final bool rewarded;
  final bool definitive;
  final String? errorAr;

  const ReferralResult({
    required this.success,
    this.rewarded = false,
    this.definitive = false,
    this.errorAr,
  });
}

class _ReferralFailure implements Exception {
  final String messageAr;
  const _ReferralFailure(this.messageAr);
}

/// App-level auth state broadcast to the bloc and auth screen, so no
/// screen depends on Firebase types directly.
/// Outcome of permanent account deletion, with honest partial state:
/// Firestore data and the Auth account are separate steps and either
/// can fail after the other succeeded.
class DeleteAccountResult {
  final bool success;
  final bool firestoreDeleted;
  final bool authDeleted;
  final String? errorAr;

  const DeleteAccountResult({
    required this.success,
    this.firestoreDeleted = false,
    this.authDeleted = false,
    this.errorAr,
  });
}

class AppAuthState {
  final String? email;
  final String? displayName;
  final String? photoUrl;

  const AppAuthState({this.email, this.displayName, this.photoUrl});

  bool get isSignedIn => email != null;
}

/// Background FCM handler. Notification messages are displayed by the
/// system; this keeps data messages from being dropped silently and
/// gives future reminder logic a place to run.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('Background FCM message: ${message.messageId}');
}

/// All Firebase access goes through here (Auth + Firestore + FCM).
/// Every method is fail-safe: missing google-services.json, network
/// errors or missing documents never crash the app — it keeps working
/// as guest/offline and retries sync later.
class FirebaseService {
  FirebaseService._({
    this._initializerOverride,
    this._googleOverride,
    this._messagingInitializerOverride,
    this._deleteOverride,
    this._redeemOverride,
    this._referralOverviewOverride,
    this._referralClaimOverride,
  });

  /// Test seam: inject a fake initializer (slow/failing) and Google
  /// flow so wait-and-retry behaviour can be exercised without a device.
  factory FirebaseService.forTest({
    required Future<void> Function(void Function() markReady) initializer,
    Future<AuthResult> Function()? google,
    Future<void> Function()? messagingInitializer,
    Future<DeleteAccountResult> Function(String? password)? deleteAccount,
    Future<RedeemResult> Function(String code)? redeemCode,
    Future<ReferralOverview?> Function()? referralOverview,
    Future<ReferralResult?> Function()? referralClaim,
  }) => FirebaseService._(
    initializerOverride: initializer,
    googleOverride: google,
    messagingInitializerOverride: messagingInitializer,
    deleteOverride: deleteAccount,
    redeemOverride: redeemCode,
    referralOverviewOverride: referralOverview,
    referralClaimOverride: referralClaim,
  );

  static final FirebaseService instance = FirebaseService._();

  final Future<void> Function(void Function() markReady)? _initializerOverride;
  final Future<AuthResult> Function()? _googleOverride;
  final Future<void> Function()? _messagingInitializerOverride;
  final Future<DeleteAccountResult> Function(String? password)? _deleteOverride;
  final Future<RedeemResult> Function(String code)? _redeemOverride;
  final Future<ReferralOverview?> Function()? _referralOverviewOverride;
  final Future<ReferralResult?> Function()? _referralClaimOverride;

  bool _ready = false;
  bool get isReady => _ready;
  Future<void>? _initFuture;
  Object? _initError;
  bool _googleInitialized = false;

  // Notifications are fully decoupled from accounts (Karim's request):
  // messaging initializes separately, later, and optionally. A
  // messaging failure is recorded here only — it never touches
  // [_ready] or [_initError], so it can never block sign-up/sign-in.
  bool _messagingReady = false;
  bool get isMessagingReady => _messagingReady;
  Object? _messagingError;
  Object? get lastMessagingError => _messagingError;

  /// Last initialization failure, kept for diagnostics instead of being
  /// swallowed silently (that silence caused repeated device bugs where
  /// the user only saw a generic message).
  Object? get lastInitError => _initError;

  // Broadcast so listeners attached before init() finishes (bloc, auth
  // screen) still receive the session when it lands.
  final _authController = StreamController<AppAuthState>.broadcast();
  StreamSubscription<User?>? _authForwarding;
  StreamSubscription<String>? _tokenForwarding;

  FirebaseAuth? get _auth => _ready ? FirebaseAuth.instance : null;
  FirebaseFirestore? get _db => _ready ? FirebaseFirestore.instance : null;

  User? get currentUser => _auth?.currentUser;

  /// Only a verified account counts as signed in for sync purposes.
  /// Email/password users must open the verification link first;
  /// Google accounts arrive verified.
  bool get isSignedIn {
    final user = currentUser;
    return user != null && user.emailVerified;
  }

  String? get currentEmail => isSignedIn ? currentUser?.email : null;
  String? get currentDisplayName =>
      isSignedIn ? displayNameOf(currentUser) : null;

  /// Google account photo (null for email/guest accounts).
  String? get currentPhotoUrl {
    if (!isSignedIn) return null;
    final url = currentUser?.photoURL?.trim();
    return (url == null || url.isEmpty) ? null : url;
  }

  static String? displayNameOf(User? user) {
    final name = user?.displayName?.trim();
    return (name == null || name.isEmpty) ? null : name;
  }

  Stream<AppAuthState> get authChanges => _authController.stream;

  AppAuthState _stateOf(User? user) {
    if (user == null || !user.emailVerified) return const AppAuthState();
    final photo = user.photoURL?.trim();
    return AppAuthState(
      email: user.email,
      displayName: displayNameOf(user),
      photoUrl: (photo == null || photo.isEmpty) ? null : photo,
    );
  }

  /// Starts background initialization. Never blocks app start: if it is
  /// slow or google-services.json is missing, the app opens as guest
  /// and account actions call [ensureReady] to wait/retry instead of
  /// failing fast with a generic message.
  Future<void> init() => _startInit();

  Future<void> _startInit() {
    if (_ready) return Future.value();
    return _initFuture ??= _runInit().whenComplete(() {
      _initFuture = null;
    });
  }

  Future<void> _runInit() async {
    try {
      final override = _initializerOverride;
      if (override != null) {
        await override(() => _ready = true);
      } else {
        await Firebase.initializeApp();
        await _activateAppCheck();
        _ready = true;
        _authForwarding ??= FirebaseAuth.instance.authStateChanges().listen(
          (user) => _authController.add(_stateOf(user)),
          onError: _authController.addError,
        );
        // Announce any restored session to early listeners.
        _authController.add(_stateOf(FirebaseAuth.instance.currentUser));
        if (isSignedIn) unawaited(registerDeviceToken());
      }
      _initError = null;
      // Accounts are ready at this point. Notifications initialize
      // afterwards, separately and optionally; their failure must
      // never affect sign-up/sign-in (see _initMessaging).
      unawaited(_initMessaging());
    } catch (error, stackTrace) {
      _ready = false; // Guest/offline mode still works.
      _initError = error;
      debugPrint('Firebase initialization failed: $error\n$stackTrace');
    }
  }

  /// App Check (Play Integrity on Android) so Firestore/Auth can
  /// reject requests that do not come from the real app — this is
  /// what stops scripted code guessing against activationCodes.
  /// Fail-safe by design: until Karim registers the app and turns
  /// on enforcement in Firebase Console > App Check, activation
  /// may fail or tokens may be rejected, and the app must keep
  /// working exactly as before. Never blocks account readiness.
  Future<void> _activateAppCheck() async {
    try {
      await FirebaseAppCheck.instance
          .activate(providerAndroid: const AndroidPlayIntegrityProvider())
          .timeout(const Duration(seconds: 10));
    } catch (error) {
      debugPrint('App Check activation skipped/failed: $error');
    }
  }

  /// Optional, isolated notifications setup. Runs only after accounts
  /// (Auth/Firestore) are ready, in its own try/catch: any failure is
  /// recorded in [_messagingError] and swallowed, leaving [_ready]
  /// and [_initError] untouched so account actions keep working.
  Future<void> _initMessaging() async {
    if (_messagingReady) return;
    try {
      final override = _messagingInitializerOverride;
      if (override != null) {
        await override();
      } else if (_initializerOverride != null) {
        // Test seam without a messaging fake: do not touch the real
        // platform channel from unit tests.
        return;
      } else {
        FirebaseMessaging.onBackgroundMessage(
          firebaseMessagingBackgroundHandler,
        );
      }
      _messagingReady = true;
      _messagingError = null;
    } catch (error, stackTrace) {
      _messagingReady = false;
      _messagingError = error;
      debugPrint(
        'Firebase Messaging init failed (accounts unaffected): '
        '$error\n$stackTrace',
      );
    }
  }

  /// Waits for initialization before an account action, retrying once
  /// if the first attempt failed.
  Future<bool> ensureReady({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (_ready) return true;
    final deadline = DateTime.now().add(timeout);
    for (var attempt = 0; attempt < 2 && !_ready; attempt++) {
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) break;
      try {
        await _startInit().timeout(remaining);
      } on TimeoutException {
        debugPrint('Firebase initialization timed out after $timeout');
        break;
      }
      if (!_ready && attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    }
    return _ready;
  }

  Future<FirebaseAuth?> _readyAuth() async {
    if (await ensureReady()) return _auth;
    return null;
  }

  String get _unavailableAr {
    final error = _initError;
    if (error == null) {
      return 'خدمة الحسابات ما زالت تُجهَّز. تحقق من الإنترنت وحاول مرة أخرى بعد لحظات، أو تابع كضيف.';
    }
    // Surface a short diagnostic code so a screenshot identifies the
    // real initialization exception instead of a generic message.
    final raw = error.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    final diag = raw.length > 140 ? '${raw.substring(0, 140)}…' : raw;
    final suffix = ' (رمز التشخيص: ${error.runtimeType}: $diag)';
    final text = error.toString().toLowerCase();
    if (text.contains('no firebase app') ||
        text.contains('google-services') ||
        text.contains('failed to load') ||
        text.contains('options')) {
      return 'خدمة الحسابات غير مفعّلة في هذه النسخة بعد. تابع كضيف حاليًا.$suffix';
    }
    if (text.contains('socket') ||
        text.contains('network') ||
        text.contains('connection') ||
        text.contains('host lookup') ||
        text.contains('timed out') ||
        text.contains('timeout')) {
      return 'تعذّر الاتصال بخدمة الحسابات. تحقق من الإنترنت وحاول مرة أخرى، أو تابع كضيف.$suffix';
    }
    if (text.contains('missingpluginexception') ||
        text.contains('platformexception') ||
        text.contains('channel')) {
      return 'تعذّر تجهيز خدمة الحسابات على هذا الجهاز. أعد تشغيل التطبيق وحاول مرة أخرى، أو تابع كضيف.$suffix';
    }
    return 'تعذّرت تهيئة خدمة الحسابات. حاول مرة أخرى، أو تابع كضيف.$suffix';
  }

  /// Precise Arabic message for a non-auth failure, by real exception
  /// type, with a short diagnostic code so a screenshot identifies the
  /// real exception instead of blaming the network.
  static String networkErrorAr(Object error) {
    debugPrint('Auth network error: ${error.runtimeType}: $error');
    if (error is TimeoutException) {
      return 'الاتصال بطيء جدًا ولم يكتمل الطلب. جرّب شبكة أسرع وحاول مرة أخرى.';
    }
    if (error is HandshakeException) {
      return 'تعذّر إنشاء اتصال آمن بالخادم. تأكد أن تاريخ ووقت الجهاز مضبوطان تلقائيًا وحاول مرة أخرى.';
    }
    if (error is SocketException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('host lookup') || msg.contains('name resolution')) {
        return 'تعذّر الوصول إلى خادم الحسابات (مشكلة في الشبكة أو DNS). جرّب Wi-Fi أو بيانات الهاتف وحاول مرة أخرى.';
      }
      return 'انقطع الاتصال بالخادم أثناء الطلب. تحقق من الإنترنت وحاول مرة أخرى.';
    }
    final text = error.toString().toLowerCase();
    if (text.contains('clientexception') || text.contains('connection')) {
      return 'تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مرة أخرى، وإن استمرت المشكلة جرّب شبكة أخرى.';
    }
    if (text.contains('missingpluginexception') ||
        text.contains('platformexception') ||
        error is StateError ||
        error is ArgumentError ||
        error is UnimplementedError) {
      return 'تعذّر تجهيز تسجيل الدخول على هذا الجهاز. أعد تشغيل التطبيق وحاول مرة أخرى، أو تابع كضيف. (رمز التشخيص: ${error.runtimeType})';
    }
    return 'حدث خطأ غير متوقع أثناء الاتصال بالخادم. حاول مرة أخرى، أو تابع كضيف. (رمز التشخيص: ${error.runtimeType})';
  }

  static bool _isTransient(Object error) =>
      error is TimeoutException ||
      error is SocketException ||
      error.toString().toLowerCase().contains('clientexception');

  Future<T> _authRequest<T>(Future<T> Function() run) async {
    try {
      return await run().timeout(const Duration(seconds: 20));
    } catch (e) {
      if (e is FirebaseAuthException || !_isTransient(e)) rethrow;
      debugPrint('Retrying auth request after transient error: $e');
      await Future<void>.delayed(const Duration(milliseconds: 800));
      return run().timeout(const Duration(seconds: 20));
    }
  }

  String _authErrorAr(FirebaseAuthException e) {
    debugPrint('FirebaseAuth error: ${e.code}: ${e.message}');
    return switch (e.code) {
      'invalid-email' => 'صيغة الإيميل غير صحيحة.',
      'user-disabled' => 'هذا الحساب موقوف. تواصل مع الدعم.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'invalid-login-credentials' => 'الإيميل أو كلمة المرور غير صحيحة.',
      'email-already-in-use' =>
        'هذا الإيميل مسجل بالفعل. سجّل الدخول بدلًا من إنشاء حساب.',
      'weak-password' =>
        'كلمة المرور ضعيفة. استخدم 8 أحرف على الأقل بحروف وأرقام.',
      'operation-not-allowed' =>
        'طريقة تسجيل الدخول هذه غير مفعّلة بعد. استخدم طريقة أخرى حاليًا.',
      'too-many-requests' =>
        'محاولات كثيرة في وقت قصير. انتظر قليلًا ثم حاول مرة أخرى.',
      'network-request-failed' =>
        'تعذّر الاتصال بخدمة الحسابات. تحقق من الإنترنت وحاول مرة أخرى.',
      'requires-recent-login' => 'انتهت جلستك. سجّل الدخول مرة أخرى ثم حاول.',
      'account-exists-with-different-credential' =>
        'هذا الإيميل مسجل بطريقة دخول أخرى. جرّب الدخول بالإيميل وكلمة المرور.',
      _ =>
        'حدث خطأ أثناء تسجيل الدخول. حاول مرة أخرى. (رمز التشخيص: ${e.code})',
    };
  }

  Future<AuthResult> signIn(String email, String password) async {
    final auth = await _readyAuth();
    if (auth == null) {
      return AuthResult(success: false, errorAr: _unavailableAr);
    }
    try {
      final credential = await _authRequest(
        () => auth.signInWithEmailAndPassword(email: email, password: password),
      );
      final user = credential.user;
      if (user != null && !user.emailVerified) {
        // Resend the verification link, then sign back out so an
        // unverified account never syncs progress. Never claim the
        // email was sent when it was not (Karim's report: the
        // confirmation email "does not arrive" — a silently swallowed
        // resend failure made that impossible to diagnose).
        String? sendError;
        try {
          await _authRequest(() => user.sendEmailVerification());
        } on FirebaseAuthException catch (e) {
          sendError = e.code;
        } catch (e) {
          sendError = '$e';
        }
        await auth.signOut();
        return AuthResult(
          success: false,
          needsEmailConfirmation: true,
          errorAr: sendError == null
              ? 'لم يتم تأكيد الإيميل بعد. أرسلنا رابط تأكيد جديدًا إلى بريدك، افتحه ثم سجّل الدخول. إن لم تجده راجع مجلد الرسائل غير المرغوبة (Spam).'
              : 'لم يتم تأكيد الإيميل بعد، وتعذّر إرسال رابط التأكيد الآن. انتظر دقيقة ثم اضغط «إعادة إرسال رابط التأكيد». (رمز التشخيص: $sendError)',
        );
      }
      // Force a fresh ID token: if the verification link was opened
      // moments ago, a cached token can still carry
      // email_verified=false and Firestore rules would reject the
      // referral claim (Karim's report: friend confirmed, reward
      // stuck pending). Best-effort; sign-in itself already worked.
      try {
        await user?.getIdToken(true).timeout(const Duration(seconds: 10));
      } catch (_) {}
      unawaited(registerDeviceToken());
      return const AuthResult(success: true);
    } on FirebaseAuthException catch (e) {
      return AuthResult(success: false, errorAr: _authErrorAr(e));
    } catch (e) {
      return AuthResult(success: false, errorAr: networkErrorAr(e));
    }
  }

  Future<AuthResult> signUp(
    String email,
    String password, {
    String? fullName,
    DateTime? dateOfBirth,
    String? referralCode,
  }) async {
    final auth = await _readyAuth();
    if (auth == null) {
      return AuthResult(success: false, errorAr: _unavailableAr);
    }
    try {
      final name = fullName?.trim();
      final credential = await _authRequest(
        () => auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        ),
      );
      final user = credential.user;
      if (user == null) {
        return const AuthResult(
          success: false,
          errorAr: 'تعذّر إنشاء الحساب. حاول مرة أخرى.',
        );
      }
      if (name != null && name.isNotEmpty) {
        try {
          await user.updateDisplayName(name);
        } catch (_) {}
      }
      // Send the verification email FIRST, before anything else that
      // can delay or fail. Firestore rules require a verified email,
      // so writing the profile doc here always failed and only added
      // delay before the email went out; name/date of birth are kept
      // locally and written by ensureProfile() after verification.
      final store = LocalStore.instance;
      await store.ensureLoaded();
      await store.setString('pendingProfileEmail', email);
      if (name != null && name.isNotEmpty) {
        await store.setString('pendingProfileName', name);
      }
      if (dateOfBirth != null) {
        await store.setString(
          'pendingProfileDob',
          dateOfBirth.toIso8601String().split('T').first,
        );
      }
      String? sendError;
      try {
        await _authRequest(() => user.sendEmailVerification());
      } on FirebaseAuthException catch (e) {
        sendError = e.code;
      } catch (e) {
        sendError = '$e';
      }
      // Referral: register the invite as pending while this fresh,
      // still-unverified session exists. The reward itself is only
      // granted after the email is confirmed and the user signs in
      // (claimReferralRewardIfAny). The code is also kept locally as
      // a fallback if this registration fails transiently.
      String? referralNote;
      final inviteCode = referralCode?.trim() ?? '';
      if (inviteCode.isNotEmpty) {
        final normalized = normalizeReferralCode(inviteCode);
        if (normalized == null) {
          referralNote = 'كود الدعوة اللي كتبته شكله غير صحيح، فلم تُسجَّل الدعوة. حسابك اتعمل عادي.';
        } else {
          await ReferralDeviceGate.savePendingCode(normalized);
          referralNote = await _registerPendingReferral(
            code: normalized,
            inviteeName: (name == null || name.isEmpty) ? 'صديق جديد' : name,
          );
        }
      }
      // Sign out until the verification link is opened.
      await auth.signOut();
      if (sendError != null) {
        return AuthResult(
          success: false,
          needsEmailConfirmation: true,
          referralNoteAr: referralNote,
          errorAr:
              'تم إنشاء الحساب، لكن تعذّر إرسال رابط التأكيد الآن. انتظر دقيقة ثم اضغط «إعادة إرسال رابط التأكيد». (رمز التشخيص: $sendError)',
        );
      }
      return AuthResult(
        success: true,
        needsEmailConfirmation: true,
        referralNoteAr: referralNote,
      );
    } on FirebaseAuthException catch (e) {
      return AuthResult(success: false, errorAr: _authErrorAr(e));
    } catch (e) {
      return AuthResult(success: false, errorAr: networkErrorAr(e));
    }
  }

  /// Explicit "resend verification email" for the auth screen button.
  /// Signs in with the entered credentials, sends a fresh link if the
  /// account is still unverified, and signs back out. Reports honestly
  /// whether the email was actually accepted by the server.
  Future<AuthResult> resendVerificationEmail(
    String email,
    String password,
  ) async {
    final auth = await _readyAuth();
    if (auth == null) {
      return AuthResult(success: false, errorAr: _unavailableAr);
    }
    try {
      final credential = await _authRequest(
        () => auth.signInWithEmailAndPassword(email: email, password: password),
      );
      final user = credential.user;
      if (user == null) {
        return const AuthResult(
          success: false,
          errorAr: 'تعذّر إعادة الإرسال. حاول مرة أخرى.',
        );
      }
      if (user.emailVerified) {
        return const AuthResult(success: true);
      }
      await _authRequest(() => user.sendEmailVerification());
      await auth.signOut();
      return const AuthResult(success: true, needsEmailConfirmation: true);
    } on FirebaseAuthException catch (e) {
      try {
        await auth.signOut();
      } catch (_) {}
      return AuthResult(
        success: false,
        needsEmailConfirmation: true,
        errorAr: _authErrorAr(e),
      );
    } catch (e) {
      try {
        await auth.signOut();
      } catch (_) {}
      return AuthResult(
        success: false,
        needsEmailConfirmation: true,
        errorAr: networkErrorAr(e),
      );
    }
  }

  /// Native Google sign-in (account picker on device, no browser
  /// deep-link round trip), exchanged for a Firebase credential.
  Future<AuthResult> signInWithGoogle() async {
    if (_googleOverride != null) {
      if (!await ensureReady()) {
        return AuthResult(success: false, errorAr: _unavailableAr);
      }
      return _googleOverride();
    }
    final auth = await _readyAuth();
    if (auth == null) {
      return AuthResult(success: false, errorAr: _unavailableAr);
    }
    try {
      final google = GoogleSignIn.instance;
      if (!_googleInitialized) {
        await google.initialize();
        _googleInitialized = true;
      }
      final account = await google.authenticate().timeout(
        const Duration(minutes: 2),
      );
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        return const AuthResult(
          success: false,
          errorAr: 'تعذّر إكمال تسجيل الدخول بجوجل. حاول مرة أخرى أو استخدم الإيميل.',
        );
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      await _authRequest(() => auth.signInWithCredential(credential));
      unawaited(registerDeviceToken());
      return const AuthResult(success: true);
    } on GoogleSignInException catch (e) {
      debugPrint('Google sign-in error: ${e.code}: ${e.description}');
      return AuthResult(
        success: false,
        errorAr: switch (e.code) {
          GoogleSignInExceptionCode.canceled =>
            'أُلغي تسجيل الدخول بجوجل. يمكنك المحاولة مرة أخرى.',
          GoogleSignInExceptionCode.interrupted =>
            'توقف تسجيل الدخول بجوجل. حاول مرة أخرى أو استخدم الإيميل.',
          _ =>
            'تعذّر تسجيل الدخول بجوجل على هذا الجهاز. حاول مرة أخرى أو استخدم الإيميل. (رمز التشخيص: ${e.code.name})',
        },
      );
    } on FirebaseAuthException catch (e) {
      return AuthResult(success: false, errorAr: _authErrorAr(e));
    } catch (e) {
      return AuthResult(success: false, errorAr: networkErrorAr(e));
    }
  }

  Future<AuthResult> resetPassword(String email) async {
    final auth = await _readyAuth();
    if (auth == null) {
      return AuthResult(success: false, errorAr: _unavailableAr);
    }
    try {
      await _authRequest(() => auth.sendPasswordResetEmail(email: email));
      return const AuthResult(success: true);
    } on FirebaseAuthException catch (e) {
      // Do not reveal whether the email is registered.
      if (e.code == 'user-not-found' || e.code == 'invalid-email') {
        return const AuthResult(success: true);
      }
      return AuthResult(success: false, errorAr: _authErrorAr(e));
    } catch (e) {
      return AuthResult(success: false, errorAr: networkErrorAr(e));
    }
  }

  Future<AuthResult> updatePassword(String newPassword) async {
    final user = currentUser;
    if (!_ready || user == null) {
      return const AuthResult(
        success: false,
        errorAr: 'انتهت جلستك. سجّل الدخول مرة أخرى ثم حاول.',
      );
    }
    try {
      await _authRequest(() => user.updatePassword(newPassword));
      return const AuthResult(success: true);
    } on FirebaseAuthException catch (e) {
      return AuthResult(success: false, errorAr: _authErrorAr(e));
    } catch (e) {
      return AuthResult(success: false, errorAr: networkErrorAr(e));
    }
  }

  Future<bool> hasPendingQuizResults() async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    return (prefs.getStringList(_pendingQuizKey) ?? []).isNotEmpty;
  }

  Future<void> clearPendingQuizResults() async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    await prefs.remove(_pendingQuizKey);
  }

  /// Sign-in methods on the current account, so the delete dialog can
  /// ask for the right re-authentication (password vs Google).
  bool get hasPasswordProvider =>
      currentUser?.providerData.any((p) => p.providerId == 'password') ?? false;

  bool get hasGoogleProvider =>
      currentUser?.providerData.any((p) => p.providerId == 'google.com') ??
      false;

  /// Permanently delete the signed-in account: re-authenticate first
  /// (so a failure leaves everything intact), then delete the user's
  /// Firestore data (users/{uid} and its subcollections), then delete
  /// the Firebase Auth account itself. Any partial failure is reported
  /// as such — never a silent half-delete. The subscriptions document
  /// cannot be deleted from the app (Firestore rules: write is
  /// server-only); it becomes unreachable once the Auth account is
  /// gone, and deleting the account does not cancel a store
  /// subscription.
  Future<DeleteAccountResult> deleteAccount({String? password}) async {
    if (_deleteOverride != null) {
      if (!await ensureReady()) {
        return DeleteAccountResult(success: false, errorAr: _unavailableAr);
      }
      return _deleteOverride(password);
    }
    final auth = await _readyAuth();
    final user = auth?.currentUser;
    if (auth == null || user == null) {
      return DeleteAccountResult(
        success: false,
        errorAr: auth == null
            ? _unavailableAr
            : 'لا يوجد حساب مسجل الدخول لحذفه.',
      );
    }
    final uid = user.uid;

    // 1) Re-authenticate before deleting anything.
    try {
      if (hasPasswordProvider) {
        final email = user.email;
        if (email == null || password == null || password.isEmpty) {
          return const DeleteAccountResult(
            success: false,
            errorAr: 'اكتب كلمة المرور الحالية لتأكيد حذف الحساب.',
          );
        }
        await _authRequest(
          () => user.reauthenticateWithCredential(
            EmailAuthProvider.credential(email: email, password: password),
          ),
        );
      } else if (hasGoogleProvider) {
        final google = GoogleSignIn.instance;
        if (!_googleInitialized) {
          await google.initialize();
          _googleInitialized = true;
        }
        final account = await google.authenticate().timeout(
          const Duration(minutes: 2),
        );
        final idToken = account.authentication.idToken;
        if (idToken == null || idToken.isEmpty) {
          return const DeleteAccountResult(
            success: false,
            errorAr:
                'تعذّر تأكيد هويتك بجوجل، فلم يُحذف أي شيء. حاول مرة أخرى.',
          );
        }
        final credential = GoogleAuthProvider.credential(idToken: idToken);
        final result = await _authRequest(
          () => user.reauthenticateWithCredential(credential),
        );
        if (result.user?.uid != uid) {
          return const DeleteAccountResult(
            success: false,
            errorAr:
                'اخترت حساب جوجل مختلفًا عن حسابك الحالي، فلم يُحذف أي شيء.',
          );
        }
      }
    } on GoogleSignInException catch (e) {
      return DeleteAccountResult(
        success: false,
        errorAr: e.code == GoogleSignInExceptionCode.canceled
            ? 'أُلغي تأكيد الهوية بجوجل، فلم يُحذف أي شيء.'
            : 'تعذّر تأكيد هويتك بجوجل، فلم يُحذف أي شيء. حاول مرة أخرى.',
      );
    } on FirebaseAuthException catch (e) {
      return DeleteAccountResult(
        success: false,
        errorAr: e.code == 'wrong-password' || e.code == 'invalid-credential'
            ? 'كلمة المرور غير صحيحة، فلم يُحذف أي شيء.'
            : '${_authErrorAr(e)} لم يُحذف أي شيء.',
      );
    } catch (e) {
      return DeleteAccountResult(
        success: false,
        errorAr: '${networkErrorAr(e)} لم يُحذف أي شيء.',
      );
    }

    // 2) Delete Firestore data. On failure the Auth account stays, so
    // the user can sign in and retry the deletion.
    var firestoreDeleted = false;
    try {
      final doc = _userDoc(uid);
      if (doc != null) {
        for (final sub in ['data', 'quizResults', 'devices']) {
          await _deleteCollection(doc.collection(sub));
        }
        await doc.delete().timeout(const Duration(seconds: 15));
      }
      firestoreDeleted = true;
    } catch (e) {
      debugPrint('Firestore delete failed: $e');
      return DeleteAccountResult(
        success: false,
        errorAr:
            'تعذّر حذف بياناتك من الخادم، فأوقفنا الحذف وحسابك ما زال موجودًا. تحقق من الإنترنت وحاول مرة أخرى. (رمز التشخيص: ${e.runtimeType})',
      );
    }

    // 3) Delete the Auth account itself.
    try {
      await _authRequest(() => user.delete());
    } on FirebaseAuthException catch (e) {
      return DeleteAccountResult(
        success: false,
        firestoreDeleted: firestoreDeleted,
        errorAr:
            'حُذفت بياناتك من الخادم، لكن تعذّر حذف حساب الدخول نفسه الآن. سجّل الدخول مرة أخرى ثم أعد طلب الحذف لإتمامه. (رمز التشخيص: ${e.code})',
      );
    } catch (e) {
      return DeleteAccountResult(
        success: false,
        firestoreDeleted: firestoreDeleted,
        errorAr: 'حُذفت بياناتك من الخادم، لكن تعذّر حذف حساب الدخول نفسه الآن. سجّل الدخول مرة أخرى ثم أعد طلب الحذف لإتمامه.',
      );
    }
    try {
      if (_googleInitialized) await GoogleSignIn.instance.signOut();
    } catch (_) {}
    _authController.add(const AppAuthState());
    return const DeleteAccountResult(
      success: true,
      firestoreDeleted: true,
      authDeleted: true,
    );
  }

  Future<void> _deleteCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    while (true) {
      final snap = await collection
          .limit(100)
          .get()
          .timeout(const Duration(seconds: 15));
      if (snap.docs.isEmpty) return;
      final batch = collection.firestore.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit().timeout(const Duration(seconds: 15));
      if (snap.docs.length < 100) return;
    }
  }

  Future<void> signOut() async {
    try {
      await _auth?.signOut();
    } catch (_) {
      // Local guest mode continues regardless.
    }
    try {
      if (_googleInitialized) await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  // ---- Firestore ----

  DocumentReference<Map<String, dynamic>>? _userDoc(String uid) =>
      _db?.collection('users').doc(uid);

  Future<void> _writeProfileDoc({
    required String uid,
    String? email,
    String? displayName,
    DateTime? dateOfBirth,
    String? level,
    String? goal,
    int? dailyGoalMinutes,
  }) async {
    final doc = _userDoc(uid);
    if (doc == null) return;
    try {
      final existing = await doc.get().timeout(const Duration(seconds: 10));
      await doc
          .set({
            'email': ?email,
            if (displayName != null && displayName.isNotEmpty)
              'displayName': displayName,
            if (dateOfBirth != null)
              'dateOfBirth': dateOfBirth.toIso8601String().split('T').first,
            'level': ?level,
            'goal': ?goal,
            'dailyGoalMinutes': ?dailyGoalMinutes,
            if (!existing.exists) 'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true))
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('Profile write failed: $e');
    }
  }

  /// Create/update the profile document on sign-in.
  Future<void> ensureProfile({
    required String level,
    required String goal,
  }) async {
    final user = currentUser;
    if (!_ready || user == null || !isSignedIn) return;
    // Name/date of birth captured at sign-up (before verification,
    // when Firestore rules still block writes) are applied now.
    final store = LocalStore.instance;
    await store.ensureLoaded();
    final pendingEmail = store.getString('pendingProfileEmail');
    DateTime? dob;
    String? pendingName;
    if (pendingEmail != null && pendingEmail == user.email) {
      pendingName = store.getString('pendingProfileName');
      dob = DateTime.tryParse(store.getString('pendingProfileDob') ?? '');
    }
    await _writeProfileDoc(
      uid: user.uid,
      email: user.email,
      displayName: displayNameOf(user) ?? pendingName,
      dateOfBirth: dob,
      level: level,
      goal: goal,
    );
  }

  /// Save edited profile fields for a signed-in (Google or email)
  /// account: display name on the Auth user plus the full profile in
  /// Firestore users/{uid}. Returns false when offline/not signed in;
  /// the caller keeps the local copy either way.
  Future<bool> updateProfile({
    required String displayName,
    DateTime? dateOfBirth,
    required String level,
    required String goal,
    required int dailyGoalMinutes,
  }) async {
    final user = currentUser;
    if (!_ready || user == null || !isSignedIn) return false;
    try {
      if (displayName.trim().isNotEmpty &&
          displayName.trim() != user.displayName) {
        await user.updateDisplayName(displayName.trim());
      }
    } catch (e) {
      debugPrint('updateDisplayName failed: $e');
    }
    await _writeProfileDoc(
      uid: user.uid,
      email: user.email,
      displayName: displayName.trim(),
      dateOfBirth: dateOfBirth,
      level: level,
      goal: goal,
      dailyGoalMinutes: dailyGoalMinutes,
    );
    _authController.add(_stateOf(currentUser));
    return true;
  }

  /// Read the saved profile document (null for guest/offline/no doc).
  Future<Map<String, dynamic>?> fetchProfile() async {
    final user = currentUser;
    final doc = user == null ? null : _userDoc(user.uid);
    if (doc == null || !isSignedIn) return null;
    try {
      final snap = await doc.get().timeout(const Duration(seconds: 10));
      return snap.data();
    } catch (e) {
      debugPrint('Profile read failed: $e');
      return null;
    }
  }

  static DateTime? _asDate(Object? value) => switch (value) {
    Timestamp t => t.toDate(),
    String s => DateTime.tryParse(s),
    _ => null,
  };

  /// Subscription status + activation history. The app never writes
  /// subscriptions directly; the only write path is redeeming a valid
  /// one-time code in [redeemActivationCode], enforced by rules.
  Future<SubscriptionInfo> fetchSubscription() async {
    final db = _db;
    final user = currentUser;
    if (db == null || user == null || !isSignedIn) {
      return const SubscriptionInfo();
    }
    try {
      final ref = db.collection('subscriptions').doc(user.uid);
      final snap = await ref.get().timeout(const Duration(seconds: 10));
      final data = snap.data();
      if (data == null) return const SubscriptionInfo();
      var history = const <ActivationRecord>[];
      try {
        final acts = await ref
            .collection('activations')
            .orderBy('activatedAt', descending: true)
            .limit(20)
            .get()
            .timeout(const Duration(seconds: 10));
        history = [
          for (final doc in acts.docs)
            if (_asDate(doc.data()['activatedAt']) != null &&
                _asDate(doc.data()['expiresAt']) != null)
              ActivationRecord(
                package: doc.data()['package']?.toString() ?? 'monthly',
                durationDays:
                    (doc.data()['durationDays'] as num?)?.toInt() ?? 30,
                activatedAt: _asDate(doc.data()['activatedAt'])!,
                expiresAt: _asDate(doc.data()['expiresAt'])!,
              ),
        ];
      } catch (_) {
        // History is display-only; status above still counts.
      }
      return SubscriptionInfo(
        plan: data['plan']?.toString() ?? 'free',
        status: data['status']?.toString() ?? 'inactive',
        package: data['package']?.toString(),
        startedAt: _asDate(data['startedAt']),
        expiresAt: _asDate(data['expiresAt']),
        history: history,
      );
    } catch (_) {
      return const SubscriptionInfo();
    }
  }

  /// Redeem a one-time activation code for the signed-in account.
  ///
  /// Only the SHA-256 hash of the code is sent (as the document id).
  /// One atomic transaction: verify the code exists, is unused and not
  /// expired; mark it used by this account; extend the subscription
  /// (from the current expiry while active); record the activation.
  /// Firestore rules re-check every step server-side, so a tampered
  /// client cannot grant itself Pro or reuse a code. After the first
  /// successful activation the code is bound to that account and any
  /// later attempt is rejected as already used.
  bool _redeemInFlight = false;

  Future<RedeemResult> redeemActivationCode(String rawCode) async {
    // One redemption at a time: a double tap (or two screens) must
    // never race the same code through two transactions.
    if (_redeemInFlight) {
      return const RedeemResult(
        success: false,
        failureKind: RedeemFailureKind.unavailable,
        errorAr: 'جارٍ تفعيل الكود الآن، استنى لحظة.',
      );
    }
    _redeemInFlight = true;
    try {
      return await _redeemActivationCode(rawCode);
    } finally {
      _redeemInFlight = false;
    }
  }

  Future<RedeemResult> _redeemActivationCode(String rawCode) async {
    final override = _redeemOverride;
    if (override != null) return override(rawCode);
    if (!isPlausibleActivationCode(rawCode)) {
      return const RedeemResult(
        success: false,
        failureKind: RedeemFailureKind.invalidCode,
        errorAr: 'الكود غير مكتمل. تأكد من كتابته كاملًا كما وصلك.',
      );
    }
    if (!await ensureReady()) {
      return const RedeemResult(
        success: false,
        failureKind: RedeemFailureKind.unavailable,
        errorAr: 'خدمة الحسابات غير متاحة الآن. حاول مرة أخرى بعد قليل.',
      );
    }
    final db = _db;
    final user = currentUser;
    if (db == null || user == null || !isSignedIn) {
      return const RedeemResult(
        success: false,
        failureKind: RedeemFailureKind.unavailable,
        errorAr:
            'فعّل الكود بعد تسجيل الدخول بحساب مؤكد، لأن الباقة ترتبط بحسابك.',
      );
    }
    final hash = activationCodeHash(rawCode);
    final codeRef = db.collection('activationCodes').doc(hash);
    final subRef = db.collection('subscriptions').doc(user.uid);
    try {
      final info = await db
          .runTransaction<SubscriptionInfo>((tx) async {
            final codeSnap = await tx.get(codeRef);
            if (!codeSnap.exists) {
              throw const _RedeemFailure(
                'الكود غير صحيح. تأكد منه وحاول مرة أخرى.',
              );
            }
            final code = codeSnap.data()!;
            if (code['used'] == true) {
              throw const _RedeemFailure(
                'هذا الكود مستخدم من قبل. كل كود يعمل مرة واحدة فقط ويرتبط بالحساب الذي فعّله.',
              );
            }
            final codeExpires = _asDate(code['expiresAt']);
            if (codeExpires != null && !codeExpires.isAfter(DateTime.now())) {
              throw const _RedeemFailure(
                'انتهت صلاحية هذا الكود. تواصل مع الدعم للحصول على كود جديد.',
              );
            }
            final package = code['package']?.toString() ?? 'monthly';
            final durationDays =
                (code['durationDays'] as num?)?.toInt() ??
                (package == 'yearly' ? 365 : 30);
            final subSnap = await tx.get(subRef);
            final sub = subSnap.data();
            final now = DateTime.now();
            final currentExpiry = _asDate(sub?['expiresAt']);
            final wasActive =
                sub?['plan'] == 'pro' &&
                currentExpiry != null &&
                currentExpiry.isAfter(now);
            final newExpiry = extendedExpiry(
              now: now,
              currentExpiry: currentExpiry,
              durationDays: durationDays,
            );
            final startedAt = wasActive
                ? (_asDate(sub?['startedAt']) ?? now)
                : now;
            tx.update(codeRef, {
              'used': true,
              'usedBy': user.uid,
              'usedAt': FieldValue.serverTimestamp(),
            });
            tx.set(subRef, {
              'plan': 'pro',
              'status': 'active',
              'package': package,
              'startedAt': Timestamp.fromDate(startedAt),
              'expiresAt': Timestamp.fromDate(newExpiry),
              'lastCodeHash': hash,
              'updatedAt': FieldValue.serverTimestamp(),
            });
            tx.set(subRef.collection('activations').doc(hash), {
              'package': package,
              'durationDays': durationDays,
              'activatedAt': FieldValue.serverTimestamp(),
              'expiresAt': Timestamp.fromDate(newExpiry),
            });
            return SubscriptionInfo(
              plan: 'pro',
              status: 'active',
              package: package,
              startedAt: startedAt,
              expiresAt: newExpiry,
            );
          })
          .timeout(const Duration(seconds: 25));
      // Refresh with history for the management screen.
      final refreshed = await fetchSubscription();
      return RedeemResult(
        success: true,
        subscription: refreshed.isPro ? refreshed : info,
      );
    } on _RedeemFailure catch (e) {
      // Wrong / already used / expired code: counts toward lockout.
      return RedeemResult(
        success: false,
        failureKind: RedeemFailureKind.invalidCode,
        errorAr: e.messageAr,
      );
    } on FirebaseException catch (e) {
      debugPrint('Redeem failed: ${e.code} ${e.message}');
      return RedeemResult(
        success: false,
        failureKind: RedeemFailureKind.unavailable,
        errorAr: switch (e.code) {
          'permission-denied' => 'تعذّر تفعيل الكود الآن. تأكد أنك مسجل الدخول بحساب مؤكد، وإن استمرت المشكلة تواصل مع الدعم.',
          'unavailable' || 'deadline-exceeded' => 'تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مرة أخرى، الكود لم يُستخدم.',
          _ => 'حدث خطأ أثناء التفعيل. الكود لم يُستخدم، حاول مرة أخرى.',
        },
      );
    } catch (e) {
      debugPrint('Redeem failed: $e');
      return const RedeemResult(
        success: false,
        failureKind: RedeemFailureKind.other,
        errorAr: 'حدث خطأ أثناء التفعيل. الكود لم يُستخدم، حاول مرة أخرى.',
      );
    }
  }

  // ---- Friend referrals ----
  //
  // Karim's rules: 3 free Pro days to BOTH sides per successful
  // friend, max 10 successful invites, code entry field once per
  // device, nothing in guest mode, reward only after email
  // confirmation, once per friend, no self-referral. The reward is
  // one atomic transaction (referral flip + inviter counter + both
  // subscription extensions) re-validated server-side by Firestore
  // rules, so a tampered client cannot grant itself days, exceed
  // the cap, or claim twice. A one-time device claim keyed by a
  // hash of the Android ID stops repeat fake accounts on the same
  // device even after reinstall (factory reset still resets it).

  static const _deviceChannel = MethodChannel(
    'com.karim.englishlearningapp/device',
  );

  Future<String> _referralDeviceHash() async {
    String? androidId;
    try {
      androidId = await _deviceChannel
          .invokeMethod<String>('getAndroidId')
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Tests/web/no handler: fall back to a per-install id.
    }
    return ReferralDeviceGate.deviceClaimHash(androidId);
  }

  bool _referralClaimInFlight = false;

  /// The signed-in user's personal referral code, created on first
  /// use. Guests get null — referral features need an account.
  Future<String?> ensureReferralCode() async {
    if (!await ensureReady()) return null;
    final db = _db;
    final user = currentUser;
    if (db == null || user == null || !isSignedIn) return null;
    try {
      final profile = await _userDoc(user.uid)
          ?.get()
          .timeout(const Duration(seconds: 10));
      final existing = profile?.data()?['referralCode']?.toString();
      if (existing != null && normalizeReferralCode(existing) != null) {
        return normalizeReferralCode(existing);
      }
      for (var attempt = 0; attempt < 5; attempt++) {
        final code = generateReferralCode();
        try {
          await db
              .runTransaction<void>((tx) async {
                final codeRef = db.collection('referralCodes').doc(code);
                final codeSnap = await tx.get(codeRef);
                if (codeSnap.exists) {
                  throw const _ReferralFailure('collision');
                }
                tx.set(codeRef, {
                  'ownerUid': user.uid,
                  'createdAt': FieldValue.serverTimestamp(),
                });
                tx.set(_userDoc(user.uid)!, {
                  'referralCode': code,
                  'updatedAt': FieldValue.serverTimestamp(),
                }, SetOptions(merge: true));
              })
              .timeout(const Duration(seconds: 20));
          return code;
        } on _ReferralFailure {
          continue; // Code collision: generate another.
        }
      }
      return null;
    } catch (e) {
      debugPrint('ensureReferralCode failed: $e');
      return null;
    }
  }

  /// Referral page data for a signed-in user (null for guest or
  /// when offline/unavailable; the page offers retry).
  Future<ReferralOverview?> fetchReferralOverview() async {
    // Retry our own pending reward first: if this user was invited,
    // confirmed their email and signed in, opening this page must
    // land the 3 days even if the sign-in sync claim was missed or
    // failed transiently. Idempotent; guests get null below.
    await claimReferralRewardIfAny();
    final override = _referralOverviewOverride;
    if (override != null) return override();
    if (!await ensureReady()) return null;
    final db = _db;
    final user = currentUser;
    if (db == null || user == null || !isSignedIn) return null;
    try {
      final code = await ensureReferralCode();
      if (code == null) return null;
      var successful = 0;
      try {
        final stats = await db
            .collection('referralStats')
            .doc(user.uid)
            .get()
            .timeout(const Duration(seconds: 10));
        successful = (stats.data()?['successfulCount'] as num?)?.toInt() ?? 0;
      } catch (_) {
        // No stats yet = no successful invites.
      }
      var friends = const <ReferralFriend>[];
      try {
        final snap = await db
            .collection('referrals')
            .where('inviterUid', isEqualTo: user.uid)
            .limit(50)
            .get()
            .timeout(const Duration(seconds: 10));
        friends =
            [
              for (final doc in snap.docs)
                ReferralFriend(
                  name: doc.data()['inviteeName']?.toString() ?? 'صديق جديد',
                  rewarded: doc.data()['status'] == 'rewarded',
                  createdAt: _asDate(doc.data()['createdAt']),
                ),
            ]..sort(
              (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
                a.createdAt ?? DateTime(0),
              ),
            );
      } catch (e) {
        debugPrint('Referral friends read failed: $e');
      }
      return ReferralOverview(
        code: code,
        successfulCount: successful,
        friends: friends,
      );
    } catch (e) {
      debugPrint('fetchReferralOverview failed: $e');
      return null;
    }
  }

  /// Register a pending referral right after email sign-up, while
  /// the fresh unverified session still exists. Returns an honest
  /// Arabic note for the sign-up result. The reward lands later,
  /// after email confirmation + sign-in.
  Future<String?> _registerPendingReferral({
    required String code,
    required String inviteeName,
  }) async {
    final db = _db;
    final user = currentUser;
    if (db == null || user == null) {
      return 'تعذّر تسجيل كود الدعوة الآن، لكنه محفوظ وهنحاول تاني بعد تأكيد إيميلك وتسجيل الدخول.';
    }
    try {
      final deviceHash = await _referralDeviceHash();
      await db
          .runTransaction<void>((tx) async {
            final codeSnap = await tx.get(
              db.collection('referralCodes').doc(code),
            );
            if (!codeSnap.exists) {
              throw const _ReferralFailure(
                'كود الدعوة غير صحيح، فلم تُسجَّل الدعوة. حسابك اتعمل عادي.',
              );
            }
            final inviterUid = codeSnap.data()?['ownerUid']?.toString() ?? '';
            if (inviterUid.isEmpty || inviterUid == user.uid) {
              throw const _ReferralFailure(
                'كود الدعوة غير صالح لحسابك، فلم تُسجَّل الدعوة.',
              );
            }
            final referralRef = db.collection('referrals').doc(user.uid);
            final existing = await tx.get(referralRef);
            if (existing.exists) {
              throw const _ReferralFailure('الدعوة مسجلة بالفعل لهذا الحساب.');
            }
            tx.set(db.collection('referralDevices').doc(deviceHash), {
              'inviteeUid': user.uid,
              'createdAt': FieldValue.serverTimestamp(),
            });
            tx.set(referralRef, {
              'inviterUid': inviterUid,
              'code': code,
              'inviteeName': inviteeName,
              'deviceHash': deviceHash,
              'status': 'pending',
              'createdAt': FieldValue.serverTimestamp(),
              'rewardedAt': null,
            });
          })
          .timeout(const Duration(seconds: 20));
      return 'اتسجلت دعوتك! أكّد إيميلك وسجّل الدخول، وهتوصلك أنت وصديقك 3 أيام برو مجانًا تلقائيًا، من غير موافقة من الإدارة.';
    } on _ReferralFailure catch (e) {
      await ReferralDeviceGate.clearPendingCode();
      return e.messageAr;
    } on FirebaseException catch (e) {
      debugPrint('Pending referral failed: ${e.code} ${e.message}');
      if (e.code == 'permission-denied') {
        await ReferralDeviceGate.clearPendingCode();
        return 'تعذّر تسجيل كود الدعوة: ممكن يكون الجهاز ده استخدم دعوة قبل كده. حسابك اتعمل عادي.';
      }
      return 'تعذّر تسجيل كود الدعوة الآن، لكنه محفوظ وهنحاول تاني بعد تأكيد إيميلك وتسجيل الدخول.';
    } catch (e) {
      debugPrint('Pending referral failed: $e');
      return 'تعذّر تسجيل كود الدعوة الآن، لكنه محفوظ وهنحاول تاني بعد تأكيد إيميلك وتسجيل الدخول.';
    }
  }

  Map<String, dynamic> _referralSubscriptionWrite(
    Map<String, dynamic>? existing,
    DateTime now,
  ) {
    final currentExpiry = _asDate(existing?['expiresAt']);
    final wasActive =
        existing?['plan'] == 'pro' &&
        currentExpiry != null &&
        currentExpiry.isAfter(now);
    return {
      'plan': 'pro',
      'status': 'active',
      'package': existing?['package']?.toString() ?? 'referral',
      'startedAt': Timestamp.fromDate(
        wasActive ? (_asDate(existing?['startedAt']) ?? now) : now,
      ),
      'expiresAt': Timestamp.fromDate(
        extendedExpiry(
          now: now,
          currentExpiry: currentExpiry,
          durationDays: kReferralRewardDays,
        ),
      ),
      'source': 'referral',
      if (existing?['lastCodeHash'] != null)
        'lastCodeHash': existing!['lastCodeHash'],
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Grant the referral reward when one is waiting for the signed-in
  /// (verified) user: a pending referral from email sign-up, or a
  /// locally stored code from the create-account form (Google).
  /// Returns null when there is nothing to claim. Idempotent and
  /// safe to call on every sign-in.
  Future<ReferralResult?> claimReferralRewardIfAny() async {
    final override = _referralClaimOverride;
    if (override != null) return override();
    if (_referralClaimInFlight) return null;
    if (!await ensureReady()) return null;
    final db = _db;
    final user = currentUser;
    if (db == null || user == null) return null;
    // Refresh the session before judging verification: a user who
    // just opened the confirmation link can still hold a cached
    // user/token with email_verified=false, and Firestore rules
    // check the token claim. Without this the reward stayed
    // pending even though the email WAS confirmed (Karim's
    // report). Guests (no user) never reach here.
    if (!user.emailVerified) {
      try {
        await user.reload().timeout(const Duration(seconds: 10));
        await user.getIdToken(true).timeout(const Duration(seconds: 10));
      } catch (_) {}
    }
    if (!isSignedIn) return null;
    _referralClaimInFlight = true;
    try {
      final referralRef = db.collection('referrals').doc(user.uid);
      var existing = await referralRef.get().timeout(
        const Duration(seconds: 10),
      );
      final localCode = await ReferralDeviceGate.pendingCode();
      if (existing.exists && existing.data()?['status'] == 'rewarded') {
        await ReferralDeviceGate.clearPendingCode();
        return null; // Already granted earlier; nothing new.
      }
      if (!existing.exists && localCode == null) return null;
      if (!existing.exists) {
        // Direct claim (Google / fallback code kept locally):
        // register the pending referral FIRST, in its own
        // transaction, then grant below. The reward transaction
        // must read the inviter's subscription to extend it, and
        // Firestore rules only allow that read to an invitee with
        // a pending referral naming that inviter — reading it
        // without the pending record was permission-denied and
        // silently killed every claim (root cause of Karim's
        // stuck-pending report).
        final normalized = normalizeReferralCode(localCode ?? '');
        if (normalized == null) {
          await ReferralDeviceGate.clearPendingCode();
          return const ReferralResult(
            success: false,
            definitive: true,
            errorAr: 'كود الدعوة غير صحيح.',
          );
        }
        final note = await _registerPendingReferral(
          code: normalized,
          inviteeName:
              displayNameOf(user) ??
              user.email?.split('@').first ??
              'صديق جديد',
        );
        existing = await referralRef.get().timeout(const Duration(seconds: 10));
        if (!existing.exists) {
          return ReferralResult(
            success: false,
            errorAr: note ?? 'تعذّر تسجيل الدعوة الآن. هنحاول تاني تلقائيًا عند تسجيل الدخول.',
          );
        }
      }

      await db
          .runTransaction<void>((tx) async {
            // All reads first (Firestore transaction rule).
            final referralSnap = await tx.get(referralRef);
            if (!referralSnap.exists) {
              throw const _ReferralFailure(
                'الدعوة غير مسجلة بعد. هنحاول تاني تلقائيًا عند تسجيل الدخول.',
              );
            }
            final data = referralSnap.data()!;
            if (data['status'] == 'rewarded') return;
            final inviterUid = data['inviterUid']?.toString() ?? '';
            if (inviterUid.isEmpty || inviterUid == user.uid) {
              throw const _ReferralFailure('لا يمكنك استخدام كود دعوتك لنفسك.');
            }
            final statsRef = db.collection('referralStats').doc(inviterUid);
            final statsSnap = await tx.get(statsRef);
            final count =
                (statsSnap.data()?['successfulCount'] as num?)?.toInt() ?? 0;
            if (count >= kReferralMaxInvites) {
              throw const _ReferralFailure(
                'صاحب الدعوة وصل للحد الأقصى (10 دعوات ناجحة)، فلا مكافأة جديدة.',
              );
            }
            final inviterSubRef = db
                .collection('subscriptions')
                .doc(inviterUid);
            final inviteeSubRef = db.collection('subscriptions').doc(user.uid);
            final inviterSubSnap = await tx.get(inviterSubRef);
            final inviteeSubSnap = await tx.get(inviteeSubRef);
            final now = DateTime.now();
            tx.update(referralRef, {
              'status': 'rewarded',
              'rewardedAt': FieldValue.serverTimestamp(),
            });
            tx.set(statsRef, {
              'successfulCount': count + 1,
              'daysEarned': (count + 1) * kReferralRewardDays,
              'updatedAt': FieldValue.serverTimestamp(),
            });
            tx.set(
              inviteeSubRef,
              _referralSubscriptionWrite(inviteeSubSnap.data(), now),
            );
            tx.set(
              inviterSubRef,
              _referralSubscriptionWrite(inviterSubSnap.data(), now),
            );
          })
          .timeout(const Duration(seconds: 25));
      await ReferralDeviceGate.clearPendingCode();
      return const ReferralResult(success: true, rewarded: true);
    } on _ReferralFailure catch (e) {
      await ReferralDeviceGate.clearPendingCode();
      return ReferralResult(
        success: false,
        definitive: true,
        errorAr: e.messageAr,
      );
    } on FirebaseException catch (e) {
      debugPrint('Referral claim failed: ${e.code} ${e.message}');
      if (e.code == 'permission-denied') {
        // Server rules rejected it: device already used, not a new
        // account, cap reached, or rules not published yet. Keep the
        // pending code only when a referral record already exists
        // (rules may simply not be published yet); otherwise this
        // device/account cannot claim.
        return const ReferralResult(
          success: false,
          errorAr: 'تعذّر منح مكافأة الدعوة الآن، وهنحاول تاني تلقائيًا عند تسجيل الدخول — لا تحتاج موافقة من الإدارة. إن استمرت، ممكن يكون الجهاز أو الحساب استخدم دعوة قبل كده أو صاحب الدعوة وصل للحد الأقصى.',
        );
      }
      return const ReferralResult(
        success: false,
        errorAr: 'تعذّر الاتصال بالخادم لمنح مكافأة الدعوة. هنحاول تاني عند تسجيل الدخول.',
      );
    } catch (e) {
      debugPrint('Referral claim failed: $e');
      return const ReferralResult(
        success: false,
        errorAr: 'تعذّر منح مكافأة الدعوة الآن. هنحاول تاني عند تسجيل الدخول.',
      );
    } finally {
      _referralClaimInFlight = false;
    }
  }

  Future<ProgressSnapshot?> fetchCloudProgress() async {
    final user = currentUser;
    final doc = user == null ? null : _userDoc(user.uid);
    if (doc == null || !isSignedIn) return null;
    try {
      final snap = await doc
          .collection('data')
          .doc('progress')
          .get()
          .timeout(const Duration(seconds: 10));
      final data = snap.data();
      if (data == null) return null;
      return ProgressSnapshot.fromRow(data);
    } catch (_) {
      return null;
    }
  }

  /// Push progress; returns false on failure so the caller can mark it
  /// pending and retry on the next change / sign-in / app start.
  Future<bool> pushProgress(ProgressSnapshot snapshot) async {
    final user = currentUser;
    final doc = user == null ? null : _userDoc(user.uid);
    if (doc == null || !isSignedIn) return false;
    try {
      final row = snapshot.toRow(user!.uid)..remove('user_id');
      await doc
          .collection('data')
          .doc('progress')
          .set(row, SetOptions(merge: true))
          .timeout(const Duration(seconds: 10));
      return true;
    } catch (e) {
      debugPrint('Progress push failed: $e');
      return false;
    }
  }

  static const _pendingQuizKey = 'pendingQuizResults';

  /// Queue a quiz result locally, then try to flush the queue.
  Future<void> recordQuizResult({
    required String category,
    required int score,
    required int total,
  }) async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    final pending = prefs.getStringList(_pendingQuizKey) ?? [];
    pending.add(
      jsonEncode({
        'category': category,
        'score': score,
        'total': total,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    await prefs.setStringList(_pendingQuizKey, pending);
    await flushPendingQuizResults();
  }

  Future<void> flushPendingQuizResults() async {
    final user = currentUser;
    final doc = user == null ? null : _userDoc(user.uid);
    if (doc == null || !isSignedIn) return;
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    final pending = prefs.getStringList(_pendingQuizKey) ?? [];
    if (pending.isEmpty) return;
    final remaining = <String>[];
    for (final item in pending) {
      try {
        final data = jsonDecode(item) as Map<String, dynamic>;
        await doc
            .collection('quizResults')
            .add({
              'category': data['category'],
              'score': data['score'],
              'total': data['total'],
              'createdAt': data['created_at'],
            })
            .timeout(const Duration(seconds: 10));
      } catch (_) {
        remaining.add(item); // Retry next time.
      }
    }
    await prefs.setStringList(_pendingQuizKey, remaining);
  }

  // ---- Firebase Cloud Messaging ----

  /// Requests notification permission (only after sign-in, never on
  /// first launch) and stores this device's FCM token in Firestore.
  Future<void> registerDeviceToken() async {
    if (!_ready || !isSignedIn) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('Notification permission denied by user');
        return;
      }
      // Token API (not FID registration): the standard direct-send
      // target, stored per user in Firestore.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null) await _saveDeviceToken(token);
      // ignore: deprecated_member_use
      _tokenForwarding ??= messaging.onTokenRefresh.listen(
        (token) => unawaited(_saveDeviceToken(token)),
        onError: (Object e) => debugPrint('FCM token refresh error: $e'),
      );
    } catch (e) {
      debugPrint('FCM registration failed: $e');
    }
  }

  Future<void> _saveDeviceToken(String token) async {
    final user = currentUser;
    final doc = user == null ? null : _userDoc(user.uid);
    if (doc == null || !isSignedIn) return;
    try {
      await doc
          .collection('devices')
          .doc(token)
          .set({
            'platform': Platform.isAndroid
                ? 'android'
                : Platform.operatingSystem,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true))
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('FCM token save failed: $e');
    }
  }
}

class _RedeemFailure implements Exception {
  final String messageAr;
  const _RedeemFailure(this.messageAr);
}
