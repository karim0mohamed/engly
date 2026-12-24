import 'package:english_learning_app/services/firebase_service.dart';
import 'package:english_learning_app/services/referral_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('opening referral overview retries own pending claim first', () async {
    // Regression (Karim, 1.6.9): friend confirmed email but the
    // invite stayed pending. The reward must be retried when the
    // invitee opens the referral page, not only on sign-in sync.
    final order = <String>[];
    final service = FirebaseService.forTest(
      initializer: (markReady) async => markReady(),
      referralClaim: () async {
        order.add('claim');
        return const ReferralResult(success: true, rewarded: true);
      },
      referralOverview: () async {
        order.add('overview');
        return const ReferralOverview(
          code: 'K7X4-9P2M',
          successfulCount: 1,
          friends: [],
        );
      },
    );
    final overview = await service.fetchReferralOverview();
    expect(order, ['claim', 'overview']);
    expect(overview?.successfulCount, 1);
  });

  test('pending status wording: automatic, no admin approval', () {
    final pending = referralFriendStatusAr(false);
    expect(pending, contains('تأكيد إيميله وتسجيل دخوله'));
    expect(pending, contains('المكافأة تلقائية'));
    expect(pending, contains('من غير موافقة من الإدارة'));
    expect(referralFriendChipAr(false), 'قيد الانتظار');
    expect(referralFriendStatusAr(true), contains('وصلتك المكافأة'));
    expect(referralFriendChipAr(true), 'مكتملة');
  });
}
