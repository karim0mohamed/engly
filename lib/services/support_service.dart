import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/support_config.dart';
import 'firebase_service.dart';
import 'local_store.dart';

/// WhatsApp/Telegram support links, configured in Firestore
/// `appConfig/support` so Karim can change them any time. Falls back
/// to the last cached values, then to the empty placeholders in
/// [SupportConfig]. Opening a link goes through a tiny native channel
/// (ACTION_VIEW); when no app can handle it, the caller shows an
/// honest message.
class SupportService {
  SupportService._();
  static final SupportService instance = SupportService._();

  static const _channel = MethodChannel('com.karim.englishlearningapp/links');

  String? _whatsapp;
  String? _telegram;

  Future<void> _load() async {
    if (_whatsapp != null) return;
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    _whatsapp =
        prefs.getString('supportWhatsapp') ??
        SupportConfig.fallbackWhatsappNumber;
    _telegram =
        prefs.getString('supportTelegram') ??
        SupportConfig.fallbackTelegramUsername;
    // Refresh from Firestore in the background of this call; the
    // document is public-read by rules, editable only in the console.
    try {
      await FirebaseService.instance.ensureReady(
        timeout: const Duration(seconds: 8),
      );
      final snap = await FirebaseFirestore.instance
          .collection(SupportConfig.collection)
          .doc(SupportConfig.document)
          .get()
          .timeout(const Duration(seconds: 8));
      final data = snap.data();
      if (data != null) {
        final wa = (data['whatsappNumber']?.toString() ?? '').trim();
        final tg = (data['telegramUsername']?.toString() ?? '').trim();
        _whatsapp = wa;
        _telegram = tg;
        await prefs.setString('supportWhatsapp', wa);
        await prefs.setString('supportTelegram', tg);
      }
    } catch (e) {
      debugPrint('Support config read failed, using cache/fallback: $e');
    }
  }

  static String _digits(String value) =>
      value.replaceAll(RegExp(r'[^0-9]'), '');

  /// Returns null on success, or an honest Arabic error message.
  Future<String?> openWhatsApp() async {
    await _load();
    final number = _digits(_whatsapp ?? '');
    if (number.length < 8) {
      return 'رقم دعم واتساب غير مضبوط بعد. حاول مرة أخرى لاحقًا.';
    }
    final opened = await _open('https://wa.me/$number');
    return opened
        ? null
        : 'تعذّر فتح واتساب على هذا الجهاز. تأكد أن التطبيق مثبّت وحاول مرة أخرى.';
  }

  /// Returns null on success, or an honest Arabic error message.
  Future<String?> openTelegram() async {
    await _load();
    final username = (_telegram ?? '').trim().replaceAll('@', '');
    if (username.isEmpty) {
      return 'حساب دعم تلجرام غير مضبوط بعد. حاول مرة أخرى لاحقًا.';
    }
    final opened = await _open('https://t.me/$username');
    return opened
        ? null
        : 'تعذّر فتح تلجرام على هذا الجهاز. تأكد أن التطبيق مثبّت وحاول مرة أخرى.';
  }

  Future<bool> _open(String url) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok ?? false;
    } catch (e) {
      debugPrint('Open link failed: $e');
      return false;
    }
  }
}
