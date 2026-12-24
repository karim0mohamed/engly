import 'package:english_learning_app/bloc/app_bloc.dart';
import 'package:english_learning_app/config/ads_config.dart';
import 'package:english_learning_app/services/ads_service.dart';
import 'package:english_learning_app/services/banner_fallback.dart';
import 'package:english_learning_app/data/content_lessons.dart';
import 'package:english_learning_app/screens/lessons_screen.dart';
import 'package:english_learning_app/screens/listening_screen.dart';
import 'package:english_learning_app/widgets/ad_banner.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('InterstitialGate', () {
    test('first completion never shows an ad', () {
      final gate = InterstitialGate();
      expect(gate.registerCompletion(isPro: false), isFalse);
    });

    test('second completion may show, then frequency cap applies', () {
      final gate = InterstitialGate();
      final t0 = DateTime(2026, 12, 23, 12);
      expect(gate.registerCompletion(isPro: false, now: t0), isFalse);
      expect(gate.registerCompletion(isPro: false, now: t0), isTrue);
      gate.markShown(now: t0);
      // Too soon: interval and completion count both block.
      final soon = t0.add(const Duration(minutes: 1));
      expect(gate.registerCompletion(isPro: false, now: soon), isFalse);
      expect(gate.registerCompletion(isPro: false, now: soon), isFalse);
      // After the interval and enough completions it may show again.
      final later = t0.add(const Duration(minutes: 4));
      expect(gate.registerCompletion(isPro: false, now: later), isTrue);
    });

    test('Pro never sees interstitials', () {
      final gate = InterstitialGate();
      for (var i = 0; i < 10; i++) {
        expect(gate.registerCompletion(isPro: true), isFalse);
      }
    });

    test('default density: 90s interval, no caps (1.6.26)', () {
      final gate = InterstitialGate();
      expect(gate.minInterval, const Duration(seconds: 90));
      final t0 = DateTime(2026, 12, 24, 12);
      expect(gate.registerCompletion(isPro: false, now: t0), isFalse);
      expect(gate.registerCompletion(isPro: false, now: t0), isTrue);
      gate.markShown(now: t0);
      // 89 seconds later: still blocked even with completions.
      final soon = t0.add(const Duration(seconds: 89));
      expect(gate.registerCompletion(isPro: false, now: soon), isFalse);
      expect(gate.registerCompletion(isPro: false, now: soon), isFalse);
      // 90 seconds later: allowed again.
      final later = t0.add(const Duration(seconds: 90));
      expect(gate.registerCompletion(isPro: false, now: later), isTrue);
    });

    test('no daily cap: all-day user keeps seeing ads (1.6.26)', () {
      final gate = InterstitialGate(
        minCompletionsBetweenAds: 1,
        minInterval: Duration.zero,
      );
      final t0 = DateTime(2026, 12, 24, 12);
      for (var i = 0; i < 150; i++) {
        expect(gate.registerCompletion(isPro: false, now: t0), isTrue);
        gate.markShown(now: t0);
      }
      expect(gate.shownToday, 150);
      final tomorrow = t0.add(const Duration(days: 1));
      expect(gate.registerCompletion(isPro: false, now: tomorrow), isTrue);
      gate.markShown(now: tomorrow);
      expect(gate.shownToday, 1);
    });

    test('restored daily count survives restart, stale day resets', () {
      final gate = InterstitialGate(
        minCompletionsBetweenAds: 1,
        minInterval: Duration.zero,
      );
      gate.restoreDaily(dayKey: '2026-12-24', shownToday: 12);
      // No cap: restored count never blocks (1.6.26).
      expect(
        gate.registerCompletion(isPro: false, now: DateTime(2026, 12, 24, 18)),
        isTrue,
      );
      expect(
        gate.registerCompletion(isPro: false, now: DateTime(2026, 12, 25, 9)),
        isTrue,
      );
    });

    test('no session cap (1.6.26)', () {
      final gate = InterstitialGate(
        minCompletionsBetweenAds: 1,
        minInterval: Duration.zero,
      );
      var now = DateTime(2026, 12, 23, 12);
      for (var i = 0; i < 60; i++) {
        expect(gate.registerCompletion(isPro: false, now: now), isTrue);
        gate.markShown(now: now);
        now = now.add(const Duration(minutes: 10));
      }
    });
  });

  test('default ad units are Google test units', () {
    expect(AdsConfig.usingTestUnits, isTrue);
    expect(AdsConfig.bannerUnitId, contains('3940256099942544'));
    expect(AdsConfig.interstitialUnitId, contains('3940256099942544'));
    expect(AdsConfig.rewardedUnitId, contains('3940256099942544'));
  });

  group('chooseAdProvider (AdMob, then Unity)', () {
    test('AdMob wins when both are ready', () {
      expect(
        chooseAdProvider(isPro: false, adsEnabled: true, admobReady: true),
        AdProvider.admob,
      );
    });

    test('Unity fills when AdMob has nothing', () {
      expect(
        chooseAdProvider(
          isPro: false,
          adsEnabled: true,
          admobReady: false,
          unityReady: true,
        ),
        AdProvider.unity,
      );
    });

    test('no provider ready means no ad', () {
      expect(
        chooseAdProvider(isPro: false, adsEnabled: true, admobReady: false),
        AdProvider.none,
      );
    });

    test('Pro and disabled ads get nothing from either provider', () {
      expect(
        chooseAdProvider(isPro: true, adsEnabled: true, admobReady: true),
        AdProvider.none,
      );
      expect(
        chooseAdProvider(isPro: false, adsEnabled: false, admobReady: true),
        AdProvider.none,
      );
    });
  });

  group('BannerFallback', () {
    test('Unity first, then AdMob, then collapses (1.6.20)', () {
      // Karim 1.6.19: no banner at all. AdMob's limited-serving
      // stage sat in front of Unity, the provider that fills.
      final fallback = BannerFallback();
      expect(fallback.provider, AdProvider.unity);
      fallback.onUnityFailed();
      expect(fallback.provider, AdProvider.admob);
      fallback.onAdmobFailed();
      expect(fallback.provider, AdProvider.none);
    });

    test('a failure alone never resurrects an earlier provider', () {
      final fallback = BannerFallback();
      fallback.onAdmobFailed();
      expect(fallback.provider, AdProvider.unity);
      fallback.onUnityFailed();
      expect(fallback.provider, AdProvider.none);
    });
  });

  group('Unity Ads primary fallback (1.6.15)', () {
    test('Unity is off by default and placements match the SDK setup', () {
      expect(AdsConfig.unityEnabled, isFalse);
      expect(AdsConfig.unityGameId, isEmpty);
      expect(AdsConfig.unityBannerPlacement, 'BP_Banner_Android');
      expect(AdsConfig.unityInterstitialPlacement, 'BP_Interstitial_Android');
      expect(AdsConfig.unityRewardedPlacement, 'BP_Rewarded_Android');
      // Production must request live ads, never dashboard test ads.
      expect(AdsConfig.unityTestMode, isFalse);
    });

    test('Unity banner view is created only after init, on Unity turn', () {
      expect(
        canCreateFallbackBanner(
          initReady: false,
          provider: AdProvider.unity,
          expected: AdProvider.unity,
        ),
        isFalse,
      );
      expect(
        canCreateFallbackBanner(
          initReady: true,
          provider: AdProvider.admob,
          expected: AdProvider.unity,
        ),
        isFalse,
      );
      expect(
        canCreateFallbackBanner(
          initReady: true,
          provider: AdProvider.unity,
          expected: AdProvider.unity,
        ),
        isTrue,
      );
    });
  });

  group('1.6.14 ad fixes (Karim saw no ads at all in 1.6.13)', () {
    test('markShown marks the gate instead of recursing (StackOverflow)', () {
      final service = AdsService.instance;
      final beforeSession = service.gate.shownThisSession;
      final beforeToday = service.gate.shownToday;
      // The 1.6.13 bug called itself here and overflowed the stack.
      service.markShownForTest();
      expect(service.gate.shownThisSession, beforeSession + 1);
      expect(service.gate.shownToday, beforeToday + 1);
    });

    test('banner retry backoff: 10/20/30 then capped at 60s', () {
      const policy = BannerRetryPolicy();
      expect(policy.delayForAttempt(0), const Duration(seconds: 10));
      expect(policy.delayForAttempt(1), const Duration(seconds: 20));
      expect(policy.delayForAttempt(2), const Duration(seconds: 30));
      expect(policy.delayForAttempt(3), const Duration(seconds: 60));
      expect(policy.delayForAttempt(99), const Duration(seconds: 60));
    });

    test('fallback reset starts a fresh Unity-first retry cycle', () {
      final fallback = BannerFallback();
      fallback.onUnityFailed();
      fallback.onAdmobFailed();
      expect(fallback.provider, AdProvider.none);
      fallback.reset();
      expect(fallback.provider, AdProvider.unity);
      fallback.onUnityFailed();
      expect(fallback.provider, AdProvider.admob);
    });

    test('queried native state wins the event-channel race', () {
      // Banner finished loading before Dart registered its handler:
      // the event was lost, the stored-state query still reports it.
      final loaded = NativeBannerState();
      expect(loaded.isPending, isTrue);
      loaded.applyQueriedState('loaded');
      expect(loaded.isLoaded, isTrue);
      // A stale queried 'failed' never un-loads a showing banner,
      // and a manual-refresh failure (1.6.18) keeps the old
      // creative up instead of blanking the slot.
      loaded.applyQueriedState('failed');
      expect(loaded.isLoaded, isTrue);
      loaded.applyEvent(false);
      expect(loaded.isLoaded, isTrue);

      final failed = NativeBannerState();
      failed.applyQueriedState('failed');
      expect(failed.isFailed, isTrue);

      final pending = NativeBannerState();
      pending.applyQueriedState('pending');
      pending.applyQueriedState(null);
      expect(pending.isPending, isTrue);
      pending.applyEvent(true);
      expect(pending.isLoaded, isTrue);
    });
  });

  testWidgets('1.6.26: no banner anywhere, content direct', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: PageWithBanner(child: Text('محتوى'))),
      ),
    );
    await tester.pump();
    expect(find.text('محتوى'), findsOneWidget);
    expect(find.byType(AndroidView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('NavigationAdGate (1.6.16 navigation video)', () {
    test('never first transition; shows on every 4th (Karim)', () {
      final gate = NavigationAdGate();
      final t0 = DateTime(2026, 12, 24, 14);
      for (var i = 1; i <= 3; i++) {
        expect(
          gate.registerTransition(
            isPro: false,
            shownThisSession: 0,
            shownToday: 0,
            now: t0,
          ),
          isFalse,
          reason: 'transition $i',
        );
      }
      expect(
        gate.registerTransition(
          isPro: false,
          shownThisSession: 0,
          shownToday: 0,
          now: t0,
        ),
        isTrue,
      );
    });

    test('show -> close -> reload -> second show cycle recovers', () {
      // Karim: ads only returned after killing the app. The gate
      // must allow a second show in the same session after the
      // interval, never sticking in a shown/failed state.
      final gate = NavigationAdGate();
      final t0 = DateTime(2026, 12, 24, 15);
      bool transition(DateTime now, int shown) => gate.registerTransition(
        isPro: false,
        shownThisSession: shown,
        shownToday: shown,
        now: now,
      );
      expect(transition(t0, 0), isFalse);
      expect(transition(t0, 0), isFalse);
      expect(transition(t0, 0), isFalse);
      expect(transition(t0, 0), isTrue); // first show
      gate.markShown(now: t0); // closed; preload restarts
      final t1 = t0.add(const Duration(seconds: 46));
      expect(transition(t1, 1), isFalse);
      expect(transition(t1, 1), isFalse);
      expect(transition(t1, 1), isFalse);
      expect(transition(t1, 1), isTrue); // second show, same session
    });

    test('45s minimum interval, Pro blocks, no caps', () {
      final gate = NavigationAdGate();
      final t0 = DateTime(2026, 12, 24, 14);
      for (var i = 0; i < 4; i++) {
        gate.registerTransition(
          isPro: false,
          shownThisSession: 0,
          shownToday: 0,
          now: t0,
        );
      }
      gate.markShown(now: t0);
      // 4 more transitions inside 45s: still blocked.
      for (var i = 0; i < 4; i++) {
        expect(
          gate.registerTransition(
            isPro: false,
            shownThisSession: 1,
            shownToday: 1,
            now: t0.add(const Duration(seconds: 30)),
          ),
          isFalse,
        );
      }
      // After 45s the accumulated transitions allow the next ad.
      expect(
        gate.registerTransition(
          isPro: false,
          shownThisSession: 1,
          shownToday: 1,
          now: t0.add(const Duration(seconds: 46)),
        ),
        isTrue,
      );
      // Pro never; no session/day caps (1.6.26).
      final pro = NavigationAdGate();
      for (var i = 0; i < 8; i++) {
        expect(
          pro.registerTransition(
            isPro: true,
            shownThisSession: 0,
            shownToday: 0,
            now: t0,
          ),
          isFalse,
        );
      }
      final capped = NavigationAdGate();
      for (var i = 0; i < 4; i++) {
        capped.registerTransition(
          isPro: false,
          shownThisSession: 200,
          shownToday: 200,
          now: t0,
        );
      }
      expect(
        capped.registerTransition(
          isPro: false,
          shownThisSession: 200,
          shownToday: 200,
          now: t0,
        ),
        isTrue,
      );
    });
  });

  group('1.6.17 regression: banner slot + blank navigation', () {
    test('navigation ad shows only when already loaded', () {
      expect(
        navigationAdReadyNow(admobReady: false, unityReady: false),
        isFalse,
        reason: 'not ready: skip, never blank the page waiting',
      );
      expect(navigationAdReadyNow(admobReady: false, unityReady: true), isTrue);
      expect(navigationAdReadyNow(admobReady: true, unityReady: false), isTrue);
    });
  });

  group('1.6.26 no banner, no white page', () {
    testWidgets('lesson page content immediate, no banner (1.6.26)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final lesson = kGrammarLessons.firstWhere(
        (l) => l.titleAr == 'الماضي البسيط',
      );
      await tester.pumpWidget(
        BlocProvider(
          create: (_) => AppBloc(),
          child: MaterialApp(home: GrammarLessonScreen(lesson: lesson)),
        ),
      );
      await tester.pump();
      expect(find.byType(AndroidView), findsNothing);
      expect(find.textContaining('نستخدم الماضي البسيط'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('نستخدم الماضي البسيط'), findsOneWidget);
    });
    testWidgets('listening content immediate, no banner (1.6.26)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: ListeningScreen()));
      await tester.pump();
      expect(find.text('الاستماع والنطق'), findsOneWidget);
      expect(find.byType(AndroidView), findsNothing);
      expect(find.text('استمع للجملة ثم اختر ما سمعته'), findsOneWidget);
    });
  });

  group('1.6.23 regression: simple nav gate repetition', () {
    test('rapid transitions count immediately; due persists to 2nd show', () {
      // Karim 1.6.21: first nav video after 6 transitions, then
      // 200 transitions with none. Counting must be instant
      // (no cancellable timer) and due-ness must persist until
      // an actual show, then repeat every 4.
      final gate = NavigationAdGate();
      final t0 = DateTime(2026, 12, 24, 18);
      bool reg(DateTime now, int shown) => gate.registerTransition(
        isPro: false,
        shownThisSession: shown,
        shownToday: shown,
        now: now,
      );
      bool due(DateTime now, int shown) => gate.isDue(
        isPro: false,
        shownThisSession: shown,
        shownToday: shown,
        now: now,
      );
      // 200 rapid transitions: due from the 4th, never lost.
      for (var i = 0; i < 200; i++) {
        reg(t0, 0);
      }
      expect(due(t0, 0), isTrue);
      gate.markShown(now: t0); // first show closes, reload starts
      expect(due(t0, 1), isFalse);
      // Next 4 transitions inside 45s: not yet, but pending.
      for (var i = 0; i < 4; i++) {
        reg(t0.add(const Duration(seconds: 10)), 1);
      }
      expect(due(t0.add(const Duration(seconds: 10)), 1), isFalse);
      // After the interval the pending ad is due: second show.
      expect(due(t0.add(const Duration(seconds: 46)), 1), isTrue);
      gate.markShown(now: t0.add(const Duration(seconds: 46)));
      // And it repeats again.
      final t2 = t0.add(const Duration(seconds: 120));
      for (var i = 0; i < 4; i++) {
        reg(t2, 2);
      }
      expect(due(t2, 2), isTrue);
    });

    test('stale daily count rolls over for navigation', () {
      final gate = InterstitialGate();
      gate.restoreDaily(dayKey: '2026-12-23', shownToday: 100);
      gate.rollDay(DateTime(2026, 12, 24, 18));
      expect(gate.shownToday, 0);
    });

    test('not-ready due ad stays due for next transition, then repeats', () {
      // Simple gate: if the due video was not loaded, nothing is
      // marked and the next transition is due again (no pending
      // timer machinery). After a show, 4 more transitions repeat.
      final gate = NavigationAdGate();
      final t0 = DateTime(2026, 12, 24, 19);
      bool reg(DateTime now, int shown) => gate.registerTransition(
        isPro: false,
        shownThisSession: shown,
        shownToday: shown,
        now: now,
      );
      expect(reg(t0, 0), isFalse);
      expect(reg(t0, 0), isFalse);
      expect(reg(t0, 0), isFalse);
      expect(reg(t0, 0), isTrue); // due, but ad not ready: no mark
      expect(reg(t0, 0), isTrue); // still due next transition
      gate.markShown(now: t0);
      final t1 = t0.add(const Duration(seconds: 46));
      expect(reg(t1, 1), isFalse);
      expect(reg(t1, 1), isFalse);
      expect(reg(t1, 1), isFalse);
      expect(reg(t1, 1), isTrue); // repeats every 4
    });
  });
}
