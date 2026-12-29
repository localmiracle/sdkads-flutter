import Flutter
import SDKAds
import UIKit

private let bannerType = "online.sdkads/banner"
private enum InputError: Error { case invalid }

public final class SdkAdsPlugin: NSObject, FlutterPlugin {
    private var registrar: FlutterPluginRegistrar?
    private var channel: FlutterMethodChannel?
    private var events: InteractiveEvents?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "online.sdkads/flutter", binaryMessenger: registrar.messenger())
        let instance = SdkAdsPlugin()
        instance.registrar = registrar
        instance.channel = channel
        registrar.addMethodCallDelegate(instance, channel: channel)
        registrar.register(BannerFactory(registrar.messenger()), withId: bannerType)
        registrar.publish(instance)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        self.registrar = nil
        MainActor.assumeIsolated { listen(false) }
        channel = nil
    }

    @MainActor private func listen(_ on: Bool) {
        // Another Flutter engine may be the one that listens.
        guard on || events != nil else { return }
        events = on ? InteractiveEvents { [weak self] in self?.channel?.invokeMethod("interactive", arguments: $0) } : nil
        SDKAds.setInteractiveListener(events)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        // This channel uses Flutter's default platform (main) queue.
        MainActor.assumeIsolated {
            do {
                try dispatch(call, result)
            } catch {
                result(FlutterError(code: "sdk_error", message: "Check the SDK Ads configuration.", details: nil))
            }
        }
    }

    @MainActor private func dispatch(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) throws {
        let args = call.arguments as? [String: Any] ?? [:]
        func string(_ key: String) throws -> String {
            guard let value = args[key] as? String, !value.isEmpty else { throw InputError.invalid }
            return value
        }
        func flag() throws -> Bool {
            guard let value = args["value"] as? Bool else { throw InputError.invalid }
            return value
        }
        switch call.method {
        case "version": return result(SDKAds.version)
        case "initialize":
            let id = try string("bundleId")
            guard Bundle.main.bundleIdentifier == id else {
                return result(FlutterError(code: "bundle_mismatch", message: "Check the iOS bundle ID.", details: nil))
            }
            try SDKAds.initialize(config: SDKAdsConfig(
                publisherSite: string("publisherSite"), configId: string("configId"),
                publicKey: string("publicKey"), bundleId: id,
                appodealAppKey: args["appodealAppKey"] as? String, testMode: args["testMode"] as? Bool ?? false
            ))
        case "consent":
            SDKAds.setConsent(gdpr: args["gdpr"] as? Bool, ccpa: args["ccpa"] as? Bool, lgpd: args["lgpd"] as? Bool)
        case "childDirected": SDKAds.setChildDirected(try flag())
        case "firebaseRevenue": SDKAds.setFirebaseAdRevenue(try flag())
        case "premium": SDKAds.setUser(premium: try flag())
        case "userId": SDKAds.setUserId(try string("value"))
        case "interactiveListener": listen(try flag())
        case "confirmReward": SDKAds.confirmReward(try string("value"))
        case "preload": SDKAds.preload(try string("placement"))
        case "report":
            guard let amount = args["revenue"] as? Double else { throw InputError.invalid }
            try SDKAds.reportNetworkImpression(
                placement: string("placement"), revenue: amount, currency: string("currency"),
                precision: args["precision"] as? String, networkName: args["networkName"] as? String,
                demandSource: args["demandSource"] as? String
            )
        case "diagnostics", "interstitial", "rewarded", "appOpen", "interstitialFallback", "rewardedFallback":
            guard let host = registrar?.viewController, host.viewIfLoaded?.window != nil,
                  host.presentedViewController == nil else {
                return result(FlutterError(code: "no_controller", message: "A visible Flutter screen is required.", details: nil))
            }
            if call.method == "diagnostics" {
                SDKAds.presentDebugPanel(from: host)
                return result(nil)
            }
            let key = try string("placement")
            var replied = false
            let done: (SDKAdsShowResult) -> Void = { response in
                guard !replied else { return }
                replied = true
                switch response {
                case .noFill: result(["outcome": "noFill"])
                case .network(let placement): result(["outcome": "network", "placement": placement])
                case .finished(let rewarded, let deliveryID):
                    var payload: [String: Any] = ["outcome": "finished", "rewarded": rewarded]
                    payload["deliveryId"] = deliveryID
                    result(payload)
                }
            }
            switch call.method {
            case "interstitial": SDKAds.showInterstitial(from: host, placement: key, completion: done)
            case "rewarded": SDKAds.showRewarded(from: host, placement: key, completion: done)
            case "appOpen": SDKAds.showAppOpen(from: host, placement: key, completion: done)
            case "interstitialFallback": SDKAds.showInterstitialAfterNetworkNoFill(from: host, placement: key, completion: done)
            case "rewardedFallback": SDKAds.showRewardedAfterNetworkNoFill(from: host, placement: key, completion: done)
            default: result(FlutterMethodNotImplemented)
            }
            return
        default: return result(FlutterMethodNotImplemented)
        }
        result(nil)
    }
}

