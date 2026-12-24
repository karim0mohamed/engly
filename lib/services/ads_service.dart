import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:flutter/rendering.dart' show RendererBinding;
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config/ads_config.dart';
import 'local_store.dart';
import 'banner_fallback.dart';
import 'unity_ads.dart';

/// Decides when an interstitial may interrupt the user.
///
/// Pure logic, unit-tested: the first completed lesson/quiz/session
/// never shows an ad, then at most one ad every
/// [minCompletionsBetweenAds] completions, at least [minInterval]
/// (90 seconds) apart. 1.6.26: no session/day caps (Karim:
/// an all-day user must not run out of ads); the 45s navigation
/// interval + every-4-transitions remain the account protection.
/// Ads only
/// ever appear at natural transitions (after a completion), never
/// at app open or during solving/listening. Pro subscribers never
/// see ads at all.
class InterstitialGate {
  InterstitialGate({
    this.minCompletionsBetweenAds = 2,
    this.minInterval = const Duration(seconds: 90),
  });

  final int minCompletionsBetweenAds;
  final Duration minInterval;

  int _completionsSinceAd = 0;
  int _shownThisSession = 0;
  int _shownToday = 0;
  String? _dayKey;
  DateTime? _lastShownAt;

  int get shownThisSession => _shownThisSession;
  int get shownToday => _shownToday;
  String? get dayKey => _dayKey;

  static String dayKeyFor(DateTime now) =>
      '${now.year}-${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';

  /// Restore today's count from durable storage (daily cap survives
  /// restarts). A stale day key resets the count.
  void restoreDaily({required String? dayKey, required int shownToday}) {
    _dayKey = dayKey;
    _shownToday = shownToday < 0 ? 0 : shownToday;
  }

  /// Public day rollover: navigation must not read yesterday's
  /// restored daily count as today's (1.6.22 — a stale count at
  /// the cap silenced navigation ads after the first show).
  void rollDay(DateTime now) => _rollDay(now);

  void _rollDay(DateTime now) {
    final key = dayKeyFor(now);
    if (_dayKey != key) {
      _dayKey = key;
      _shownToday = 0;
    }
  }

  /// Call after a lesson or quiz is completed. Returns true when an
  /// interstitial may be shown now.
  bool registerCompletion({required bool isPro, DateTime? now}) {
    if (isPro) return false;
    _rollDay(now ?? DateTime.now());
    _completionsSinceAd++;
    if (_completionsSinceAd < minCompletionsBetweenAds) return false;
    final last = _lastShownAt;
    if (last != null &&
        (now ?? DateTime.now()).difference(last) < minInterval) {
      return false;
    }
    return true;
  }

  void markShown({DateTime? now}) {
    final at = now ?? DateTime.now();
    _rollDay(at);
    _completionsSinceAd = 0;
    _shownThisSession++;
    _shownToday++;
    _lastShownAt = at;
  }
}

/// Decides when a navigation interstitial video may appear while
/// moving between bottom-nav tabs and main pages (Karim asked for
/// video ads during navigation, 1.6.16). Balanced limits: never
/// on the first transition, at most one per [transitionsPerAd]
/// transitions, at least [minInterval] apart, and it shares the
/// session/day caps with completion interstitials through
/// [InterstitialGate.markShown]. Pure logic, unit-tested.
class NavigationAdGate {
  NavigationAdGate({
    this.transitionsPerAd = 4,
    this.minInterval = const Duration(seconds: 45),
  });

  final int transitionsPerAd;
  final Duration minInterval;

  int _transitionsSinceAd = 0;
  DateTime? _lastShownAt;

  int get transitionsSinceAd => _transitionsSinceAd;

  /// Call on each tab switch / main-page open. Returns true when
  /// a navigation interstitial may show now.
  bool registerTransition({
    required bool isPro,
    required int shownThisSession,
    required int shownToday,
    DateTime? now,
  }) {
    if (isPro) return false;
    _transitionsSinceAd++;
    if (_transitionsSinceAd < transitionsPerAd) return false;
    final last = _lastShownAt;
    if (last != null &&
        (now ?? DateTime.now()).difference(last) < minInterval) {
      return false;
    }
    return true;
  }

  void markShown({DateTime? now}) {
    _transitionsSinceAd = 0;
    _lastShownAt = now ?? DateTime.now();
  }

  /// Due right now, without counting a transition. Re-checked at
  /// show time so a stale scheduled show never fires twice.
  bool isDue({
    required bool isPro,
    required int shownThisSession,
    required int shownToday,
    DateTime? now,
  }) {
    if (isPro || _transitionsSinceAd < transitionsPerAd) return false;
    final last = _lastShownAt;
    return last == null ||
        (now ?? DateTime.now()).difference(last) >= minInterval;
  }
}

