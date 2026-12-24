/// Forced-update settings — controlled from Firebase.
///
/// Karim changes these any time in Firestore document
/// `appConfig/update` without a new app release:
///   minVersionCode: number — versions BELOW this are locked out
///                   with a full-screen forced-update page.
///   latestVersionCode: number — newest available version; below it
///                   (but at/above the minimum) an optional,
///                   dismissible update notice is shown.
///   downloadUrl: string — THE ONLY source of the update button
///                   link. Karim can point it at any store/site and
///                   change it any time in the Firebase console;
///                   no store link is hard-coded in the app.
///   latestVersionName: string — display name, e.g. '1.7.0'.
///   message: string — Arabic message shown on the update screen.
/// Rules allow public read of that document and no client writes;
/// Karim edits it in the Firebase console.
///
/// The fallback below NEVER locks the current version: if Firestore
/// is unreachable and nothing was cached yet, the app opens normally.
class UpdateConfig {
  /// Must stay in sync with `version:` in pubspec.yaml
  /// (1.6.27+37). A test asserts they match.
  static const int currentVersionCode = 37;
  static const String currentVersionName = '1.6.27';

  static const String collection = 'appConfig';
  static const String document = 'update';

  /// Safe fallback: minimum 0 locks nobody.
  static const int fallbackMinVersionCode = 0;
  static const int fallbackLatestVersionCode = currentVersionCode;
  static const String fallbackDownloadUrl = '';
  static const String fallbackMessage =
      'النسخة الحالية لم تعد مدعومة،\nولازم تحدّث التطبيق عشان تكمّل تعلّمك.';
}
