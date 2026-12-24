import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;

import '../config/ads_config.dart';

/// Unity Ads (direct SDK, no LevelPlay mediation) through our own
/// MethodChannel to the native Android SDK
/// (com.unity3d.ads:unity-ads). Since 1.6.15 Unity is the primary
/// fallback behind AdMob — Karim's priority is video ads that
/// actually fill without a store listing.
///
/// Every method is fail-safe with a timeout: a missing native
/// component, offline device or SDK error just means no Unity ad —
/// the app, accounts and the AdMob path are never
/// affected. Production builds pass testMode=false to
/// UnityAds.initialize, so live ads are requested regardless of
/// the dashboard's test-mode default. Never click live ads.
class UnityAdsService {
  UnityAdsService._();
  static final UnityAdsService instance = UnityAdsService._();

  static const MethodChannel channel = MethodChannel(
    'com.karim.englishlearningapp/unityads',
  );

  Future<bool>? _initFuture;
  bool _ready = false;
  bool _interstitialReady = false;
  bool _rewardedReady = false;
  bool _loadingInterstitial = false;
  bool _loadingRewarded = false;
  Future<void>? _interstitialLoadFuture;
  Future<void>? _rewardedLoadFuture;
  Timer? _interstitialRetryTimer;
  Timer? _rewardedRetryTimer;

  bool get isReady => _ready;
  bool get interstitialReady => _ready && _interstitialReady;
  bool get rewardedReady => _ready && _rewardedReady;

  static bool get _supportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get _inTestBinding => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  /// Initialize the native SDK. Concurrent callers share one
  /// in-flight future and all learn the real result (the banner
  /// view must never be created before init completes). Never
  /// throws.
  /// Platform-view type of the visible in-page Unity banner
  /// (1.6.24). The banner loads VISIBLE at full 320x50 inside
  /// its page — loading while hidden never completed on device.
  static const String bannerViewType =
      'com.karim.englishlearningapp/unitybanner';

  /// Banner load events from native, keyed by platform view id.
  /// error carries BannerErrorInfo detail (never swallowed).
  static final Map<int, void Function(String state, String? error)>
  _bannerListeners = {};
  static bool _bannerHandlerSet = false;

