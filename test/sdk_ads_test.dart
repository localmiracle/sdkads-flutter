import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdk_ads/sdk_ads.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('online.sdkads/flutter');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  Object? response;

  setUp(() {
    calls.clear();
    response = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return response;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('passes public settings and test mode', () async {
    await SdkAds.initialize(
      const SdkAdsConfig(
        publisherSite: 'https://example.org',
        configId: 'test',
        publicKey: 'example',
        bundleId: 'org.example.app',
        testMode: true,
      ),
    );
    expect(calls.single.method, 'initialize');
    expect(calls.single.arguments, {
      'publisherSite': 'https://example.org',
      'configId': 'test',
      'publicKey': 'example',
      'bundleId': 'org.example.app',
      'testMode': true,
    });
  });

  test('rejects insecure URLs and empty placements before dispatch', () async {
    expect(
      () => SdkAds.initialize(
        const SdkAdsConfig(
          publisherSite: 'http://example.org',
          configId: 'test',
          publicKey: 'example',
          bundleId: 'org.example.app',
        ),
      ),
      throwsArgumentError,
    );
    await expectLater(SdkAds.showInterstitial(' '), throwsArgumentError);
    expect(calls, isEmpty);
  });

  test('preserves unknown consent and explicit opt-outs', () async {
    await SdkAds.setConsent(gdpr: false, lgpd: true);
    expect(calls.single.arguments, {'gdpr': false, 'ccpa': null, 'lgpd': true});
    await SdkAds.setFirebaseAdRevenue(false);
    await SdkAds.setChildDirected(true);
    await SdkAds.setPremium(true);
    await SdkAds.setUserId('anon');
    expect(calls.map((c) => c.method), [
      'consent',
      'firebaseRevenue',
      'childDirected',
      'premium',
      'userId',
    ]);
    expect(calls[1].arguments['value'], isFalse);
  });

  test('network handoff cannot grant a reward', () async {
    response = {
      'outcome': 'network',
      'placement': 'other',
      'rewarded': true,
      'deliveryId': 'bad',
    };
    final result = await SdkAds.showRewarded('bonus');
    expect(result.outcome, SdkAdsOutcome.network);
    expect(result.placement, 'other');
    expect(result.rewarded, isFalse);
    expect(result.deliveryId, isNull);
  });

  test(
    'no fill and dismiss without completion do not grant a reward',
    () async {
      response = {'outcome': 'noFill', 'rewarded': true};
      final empty = await SdkAds.showRewarded('bonus');
      expect(empty.rewarded, isFalse);
      expect(empty.placement, 'bonus');
      response = {'outcome': 'finished', 'rewarded': false};
      expect((await SdkAds.showRewarded('bonus')).rewarded, isFalse);
    },
  );

  test('confirmed rewards are limited to rewarded requests', () async {
    response = {
      'outcome': 'finished',
      'rewarded': true,
      'deliveryId': 'confirmed',
    };
    expect((await SdkAds.showRewarded('bonus')).rewarded, isTrue);
    expect((await SdkAds.showInterstitial('test')).rewarded, isFalse);
    expect((await SdkAds.showAppOpen('launch')).rewarded, isFalse);
    final reward = await SdkAds.showAfterNetworkNoFill('bonus', rewarded: true);
    expect(reward.rewarded, isTrue);
    expect(reward.deliveryId, 'confirmed');
    expect(calls.last.method, 'rewardedFallback');
    expect(
      (await SdkAds.showAfterNetworkNoFill('test', rewarded: false)).rewarded,
      isFalse,
    );
    expect(calls.last.method, 'interstitialFallback');
  });

  test(
    'blocks simultaneous fullscreen requests and recovers after failure',
    () async {
      final pending = Completer<Object?>();
      response = pending.future;
      final first = SdkAds.showInterstitial('pause');
      await expectLater(SdkAds.showRewarded('bonus'), throwsStateError);
      pending.complete({'outcome': 'unexpected'});
      await expectLater(first, throwsFormatException);
      response = {'outcome': 'noFill'};
      expect(
        (await SdkAds.showInterstitial('pause')).outcome,
        SdkAdsOutcome.noFill,
      );
      expect(calls, hasLength(2));
    },
  );

  test('retains zero revenue, network and source', () async {
    await SdkAds.reportNetworkImpression(
      placement: 'pause',
      revenue: 0,
      currency: 'usd',
      networkName: 'test',
      demandSource: 'source',
    );
    expect(calls.single.arguments, {
      'placement': 'pause',
      'revenue': 0.0,
      'currency': 'USD',
      'networkName': 'test',
      'demandSource': 'source',
    });
  });

  test('rejects invalid impression data', () async {
    for (final value in [-1.0, double.nan, double.infinity]) {
      await expectLater(
        SdkAds.reportNetworkImpression(placement: 'pause', revenue: value),
        throwsArgumentError,
      );
    }
    await expectLater(
      SdkAds.reportNetworkImpression(
        placement: 'pause',
        revenue: 0,
        currency: 'US',
      ),
      throwsArgumentError,
    );
    expect(calls, isEmpty);
  });

  Future<void> event(Map<String, Object?> arguments) =>
      messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('interactive', arguments)),
        (_) {},
      );

  test('a playable interstitial reports events without a reward', () async {
    final listener = _Interactive();
    await SdkAds.setInteractiveListener(listener);
    addTearDown(() => SdkAds.setInteractiveListener(null));
    final pending = Completer<Object?>();
    response = pending.future;
    final show = SdkAds.showInterstitial('break');
    expect(calls.last.method, 'interstitial');
    expect(calls.last.arguments, {'placement': 'break'});
    await event({'event': 'shown', 'placement': 'break'});
    await event({'event': 'interaction', 'placement': 'break'});
    await event({
      'event': 'closed',
      'placement': 'break',
      'reason': 'completed',
    });
    pending.complete({'outcome': 'finished', 'deliveryId': 'game-1'});
    final result = await show;
    expect(result.outcome, SdkAdsOutcome.finished);
    expect(result.rewarded, isFalse);
    expect(result.deliveryId, 'game-1');
    expect(listener.seen, [
      'break shown',
      'break interaction',
      'break completed',
    ]);
    expect(calls.map((call) => call.method), [
      'interactiveListener',
      'interstitial',
    ]);
  });

  test('delivers interactive events and confirms the reward', () async {
    final listener = _Interactive();
    await SdkAds.setInteractiveListener(listener);
    expect(calls.single.arguments, {'value': true});
    await event({
      'event': 'reward',
      'placement': 'bonus',
      'id': 'rw_1',
      'type': 'coins',
      'amount': 50,
      'test': false,
    });
    await event({'event': 'closed', 'placement': 'bonus', 'reason': 'timeout'});
    expect(listener.seen, ['bonus rw_1 coins 50', 'bonus timeout']);
    await SdkAds.confirmReward('rw_1');
    expect(calls.last.method, 'confirmReward');
    await SdkAds.setInteractiveListener(null);
    expect(calls.last.arguments, {'value': false});
  });
}

class _Interactive extends SdkAdsInteractiveListener {
  final seen = <String>[];

  @override
  void onAdShown(String placement) => seen.add('$placement shown');

  @override
  void onAdInteraction(String placement) => seen.add('$placement interaction');

  @override
  void onUserEarnedReward(String placement, SdkAdsReward reward) =>
      seen.add('$placement ${reward.id} ${reward.type} ${reward.amount}');

  @override
  void onAdClosed(String placement, String reason) =>
      seen.add('$placement $reason');
}
