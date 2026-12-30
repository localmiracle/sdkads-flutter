# SDK Ads for Flutter

Native banners, interstitials, rewarded ads and app open ads on Android and iOS. Version **0.2.2** links SDK Ads **0.11.1** on both platforms.

[Developer portal](https://sdkads.online/en/developers) · [Example app](https://github.com/localmiracle/sdkads-flutter/tree/main/example) · [Документация на русском](https://sdkads.online/developers)

## Install

Requires Flutter 3.41 or later, Dart 3.11+, Android API 26+ with Java 17, or iOS 15+ with Swift 5.9+. The example uses Flutter 3.44.9.

Install the released package from [pub.dev](https://pub.dev/packages/sdk_ads) in your Flutter project.

```sh
flutter pub add sdk_ads
```

To pin the same release directly from GitHub, use this dependency instead.

```yaml
dependencies:
  sdk_ads:
    git:
      url: https://github.com/localmiracle/sdkads-flutter.git
      ref: 0.2.2
```

**Android** — add this repository to the existing `allprojects.repositories` block in `android/build.gradle.kts`. If you manage repositories in settings, put it in `dependencyResolutionManagement.repositories` there. Set `minSdk = 26` or higher in the app module.

```kotlin
maven("https://sdkads.online/maven") {
    content { includeGroup("online.sdkads") }
}
```

**iOS** — set the Runner deployment target to 15.0 or higher for every configuration. Use Flutter's Swift Package Manager integration. It resolves [SDKAds](https://github.com/localmiracle/sdkads-ios) at 0.11.1. For a CocoaPods-only project, set `platform :ios, '15.0'` and add this line inside the Runner target:

```ruby
pod 'SDKAds', :podspec => 'https://sdkads.online/sdk/ios/0.11.1/SDKAds.podspec'
```

When upgrading a CocoaPods project, update the podspec URL above and run `pod update SDKAds sdk_ads` in the `ios` directory after `flutter pub get`. Earlier plugin versions need their matching podspec for [0.2.1](https://sdkads.online/sdk/ios/0.10.1/SDKAds.podspec) or [0.2.0](https://sdkads.online/sdk/ios/0.10.0/SDKAds.podspec).

Run `flutter pub get` and rebuild the native app. Hot reload alone cannot register the plugin.

## Configure an app

1. Register each platform in the [dashboard](https://sdkads.online/login), verify the publisher site and create placements.
2. Open **Connect** (Подключить). Use the public configuration values for the active platform and its exact application ID. Keep installation tokens, private keys and account credentials out of the app.
3. Before showing ads, resolve privacy choices in the host app. Supply the actual signals for the current user. Set child-directed status where applicable. Initialize once per process. Avoid adding a second native bootstrap configuration to the example.

```dart
import 'package:sdk_ads/sdk_ads.dart';

Future<void> startAds({
  required SdkAdsConfig config,
  required bool childDirected,
  bool? gdpr,
  bool? ccpa,
  bool? lgpd,
}) async {
  await SdkAds.setChildDirected(childDirected);
  await SdkAds.setConsent(gdpr: gdpr, ccpa: ccpa, lgpd: lgpd);
  await SdkAds.setFirebaseAdRevenue(false);
  await SdkAds.initialize(config);
}
```

Example configuration for a development build:

```dart
const config = SdkAdsConfig(
  publisherSite: String.fromEnvironment('PUBLISHER_SITE'),
  configId: String.fromEnvironment('CONFIG_ID'),
  publicKey: String.fromEnvironment('PUBLIC_KEY'),
  bundleId: String.fromEnvironment('BUNDLE_ID'),
  testMode: true,
);
```

Use a verified HTTPS URL for the publisher site. The optional `appodealAppKey` does not install or start Appodeal. Test mode applies to SDK Ads. Configure any other network's test mode separately. Set `testMode: false` only for a production build.

Initialization returns when the native SDK accepts the settings. It loads the signed configuration in the background. Use `await SdkAds.showDebugPanel()` on a visible screen to check delivery. Use `await SdkAds.nativeVersion` for the linked SDK version.

## Display ads

Give the banner a bounded width. It reserves 50 logical pixels. On no fill, the host may remove the widget. On a network handoff, the host may replace it with a network banner.

```dart
SdkAdsBanner(
  placement: bannerKey,
  onNoFill: hideSlot,
  onNetwork: showNetworkBanner,
)
```

Use the technical keys created in the dashboard. Preload before an expected break. Request only one fullscreen ad at a time, and handle platform errors without issuing a reward.

```dart
// This placement only serves non-interactive ads.
await SdkAds.preload(rewardKey);
// Later, after the user requests a reward:
final result = await SdkAds.showRewarded(rewardKey);
if (result.rewarded) {
  grantRewardOnce(result.deliveryId);
}
```

- `SdkAds.showInterstitial(key)` is for natural breaks. Use `SdkAds.showAppOpen(key)` during startup or resumption.
- `SdkAdsOutcome.noFill` means the app can continue without an ad. A closed ad can also have `rewarded == false`.
- `SdkAdsOutcome.network` asks the host app to show the external network for `result.placement`. The plugin does not bundle Appodeal, its adapters or Firebase. Follow the [native setup](https://sdkads.online/android) for your mediation stack.
- If the external network truly has no fill, try `SdkAds.showAfterNetworkNoFill(key, rewarded: true)` for a rewarded slot or `rewarded: false` for an interstitial. Do this at most once.
- For an external impression, call `SdkAds.reportNetworkImpression` once with the actual placement, revenue, currency and available network metadata. Zero is valid. Avoid duplicating native reporting or attributing simulated revenue.
- `setPremium` and `setUserId` expose the corresponding native settings. Only use opaque identifiers suitable for the app's privacy policy.

## Interactive ads

To show a [playable interstitial](https://sdkads.online/en/docs#games), select a game in an interstitial campaign and call `await SdkAds.showInterstitial(key)` as usual. The game and the countdown to the close button start when the ad becomes visible. Completing the game in this format does not earn a reward.

For interactive rewarded ads, grant rewards only in `onUserEarnedReward`. The same game can also close with `result.rewarded == true`. Do not grant a second reward from the close result. Register the listener at every app start.

```dart
class Rewards extends SdkAdsInteractiveListener {
  @override
  void onUserEarnedReward(String placement, SdkAdsReward reward) async {
    // Persist the grant and its unique ID together before confirming it.
    await wallet.addOnce(reward.id, reward.amount);
    await SdkAds.confirmReward(reward.id);
  }
}

await SdkAds.setInteractiveListener(Rewards());
```

Implement `wallet.addOnce` in your app. It should succeed without crediting again if the ID has already been saved. If saving fails, leave the reward unconfirmed so the SDK can deliver it again with the same ID.

## Development

Clone this repository for the full [test application and setup instructions](https://github.com/localmiracle/sdkads-flutter/tree/main/example). Run `flutter analyze` and `flutter test` from the plugin directory. Use [GitHub issues](https://github.com/localmiracle/sdkads-flutter/issues) for minimal reproductions. Remove keys, user identifiers and private URLs from reports.

[SDK Ads terms](https://sdkads.online/terms) · [Privacy](https://sdkads.online/privacy) · [Commercial notice](LICENSE)
