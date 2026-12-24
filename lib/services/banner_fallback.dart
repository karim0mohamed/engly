/// Which provider should serve an ad slot: AdMob first, Unity
/// Ads fallback, nothing for Pro/disabled. (Start.io removed
/// entirely in 1.6.17 at Karim's request.)
enum AdProvider { admob, unity, none }

AdProvider chooseAdProvider({
  required bool isPro,
  required bool adsEnabled,
  required bool admobReady,
  bool unityReady = false,
}) {
  if (isPro || !adsEnabled) return AdProvider.none;
  if (admobReady) return AdProvider.admob;
  if (unityReady) return AdProvider.unity;
  return AdProvider.none;
}

/// Banner fallback state machine: AdMob, then Unity after an
/// AdMob failure, then collapse when both fail. A failure never
/// resurrects an earlier failed provider within the same cycle.
class BannerFallback {
  AdProvider _provider = AdProvider.unity;
  bool _unityFailed = false;
  bool _admobFailed = false;

  AdProvider get provider => _provider;

  /// 1.6.20: Unity first. AdMob serving is limited until the app
  /// links a supported store, and its stage (load + 4s timeout +
  /// dispose) sat in front of the one provider that actually
  /// filled on Karim's phone — the shell banner never appeared
  /// in 1.6.19. AdMob is now the fallback if Unity cannot fill.
  void reset() {
    _provider = AdProvider.unity;
    _unityFailed = false;
    _admobFailed = false;
  }

  void onUnityFailed() {
    _unityFailed = true;
    if (_provider == AdProvider.unity) {
      _provider = _admobFailed ? AdProvider.none : AdProvider.admob;
    }
  }

  void onAdmobFailed() {
    _admobFailed = true;
    if (_provider == AdProvider.admob) {
      _provider = _unityFailed ? AdProvider.none : AdProvider.unity;
    }
  }
}

/// Backoff for banner retries when neither provider fills:
/// 30s, 60s, then capped at 120s.
class BannerRetryPolicy {
  const BannerRetryPolicy();

  static const List<Duration> delays = [
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 30),
    Duration(seconds: 60),
  ];

  Duration delayForAttempt(int attempt) =>
      delays[attempt < 0
          ? 0
          : (attempt >= delays.length ? delays.length - 1 : attempt)];
}

/// Create the native fallback banner view only after that
/// provider's SDK finished initializing and the fallback chain
/// is actually on that provider.
bool canCreateFallbackBanner({
  required bool initReady,
  required AdProvider provider,
  required AdProvider expected,
}) => initReady && provider == expected;

/// Tracks a native banner's load state across the event-channel
/// race: the native side may finish loading before Dart registers
/// its handler, so Dart also queries the stored native state
/// right after creating the view.
class NativeBannerState {
  bool? _loaded;

  bool get isLoaded => _loaded == true;
  bool get isFailed => _loaded == false;
  bool get isPending => _loaded == null;

  void applyEvent(bool loaded) {
    // A refresh failure after a successful load (1.6.18 manual
    // 60s refresh) must not kill the showing banner: the old
    // creative stays up and the next refresh tries again. Only a
    // failure before any load marks the slot failed.
    if (!loaded && _loaded == true) return;
    _loaded = loaded;
  }

  void applyQueriedState(String? state) {
    if (state == 'loaded') {
      applyEvent(true);
    } else if (state == 'failed' && _loaded != true) {
      _loaded = false;
    }
  }
}
