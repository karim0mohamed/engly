import 'dart:convert';

/// Pure logic for Pro activation codes. No code values live in the app:
/// a code is normalized, hashed with SHA-256, and only the hash is used
/// as the Firestore document id under `activationCodes/{hash}`.
/// Verification and one-time use are enforced server-side by Firestore
/// rules + an atomic transaction. Firestore security rules are not part of
/// this repository — see SETUP.md.

/// Normalize a typed code so spacing/case/dashes do not matter.
/// Only letters, digits, spaces, dashes and underscores are accepted;
/// anything else makes the code implausible before any network call.
String normalizeActivationCode(String raw) =>
    raw.trim().toUpperCase().replaceAll(RegExp(r'[\s\-_]'), '');

/// Strict local shape check, run before any network request so junk
/// input never becomes a guessing oracle against Firestore.
/// Accepted normalized lengths: 11 (the first monthly code Karim
/// issued by hand, already stored in Firebase), 16 (codes generated
/// by the previous tool) and 20 (codes generated now). A code must
/// mix letters and digits, like every code ever issued.
bool isPlausibleActivationCode(String raw) {
  if (!RegExp(r'^[A-Za-z0-9\s\-_]+$').hasMatch(raw.trim())) return false;
  final code = normalizeActivationCode(raw);
  if (!const {11, 16, 20}.contains(code.length)) return false;
  return RegExp(r'[A-Z]').hasMatch(code) && RegExp(r'[0-9]').hasMatch(code);
}

/// Escalating local lockout after repeated invalid-code attempts.
/// Pure logic so it is unit-testable; the UI persists the counters.
/// Only genuinely wrong/used/expired codes count — network or
/// sign-in failures never lock an honest user out. Clearing app
/// data resets this, so it slows casual guessing on one device;
/// the real barriers are long random codes, server rules and
/// App Check enforcement in the Firebase console.
class RedeemAttemptLimiter {
  static const int maxFailures = 5;

  /// Lock durations by lockout number (1st, 2nd, 3rd, then capped).
  static const List<Duration> lockDurations = [
    Duration(minutes: 15),
    Duration(hours: 1),
    Duration(hours: 6),
    Duration(hours: 24),
  ];

  static Duration lockFor(int lockoutCount) =>
      lockDurations[(lockoutCount - 1).clamp(0, lockDurations.length - 1)];

  /// Minutes left of an active lock, 0 when not locked.
  static int lockMinutesLeft(int lockUntilMs, DateTime now) {
    final left = lockUntilMs - now.millisecondsSinceEpoch;
    return left <= 0 ? 0 : (left / 60000).ceil();
  }
}

/// SHA-256 hex digest (pure Dart, no extra dependency).
String sha256Hex(String input) {
  final bytes = utf8.encode(input);
  final h = <int>[
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];
  const k = <int>[
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];
  int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;

  final bitLength = bytes.length * 8;
  final padded = <int>[...bytes, 0x80];
  while (padded.length % 64 != 56) {
    padded.add(0);
  }
  for (var i = 7; i >= 0; i--) {
    padded.add((bitLength >> (8 * i)) & 0xff);
  }

  final w = List<int>.filled(64, 0);
  for (var chunk = 0; chunk < padded.length; chunk += 64) {
    for (var i = 0; i < 16; i++) {
      final j = chunk + i * 4;
      w[i] =
          (padded[j] << 24) |
          (padded[j + 1] << 16) |
          (padded[j + 2] << 8) |
          padded[j + 3];
    }
    for (var i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var a = h[0], b = h[1], c = h[2], d = h[3];
    var e = h[4], f = h[5], g = h[6], hh = h[7];
    for (var i = 0; i < 64; i++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final t1 = (hh + s1 + ch + k[i] + w[i]) & 0xffffffff;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & 0xffffffff;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    h[0] = (h[0] + a) & 0xffffffff;
    h[1] = (h[1] + b) & 0xffffffff;
    h[2] = (h[2] + c) & 0xffffffff;
    h[3] = (h[3] + d) & 0xffffffff;
    h[4] = (h[4] + e) & 0xffffffff;
    h[5] = (h[5] + f) & 0xffffffff;
    h[6] = (h[6] + g) & 0xffffffff;
    h[7] = (h[7] + hh) & 0xffffffff;
  }
  return h.map((v) => v.toRadixString(16).padLeft(8, '0')).join();
}

String activationCodeHash(String rawCode) =>
    sha256Hex(normalizeActivationCode(rawCode));

/// New expiry after redeeming [durationDays]: extends from the current
/// expiry while the subscription is still active, otherwise from now.
DateTime extendedExpiry({
  required DateTime now,
  required DateTime? currentExpiry,
  required int durationDays,
}) {
  final base = (currentExpiry != null && currentExpiry.isAfter(now))
      ? currentExpiry
      : now;
  return base.add(Duration(days: durationDays));
}

int daysRemaining(DateTime? expiresAt, [DateTime? now]) {
  if (expiresAt == null) return 0;
  final diff = expiresAt.difference(now ?? DateTime.now());
  if (diff.isNegative) return 0;
  return (diff.inHours / 24).ceil();
}

bool isExpiringSoon(DateTime? expiresAt, [DateTime? now]) {
  if (expiresAt == null) return false;
  final remaining = daysRemaining(expiresAt, now);
  return remaining > 0 && remaining <= 7;
}

String packageLabelAr(String? package) => switch (package) {
  'monthly' => 'الباقة الشهرية',
  'yearly' => 'الباقة السنوية',
  _ => 'باقة برو',
};

/// One past activation, shown in subscription management history.
class ActivationRecord {
  final String package; // monthly | yearly
  final int durationDays;
  final DateTime activatedAt;
  final DateTime expiresAt;

  const ActivationRecord({
    required this.package,
    required this.durationDays,
    required this.activatedAt,
    required this.expiresAt,
  });

  bool get isCurrent => expiresAt.isAfter(DateTime.now());
}

/// Pro benefits shown on the approved design. Each maps to a real gate:
/// exams locked, ads off, unlimited word review, all quiz stages open,
/// all dictation lessons open, account sync, WhatsApp priority support.
const List<String> kProBenefitsAr = [
  'دورات IELTS و TOEFL كاملة',
  'بدون إعلانات نهائيًا',
  'مراجعة كلمات بلا حدود',
  'كل مراحل الاختبارات مفتوحة',
  'دروس الإملاء كاملة',
  'مزامنة تقدمك على كل أجهزتك',
  'دعم أولوية عبر واتساب',
];

/// Free word-review cap per session; Pro reviews without a cap.
const int kFreeReviewLimit = 10;
