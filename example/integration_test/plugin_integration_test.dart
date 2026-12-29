import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sdk_ads/sdk_ads.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('links the real SDK and rejects config for another app', (
    _,
  ) async {
    expect(await SdkAds.nativeVersion, '0.10.0');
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

  testWidgets('a native banner without configuration reports no fill', (
    tester,
  ) async {
    var noFill = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SdkAdsBanner(
            placement: 'unconfigured',
            onNoFill: () => noFill++,
          ),
        ),
      ),
    );
    for (var i = 0; i < 60 && noFill == 0; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(noFill, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
