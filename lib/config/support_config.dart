/// Support contact settings — ONE place to change them.
///
/// Karim asked for these to live in Firebase so he can change them any
/// time without an app update: the app reads Firestore document
/// `appConfig/support` with fields:
///   whatsappNumber: string, international format digits only
///                   (country code + number, no + or spaces)
///   telegramUsername: string, without @ (may be empty)
/// Rules allow public read of that document and no client writes;
/// Karim edits it in the Firebase console.
///
/// The constants below are only a local fallback used when Firestore
/// is unreachable and nothing was cached yet. They are intentionally
/// EMPTY placeholders — no real contact data is invented or hard-coded
/// here. While a value is empty the app shows an honest message
/// instead of opening a wrong link.
class SupportConfig {
  static const String fallbackWhatsappNumber = '';
  static const String fallbackTelegramUsername = '';

  /// Firestore location of the live settings.
  static const String collection = 'appConfig';
  static const String document = 'support';
}