/// A navigation interstitial may only show when an ad is
/// already loaded right now (1.6.17): waiting on a load during
/// navigation left Karim staring at a blank page for seconds.
/// Not ready means skip silently and preload for next time.
bool navigationAdReadyNow({
  required bool admobReady,
  required bool unityReady,
}) => admobReady || unityReady;

/// All ad access goes through here: AdMob first, Unity Ads as the
/// primary fallback when AdMob cannot fill (see unity_ads.dart),
/// Every
/// method is fail-safe: offline, load failure, or a missing native
/// component must never crash or block the app — the user just
/// sees no ad. Pro subscribers never see ads from either provider,
/// and the interstitial gate/frequency caps are unchanged.
class AdsService {
  AdsService._();
  static final AdsService instance = AdsService._();

  final InterstitialGate gate = InterstitialGate();
  final NavigationAdGate navigationGate = NavigationAdGate();

  Future<void>? _initFuture;
  bool _ready = false;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _loadingInterstitial = false;
  bool _loadingRewarded = false;
  bool _showingFullscreen = false;
  Timer? _interstitialRetryTimer;
  Timer? _rewardedRetryTimer;
  Timer? _interstitialLoadTimeout;
  Timer? _rewardedLoadTimeout;
  DateTime? _lastFailedAttemptAt;
  bool _navigationShowScheduled = false;
  Timer? _navigationPendingTimer;
  DateTime? _navigationPendingSince;

  bool get isReady => _ready;

  static const _dailyPref = 'ads_interstitial_daily';
  Future<void>? _dailyFuture;

  /// Shared future: concurrent callers all wait for the restore,
  /// so nobody reads a zero daily count before it lands and
  /// slips past the cap.
  Future<void> _loadDaily() => _dailyFuture ??= _doLoadDaily();

  Future<void> _doLoadDaily() async {
    try {
      await LocalStore.instance.ensureLoaded();
      final raw = LocalStore.instance.getString(_dailyPref) ?? '';
      final parts = raw.split(':');
      if (parts.length == 2) {
        gate.restoreDaily(
          dayKey: parts[0],
          shownToday: int.tryParse(parts[1]) ?? 0,
        );
      }
    } catch (e) {
      debugPrint('Ads daily cap load failed: $e');
    }
  }

  /// Test seam for the 1.6.13 StackOverflow regression: this used to
  /// call itself instead of [InterstitialGate.markShown], so showing
  /// any interstitial crashed the ad path.
  @visibleForTesting
  void markShownForTest() => _markShown();

  void _markShown() {
    gate.markShown();
    // One combined value: day and count can never tear apart.
    unawaited(
      LocalStore.instance.setString(
        _dailyPref,
        '${gate.dayKey ?? ''}:${gate.shownToday}',
      ),
    );
  }

  static bool get _supportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static bool get _inTestBinding => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  /// Fire-and-forget from main() after runApp: never holds the first
  /// frame, never throws.
  Future<void> init() {
    if (_ready) return Future.value();
    if (!AdsConfig.enabled || !_supportedPlatform || _inTestBinding) {
      return Future.value();
    }
    // Shared future: callers during init wait for the real result
    // instead of racing ahead with _ready=false (which made the
    // banner load before MobileAds.initialize finished).
    return _initFuture ??= _doInit().whenComplete(() => _initFuture = null);
  }

  Future<void> _doInit() async {
    unawaited(_loadDaily());
    // Fallback provider initializes in parallel; its failure only
    // means AdMob-only, never an app problem. Its video formats
    // preload immediately after init — not only after an AdMob
    // failure — so a video interstitial/rewarded is already ready
    // at the moment the gate opens or the user taps.
    unawaited(
      UnityAdsService.instance.init().then((ready) {
        if (!ready) return;
        unawaited(UnityAdsService.instance.preloadInterstitial());
        unawaited(UnityAdsService.instance.preloadRewarded());
      }),
    );
    try {
      await MobileAds.instance.initialize().timeout(
        const Duration(seconds: 15),
      );
      _ready = true;
      _preloadInterstitial();
      _preloadRewarded();
    } catch (e) {
      debugPrint('Ads init failed (app continues without ads): $e');
      _ready = false; // a later init() call retries
      // AdMob unavailable: warm the fallbacks so slots can fill.
      unawaited(UnityAdsService.instance.preloadInterstitial());
      unawaited(UnityAdsService.instance.preloadRewarded());
    }
  }

