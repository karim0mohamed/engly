import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/screens/subscription_screen.dart';
import 'package:english_learning_app/services/firebase_service.dart';
import 'package:english_learning_app/services/local_store.dart';
import 'package:english_learning_app/services/subscription_logic.dart';
import 'package:english_learning_app/theme/app_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('activation code logic', () {
    test('sha256 matches known vectors', () {
      expect(
        sha256Hex(''),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        sha256Hex('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('normalization ignores case, spaces and dashes', () {
      expect(
        activationCodeHash('abcd-efgh ijkl-mnop'),
        activationCodeHash('ABCDEFGHIJKLMNOP'),
      );
      expect(
        isPlausibleActivationCode('ABCD-EFGH-IJKL-MNOP'),
        isFalse,
        reason: 'letters only, no digits',
      );
      expect(isPlausibleActivationCode('short'), isFalse);
    });

    test('strict code shape: legacy 11, old 16, new 20 only', () {
      // First hand-issued monthly code shape (11) stays compatible.
      expect(isPlausibleActivationCode('ABC-D2F3-GH45'), isTrue);
      // Previous generated shape (16) and new generated shape (20).
      expect(isPlausibleActivationCode('ABCD-EFGH-IJKL-MN2P'), isTrue);
      expect(isPlausibleActivationCode('ABCD-EFGH-IJKL-MN2P-QR34'), isTrue);
      // Other lengths never reach the network.
      expect(isPlausibleActivationCode('ABCD-EFGH-IJ23'), isFalse);
      expect(isPlausibleActivationCode('ABCD-EFGH-IJKL-MN2P-QR345'), isFalse);
      expect(isPlausibleActivationCode('A' * 100), isFalse);
      // Junk characters and digit-only strings are rejected locally.
      expect(isPlausibleActivationCode('ABCD!EFGH-IJKL-MN2P'), isFalse);
      expect(isPlausibleActivationCode('1234-5678-9012-3456'), isFalse);
      expect(isPlausibleActivationCode(''), isFalse);
    });

    test('escalating lockout durations and remaining minutes', () {
      expect(RedeemAttemptLimiter.lockFor(1), const Duration(minutes: 15));
      expect(RedeemAttemptLimiter.lockFor(2), const Duration(hours: 1));
      expect(RedeemAttemptLimiter.lockFor(3), const Duration(hours: 6));
      expect(RedeemAttemptLimiter.lockFor(4), const Duration(hours: 24));
      expect(RedeemAttemptLimiter.lockFor(9), const Duration(hours: 24));
      final now = DateTime(2026, 12, 24, 12);
      expect(
        RedeemAttemptLimiter.lockMinutesLeft(
          now
              .add(const Duration(minutes: 14, seconds: 30))
              .millisecondsSinceEpoch,
          now,
        ),
        15,
      );
      expect(
        RedeemAttemptLimiter.lockMinutesLeft(
          now.subtract(const Duration(minutes: 1)).millisecondsSinceEpoch,
          now,
        ),
        0,
      );
    });

    test('renewal extends from current expiry while active', () {
      final now = DateTime(2026, 12, 24);
      final active = DateTime(2027, 1, 10);
      expect(
        extendedExpiry(now: now, currentExpiry: active, durationDays: 30),
        DateTime(2027, 2, 9),
      );
      // Expired or no subscription: extends from now.
      expect(
        extendedExpiry(
          now: now,
          currentExpiry: DateTime(2026, 1, 1),
          durationDays: 365,
        ),
        DateTime(2027, 12, 24),
      );
      expect(
        extendedExpiry(now: now, currentExpiry: null, durationDays: 30),
        DateTime(2027, 1, 23),
      );
    });

    test('days remaining and expiring-soon window', () {
      final now = DateTime(2026, 12, 24, 12);
      expect(daysRemaining(DateTime(2026, 12, 31, 12), now), 7);
      expect(isExpiringSoon(DateTime(2026, 12, 31, 12), now), isTrue);
      expect(isExpiringSoon(DateTime(2027, 6, 1), now), isFalse);
      expect(daysRemaining(DateTime(2026, 1, 1), now), 0);
      expect(isExpiringSoon(null, now), isFalse);
    });
  });

  group('pro screens', () {
    setUp(() {
      LocalStore.instance.resetForTest();
      SharedPreferences.setMockInitialValues({
        'onboarded': true,
        'welcomeFlowVersion': 2,
        'guestName': 'سارة',
      });
    });

    Future<AppBloc> pumpPro(
      WidgetTester tester, {
      bool signedIn = false,
      bool pro = false,
    }) async {
      tester.view.physicalSize = const Size(840, 1800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      final bloc = AppBloc();
      addTearDown(bloc.close);
      await tester.pumpWidget(
        BlocProvider.value(
          value: bloc,
          child: MaterialApp(
            theme: buildAppTheme(dark: false, fontScale: 1),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ProScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      if (pro) {
        bloc.add(
          SubscriptionUpdated(
            SubscriptionInfo(
              plan: 'pro',
              status: 'active',
              package: 'yearly',
              startedAt: DateTime(2026, 12, 1),
              expiresAt: DateTime(2027, 12, 1),
              history: [
                ActivationRecord(
                  package: 'yearly',
                  durationDays: 365,
                  activatedAt: DateTime(2026, 12, 1),
                  expiresAt: DateTime(2027, 12, 1),
                ),
              ],
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
      return bloc;
    }

    testWidgets('pro page shows all benefits, code entry, no plans', (
      tester,
    ) async {
      await pumpPro(tester);
      expect(find.text('اشتراك برو'), findsOneWidget);
      expect(find.text('مزايا برو'), findsOneWidget);
      for (final benefit in kProBenefitsAr) {
        expect(find.text(benefit), findsOneWidget, reason: benefit);
      }
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('الكود صالح لمرة واحدة ويرتبط بحسابك فقط'),
        findsOneWidget,
      );
      // Approved design: no plan cards/prices, no WhatsApp button,
      // no activation steps on this page.
      expect(find.textContaining('جنيه'), findsNothing);
      expect(find.textContaining('تواصل مع الدعم'), findsNothing);
      expect(find.textContaining('اختر الباقة'), findsNothing);
      // Guest must sign in first (code binds to the account).
      expect(find.text('تسجيل الدخول / إنشاء حساب'), findsOneWidget);
    });

    testWidgets('management shows status, dates, renewal and history', (
      tester,
    ) async {
      final bloc = await pumpPro(tester, pro: true);
      expect(bloc.state.isPro, isTrue);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('إدارة الاشتراك'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('برو مفعّل'), findsOneWidget);
      expect(find.text('الباقة السنوية'), findsWidgets);
      expect(find.text('تفاصيل الاشتراك'), findsOneWidget);
      expect(find.text('1 ديسمبر 2026'), findsWidgets);
      expect(find.text('1 ديسمبر 2027'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -700));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('هننبهك قبل انتهاء اشتراكك بـ 7 أيام'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -700));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('مفعّلة'), findsOneWidget);
    });

    testWidgets('expired subscription is not pro', (tester) async {
      final bloc = await pumpPro(tester);
      bloc.add(
        SubscriptionUpdated(
          SubscriptionInfo(
            plan: 'pro',
            status: 'active',
            package: 'monthly',
            startedAt: DateTime(2026, 1, 1),
            expiresAt: DateTime(2026, 1, 31),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(bloc.state.isPro, isFalse);
    });
  });
}
