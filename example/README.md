# SDK Ads test application

Run the example from the GitHub checkout. It opens without configuration and makes no ad requests until initialized. SDK Ads test mode is fixed on, and Firebase ad revenue reporting is off. No external ad network is bundled.

Create a local `example/sdkads-test.json` with your own **public** settings from Connect. Use separate files for iOS and Android. Omit placement keys to disable individual buttons. Everything provided to Dart as a build setting can be read from the compiled application.

```json
{
  "PUBLISHER_SITE": "https://example.org",
  "CONFIG_ID": "YOUR_PUBLIC_CONFIG_ID",
  "PUBLIC_KEY": "YOUR_PUBLIC_KEY",
  "BUNDLE_ID": "org.example.yourapp",
  "BANNER": "YOUR_BANNER_KEY",
  "INTERSTITIAL": "YOUR_INTERSTITIAL_KEY",
  "REWARDED": "YOUR_REWARDED_KEY",
  "APP_OPEN": "YOUR_APP_OPEN_KEY"
}
```

From the repository root:

```sh
flutter pub get
cd example
flutter pub get
flutter devices
```

On Android, use the same application ID as in your local file. Install on a dedicated test device or emulator.

```sh
ORG_GRADLE_PROJECT_sdkAdsApplicationId=org.example.yourapp flutter run --dart-define-from-file=sdkads-test.json
```

On iOS, set the Runner bundle identifier in Xcode to the registered iOS bundle ID. Select a simulator or configure signing for your own test device.

```sh
flutter run --dart-define-from-file=sdkads-test.json
```

Choose **Initialize**, then **Diagnostics**. Verify that the remote configuration loads. Try each enabled format. The local reward count should increase only on a completed rewarded ad. A network handoff is displayed as a message. The example grants no real rewards.

For a native registration check on a connected device, run `flutter test integration_test/plugin_integration_test.dart`. The check uses a deliberately mismatched bundle ID and makes no live ad request.
