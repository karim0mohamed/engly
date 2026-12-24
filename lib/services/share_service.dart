import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native share sheet via the same tiny links channel used for
/// support links. Returns false when no share target handled it;
/// the caller then falls back to copying the text honestly.
class ShareService {
  ShareService._();
  static final ShareService instance = ShareService._();

  static const _channel = MethodChannel('com.karim.englishlearningapp/links');

  Future<bool> shareText(String text) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareText', {'text': text});
      return ok ?? false;
    } catch (e) {
      debugPrint('Share failed: $e');
      return false;
    }
  }
}
