import 'dart:math';

import '../config/app_identity.dart';
import 'local_store.dart';
import 'subscription_logic.dart' show sha256Hex;

/// Pure logic for friend referrals (Karim's rules):
/// - Every successful friend grants 3 free Pro days to BOTH sides.
/// - At most 10 successful invitations per inviter (30 days max).
/// - The invite-code entry field appears only ONCE on a device;
///   after an account is created on that device it never shows
///   again, even for a new account (see [ReferralDeviceGate]).
/// - Nothing referral-related is available in guest mode: no code,
///   no sharing, no code entry. The entry field lives only inside
///   the create-account form, and the referral page asks guests to
///   sign in.
/// - Rewards are verified server-side by Firestore rules + one
///   atomic transaction; the client alone can never grant itself
///   days. Firestore security rules are not part of this repository —
///   see SETUP.md.
const int kReferralRewardDays = 3;
const int kReferralMaxInvites = 10;
const int kReferralMaxDays = kReferralRewardDays * kReferralMaxInvites;

/// Unambiguous alphabet (no 0/O, 1/I/L) so codes survive being read
/// aloud or copied from WhatsApp.
const String kReferralAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

/// Personal referral code, e.g. `K7X4-9P2M` (8 symbols, ~40 bits —
/// guessing a specific friend's code is impractical, and a guessed
/// code only ever rewards its real owner anyway).
String generateReferralCode([Random? random]) {
  final rng = random ?? Random.secure();
  String part() => List.generate(
    4,
    (_) => kReferralAlphabet[rng.nextInt(kReferralAlphabet.length)],
  ).join();
  return '${part()}-${part()}';
}

/// Normalize a typed referral code: case, spaces and dashes do not
/// matter. Returns the canonical `XXXX-XXXX` form, or null when the
/// input cannot be a referral code (checked locally, before any
/// network request).
String? normalizeReferralCode(String raw) {
  final compact = raw.trim().toUpperCase().replaceAll(RegExp(r'[\s\-_]'), '');
  if (compact.length != 8) return null;
  if (!compact.split('').every(kReferralAlphabet.contains)) return null;
  return '${compact.substring(0, 4)}-${compact.substring(4)}';
}

bool isPlausibleReferralCode(String raw) => normalizeReferralCode(raw) != null;

/// Progress values for the referral page, clamped to the cap so a
/// stale/over-cap counter can never render nonsense.
class ReferralProgress {
  final int successful;
  final int daysEarned;
  final int remainingInvites;
  final int remainingDays;

  const ReferralProgress({
    required this.successful,
    required this.daysEarned,
    required this.remainingInvites,
    required this.remainingDays,
  });

  double get fraction => successful / kReferralMaxInvites;
  bool get capReached => successful >= kReferralMaxInvites;
}

ReferralProgress referralProgress(int successfulCount) {
  final successful = successfulCount.clamp(0, kReferralMaxInvites);
  final remaining = kReferralMaxInvites - successful;
  return ReferralProgress(
    successful: successful,
    daysEarned: successful * kReferralRewardDays,
    remainingInvites: remaining,
    remainingDays: remaining * kReferralRewardDays,
  );
}

/// One friend who joined through the inviter's code.
class ReferralFriend {
  final String name;
  final bool rewarded; // false = registered, email not confirmed yet
  final DateTime? createdAt;

  const ReferralFriend({
    required this.name,
    required this.rewarded,
    this.createdAt,
  });
}

/// Everything the referral page renders for a signed-in user.
class ReferralOverview {
  final String code;
  final int successfulCount;
  final List<ReferralFriend> friends;

  const ReferralOverview({
    required this.code,
    required this.successfulCount,
    required this.friends,
  });

  ReferralProgress get progress => referralProgress(successfulCount);
}

