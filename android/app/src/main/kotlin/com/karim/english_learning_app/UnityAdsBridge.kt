package com.karim.english_learning_app

import android.os.Handler
import android.os.Looper
import android.content.Context
import android.util.Log
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import com.unity3d.ads.IUnityAdsInitializationListener
import com.unity3d.ads.IUnityAdsLoadListener
import com.unity3d.ads.IUnityAdsShowListener
import com.unity3d.ads.UnityAds
import com.unity3d.services.banners.BannerErrorInfo
import com.unity3d.services.banners.BannerView
import com.unity3d.services.banners.UnityBannerSize
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * Unity Ads (direct SDK 4.22.0, no LevelPlay mediation), bridged
 * by hand instead of a third-party Flutter adapter. Since 1.6.15
 * Unity is the primary fallback behind AdMob for interstitial
 * video, rewarded video and banner.
 *
 * Fail-safe by design: every entry point catches Throwable and
 * reports failure to Dart, so a Unity problem can never crash the
 * app or disturb accounts/AdMob. Production builds pass
 * testMode=false to UnityAds.initialize, requesting live ads
 * regardless of the dashboard default (a dashboard "force test
 * mode" override, if ever enabled, would still win server-side).
 *
 * Uses the classic static API (initialize/load/show/BannerView),
 * deprecated since 4.19 in favour of instance APIs but present
 * and supported in the pinned 4.22.0 SDK.
 */
class UnityAdsBridge(private val activity: MainActivity) {

    @Volatile
    private var initialized = false
    @Volatile
    private var bannerPlacement: String = ""
    @Volatile
    private var interstitialPlacement: String = ""
    @Volatile
    private var rewardedPlacement: String = ""
    @Volatile
    private var interstitialLoaded = false
    @Volatile
    private var rewardedLoaded = false
    private var initInFlight = false
    // 1.6.20: concurrent init callers queue instead of getting an
    // instant false (that false killed the banner cycle in 1.6.19
    // when AdsService and the banner raced to initialize Unity).
    private val initWaiters = mutableListOf<MethodChannel.Result>()
    private var interstitialGeneration = 0
    private var rewardedGeneration = 0

    // 1.6.24: banner is a VISIBLE Flutter platform view inside
    // each content page. Diagnosis: loading while hidden
    // (INVISIBLE overlay 1.6.23, collapsed slots before) never
    // completed on device; it only filled in 1.6.15 when the
    // banner was visible at full 320x50 during load. So the
    // platform view is white, full-size and VISIBLE from
    // creation, load() runs after attach while visible, and
    // Dart collapses the slot only after both providers fail.
    // Dart keeps ONE live banner (active tab / top page).
    private var channel: MethodChannel? = null
    private val bannerViews = mutableMapOf<Int, BannerView>()

    private fun sendBannerEvent(viewId: Int, state: String, error: String?) {
        activity.runOnUiThread {
            try {
                channel?.invokeMethod(
                    "onBannerEvent",
                    mapOf(
                        "viewId" to viewId,
                        "state" to state,
                        "error" to error
                    )
                )
            } catch (t: Throwable) {
                Log.w(TAG, "banner event send failed", t)
            }
        }
    }

    inner class BannerPlatformView(
        private val viewId: Int
    ) : PlatformView {
        private val container = FrameLayout(activity).apply {
            setBackgroundColor(android.graphics.Color.TRANSPARENT)
            visibility = View.VISIBLE
        }
        private var banner: BannerView? = null
        private var loadStarted = false

        init {
            try {
                val view = BannerView(
                    activity,
                    bannerPlacement,
                    UnityBannerSize(320, 50)
                )
                view.setBackgroundColor(android.graphics.Color.TRANSPARENT)
                view.visibility = View.VISIBLE
                view.setListener(object : BannerView.IListener {
                    override fun onBannerLoaded(bannerAdView: BannerView?) {
                        Log.i(TAG, "banner loaded viewId=$viewId")
                        sendBannerEvent(viewId, "loaded", null)
                    }

                    override fun onBannerShown(bannerAdView: BannerView?) {
                        sendBannerEvent(viewId, "shown", null)
                    }

                    override fun onBannerClick(bannerAdView: BannerView?) {}

                    override fun onBannerFailedToLoad(
                        bannerAdView: BannerView?,
                        errorInfo: BannerErrorInfo?
                    ) {
                        val detail = "code=${errorInfo?.errorCode} " +
                            "public=${errorInfo?.publicErrorCode} " +
                            "msg=${errorInfo?.errorMessage}"
                        Log.e(TAG, "banner failed viewId=$viewId $detail")
                        sendBannerEvent(viewId, "failed", detail)
                    }

                    override fun onBannerLeftApplication(
                        bannerAdView: BannerView?
                    ) {}
                })
                banner = view
                bannerViews[viewId] = view
                container.addView(
                    view,
                    FrameLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT,
                        ViewGroup.LayoutParams.MATCH_PARENT
                    )
                )
                // Load only after attach, while VISIBLE at full
                // size — the order that filled on device (1.6.15).
                container.addOnAttachStateChangeListener(
                    object : View.OnAttachStateChangeListener {
                        override fun onViewAttachedToWindow(v: View) {
                            startLoad()
                        }

                        override fun onViewDetachedFromWindow(v: View) {}
                    }
                )
                container.post { startLoad() }
            } catch (t: Throwable) {
                Log.e(TAG, "banner create failed viewId=$viewId", t)
                sendBannerEvent(viewId, "failed", t.toString())
            }
        }

        private fun startLoad() {
            if (loadStarted) return
            loadStarted = true
            try {
                banner?.load()
            } catch (t: Throwable) {
                Log.e(TAG, "banner load failed viewId=$viewId", t)
                sendBannerEvent(viewId, "failed", t.toString())
            }
        }

        override fun getView(): View = container

        override fun dispose() {
            bannerViews.remove(viewId)
            try { banner?.destroy() } catch (t: Throwable) {}
            banner = null
            container.removeAllViews()
        }
    }

    inner class BannerViewFactory :
        PlatformViewFactory(StandardMessageCodec.INSTANCE) {
        override fun create(
            context: Context,
            viewId: Int,
            args: Any?
        ): PlatformView = BannerPlatformView(viewId)
    }

    /** Dart-driven 39s refresh in place; failure keeps creative. */
    fun refreshBanner(viewId: Int) {
        activity.runOnUiThread {
            try {
                bannerViews[viewId]?.load()
            } catch (t: Throwable) {
                Log.e(TAG, "banner refresh failed viewId=$viewId", t)
                sendBannerEvent(viewId, "failed", t.toString())
            }
        }
    }

    fun register(flutterEngine: FlutterEngine) {
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        )
        this.channel = channel
        flutterEngine.platformViewsController.registry
            .registerViewFactory(BANNER_VIEW_TYPE, BannerViewFactory())
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "init" -> init(
                    call.argument<String>("gameId"),
                    call.argument<Boolean>("testMode") ?: false,
                    call.argument<String>("bannerPlacement") ?: "",
                    call.argument<String>("interstitialPlacement") ?: "",
                    call.argument<String>("rewardedPlacement") ?: "",
                    result
                )
                "loadInterstitial" -> load(interstitialPlacement, false, result)
                "loadRewarded" -> load(rewardedPlacement, true, result)
                "showInterstitial" -> show(
                    interstitialPlacement,
                    rewardedMode = false,
                    result
                )
                "showRewarded" -> show(
                    rewardedPlacement,
                    rewardedMode = true,
                    result
                )
                "refreshBanner" -> {
                    refreshBanner(call.argument<Int>("viewId") ?: -1)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun init(
        gameId: String?,
        testMode: Boolean,
        banner: String,
        interstitial: String,
        rewarded: String,
        result: MethodChannel.Result
    ) {
        bannerPlacement = banner
        if (interstitial != interstitialPlacement) {
            interstitialPlacement = interstitial
            interstitialLoaded = false
            interstitialGeneration++
        }
        if (rewarded != rewardedPlacement) {
            rewardedPlacement = rewarded
            rewardedLoaded = false
            rewardedGeneration++
        }
        if (initialized || UnityAds.isInitialized) {
            initialized = true
            result.success(true)
            return
        }
        if (gameId.isNullOrBlank()) {
            result.success(false)
            return
        }
        if (initInFlight) {
            initWaiters.add(result)
            return
        }
        initInFlight = true
        val completed = java.util.concurrent.atomic.AtomicBoolean(false)
        fun complete(value: Boolean) {
            if (!completed.compareAndSet(false, true)) return
            initInFlight = false
            initialized = value
            val waiters = initWaiters.toList()
            initWaiters.clear()
            activity.runOnUiThread {
                result.success(value)
                waiters.forEach { it.success(value) }
            }
        }
        try {
            UnityAds.initialize(
                activity.applicationContext,
                gameId,
                testMode,
                object : IUnityAdsInitializationListener {
                    override fun onInitializationComplete() = complete(true)

                    override fun onInitializationFailed(
                        error: UnityAds.UnityAdsInitializationError?,
                        message: String?
                    ) = complete(false)
                }
            )
        } catch (t: Throwable) {
            complete(false)
        }
    }

    private fun load(
        placement: String,
        rewardedMode: Boolean,
        result: MethodChannel.Result
    ) {
        if (!initialized || placement.isBlank()) {
            result.success(false)
            return
        }
        // Generation + placement guard: a late callback from an
        // older load must never overwrite newer state.
        val generation =
            if (rewardedMode) ++rewardedGeneration else ++interstitialGeneration
        fun isCurrent() =
            generation ==
                (if (rewardedMode) rewardedGeneration else interstitialGeneration)
        val completed = java.util.concurrent.atomic.AtomicBoolean(false)
        fun complete(value: Boolean) {
            if (!completed.compareAndSet(false, true)) return
            if (isCurrent()) {
                if (rewardedMode) rewardedLoaded = value
                else interstitialLoaded = value
            }
            activity.runOnUiThread { result.success(value && isCurrent()) }
        }
        try {
            UnityAds.load(placement, object : IUnityAdsLoadListener {
                override fun onUnityAdsAdLoaded(placementId: String?) {
                    if (placementId != null && placementId != placement) {
                        complete(false)
                    } else {
                        complete(true)
                    }
                }

                override fun onUnityAdsFailedToLoad(
                    placementId: String?,
                    error: UnityAds.UnityAdsLoadError?,
                    message: String?
                ) = complete(false)
            })
        } catch (t: Throwable) {
            complete(false)
        }
    }

    private fun show(
        placement: String,
        rewardedMode: Boolean,
        result: MethodChannel.Result
    ) {
        val loaded = if (rewardedMode) rewardedLoaded else interstitialLoaded
        if (!initialized || placement.isBlank() || !loaded) {
            if (rewardedMode) {
                result.success(mapOf("displayed" to false, "earned" to false))
            } else {
                result.success(false)
            }
            return
        }
        if (rewardedMode) rewardedLoaded = false else interstitialLoaded = false
        var displayed = false
        val completed = java.util.concurrent.atomic.AtomicBoolean(false)
        fun complete(earned: Boolean) {
            if (!completed.compareAndSet(false, true)) return
            activity.runOnUiThread {
                if (rewardedMode) {
                    result.success(
                        mapOf("displayed" to displayed, "earned" to earned)
                    )
                } else {
                    result.success(displayed)
                }
            }
        }
        try {
            UnityAds.show(activity, placement, object : IUnityAdsShowListener {
                override fun onUnityAdsShowStart(placementId: String?) {
                    displayed = true
                }

                override fun onUnityAdsShowClick(placementId: String?) {}

                override fun onUnityAdsShowComplete(
                    placementId: String?,
                    state: UnityAds.UnityAdsShowCompletionState?
                ) {
                    displayed = true
                    complete(
                        state ==
                            UnityAds.UnityAdsShowCompletionState.COMPLETED
                    )
                }

                override fun onUnityAdsShowFailure(
                    placementId: String?,
                    error: UnityAds.UnityAdsShowError?,
                    message: String?
                ) = complete(false)
            })
        } catch (t: Throwable) {
            complete(false)
        }
    }

    companion object {
        const val CHANNEL = "com.karim.englishlearningapp/unityads"
        const val BANNER_VIEW_TYPE =
            "com.karim.englishlearningapp/unitybanner"
        const val TAG = "EnglyUnityAds"
    }
}
