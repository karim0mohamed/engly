import 'dart:math';

import 'package:english_learning_app/services/local_store.dart';
import 'package:english_learning_app/services/referral_logic.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    LocalStore.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  test('generated codes match the XXXX-XXXX unambiguous format', () {
    final pattern = RegExp(
      r'^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{4}-[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{4}$',
    );
    for (var i = 0; i < 200; i++) {
      expect(generateReferralCode(Random(i)), matches(pattern));
    }
  });

  test('normalize accepts case/space/dash variants, rejects junk', () {
    expect(normalizeReferralCode('k7x4-9p2m'), 'K7X4-9P2M');
    expect(normalizeReferralCode(' K7X4 9P2M '), 'K7X4-9P2M');
    expect(normalizeReferralCode('K7X49P2M'), 'K7X4-9P2M');
    expect(normalizeReferralCode('K7X4-9P2'), isNull); // too short
    expect(normalizeReferralCode('K7X4-9P2MM'), isNull); // too long
    expect(normalizeReferralCode('K7X4-9P20'), isNull); // 0 not in alphabet
    expect(normalizeReferralCode('K7X4-9P2O'), isNull); // O not in alphabet
    expect(normalizeReferralCode(''), isNull);
    expect(isPlausibleReferralCode('ABCD-EFGH'), isTrue);
    expect(isPlausibleReferralCode('not a code!'), isFalse);
  });

  test('progress: 3 days per friend, hard cap at 10 invites / 30 days', () {
    final zero = referralProgress(0);
    expect(zero.daysEarned, 0);
    expect(zero.remainingInvites, 10);
    expect(zero.remainingDays, 30);
    expect(zero.capReached, isFalse);

    final two = referralProgress(2);
    expect(two.daysEarned, 6);
    expect(two.remainingInvites, 8);
    expect(two.remainingDays, 24);
    expect(two.fraction, 0.2);

    final capped = referralProgress(10);
    expect(capped.daysEarned, 30);
    expect(capped.remainingInvites, 0);
    expect(capped.capReached, isTrue);

    // Over-cap / negative counters clamp instead of rendering nonsense.
    expect(referralProgress(99).successful, 10);
    expect(referralProgress(-3).successful, 0);
  });

  test('share text carries the code and the 3-days reward', () {
    final text = referralShareTextAr('K7X4-9P2M');
    expect(text, contains('K7X4-9P2M'));
    expect(text, contains('3 أيام برو'));
  });

  test(
    'device gate: field available once, consumed forever on device',
    () async {
      expect(await ReferralDeviceGate.fieldAvailable(), isTrue);
      await ReferralDeviceGate.consumeField();
      expect(await ReferralDeviceGate.fieldAvailable(), isFalse);
      // Simulated restart: cache forgotten, backing store re-read.
      LocalStore.instance.resetForTest();
      expect(await ReferralDeviceGate.fieldAvailable(), isFalse);
    },
  );

  test('pending code survives until cleared', () async {
    expect(await ReferralDeviceGate.pendingCode(), isNull);
    await ReferralDeviceGate.savePendingCode('K7X4-9P2M');
    expect(await ReferralDeviceGate.pendingCode(), 'K7X4-9P2M');
    await ReferralDeviceGate.clearPendingCode();
    expect(await ReferralDeviceGate.pendingCode(), isNull);
  });

  test('device claim hash is deterministic and never the raw id', () async {
    final a = await ReferralDeviceGate.deviceClaimHash('android-id-123');
    final b = await ReferralDeviceGate.deviceClaimHash('android-id-123');
    final c = await ReferralDeviceGate.deviceClaimHash('android-id-999');
    expect(a, b);
    expect(a, isNot(c));
    expect(a, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(a, isNot(contains('android-id')));
    // Fallback per-install id is stable across calls.
    final f1 = await ReferralDeviceGate.deviceClaimHash(null);
    final f2 = await ReferralDeviceGate.deviceClaimHash('');
    expect(f1, f2);
    expect(f1, matches(RegExp(r'^[0-9a-f]{64}$')));
  });
}