/// Passes what happens to an interactive ad to Dart as one method with a map.
@MainActor private final class InteractiveEvents: SDKAdsInteractiveListener {
    private let send: ([String: Any]) -> Void
    init(_ send: @escaping ([String: Any]) -> Void) { self.send = send }

    func onAdLoaded(placement: String) { event("loaded", placement) }
    func onAdFailed(placement: String, reason: String) { event("failed", placement, ["reason": reason]) }
    func onAdShown(placement: String) { event("shown", placement) }
    func onAdInteraction(placement: String) { event("interaction", placement) }
    func onAdClicked(placement: String) { event("clicked", placement) }
    func onUserEarnedReward(placement: String, reward: SDKAdsReward) {
        event("reward", placement, ["id": reward.id, "type": reward.type, "amount": reward.amount, "test": reward.test])
    }
    func onAdClosed(placement: String, reason: String) { event("closed", placement, ["reason": reason]) }

    private func event(_ name: String, _ placement: String, _ more: [String: Any] = [:]) {
        send(more.merging(["event": name, "placement": placement]) { $1 })
    }
}

private final class BannerFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger
    init(_ messenger: FlutterBinaryMessenger) { self.messenger = messenger }
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        MainActor.assumeIsolated { Banner(frame, viewId, messenger) }
    }
}

private final class Banner: NSObject, FlutterPlatformView, SDKAdsBannerViewDelegate {
    private let banner: SDKAdsBannerView
    private let channel: FlutterMethodChannel

    @MainActor init(_ frame: CGRect, _ id: Int64, _ messenger: FlutterBinaryMessenger) {
        banner = SDKAdsBannerView(frame: frame)
        channel = FlutterMethodChannel(name: "\(bannerType)/\(id)", binaryMessenger: messenger)
        super.init()
        banner.autoLoad = false
        banner.reserveHeight = true
        banner.delegate = self
        channel.setMethodCallHandler { [weak self] call, result in
            MainActor.assumeIsolated {
                guard call.method == "load" else { return result(FlutterMethodNotImplemented) }
                guard let self, let key = call.arguments as? String, !key.isEmpty else {
                    return result(FlutterError(code: "invalid_placement", message: "Missing banner placement.", details: nil))
                }
                // UIKit can attach the platform view after Dart sends its first request.
                self.banner.placement = key
                self.banner.autoLoad = true
                if self.banner.window != nil { self.banner.load(placement: key) }
                result(nil)
            }
        }
    }

    func view() -> UIView { banner }
    func bannerViewDidNotFill(_ bannerView: SDKAdsBannerView) {
        channel.invokeMethod("noFill", arguments: nil)
    }
    func bannerView(_ bannerView: SDKAdsBannerView, handToNetworkFor placement: String) {
        channel.invokeMethod("network", arguments: placement)
    }

    deinit { channel.setMethodCallHandler(nil) }
}
