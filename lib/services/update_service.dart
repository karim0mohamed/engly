import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/update_config.dart';
import 'firebase_service.dart';
import 'local_store.dart';
import 'update_logic.dart';

/// Reads forced-update settings from Firestore `appConfig/update`
/// (public read, console-only write) so Karim can retire old
/// versions any time. Last known settings are cached locally, so a
/// locked-out version stays locked offline; with no cache and no
/// network the safe fallback locks nobody.
class UpdateService {
  UpdateService._();
  static final UpdateService instance = UpdateService._();

  static const _channel = MethodChannel('com.karim.englishlearningapp/links');
  static const _cacheKey = 'updateSettingsCache';

  Future<UpdateSettings> check() async {
    final prefs = LocalStore.instance;
    await prefs.ensureLoaded();
    var settings = _fromCache(prefs.getString(_cacheKey));
    // A cached lock applies immediately, even offline.
    if (settings.decisionFor(UpdateConfig.currentVersionCode) ==
        UpdateDecision.forced) {
      return settings;
    }
    try {
      await FirebaseService.instance.ensureReady(
        timeout: const Duration(seconds: 6),
      );
      final snap = await FirebaseFirestore.instance
          .collection(UpdateConfig.collection)
          .doc(UpdateConfig.document)
          .get()
          .timeout(const Duration(seconds: 6));
      final data = snap.data();
      if (data != null) {
        settings = UpdateSettings.fromMap(data);
        await prefs.setString(_cacheKey, jsonEncode(settings.toCacheMap()));
      }
    } catch (e) {
      debugPrint('Update config read failed, using cache/fallback: $e');
    }
    return settings;
  }

  UpdateSettings _fromCache(String? raw) {
    if (raw == null || raw.isEmpty) return UpdateSettings.fallback;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return UpdateSettings.fromMap(decoded);
      }
    } catch (_) {
      // Corrupt cache: safe fallback.
    }
    return UpdateSettings.fallback;
  }

  /// Returns null on success, or an honest Arabic error message.
  Future<String?> openDownload(String url) async {
    final trimmed = url.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return 'رابط التحديث غير مضبوط بعد. تواصل مع الدعم.';
    }
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': trimmed});
      return (ok ?? false) ? null : 'تعذّر فتح رابط التحديث على هذا الجهاز.';
    } catch (e) {
      debugPrint('Open update url failed: $e');
      return 'تعذّر فتح رابط التحديث على هذا الجهاز.';
    }
  }
}
