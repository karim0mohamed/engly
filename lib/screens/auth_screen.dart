import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/firebase_service.dart';
import '../services/referral_logic.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    this.signInWithGoogle,
    this.signIn,
    this.signUp,
    this.authChanges,
    this.isSignedIn,
    this.referralFieldAvailable,
    this.googleTimeout = const Duration(minutes: 2),
    this.resumeGrace = const Duration(seconds: 15),
    this.signInTimeout = const Duration(seconds: 45),
  });

  /// Injectable for tests; defaults to the real Firebase service.
  final Future<AuthResult> Function()? signInWithGoogle;

  /// Injectable for tests; defaults to the real Firebase service.
  final Future<AuthResult> Function(String email, String password)? signIn;

  /// Injectable for tests; defaults to the real Firebase service.
  final Future<AuthResult> Function(
    String email,
    String password, {
    String? fullName,
    DateTime? dateOfBirth,
    String? referralCode,
  })?
  signUp;

  /// Injectable for tests; defaults to the device-once gate. The
  /// invite-code field appears only inside the create-account form
  /// and only until an account has been created on this device —
  /// never in guest mode and never again on the same device.
  final bool? referralFieldAvailable;

  /// Hard stop for the email sign-in waiting state so loading never
  /// hangs without a message.
  final Duration signInTimeout;
  final Stream<AppAuthState>? authChanges;
  final bool Function()? isSignedIn;

  /// Hard stop for the Google waiting state so loading never hangs.
  final Duration googleTimeout;

  /// After returning to the foreground without a session (user cancelled
  /// the account picker), wait this long, then stop loading.
  final Duration resumeGrace;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _confirmController = TextEditingController();
  final _referralController = TextEditingController();
  bool _referralFieldAvailable = false;
  DateTime? _dateOfBirth;
  String? _dobError;
  bool _isSignUp = false;
  bool _busy = false;

  /// Set once this screen starts closing. Email sign-in succeeds via
  /// two paths at almost the same moment — the auth-state listener
  /// below and the awaited sign-in future in [_submit] — and both
  /// used to pop the navigator. The second pop removed the home
  /// route itself, leaving a black screen until the app restarted
  /// (Karim's report on 1.6.5). Every exit now goes through
  /// [_closeOnce], so the screen can only ever pop once.
  bool _closed = false;
  bool _googleBusy = false;
  bool _obscurePassword = true;
  String? _error;
  String? _info;
  bool _needsConfirmation = false;
  int _resendCooldown = 0;
  Timer? _resendTimer;
  StreamSubscription<dynamic>? _authSubscription;
  Timer? _googleTimer;
  Timer? _resumeTimer;

  bool get _signedIn =>
      widget.isSignedIn?.call() ?? FirebaseService.instance.isSignedIn;

  /// The only way out of this screen: pops at most once, so a late
  /// success path can never pop the home route underneath.
  void _closeOnce(bool result) {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(result);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _referralFieldAvailable = widget.referralFieldAvailable ?? false;
    // When a verified session lands (Google or email), close this
    // screen like a successful sign-in.
    final stream = widget.authChanges ?? FirebaseService.instance.authChanges;
    _authSubscription = stream.listen(
      (_) {
        if (!mounted || _closed || !_signedIn) return;
        _stopGoogleWaiting();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تم تسجيل الدخول بنجاح')));
        _closeOnce(true);
      },
      onError: (_) {
        // Session exchange failed after the deep link returned.
        if (!mounted || !_googleBusy) return;
        _stopGoogleWaiting();
        setState(
          () => _error = 'تعذّر إكمال تسجيل الدخول بجوجل. حاول مرة أخرى أو استخدم الإيميل.',
        );
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back in the foreground while Google sign-in is still pending:
    // give it a short grace period, then end the loading state instead
    // of spinning forever (covers cancelling the account picker).
    if (state == AppLifecycleState.resumed && _googleBusy && !_signedIn) {
      _resumeTimer?.cancel();
      _resumeTimer = Timer(widget.resumeGrace, () {
        if (!mounted || !_googleBusy || _signedIn) return;
        _stopGoogleWaiting();
        setState(
          () => _error =
              'لم يكتمل تسجيل الدخول بجوجل. حاول مرة أخرى أو استخدم الإيميل.',
        );
      });
    }
  }

  void _stopGoogleWaiting() {
    _googleTimer?.cancel();
    _resumeTimer?.cancel();
    if (mounted && _googleBusy) {
      setState(() => _googleBusy = false);
    } else {
      _googleBusy = false;
    }
  }

  // 1.6.27 (Karim): no 'إلغاء الانتظار' button during Google
  // sign-in; the existing timeout/resume grace ends waiting.

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _googleTimer?.cancel();
    _resumeTimer?.cancel();
    _resendTimer?.cancel();
    _authSubscription?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _confirmController.dispose();
    _referralController.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(now.year - 100),
      lastDate: DateTime(now.year - 5, now.month, now.day),
      helpText: 'اختر تاريخ ميلادك',
    );
    if (picked != null && mounted) {
      setState(() {
        _dateOfBirth = picked;
        _dobError = null;
      });
    }
  }

  String? _validateDateOfBirth() {
    final dob = _dateOfBirth;
    if (dob == null) return 'اختر تاريخ ميلادك';
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    if (age < 5 || age > 100) return 'تاريخ الميلاد غير منطقي، راجعه من فضلك';
    return null;
  }

  Future<void> _signInWithGoogle() async {
    final inviteCode = _referralController.text.trim();
    if (_isSignUp && inviteCode.isNotEmpty) {
      final normalized = normalizeReferralCode(inviteCode);
      if (normalized == null) {
        setState(
          () => _error = 'كود الدعوة شكله غير صحيح. راجعه أو امسحه وكمل عادي.',
        );
        return;
      }
      await ReferralDeviceGate.savePendingCode(normalized);
    }
    setState(() {
      _googleBusy = true;
      _error = null;
      _info = null;
    });
    final signIn =
        widget.signInWithGoogle ?? FirebaseService.instance.signInWithGoogle;
    AuthResult result;
    try {
      result = await signIn().timeout(const Duration(minutes: 2, seconds: 30));
    } catch (_) {
      result = const AuthResult(
        success: false,
        errorAr: 'تعذّر فتح صفحة تسجيل الدخول بجوجل. حاول مرة أخرى.',
      );
    }
    if (!mounted) return;
    if (!result.success) {
      _stopGoogleWaiting();
      setState(() => _error = result.errorAr);
      return;
    }
    if (_isSignUp) {
      // An account was created/used on this device: the invite-code
      // field must never appear here again. Fire-and-forget so the
      // sign-in close is never delayed by local storage; the server
      // device claim is the hard barrier either way.
      unawaited(ReferralDeviceGate.consumeField());
    }
    if (_signedIn) return; // Listener above closes the screen.
    // Native Google sign-in returns only when finished; if it reported
    // success without a session, wait briefly for the auth stream,
    // then end the loading state with a clear message.
    setState(() => _info = 'جارٍ إكمال تسجيل الدخول بجوجل…');
    _googleTimer?.cancel();
    _googleTimer = Timer(widget.googleTimeout, () {
      if (!mounted || !_googleBusy || _signedIn) return;
      _stopGoogleWaiting();
      setState(
        () => _error =
            'انتهت مهلة تسجيل الدخول بجوجل. تحقق من الإنترنت وحاول مرة أخرى.',
      );
    });
  }

  Future<void> _submit() async {
    if (_busy || _closed) return;
    final formValid = _formKey.currentState!.validate();
    final dobError = _isSignUp ? _validateDateOfBirth() : null;
    if (dobError != null) setState(() => _dobError = dobError);
    if (!formValid || dobError != null) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    AuthResult result;
    try {
      result =
          await (_isSignUp
                  ? (widget.signUp ?? FirebaseService.instance.signUp)(
                      email,
                      password,
                      fullName: _nameController.text.trim(),
                      dateOfBirth: _dateOfBirth,
                      referralCode: _referralFieldAvailable
                          ? _referralController.text.trim()
                          : null,
                    )
                  : (widget.signIn ?? FirebaseService.instance.signIn)(
                      email,
                      password,
                    ))
              .timeout(widget.signInTimeout);
    } on TimeoutException {
      if (!mounted || _closed) return;
      setState(() {
        _busy = false;
        _error = 'انتهت مهلة تسجيل الدخول. تحقق من الإنترنت وحاول مرة أخرى، أو تابع كضيف.';
      });
      return;
    } catch (_) {
      if (!mounted || _closed) return;
      setState(() {
        _busy = false;
        _error = 'حدث خطأ غير متوقع أثناء تسجيل الدخول. حاول مرة أخرى.';
      });
      return;
    }
    // The auth-state listener may already have closed this screen
    // while the request was in flight; never act (or pop) again.
    if (!mounted || _closed) return;
    setState(() => _busy = false);
    if (_isSignUp && (result.success || result.needsEmailConfirmation)) {
      // Account created on this device: burn the one appearance of
      // the invite-code field, code entered or not.
      unawaited(ReferralDeviceGate.consumeField());
      setState(() => _referralFieldAvailable = false);
    }
    if (result.needsEmailConfirmation) {
      setState(() {
        _needsConfirmation = true;
        _isSignUp = false;
        if (result.success) {
          _error = null;
          _info =
              'تم إنشاء الحساب. أرسلنا رابط تأكيد إلى بريدك، افتحه ثم سجّل الدخول. إن لم تجده راجع مجلد الرسائل غير المرغوبة (Spam).'
              '${result.referralNoteAr == null ? '' : '\n${result.referralNoteAr}'}';
          _startResendCooldown();
        } else {
          _info = null;
          _error = result.errorAr;
        }
      });
      return;
    }
    if (!result.success) {
      setState(() => _error = result.errorAr);
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم تسجيل الدخول بنجاح')));
    _closeOnce(true);
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendCooldown = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _resendCooldown--);
      if (_resendCooldown <= 0) timer.cancel();
    });
  }

  Future<void> _resendVerification() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(
        () => _error = 'اكتب الإيميل وكلمة المرور أولًا ثم اضغط إعادة الإرسال.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final result = await FirebaseService.instance.resendVerificationEmail(
      email,
      password,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result.success && !result.needsEmailConfirmation) {
      setState(() {
        _needsConfirmation = false;
        _info = 'إيميلك مؤكد بالفعل. سجّل الدخول الآن.';
      });
      return;
    }
    if (result.success) {
      setState(
        () => _info = 'أرسلنا رابط تأكيد جديدًا إلى بريدك. إن لم تجده راجع مجلد الرسائل غير المرغوبة (Spam).',
      );
      _startResendCooldown();
    } else {
      setState(() => _error = result.errorAr);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isSignUp ? 'إنشاء حساب' : 'تسجيل الدخول')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.greenDark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                children: [
                  Icon(Icons.school, size: 52, color: AppColors.white),
                  SizedBox(height: 10),
                  Text(
                    'حسابك يحفظ تقدمك',
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'دروسك المكتملة ومفضلتك واشتراكك على أي جهاز',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('تسجيل الدخول')),
                ButtonSegment(value: true, label: Text('حساب جديد')),
              ],
              selected: {_isSignUp},
              onSelectionChanged: _busy
                  ? null
                  : (s) {
                      setState(() {
                        _isSignUp = s.first;
                        _error = null;
                        _info = null;
                      });
                      if (_isSignUp &&
                          widget.referralFieldAvailable == null &&
                          !_referralFieldAvailable) {
                        // Load the device-once gate only when the
                        // create-account form actually opens.
                        ReferralDeviceGate.fieldAvailable().then((available) {
                          if (mounted && available && _isSignUp) {
                            setState(() => _referralFieldAvailable = true);
                          }
                        });
                      }
                    },
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: AppColors.green,
                selectedForegroundColor: AppColors.white,
                side: const BorderSide(color: AppColors.border),
              ),
            ),
            const SizedBox(height: 20),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  if (_isSignUp) ...[
                    TextFormField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'الاسم الكامل',
                        prefixIcon: Icon(
                          Icons.person_outline,
                          color: AppColors.green,
                        ),
                      ),
                      validator: (value) {
                        final name = (value ?? '').trim();
                        if (name.isEmpty) return 'اكتب اسمك الكامل';
                        if (name.length < 2) return 'الاسم قصير جدًا';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: _busy ? null : _pickDateOfBirth,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'تاريخ الميلاد',
                          prefixIcon: const Icon(
                            Icons.cake_outlined,
                            color: AppColors.green,
                          ),
                          errorText: _dobError,
                        ),
                        child: Text(
                          _dateOfBirth == null
                              ? 'اختر تاريخ ميلادك'
                              : '${_dateOfBirth!.day}/${_dateOfBirth!.month}/${_dateOfBirth!.year}',
                          style: TextStyle(
                            color: _dateOfBirth == null
                                ? AppColors.muted
                                : null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'البريد الإلكتروني',
                      hintText: 'name@example.com',
                      prefixIcon: Icon(
                        Icons.email_outlined,
                        color: AppColors.green,
                      ),
                    ),
                    validator: (value) {
                      final email = (value ?? '').trim();
                      if (email.isEmpty) return 'اكتب البريد الإلكتروني';
                      final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch(email);
                      return valid ? null : 'صيغة البريد الإلكتروني غير صحيحة';
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'كلمة المرور',
                      prefixIcon: const Icon(
                        Icons.lock_outlined,
                        color: AppColors.green,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.green,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'اكتب كلمة المرور';
                      }
                      if (_isSignUp) {
                        if (value.length < 8) {
                          return 'كلمة المرور 8 أحرف على الأقل';
                        }
                        if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
                            !RegExp(r'[0-9]').hasMatch(value)) {
                          return 'كلمة المرور يجب أن تحتوي على حروف وأرقام';
                        }
                      } else if (value.length < 6) {
                        return 'كلمة المرور 6 أحرف على الأقل';
                      }
                      return null;
                    },
                  ),
                  if (_isSignUp) ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _confirmController,
                      obscureText: _obscurePassword,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'تأكيد كلمة المرور',
                        prefixIcon: Icon(
                          Icons.lock_outlined,
                          color: AppColors.green,
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'أعد كتابة كلمة المرور للتأكيد';
                        }
                        if (value != _passwordController.text) {
                          return 'كلمتا المرور غير متطابقتين، راجعهما من فضلك';
                        }
                        return null;
                      },
                    ),
                    if (_referralFieldAvailable) ...[
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _referralController,
                        textDirection: TextDirection.ltr,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'كود دعوة صديق (اختياري)',
                          hintText: 'XXXX-XXXX',
                          helperText:
                              '3 أيام برو مجانًا لك ولصديقك بعد تأكيد إيميلك',
                          prefixIcon: Icon(
                            Icons.card_giftcard,
                            color: AppColors.green,
                          ),
                        ),
                        validator: (value) {
                          final code = (value ?? '').trim();
                          if (code.isEmpty) return null;
                          return normalizeReferralCode(code) == null
                              ? 'كود الدعوة شكله غير صحيح'
                              : null;
                        },
                      ),
                    ],
                  ],
                ],
              ),
            ),
            if (!_isSignUp)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: (_busy || _googleBusy)
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ForgotPasswordScreen(),
                          ),
                        ),
                  child: const Text('نسيت كلمة المرور؟'),
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.greenLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.danger),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_error!)),
                  ],
                ),
              ),
            ],
            if (_info != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.greenLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.mark_email_read_outlined,
                      color: AppColors.green,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_info!)),
                  ],
                ),
              ),
            ],
            if (_needsConfirmation) ...[
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: (_busy || _resendCooldown > 0)
                    ? null
                    : _resendVerification,
                child: Text(
                  _resendCooldown > 0
                      ? 'إعادة إرسال رابط التأكيد بعد $_resendCooldown ثانية'
                      : 'إعادة إرسال رابط التأكيد',
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _isSignUp
                              ? 'جارٍ إنشاء الحساب…'
                              : 'جارٍ تسجيل الدخول…',
                        ),
                      ],
                    )
                  : Text(_isSignUp ? 'إنشاء الحساب' : 'تسجيل الدخول'),
            ),
            const SizedBox(height: 18),
            const Row(
              children: [
                Expanded(child: Divider(color: AppColors.border)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('أو', style: TextStyle(color: AppColors.muted)),
                ),
                Expanded(child: Divider(color: AppColors.border)),
              ],
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: (_busy || _googleBusy) ? null : _signInWithGoogle,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.greenDark,
                side: const BorderSide(color: AppColors.green),
              ),
              child: _googleBusy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.green,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: AppColors.greenLight,
                          child: Text(
                            'G',
                            style: TextStyle(
                              color: AppColors.greenDark,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        SizedBox(width: 10),
                        Text('المتابعة بجوجل'),
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _busy ? null : () => _closeOnce(false),
              child: const Text('المتابعة كضيف'),
            ),
            const SizedBox(height: 12),
            const Text(
              'تسجيل الدخول اختياري. يمكنك استخدام كل المحتوى كضيف، '
              'لكن تقدمك لن يُحفظ على أجهزة أخرى.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final result = await FirebaseService.instance.resetPassword(
      _emailController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.success) {
      setState(() => _error = result.errorAr);
      return;
    }
    setState(
      () => _info = 'أرسلنا رابط استعادة كلمة المرور إلى بريدك إن كان مسجلًا لدينا. افتح الرابط من نفس الجهاز لتعيين كلمة مرور جديدة.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('استعادة كلمة المرور')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.lock_reset, size: 56, color: AppColors.green),
            const SizedBox(height: 16),
            const Text(
              'اكتب بريدك الإلكتروني وسنرسل لك رابطًا لتعيين كلمة مرور جديدة.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Form(
              key: _formKey,
              child: TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'البريد الإلكتروني',
                  hintText: 'name@example.com',
                  prefixIcon: Icon(
                    Icons.email_outlined,
                    color: AppColors.green,
                  ),
                ),
                validator: (value) {
                  final email = (value ?? '').trim();
                  if (email.isEmpty) return 'اكتب البريد الإلكتروني';
                  final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                      .hasMatch(email);
                  return valid ? null : 'صيغة البريد الإلكتروني غير صحيحة';
                },
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
            if (_info != null) ...[
              const SizedBox(height: 14),
              Text(_info!, style: const TextStyle(color: AppColors.greenDark)),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.white,
                      ),
                    )
                  : const Text('إرسال رابط الاستعادة'),
            ),
          ],
        ),
      ),
    );
  }
}

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await FirebaseService.instance.updatePassword(
      _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.success) {
      setState(() => _error = result.errorAr);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تعيين كلمة المرور الجديدة بنجاح')),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('كلمة مرور جديدة')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.key_outlined, size: 56, color: AppColors.green),
            const SizedBox(height: 16),
            const Text(
              'عيّن كلمة مرور جديدة لحسابك.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscure,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'كلمة المرور الجديدة',
                      prefixIcon: const Icon(
                        Icons.lock_outlined,
                        color: AppColors.green,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.green,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.length < 8) {
                        return 'كلمة المرور 8 أحرف على الأقل';
                      }
                      if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
                          !RegExp(r'[0-9]').hasMatch(value)) {
                        return 'كلمة المرور يجب أن تحتوي على حروف وأرقام';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _confirmController,
                    obscureText: _obscure,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'تأكيد كلمة المرور',
                      prefixIcon: Icon(
                        Icons.lock_outlined,
                        color: AppColors.green,
                      ),
                    ),
                    validator: (value) => value != _passwordController.text
                        ? 'كلمتا المرور غير متطابقتين'
                        : null,
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.white,
                      ),
                    )
                  : const Text('حفظ كلمة المرور'),
            ),
          ],
        ),
      ),
    );
  }
}
