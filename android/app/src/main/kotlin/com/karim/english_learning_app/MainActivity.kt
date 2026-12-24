package com.karim.english_learning_app

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // One bridge per Activity so the native banner overlay is
    // attached exactly once even if the Flutter engine reconfigures.
    private var unityAdsBridge: UnityAdsBridge? = null
    // Durable local store backing LocalStore in Dart. Writes use
    // commit() so onboarding/guest-name/progress survive process death
    // immediately, independent of the shared_preferences plugin path
    // that failed silently on device.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Unity Ads fallback
        // (fail-safe; see UnityAdsBridge.kt).
        // Fail-safe: a missing ads class must never crash startup.
        try {
            (unityAdsBridge ?: UnityAdsBridge(this).also {
                unityAdsBridge = it
            }).register(flutterEngine)
        } catch (t: Throwable) {
            // Unity unavailable; AdMob still works.
        }
        val prefs = getSharedPreferences("english_app_store", Context.MODE_PRIVATE)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.karim.englishlearningapp/storage"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAll" -> {
                    val out = HashMap<String, Any?>()
                    for ((key, value) in prefs.all) {
                        out[key] = when (value) {
                            is Set<*> -> value.map { it.toString() }
                            else -> value
                        }
                    }
                    result.success(out)
                }
                "set" -> {
                    val key = call.argument<String>("key")
                    val value = call.argument<Any?>("value")
                    if (key == null) {
                        result.success(false)
                    } else {
                        val editor = prefs.edit()
                        when (value) {
                            null -> editor.remove(key)
                            is Boolean -> editor.putBoolean(key, value)
                            is Int -> editor.putInt(key, value)
                            is Long -> editor.putLong(key, value)
                            is Double -> editor.putFloat(key, value.toFloat())
                            is String -> editor.putString(key, value)
                            is List<*> -> editor.putStringSet(
                                key,
                                value.map { it.toString() }.toSet()
                            )
                            else -> editor.putString(key, value.toString())
                        }
                        result.success(editor.commit())
                    }
                }
                "remove" -> {
                    val key = call.argument<String>("key")
                    result.success(
                        key != null && prefs.edit().remove(key).commit()
                    )
                }
                else -> result.notImplemented()
            }
        }
        // Support links (WhatsApp/Telegram): open externally, report
        // honestly when no app on the device can handle the link.
        // shareText opens the native share sheet for referral invites.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.karim.englishlearningapp/links"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        try {
                            startActivity(
                                Intent(Intent.ACTION_VIEW, Uri.parse(url))
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                }
                "shareText" -> {
                    val text = call.argument<String>("text")
                    if (text.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        try {
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            startActivity(
                                Intent.createChooser(send, "شارك الدعوة")
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        // Device identity for the one-time referral device claim.
        // Dart hashes the Android ID before anything leaves the
        // device; the raw value is never stored server-side. The
        // Android ID survives reinstall for the same signing key,
        // which is what stops repeat fake accounts on one device.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.karim.englishlearningapp/device"
        ).setMethodCallHandler { call, result ->
            if (call.method == "getAndroidId") {
                val id = Settings.Secure.getString(
                    contentResolver,
                    Settings.Secure.ANDROID_ID
                )
                result.success(id)
            } else {
                result.notImplemented()
            }
        }
    }
}