  static void registerBannerListener(
    int viewId,
    void Function(String state, String? error) listener,
  ) {
    _bannerListeners[viewId] = listener;
    if (_bannerHandlerSet) return;
    _bannerHandlerSet = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'onBannerEvent') {
        final args = (call.arguments as Map?) ?? const {};
        final id = args['viewId'] as int?;
        final state = args['state'] as String? ?? '';
        final error = args['error'] as String?;
        if (state == 'failed') {
          debugPrint('Unity banner failed viewId=$id error=$error');
        }
        if (id != null) _bannerListeners[id]?.call(state, error);
      }
      return null;
    });
  }

  static void unregisterBannerListener(int viewId) {
    _bannerListeners.remove(viewId);
  }

  /// 39s in-place refresh of a live banner view. Never throws.
  Future<void> refreshBanner(int viewId) async {
    if (!_supportedPlatform || _inTestBinding) return;
    try {
      await channel
          .invokeMethod<void>('refreshBanner', {'viewId': viewId})
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Unity banner refresh failed: $e');
    }
  }

  Future<bool> init() {
    if (_ready) return Future.value(true);
    if (!AdsConfig.enabled ||
        !AdsConfig.unityEnabled ||
        !_supportedPlatform ||
        _inTestBinding) {
      return Future.value(false);
    }
    return _initFuture ??= _doInit().whenComplete(() => _initFuture = null);
  }

  Future<bool> _doInit() async {
    try {
      final ok = await channel
          .invokeMethod<bool>('init', <String, Object?>{
            'gameId': AdsConfig.unityGameId,
            'testMode': AdsConfig.unityTestMode,
            'bannerPlacement': AdsConfig.unityBannerPlacement,
            'interstitialPlacement': AdsConfig.unityInterstitialPlacement,
            'rewardedPlacement': AdsConfig.unityRewardedPlacement,
          })
          .timeout(const Duration(seconds: 20));
      _ready = ok ?? false;
    } catch (e) {
      debugPrint('Unity Ads init failed (AdMob only): $e');
      _ready = false;
    }
    return _ready;
  }

  Future<bool> _load(String method) async {
    if (!_ready) {
      await init();
      if (!_ready) return false;
    }
    try {
      final ok = await channel
          .invokeMethod<bool>(method)
          .timeout(const Duration(seconds: 30));
      return ok ?? false;
    } catch (e) {
      debugPrint('Unity Ads $method failed: $e');
      return false;
    }
  }

  /// Preload the fallback interstitial video. Starts right after
  /// init (and again when AdMob fails), and retries every 10 seconds
  /// until one is loaded, so a video is ready when the gate opens.
  Future<void> preloadInterstitial() {
    if (_interstitialReady) return Future.value();
    if (!AdsConfig.enabled ||
        !AdsConfig.unityEnabled ||
        !_supportedPlatform ||
        _inTestBinding) {
      return Future.value();
    }
    // Shared in-flight future: show* waits for a load already
    // running instead of skipping this provider, and one retry
    // timer per slot prevents multiplying polling chains.
    return _interstitialLoadFuture ??= _doPreloadInterstitial().whenComplete(
      () => _interstitialLoadFuture = null,
    );
  }

  Future<void> _doPreloadInterstitial() async {
    if (_loadingInterstitial) return;
    _loadingInterstitial = true;
    try {
      _interstitialReady = await _load('loadInterstitial');
    } catch (e) {
      debugPrint('preloadInterstitial failed: $e');
      _interstitialReady = false;
    } finally {
      _loadingInterstitial = false;
    }
    if (!_interstitialReady && !_inTestBinding) {
      _interstitialRetryTimer?.cancel();
      _interstitialRetryTimer = Timer(const Duration(seconds: 10), () {
        unawaited(preloadInterstitial());
      });
    }
  }

  /// Preload the fallback rewarded video, same early/retry policy.
  Future<void> preloadRewarded() {
    if (_rewardedReady) return Future.value();
    if (!AdsConfig.enabled ||
        !AdsConfig.unityEnabled ||
        !_supportedPlatform ||
        _inTestBinding) {
      return Future.value();
    }
    // Shared in-flight future: show* waits for a load already
    // running instead of skipping this provider, and one retry
    // timer per slot prevents multiplying polling chains.
    return _rewardedLoadFuture ??= _doPreloadRewarded().whenComplete(
      () => _rewardedLoadFuture = null,
    );
  }

  Future<void> _doPreloadRewarded() async {
    if (_loadingRewarded) return;
    _loadingRewarded = true;
    try {
      _rewardedReady = await _load('loadRewarded');
    } catch (e) {
      debugPrint('preloadRewarded failed: $e');
      _rewardedReady = false;
    } finally {
      _loadingRewarded = false;
    }
    if (!_rewardedReady && !_inTestBinding) {
      _rewardedRetryTimer?.cancel();
      _rewardedRetryTimer = Timer(const Duration(seconds: 30), () {
        unawaited(preloadRewarded());
      });
    }
  }

  /// Show the fallback interstitial video, loading one first if
  /// needed. Returns true only when an ad was actually displayed
  /// (show completed), so a failed fallback never consumes the
  /// user's frequency budget.
  Future<bool> showInterstitial() async {
    if (!interstitialReady) {
      await preloadInterstitial();
      if (!interstitialReady) return false;
    }
    _interstitialReady = false;
    try {
      final shown = await channel
          .invokeMethod<bool>('showInterstitial')
          .timeout(const Duration(minutes: 2));
      return shown ?? false;
    } catch (e) {
      debugPrint('Unity Ads showInterstitial failed: $e');
      return false;
    } finally {
      unawaited(preloadInterstitial());
    }
  }

  /// Show the fallback rewarded video. Returns true only when the
  /// native SDK reports the video completed (reward earned).
  Future<bool> showRewarded() async => (await showRewardedDetailed()).earned;

  /// Like [showRewarded] but also reports whether an ad was
  /// actually displayed, so the caller only falls through to the
  /// next provider when nothing was shown — never stacking a
  /// second rewarded video after the user skipped the first.
  Future<({bool displayed, bool earned})> showRewardedDetailed() async {
    if (!rewardedReady) {
      await preloadRewarded();
      if (!rewardedReady) return (displayed: false, earned: false);
    }
    _rewardedReady = false;
    try {
      final result = await channel
          .invokeMapMethod<String, Object?>('showRewarded')
          .timeout(const Duration(minutes: 3));
      return (
        displayed: result?['displayed'] == true,
        earned: result?['earned'] == true,
      );
    } catch (e) {
      debugPrint('Unity Ads showRewarded failed: $e');
      return (displayed: false, earned: false);
    } finally {
      unawaited(preloadRewarded());
    }
  }
}