  void _scheduleInterstitialRetry() {
    if (_inTestBinding) return;
    // One retry chain per slot: cancel any pending timer first so
    // repeated failures cannot multiply polling chains.
    _interstitialRetryTimer?.cancel();
    _interstitialRetryTimer = Timer(
      const Duration(seconds: 30),
      _preloadInterstitial,
    );
  }

  void _scheduleRewardedRetry() {
    if (_inTestBinding) return;
    _rewardedRetryTimer?.cancel();
    _rewardedRetryTimer = Timer(const Duration(seconds: 30), _preloadRewarded);
  }

  void _preloadInterstitial() {
    if (!_ready || _interstitial != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    var settled = false;
    void fail(Object error) {
      if (settled) return;
      settled = true;
      _loadingInterstitial = false;
      _interstitialLoadTimeout?.cancel();
      debugPrint('Interstitial failed to load: $error');
      unawaited(UnityAdsService.instance.preloadInterstitial());
      _scheduleInterstitialRetry();
    }

    if (!_inTestBinding) {
      _interstitialLoadTimeout?.cancel();
      _interstitialLoadTimeout = Timer(
        const Duration(seconds: 30),
        () => fail('load timeout'),
      );
    }
    InterstitialAd.load(
      adUnitId: AdsConfig.interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (settled) {
            _safeDispose(ad);
            return;
          }
          settled = true;
          _loadingInterstitial = false;
          _interstitialLoadTimeout?.cancel();
          _interstitial = ad;
        },
        onAdFailedToLoad: fail,
      ),
    ).catchError(fail);
  }

  void _preloadRewarded() {
    if (!_ready || _rewarded != null || _loadingRewarded) return;
    _loadingRewarded = true;
    var settled = false;
    void fail(Object error) {
      if (settled) return;
      settled = true;
      _loadingRewarded = false;
      _rewardedLoadTimeout?.cancel();
      debugPrint('Rewarded failed to load: $error');
      unawaited(UnityAdsService.instance.preloadRewarded());
      _scheduleRewardedRetry();
    }

    if (!_inTestBinding) {
      _rewardedLoadTimeout?.cancel();
      _rewardedLoadTimeout = Timer(
        const Duration(seconds: 30),
        () => fail('load timeout'),
      );
    }
    RewardedAd.load(
      adUnitId: AdsConfig.rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (settled) {
            _safeDispose(ad);
            return;
          }
          settled = true;
          _loadingRewarded = false;
          _rewardedLoadTimeout?.cancel();
          _rewarded = ad;
        },
        onAdFailedToLoad: fail,
      ),
    ).catchError(fail);
  }

  static void _safeDispose(Ad ad) {
    unawaited(
      ad.dispose().catchError((Object e) {
        debugPrint('Ad dispose failed: $e');
      }),
    );
  }

  /// Call after the user completes a lesson or a quiz. Shows an
  /// interstitial only when the gate allows it and one is loaded;
  /// otherwise silently does nothing. Never throws.
  Future<void> maybeShowInterstitial({required bool isPro}) async {
    // One fullscreen lock for both formats: overlapping
    // completions/taps must never stack two fullscreen ads.
    if (isPro || !AdsConfig.enabled || _showingFullscreen) return;
    _showingFullscreen = true;
    try {
      await _maybeShowInterstitial(isPro: isPro);
    } catch (e) {
      debugPrint('Interstitial flow failed (app continues): $e');
    } finally {
      _showingFullscreen = false;
      _forceRedrawAfterFullscreenAd();
    }
  }

  /// Count a navigation transition immediately and report whether
  /// a video is due (every 4 transitions, 45s apart). Simple by
  /// design (1.6.23): no pending state, no retry timers — the
  /// 1.6.22 pending/retry machinery meant no ad ever showed.
  /// If the due ad is not loaded yet, the counter stays due and
  /// the next transition tries again.
  bool registerNavigationTransition({required bool isPro}) {
    if (isPro || !AdsConfig.enabled) return false;
    gate.rollDay(DateTime.now());
    final due = navigationGate.registerTransition(
      isPro: isPro,
      shownThisSession: gate.shownThisSession,
      shownToday: gate.shownToday,
    );
    // Keep the next video warm from the first transition.
    _preloadInterstitial();
    unawaited(UnityAdsService.instance.preloadInterstitial());
    return due;
  }

  /// Show the due navigation video if one is already loaded
  /// (ready-only: never blank the page waiting). Called ~1.2s
  /// after the transition so content settles first. Not ready,
  /// inside the interval, or a fullscreen ad already up means
  /// skip silently — the next transition tries again.
  Future<void> showNavigationAdIfDue({required bool isPro}) async {
    if (isPro || !AdsConfig.enabled || _showingFullscreen) return;
    if (_navigationShowScheduled) return;
    _navigationShowScheduled = true;
    _showingFullscreen = true;
    try {
      await _loadDaily();
      gate.rollDay(DateTime.now());
      if (!navigationGate.isDue(
        isPro: isPro,
        shownThisSession: gate.shownThisSession,
        shownToday: gate.shownToday,
      )) {
        _navigationPendingSince = null;
        return;
      }
      if (!navigationAdReadyNow(
        admobReady: _interstitial != null,
        unityReady: UnityAdsService.instance.interstitialReady,
      )) {
        _preloadInterstitial();
        unawaited(UnityAdsService.instance.preloadInterstitial());
        // Pending attempt (1.6.24): re-check every 5s for up to
        // 60s so a due video is not lost to a slow load, without
        // holding the fullscreen lock or blanking the page.
        _navigationPendingSince ??= DateTime.now();
        if (DateTime.now().difference(_navigationPendingSince!) <
                const Duration(seconds: 60) &&
            !_inTestBinding) {
          _navigationPendingTimer?.cancel();
          _navigationPendingTimer = Timer(
            const Duration(seconds: 5),
            () => unawaited(showNavigationAdIfDue(isPro: isPro)),
          );
        } else {
          _navigationPendingSince = null;
        }
        return;
      }
      _navigationPendingSince = null;
      _navigationPendingTimer?.cancel();
      await _showInterstitialNow(
        markExtra: navigationGate.markShown,
        readyOnly: true,
      );
      // Preload the next video immediately after the show.
      _preloadInterstitial();
      unawaited(UnityAdsService.instance.preloadInterstitial());
    } catch (e) {
      debugPrint('Navigation interstitial failed (app continues): $e');
    } finally {
      _navigationShowScheduled = false;
      _showingFullscreen = false;
      _forceRedrawAfterFullscreenAd();
    }
  }

  Future<void> _maybeShowInterstitial({required bool isPro}) async {
    // Cooldown after a failed attempt: do not re-run the whole
    // load chain (or show a late ad out of context) on every
    // completion while no provider can fill.
    await _loadDaily();
    // Count the completion first: completions during the failed-
    // attempt cooldown must still advance the gate, otherwise the
    // first video is delayed well past the second completion.
    if (!gate.registerCompletion(isPro: isPro)) return;
    final lastFail = _lastFailedAttemptAt;
    if (lastFail != null &&
        DateTime.now().difference(lastFail) < const Duration(seconds: 60)) {
      return;
    }
    await _showInterstitialNow();
  }

  /// Shared interstitial display: AdMob, then Unity video, then
  /// [markExtra] records the show in an additional gate
  /// (navigation) exactly once alongside the shared caps.
  Future<void> _showInterstitialNow({
    void Function()? markExtra,
    bool readyOnly = false,
  }) async {
    var marked = false;
    void markOnce() {
      if (marked) return;
      marked = true;
      _markShown();
      markExtra?.call();
    }

    if (!_ready) {
      unawaited(init());
      if (!await _showFallbackInterstitial(markOnce, readyOnly: readyOnly)) {
        _lastFailedAttemptAt = DateTime.now();
      }
      return;
    }
    final ad = _interstitial;
    if (ad == null) {
      _preloadInterstitial();
      if (!await _showFallbackInterstitial(markOnce, readyOnly: readyOnly)) {
        _lastFailedAttemptAt = DateTime.now();
      }
      return;
    }
    _interstitial = null;
    final done = Completer<void>();
    var fallbackStarted = false;
    Future<void> fallbackOnce() async {
      if (fallbackStarted) return;
      fallbackStarted = true;
      if (!await _showFallbackInterstitial(markOnce, readyOnly: readyOnly)) {
        _lastFailedAttemptAt = DateTime.now();
      }
      if (!done.isCompleted) done.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      // Mark only when the ad actually showed: a failed show must
      // not consume the frequency budget (and the fallback marks
      // once itself — never double-mark one visible ad).
      onAdShowedFullScreenContent: (_) => markOnce(),
      onAdDismissedFullScreenContent: (ad) {
        _safeDispose(ad);
        _preloadInterstitial();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Interstitial failed to show: $error');
        _safeDispose(ad);
        _preloadInterstitial();
        unawaited(fallbackOnce());
      },
    );
    try {
      await ad.show();
    } catch (e) {
      debugPrint('Interstitial show error: $e');
      _safeDispose(ad);
      _preloadInterstitial();
      await fallbackOnce();
      return;
    }
    // Hold the fullscreen lock until dismissal (bounded), so a
    // second completion cannot stack an ad over this one.
    await done.future.timeout(const Duration(minutes: 2), onTimeout: () {});
  }

  /// After a fullscreen ad activity closes, some devices return
  /// to a blank white Flutter surface (only the title/native
  /// banner visible — Karim's lesson page, 1.6.18). Force a
  /// warm-up frame so the page content redraws immediately.
  void _forceRedrawAfterFullscreenAd() {
    if (WidgetsBinding.instance.runtimeType.toString().contains(
      'TestWidgetsFlutterBinding',
    )) {
      return;
    }
    try {
      RendererBinding.instance.scheduleWarmUpFrame();
      WidgetsBinding.instance.scheduleFrame();
    } catch (_) {
      // No binding (tests): nothing to redraw.
    }
  }

  /// Fallback interstitial: Unity Ads video.
  /// Returns true when an ad was actually displayed; [markOnce]
  /// records it in the gate exactly once.
  Future<bool> _showFallbackInterstitial(
    void Function() markOnce, {
    bool readyOnly = false,
  }) async {
    if (readyOnly && !UnityAdsService.instance.interstitialReady) {
      return false;
    }
    final provider = chooseAdProvider(
      isPro: false,
      adsEnabled: AdsConfig.enabled,
      admobReady: false,
      unityReady: AdsConfig.unityEnabled,
    );
    if (provider == AdProvider.unity &&
        await UnityAdsService.instance.showInterstitial()) {
      markOnce();
      return true;
    }
    return false;
  }

  /// Fallback rewarded video: Unity Ads.
  Future<bool> _showFallbackRewarded() async {
    if (AdsConfig.unityEnabled) {
      final unity = await UnityAdsService.instance.showRewardedDetailed();
      // Displayed (even if skipped) ends the chain: never stack a
      // second rewarded video on the user.
      if (unity.displayed) return unity.earned;
    }
    return false;
  }

  /// Optional rewarded ad ("watch an ad to support the app").
  /// Returns true when the user earned the reward, false when no ad
  /// was available or it was dismissed early. Never throws.
  Future<bool> showRewarded({required bool isPro}) async {
    if (isPro || !AdsConfig.enabled || _showingFullscreen) return false;
    _showingFullscreen = true;
    try {
      return await _showRewarded(isPro: isPro);
    } catch (e) {
      debugPrint('Rewarded flow failed (app continues): $e');
      return false;
    } finally {
      _showingFullscreen = false;
      _forceRedrawAfterFullscreenAd();
    }
  }

  Future<bool> _showRewarded({required bool isPro}) async {
    if (!_ready) {
      await init();
      if (!_ready) return _showFallbackRewarded();
    }
    var ad = _rewarded;
    if (ad == null && UnityAdsService.instance.rewardedReady) {
      // A fallback rewarded video is already loaded: show it now
      // instead of making the user wait on AdMob.
      _preloadRewarded();
      return _showFallbackRewarded();
    }
    if (ad == null) {
      // Fresh request on open (1.6.18): both providers load in
      // parallel and we wait briefly instead of refusing at once
      // when nothing was preloaded (Karim: «مفيش إعلانات حاليًا»
      // after 5 quiet minutes).
      _preloadRewarded();
      unawaited(UnityAdsService.instance.preloadRewarded());
      for (
        var i = 0;
        i < 32 && _rewarded == null && !UnityAdsService.instance.rewardedReady;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      ad = _rewarded;
      if (ad == null) return _showFallbackRewarded();
    }
    _rewarded = null;
    final completer = Completer<bool>();
    var earned = false;
    var fallbackStarted = false;
    void fallbackOnce() {
      if (fallbackStarted || completer.isCompleted) return;
      fallbackStarted = true;
      unawaited(
        _showFallbackRewarded()
            .then((earnedFallback) {
              if (!completer.isCompleted) completer.complete(earnedFallback);
            })
            .catchError((Object e) {
              debugPrint('Rewarded fallback failed: $e');
              if (!completer.isCompleted) completer.complete(false);
            }),
      );
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        _safeDispose(ad);
        _preloadRewarded();
        if (!completer.isCompleted) completer.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Rewarded failed to show: $error');
        _safeDispose(ad);
        _preloadRewarded();
        fallbackOnce();
      },
    );
    try {
      await ad.show(
        onUserEarnedReward: (_, _) {
          earned = true;
        },
      );
    } catch (e) {
      debugPrint('Rewarded show error: $e');
      _safeDispose(ad);
      _preloadRewarded();
      fallbackOnce();
    }
    return completer.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () => earned,
    );
  }
}
