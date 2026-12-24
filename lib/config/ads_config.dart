/// Ad configuration — the single place for every ad identifier.
///
/// No real account identifiers live in this repository. Every value is a
/// build-time constant supplied with `--dart-define` (or, more comfortably,
/// `--dart-define-from-file=.env`). The defaults are Google's official TEST
/// units, so a fresh clone runs and shows test ads with no ad account at all.
///
/// To use your own units, copy `.env.example` to `.env`, fill it in and run:
///   flutter run --dart-define-from-file=.env
///   flutter build apk --release --dart-define-from-file=.env
/// The AdMob App ID is not a Dart value: it goes in
/// `android/app/src/main/AndroidManifest.xml`
/// (com.google.android.gms.ads.APPLICATION_ID). See SETUP.md.
class AdsConfig {
  /// Master switch. Ads can be turned off for a build with
  /// --dart-define=ADS_ENABLED=false
  static const bool enabled = bool.fromEnvironment(
    'ADS_ENABLED',
    defaultValue: true,
  );

  /// Google's official test banner unit (default).
  static const String bannerUnitId = String.fromEnvironment(
    'ADMOB_BANNER_ID',
    defaultValue: 'ca-app-pub-3940256099942544/6300978111',
  );

  /// Google's official test interstitial unit (default).
  static const String interstitialUnitId = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_ID',
    defaultValue: 'ca-app-pub-3940256099942544/1033173712',
  );

  /// Google's official test rewarded unit (default).
  static const String rewardedUnitId = String.fromEnvironment(
    'ADMOB_REWARDED_ID',
    defaultValue: 'ca-app-pub-3940256099942544/5224354917',
  );

  /// True while any unit is still a Google test unit.
  static bool get usingTestUnits =>
      bannerUnitId.contains('3940256099942544') ||
      interstitialUnitId.contains('3940256099942544') ||
      rewardedUnitId.contains('3940256099942544');

  /// Unity Ads is the optional fallback provider: it fills banner,
  /// interstitial video and rewarded video when AdMob cannot.
  /// Direct Unity Ads SDK integration — no LevelPlay mediation.
  /// It is OFF until you supply your own game ID:
  ///   --dart-define=UNITY_ENABLED=true --dart-define=UNITY_GAME_ID=XXXX
  static const bool unityEnabled = bool.fromEnvironment(
    'UNITY_ENABLED',
    defaultValue: false,
  );

  static const String unityGameId = String.fromEnvironment(
    'UNITY_GAME_ID',
    defaultValue: '',
  );

  static const String unityBannerPlacement = String.fromEnvironment(
    'UNITY_BANNER_PLACEMENT',
    defaultValue: 'BP_Banner_Android',
  );

  static const String unityInterstitialPlacement = String.fromEnvironment(
    'UNITY_INTERSTITIAL_PLACEMENT',
    defaultValue: 'BP_Interstitial_Android',
  );

  static const String unityRewardedPlacement = String.fromEnvironment(
    'UNITY_REWARDED_PLACEMENT',
    defaultValue: 'BP_Rewarded_Android',
  );

  /// Test mode for Unity Ads. Production builds must keep this
  /// false — it is passed to UnityAds.initialize, so the shipped
  /// app requests live ads regardless of the dashboard default.
  /// Enable only for QA builds with
  /// --dart-define=UNITY_TEST_MODE=true. Never click live ads.
  static const bool unityTestMode = bool.fromEnvironment(
    'UNITY_TEST_MODE',
    defaultValue: false,
  );
}
