import '../config/update_config.dart';

enum UpdateDecision { none, optional, forced }

/// Remote forced-update settings from Firestore `appConfig/update`.
class UpdateSettings {
  const UpdateSettings({
    required this.minVersionCode,
    required this.latestVersionCode,
    required this.downloadUrl,
    required this.message,
    this.latestVersionName = '',
  });

  final int minVersionCode;
  final int latestVersionCode;
  final String downloadUrl;
  final String message;

  /// Display name of the newest version, e.g. '1.7.0' (chip label).
  final String latestVersionName;

  static const UpdateSettings fallback = UpdateSettings(
    minVersionCode: UpdateConfig.fallbackMinVersionCode,
    latestVersionCode: UpdateConfig.fallbackLatestVersionCode,
    downloadUrl: UpdateConfig.fallbackDownloadUrl,
    message: UpdateConfig.fallbackMessage,
  );

  /// Tolerant parsing: bad/missing values fall back safely and never
  /// lock the app by accident. A negative minimum is treated as 0.
  factory UpdateSettings.fromMap(Map<String, dynamic>? data) {
    if (data == null) return fallback;
    int asInt(Object? v, int fb) {
      if (v is num) return v.toInt();
      return int.tryParse('${v ?? ''}') ?? fb;
    }

    final min = asInt(data['minVersionCode'], fallback.minVersionCode);
    final latest = asInt(data['latestVersionCode'], fallback.latestVersionCode);
    final url = (data['downloadUrl']?.toString() ?? '').trim();
    final msg = (data['message']?.toString() ?? '').trim();
    return UpdateSettings(
      minVersionCode: min < 0 ? 0 : min,
      latestVersionCode: latest < 0 ? 0 : latest,
      downloadUrl: url,
      message: msg.isEmpty ? fallback.message : msg,
      latestVersionName: (data['latestVersionName']?.toString() ?? '').trim(),
    );
  }

  Map<String, Object?> toCacheMap() => {
    'minVersionCode': minVersionCode,
    'latestVersionCode': latestVersionCode,
    'downloadUrl': downloadUrl,
    'message': message,
    'latestVersionName': latestVersionName,
  };

  /// Below the minimum: locked out completely. Below latest only:
  /// optional notice. Otherwise: nothing.
  UpdateDecision decisionFor(int currentVersionCode) {
    if (currentVersionCode < minVersionCode) return UpdateDecision.forced;
    if (currentVersionCode < latestVersionCode) {
      return UpdateDecision.optional;
    }
    return UpdateDecision.none;
  }
}
