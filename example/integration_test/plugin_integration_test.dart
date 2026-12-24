import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sdk_ads/sdk_ads.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('links the real SDK and rejects config for another app', (
    _,
  ) async {
    expect(await SdkAds.nativeVersion, '0.7.0');
    await expectLater(
      SdkAds.initialize(
        const SdkAdsConfig(
          publisherSite: 'https://example.org',
          configId: 'example',
          publicKey: 'example',
          bundleId: 'invalid.example.mismatch',
          testMode: true,
        ),
      ),
      throwsA(
        isA<PlatformException>().having(
          (e) => e.code,
          'code',
          'bundle_mismatch',
        ),
      ),
    );
  });
}
