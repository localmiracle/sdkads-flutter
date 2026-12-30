## 0.2.2

- Link SDK Ads 0.11.1 on Android and iOS. The Dart API is unchanged.
- Show playable ads without rewards through `SdkAds.showInterstitial`. The game and close timer start when the ad appears.
- Fix an Android crash when the app goes into the background while a game video is open.

## 0.2.1

- Update both native SDKs to 0.10.1 to fix MRAID initialization, visibility events and closing interactive ads.
- Support user-initiated playback of packaged video in interactive ads. The Dart API is unchanged.

## 0.2.0

- Link SDK Ads 0.10.0 on Android and iOS.
- Show interactive ads (games) in rewarded placements, with `setInteractiveListener` and `confirmReward`.

## 0.1.0

- Connect a Flutter app to SDK Ads 0.7.0 on Android and iOS.
- Display native banners, interstitials, rewarded ads and app open ads.
- Handle no-fill and network handoff, report network impressions and inspect diagnostics.
- Configure consent, test mode and Firebase ad revenue reporting.
