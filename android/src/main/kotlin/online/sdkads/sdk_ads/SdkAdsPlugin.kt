package online.sdkads.sdk_ads

import android.app.Activity
import android.content.Context
import android.view.View
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import online.sdkads.SDKAds
import online.sdkads.SDKAdsBannerListener
import online.sdkads.SDKAdsBannerView
import online.sdkads.SDKAdsConfig
import online.sdkads.SDKAdsInteractiveListener
import online.sdkads.SDKAdsReward
import online.sdkads.SDKAdsShowResult
import java.util.concurrent.atomic.AtomicBoolean

private const val bannerType = "online.sdkads/banner"

internal fun encodeResult(value: SDKAdsShowResult): Map<String, Any?> = when (value) {
    SDKAdsShowResult.NoFill -> mapOf("outcome" to "noFill")
    is SDKAdsShowResult.Network -> mapOf("outcome" to "network", "placement" to value.placement)
    is SDKAdsShowResult.Finished -> mapOf(
        "outcome" to "finished", "rewarded" to value.rewarded, "deliveryId" to value.deliveryId,
    )
}

/** Passes what happens to an interactive ad to Dart as one method with a map. */
internal class InteractiveEvents(private val send: (Map<String, Any?>) -> Unit) : SDKAdsInteractiveListener {
    override fun onAdLoaded(placement: String) = event("loaded", placement)
    override fun onAdFailed(placement: String, reason: String) = event("failed", placement, "reason" to reason)
    override fun onAdShown(placement: String) = event("shown", placement)
    override fun onAdInteraction(placement: String) = event("interaction", placement)
    override fun onAdClicked(placement: String) = event("clicked", placement)
    override fun onUserEarnedReward(placement: String, reward: SDKAdsReward) = event(
        "reward", placement, "id" to reward.id, "type" to reward.type, "amount" to reward.amount, "test" to reward.test,
    )
    override fun onAdClosed(placement: String, reason: String) = event("closed", placement, "reason" to reason)

    private fun event(name: String, placement: String, vararg more: Pair<String, Any?>) =
        send(mapOf("event" to name, "placement" to placement, *more))
}

class SdkAdsPlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var activity: Activity? = null
    private var listening = false

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "online.sdkads/flutter")
        channel.setMethodCallHandler(this)
        binding.platformViewRegistry.registerViewFactory(bannerType, BannerFactory(binding.binaryMessenger))
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        listen(false)
        activity = null
    }

    private fun listen(on: Boolean) {
        // Another Flutter engine may be the one that listens.
        if (!on && !listening) return
        listening = on
        SDKAds.setInteractiveListener(if (on) InteractiveEvents { channel.invokeMethod("interactive", it) } else null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) { activity = binding.activity }
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = onAttachedToActivity(binding)
    override fun onDetachedFromActivity() { activity = null }
    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val answered = AtomicBoolean()
        fun success(value: Any?) {
            if (answered.compareAndSet(false, true)) result.success(value)
        }
        fun string(key: String) = requireNotNull(call.argument<String>(key)?.takeIf { it.isNotBlank() })
        fun flag() = requireNotNull(call.argument<Boolean>("value"))
        try {
            when (call.method) {
                "version" -> return success(SDKAds.VERSION)
                "initialize" -> {
                    val id = string("bundleId")
                    if (id != context.packageName) {
                        return result.error("bundle_mismatch", "Check the Android application ID.", null)
                    }
                    SDKAds.initialize(context, SDKAdsConfig(
                        publisherSite = string("publisherSite"),
                        configId = string("configId"),
                        publicKey = string("publicKey"),
                        bundleId = id,
                        appodealAppKey = call.argument("appodealAppKey"),
                        testMode = call.argument<Boolean>("testMode") ?: false,
                    ))
                }
                "consent" -> SDKAds.setConsent(call.argument("gdpr"), call.argument("ccpa"), call.argument("lgpd"))
                "childDirected" -> SDKAds.setChildDirected(flag())
                "firebaseRevenue" -> SDKAds.setFirebaseAdRevenue(flag())
                "premium" -> SDKAds.setUser(flag())
                "userId" -> SDKAds.setUserId(string("value"))
                "interactiveListener" -> listen(flag())
                "confirmReward" -> SDKAds.confirmReward(string("value"))
                "preload" -> SDKAds.preload(context, string("placement"))
                "report" -> SDKAds.reportNetworkImpression(
                    string("placement"), requireNotNull(call.argument<Double>("revenue")),
                    string("currency"), call.argument("precision"), call.argument("networkName"),
                    call.argument("demandSource"),
                )
                "diagnostics", "interstitial", "rewarded", "appOpen", "interstitialFallback", "rewardedFallback" -> {
                    val host = activity?.takeUnless { it.isFinishing }
                        ?: return result.error("no_activity", "An attached Android activity is required.", null)
                    if (call.method == "diagnostics") {
                        SDKAds.openDebugPanel(host)
                        return success(null)
                    }
                    val key = string("placement")
                    val done: (SDKAdsShowResult) -> Unit = { success(encodeResult(it)) }
                    when (call.method) {
                        "interstitial" -> SDKAds.showInterstitial(host, key, callback = done)
                        "rewarded" -> SDKAds.showRewarded(host, key, callback = done)
                        "appOpen" -> SDKAds.showAppOpen(host, key, callback = done)
                        "interstitialFallback" -> SDKAds.showInterstitialAfterNetworkNoFill(host, key, callback = done)
                        "rewardedFallback" -> SDKAds.showRewardedAfterNetworkNoFill(host, key, callback = done)
                    }
                    return
                }
                else -> return result.notImplemented()
            }
            success(null)
        } catch (_: Exception) {
            if (answered.compareAndSet(false, true)) {
                result.error("sdk_error", "SDK Ads could not process the request. Check the configuration.", null)
            }
        }
    }
}

private class BannerFactory(private val messenger: BinaryMessenger) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?) = Banner(context, viewId, messenger)
}

private class Banner(context: Context, id: Int, messenger: BinaryMessenger) : PlatformView, SDKAdsBannerListener {
    private val channel = MethodChannel(messenger, "$bannerType/$id")
    private val banner = SDKAdsBannerView(context).apply {
        autoLoad = false
        reserveHeight = true
    }
    private var disposed = false

    init {
        channel.setMethodCallHandler { call, result ->
            val key = call.arguments as? String
            when {
                call.method != "load" -> result.notImplemented()
                key.isNullOrBlank() -> result.error("invalid_placement", "Missing banner placement.", null)
                else -> {
                    // Flutter can create a platform view before it has a window.
                    banner.listener = this
                    banner.placement = key
                    banner.autoLoad = true
                    if (banner.windowToken != null) banner.load(placement = key)
                    result.success(null)
                }
            }
        }
    }

    override fun getView(): View = banner
    override fun onNoFill() { if (!disposed) channel.invokeMethod("noFill", null) }
    override fun onNetwork(placement: String) { if (!disposed) channel.invokeMethod("network", placement) }
    override fun dispose() {
        disposed = true
        banner.autoLoad = false
        banner.listener = null
        channel.setMethodCallHandler(null)
    }
}
