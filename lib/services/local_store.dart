import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Durable local key-value store for onboarding state, guest name,
/// progress and settings.
///
/// Why not SharedPreferences alone: on Karim's phone the
/// shared_preferences plugin path failed silently (the same failure
/// class that killed auth storage in 1.4.1/1.5.0), so completing the
/// welcome flow never persisted and onboarding repeated on every
/// launch. This store writes through a tiny native channel backed by
/// Android SharedPreferences with synchronous commit(), falls back to
/// the shared_preferences plugin, and finally to memory — reads and
/// writes never throw.
class LocalStore {
  LocalStore._();

  static final LocalStore instance = LocalStore._();

  static const _channel = MethodChannel('com.karim.englishlearningapp/storage');

  final Map<String, Object?> _cache = {};
  bool _loaded = false;
  bool _nativeAvailable = true;
  Future<void>? _loading;

  /// Test seam: forget the in-memory cache so the next read comes from
  /// the backing store again, simulating an app restart.
  @visibleForTesting
  void resetForTest() {
    _cache.clear();
    _loaded = false;
    _nativeAvailable = true;
    _loading = null;
  }

  Future<void> ensureLoaded() {
    if (_loaded) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    var nativeOk = false;
    try {
      final all = await _channel
          .invokeMapMethod<String, Object?>('getAll')
          .timeout(const Duration(seconds: 3));
      if (all != null) {
        _cache.addAll(all);
        nativeOk = true;
      }
    } catch (e) {
      // No native handler (tests/web): stop trying the channel so
      // writes go straight to the plugin fallback without delays.
      _nativeAvailable = false;
      debugPrint('LocalStore native read failed: $e');
    }
    // Merge anything the old shared_preferences path managed to save
    // (existing installs), without overwriting native values.
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys()) {
        _cache.putIfAbsent(key, () => prefs.get(key));
      }
    } catch (e) {
      debugPrint('LocalStore plugin read failed: $e');
    }
    _loaded = true;
    if (nativeOk) {
      // Persist merged legacy values natively so they survive even if
      // the plugin path keeps failing.
      for (final entry in _cache.entries) {
        unawaitedWrite(entry.key, entry.value);
      }
    }
  }

  void unawaitedWrite(String key, Object? value) {
    _channel.invokeMethod<bool>('set', {'key': key, 'value': value}).catchError(
      (Object e) {
        debugPrint('LocalStore native write failed for $key: $e');
        return false;
      },
    );
  }

  bool? getBool(String key) {
    final v = _cache[key];
    return v is bool ? v : null;
  }

  int? getInt(String key) {
    final v = _cache[key];
    return v is num ? v.toInt() : null;
  }

  double? getDouble(String key) {
    final v = _cache[key];
    return v is num ? v.toDouble() : null;
  }

  String? getString(String key) {
    final v = _cache[key];
    return v is String ? v : null;
  }

  List<String>? getStringList(String key) {
    final v = _cache[key];
    if (v is List) return v.map((e) => e.toString()).toList();
    return null;
  }

  Future<bool> _write(String key, Object? value) async {
    await ensureLoaded();
    _cache[key] = value;
    var ok = false;
    if (_nativeAvailable) {
      try {
        ok =
            await _channel
                .invokeMethod<bool>('set', {'key': key, 'value': value})
                .timeout(const Duration(seconds: 3)) ??
            false;
      } catch (e) {
        debugPrint('LocalStore native write failed for $key: $e');
      }
    }
    if (!ok) {
      try {
        final prefs = await SharedPreferences.getInstance();
        ok = switch (value) {
          bool v => await prefs.setBool(key, v),
          int v => await prefs.setInt(key, v),
          double v => await prefs.setDouble(key, v),
          String v => await prefs.setString(key, v),
          List<String> v => await prefs.setStringList(key, v),
          _ => false,
        };
      } catch (e) {
        debugPrint('LocalStore plugin write failed for $key: $e');
      }
    }
    return ok;
  }

  Future<bool> setBool(String key, bool value) => _write(key, value);
  Future<bool> setInt(String key, int value) => _write(key, value);
  Future<bool> setDouble(String key, double value) => _write(key, value);
  Future<bool> setString(String key, String value) => _write(key, value);
  Future<bool> setStringList(String key, List<String> value) =>
      _write(key, value);

  Future<bool> remove(String key) async {
    await ensureLoaded();
    _cache.remove(key);
    var ok = false;
    try {
      ok = await _channel.invokeMethod<bool>('remove', {'key': key}) ?? false;
    } catch (e) {
      debugPrint('LocalStore native remove failed for $key: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      ok = await prefs.remove(key) || ok;
    } catch (_) {}
    return ok;
  }
}
