import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sdk_ads/sdk_ads.dart';

void main() => runApp(const Demo());

const config = SdkAdsConfig(
  publisherSite: String.fromEnvironment('PUBLISHER_SITE'),
  configId: String.fromEnvironment('CONFIG_ID'),
  publicKey: String.fromEnvironment('PUBLIC_KEY'),
  bundleId: String.fromEnvironment('BUNDLE_ID'),
  testMode: true,
);
const banner = String.fromEnvironment('BANNER');
const interstitial = String.fromEnvironment('INTERSTITIAL');
const rewarded = String.fromEnvironment('REWARDED');
const appOpen = String.fromEnvironment('APP_OPEN');

class Demo extends StatelessWidget {
  const Demo({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SDK Ads',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xff11694c)),
    home: const TestScreen(),
  );
}

class TestScreen extends StatefulWidget {
  const TestScreen({super.key});
  @override
  State<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<TestScreen> {
  bool ready = false;
  bool busy = false;
  bool showBanner = false;
  int rewards = 0;
  String status = 'Waiting for initialization';
  bool get configured => [
    config.publisherSite,
    config.configId,
    config.publicKey,
    config.bundleId,
  ].every((value) => value.isNotEmpty);

  Future<void> run(Future<String> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    String message;
    try {
      message = await task();
    } on PlatformException catch (e) {
      message = e.message ?? e.code;
    } catch (_) {
      message = 'Check the app settings and native SDK installation.';
    }
    if (mounted) {
      setState(() {
        busy = false;
        status = message;
      });
    }
  }

  Future<String> initialize() async {
    final version = await SdkAds.nativeVersion;
    await SdkAds.setConsent(gdpr: false, ccpa: false, lgpd: false);
    await SdkAds.setFirebaseAdRevenue(false);
    await SdkAds.initialize(config);
    ready = true;
    return 'Native SDK $version accepted the test settings. Check diagnostics for delivery status.';
  }

  Future<String> present(
    Future<SdkAdsResult> Function(String) request,
    String slot,
  ) async {
    final result = await request(slot);
    if (result.rewarded) rewards++;
    return switch (result.outcome) {
      SdkAdsOutcome.noFill => 'No ad available',
      SdkAdsOutcome.network =>
        'Network handoff for ${result.placement}. No third-party SDK in this demo.',
      SdkAdsOutcome.finished =>
        result.rewarded ? 'Test reward confirmed' : 'Ad closed',
    };
  }

  void hideBanner(String message) {
    if (mounted) {
      setState(() {
        showBanner = false;
        status = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = ready && !busy;
    return Scaffold(
      appBar: AppBar(title: const Text('SDK Ads')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Test mode',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            Text(
              configured
                  ? status
                  : 'Add your public app settings with --dart-define-from-file. See example/README.md.',
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: configured && !ready && !busy
                  ? () => run(initialize)
                  : null,
              child: const Text('Initialize'),
            ),
            OutlinedButton(
              onPressed: active
                  ? () => run(() async {
                      await SdkAds.showDebugPanel();
                      return 'Diagnostics opened';
                    })
                  : null,
              child: const Text('Diagnostics'),
            ),
            const Divider(height: 40),
            Text(
              'Test rewards · $rewards',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            for (final action in [
              ('Interstitial', interstitial, SdkAds.showInterstitial),
              ('Rewarded', rewarded, SdkAds.showRewarded),
              ('App open', appOpen, SdkAds.showAppOpen),
            ])
              FilledButton.tonal(
                onPressed: active && action.$2.isNotEmpty
                    ? () => run(() => present(action.$3, action.$2))
                    : null,
                child: Text(action.$1),
              ),
            OutlinedButton(
              onPressed: active && banner.isNotEmpty
                  ? () => setState(() => showBanner = !showBanner)
                  : null,
              child: Text(showBanner ? 'Remove banner' : 'Load banner'),
            ),
            if (showBanner) ...[
              const SizedBox(height: 32),
              SdkAdsBanner(
                placement: banner,
                onNoFill: () => hideBanner('No banner available'),
                onNetwork: (_) =>
                    hideBanner('Banner handed off to the network'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
