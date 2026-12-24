import 'package:flutter_tts/flutter_tts.dart';

/// Text-to-speech wrapper with three speed presets.
class TtsService {
  TtsService._();
  static final TtsService instance = TtsService._();

  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  /// speed: 0 = slow, 1 = normal, 2 = fast
  Future<void> speak(String text, {int speed = 1}) async {
    if (!_ready) {
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      _ready = true;
    }
    final rate = switch (speed) {
      0 => 0.32,
      2 => 0.62,
      _ => 0.46,
    };
    await _tts.stop();
    await _tts.setSpeechRate(rate);
    await _tts.speak(text);
  }

  Future<void> stop() => _tts.stop();
}