/// Honest status wording for a friend row. A pending invite is NOT
/// waiting for admin approval: the reward is granted automatically
/// by the invitee's own app as soon as they confirm their email and
/// sign in. Saying only "لم يؤكد إيميله" misled Karim when the
/// friend had confirmed but the claim had not landed yet.
String referralFriendStatusAr(bool rewarded) => rewarded
    ? 'أكّد إيميله وسجّل الدخول — وصلتك المكافأة'
    : 'بانتظار تأكيد إيميله وتسجيل دخوله — المكافأة تلقائية، من غير موافقة من الإدارة';

String referralFriendChipAr(bool rewarded) =>
    rewarded ? 'مكتملة' : 'قيد الانتظار';

/// Share text for the native share sheet. No store link is invented;
/// the code itself is the invitation until a public listing exists.
String referralShareTextAr(String code) =>
    'تعلّم الإنجليزية معايا على ${AppIdentity.name}! أنشئ حسابًا جديدًا واستخدم كود الدعوة '
    '$code، وهنكسب إحنا الاتنين 3 أيام برو مجانًا بعد تأكيد إيميلك.';

/// Device-once gate for the invite-code entry field.
///
/// The flag lives in the durable native store and is deliberately
/// NOT cleared on sign-out or account deletion: once an account has
/// been created on this device, the field never appears again here,
/// so farming rewards needs a different device per fake account.
///
/// Honest limit: clearing app data or reinstalling removes the
/// local flag. That is why the server also records a one-time
/// device claim keyed by a hash of the Android ID (which survives
/// reinstall for the same signing key); a second account on the
/// same device is rejected server-side even if the field reappears.
/// A factory reset / new device still gets a fresh chance — the
/// 10-invite cap bounds the total damage either way.
class ReferralDeviceGate {
  static const String fieldConsumedKey = 'referralFieldConsumedOnDevice';
  static const String pendingCodeKey = 'pendingReferralCode';
  static const String fallbackDeviceIdKey = 'referralFallbackDeviceId';

  static Future<bool> fieldAvailable() async {
    final store = LocalStore.instance;
    await store.ensureLoaded();
    return !(store.getBool(fieldConsumedKey) ?? false);
  }

  /// Burn the one appearance: an account was created on this device
  /// (with or without a code), so the field must never show again.
  static Future<void> consumeField() async {
    final store = LocalStore.instance;
    await store.ensureLoaded();
    await store.setBool(fieldConsumedKey, true);
  }

  /// Code typed at sign-up, kept until the reward lands (email
  /// verification happens later) or is definitively rejected.
  static Future<void> savePendingCode(String code) async {
    final store = LocalStore.instance;
    await store.ensureLoaded();
    await store.setString(pendingCodeKey, code);
  }

  static Future<String?> pendingCode() async {
    final store = LocalStore.instance;
    await store.ensureLoaded();
    final code = store.getString(pendingCodeKey);
    return (code == null || code.isEmpty) ? null : code;
  }

  static Future<void> clearPendingCode() async {
    final store = LocalStore.instance;
    await store.ensureLoaded();
    await store.remove(pendingCodeKey);
  }

  /// Hash of the device identity sent to Firestore as the one-time
  /// device-claim document id. The raw Android ID never leaves the
  /// device. When no Android ID is available (tests/web), a random
  /// per-install id is used instead — weaker, and documented as such.
  static Future<String> deviceClaimHash(String? androidId) async {
    final id = androidId?.trim();
    if (id != null && id.isNotEmpty) {
      return sha256Hex('referral-device:$id');
    }
    final store = LocalStore.instance;
    await store.ensureLoaded();
    var fallback = store.getString(fallbackDeviceIdKey);
    if (fallback == null || fallback.isEmpty) {
      final rng = Random.secure();
      fallback = List.generate(
        32,
        (_) => '0123456789abcdef'[rng.nextInt(16)],
      ).join();
      await store.setString(fallbackDeviceIdKey, fallback);
    }
    return sha256Hex('referral-device-fallback:$fallback');
  }
}
