/// SDK Ads for Android and iOS.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'src/banner.dart';
part 'src/interactive.dart';

/// Public bootstrap parameters from the SDK Ads dashboard for **one** app.
/// Do not pass an installation token or private signing key.
@immutable
class SdkAdsConfig {
  const SdkAdsConfig({
    required this.publisherSite,
    required this.configId,
    required this.publicKey,
    required this.bundleId,
    this.testMode = false,
    this.appodealAppKey,
  });

  final String publisherSite;
  final String configId;
  final String publicKey;
  final String bundleId;
  final bool testMode;
  final String? appodealAppKey;

  Map<String, Object> _arguments() {
    final site = Uri.tryParse(publisherSite.trim());
    if (site == null ||
        site.scheme != 'https' ||
        site.host.isEmpty ||
        site.userInfo.isNotEmpty ||
        site.hasQuery ||
        site.hasFragment) {
      throw ArgumentError(
        'publisherSite must be an HTTPS URL without credentials, query or fragment.',
      );
    }
    return {
      'publisherSite': site.toString(),
      'configId': _required(configId, 'configId'),
      'publicKey': _required(publicKey, 'publicKey'),
      'bundleId': _required(bundleId, 'bundleId'),
      'testMode': testMode,
      if (appodealAppKey != null)
        'appodealAppKey': _required(appodealAppKey!, 'appodealAppKey'),
    };
  }
}

String _required(String value, String name) {
  if (value.trim().isEmpty) throw ArgumentError('$name is required.');
  return value.trim();
}

/// A handoff asks your application to try its own network implementation.
enum SdkAdsOutcome { finished, noFill, network }

/// Result of an interstitial, rewarded or app open request.
@immutable
class SdkAdsResult {
  const SdkAdsResult._(
    this.outcome,
    this.placement,
    this.rewarded,
    this.deliveryId,
  );
  final SdkAdsOutcome outcome;
  final String placement;

  /// True only after a confirmed rewarded completion, never on a handoff.
  final bool rewarded;
  final String? deliveryId;
}

/// The native SDK keeps one configuration per app process.
abstract final class SdkAds {
  static const _channel = MethodChannel('online.sdkads/flutter');
  static bool _showing = false;
  static SdkAdsInteractiveListener? _interactive;

  /// Version of the linked native library.
  static Future<String> get nativeVersion async =>
      (await _channel.invokeMethod<String>('version'))!;

  /// Call once after resolving consent, before mounting banners.
  /// Completion means that the native SDK accepted the configuration.
  /// Loading the remote signed file continues in the background.
  static Future<void> initialize(SdkAdsConfig config) =>
      _channel.invokeMethod<void>('initialize', config._arguments());

  /// Pass the actual privacy choices. Unspecified signals are sent as unknown.
  static Future<void> setConsent({bool? gdpr, bool? ccpa, bool? lgpd}) =>
      _channel.invokeMethod<void>('consent', {
        'gdpr': gdpr,
        'ccpa': ccpa,
        'lgpd': lgpd,
      });

  static Future<void> setChildDirected(bool value) =>
      _channel.invokeMethod<void>('childDirected', {'value': value});

  static Future<void> setFirebaseAdRevenue(bool enabled) =>
      _channel.invokeMethod<void>('firebaseRevenue', {'value': enabled});

  /// Use an opaque application ID, never a phone number or email.
  static Future<void> setUserId(String id) =>
      _channel.invokeMethod<void>('userId', {'value': _required(id, 'userId')});

  static Future<void> setPremium(bool value) =>
      _channel.invokeMethod<void>('premium', {'value': value});

  /// Receives the events and rewards of interactive ads. Call it at every start of
  /// the app: a reward that was not confirmed arrives again. Pass null to stop.
  static Future<void> setInteractiveListener(
    SdkAdsInteractiveListener? listener,
  ) {
    _interactive = listener;
    _channel.setMethodCallHandler(listener == null ? null : _onInteractive);
    return _channel.invokeMethod<void>('interactiveListener', {
      'value': listener != null,
    });
  }

  /// Call it after the player has received the reward with this [SdkAdsReward.id].
  static Future<void> confirmReward(String id) => _channel.invokeMethod<void>(
    'confirmReward',
    {'value': _required(id, 'id')},
  );

  static Future<void> _onInteractive(MethodCall call) async {
    final listener = _interactive;
    if (call.method != 'interactive' || listener == null) return;
    final event = (call.arguments as Map).cast<String, Object?>();
    final placement = event['placement']! as String;
    final reason = event['reason'] as String? ?? '';
    switch (event['event']) {
      case 'loaded':
        listener.onAdLoaded(placement);
      case 'failed':
        listener.onAdFailed(placement, reason);
      case 'shown':
        listener.onAdShown(placement);
      case 'interaction':
        listener.onAdInteraction(placement);
      case 'clicked':
        listener.onAdClicked(placement);
      case 'reward':
        listener.onUserEarnedReward(
          placement,
          SdkAdsReward(
            id: event['id']! as String,
            type: event['type']! as String,
            amount: event['amount']! as int,
            test: event['test'] == true,
          ),
        );
      case 'closed':
        listener.onAdClosed(placement, reason);
    }
  }

  static Future<void> preload(String placement) => _channel.invokeMethod<void>(
    'preload',
    {'placement': _required(placement, 'placement')},
  );

  static Future<void> showDebugPanel() =>
      _channel.invokeMethod<void>('diagnostics');

  /// Shows an interstitial, including playable games. This placement never
  /// grants a reward, even when the player completes a game.
  static Future<SdkAdsResult> showInterstitial(String placement) =>
      _show('interstitial', placement);

  static Future<SdkAdsResult> showRewarded(String placement) =>
      _show('rewarded', placement);

  /// Use only at an expected break during startup or resumption.
  static Future<SdkAdsResult> showAppOpen(String placement) =>
      _show('appOpen', placement);

  /// After an actual no-fill from the external network, try SDK Ads once.
  static Future<SdkAdsResult> showAfterNetworkNoFill(
    String placement, {
    required bool rewarded,
  }) =>
      _show(rewarded ? 'rewardedFallback' : 'interstitialFallback', placement);

  static Future<SdkAdsResult> _show(String method, String placement) async {
    final key = _required(placement, 'placement');
    if (_showing) throw StateError('Another fullscreen request is active.');
    _showing = true;
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(method, {
        'placement': key,
      });
      final outcome = switch (result?['outcome']) {
        'finished' => SdkAdsOutcome.finished,
        'network' => SdkAdsOutcome.network,
        'noFill' => SdkAdsOutcome.noFill,
        _ => throw const FormatException('Unknown SDK Ads response.'),
      };
      final completed = outcome == SdkAdsOutcome.finished;
      final rewardRequest =
          method == 'rewarded' || method == 'rewardedFallback';
      return SdkAdsResult._(
        outcome,
        result?['placement'] as String? ?? key,
        completed && rewardRequest && result?['rewarded'] == true,
        completed ? (result?['deliveryId'] as String?) : null,
      );
    } finally {
      _showing = false;
    }
  }

  /// Report only an actual external impression, once. Zero revenue is valid.
  static Future<void> reportNetworkImpression({
    required String placement,
    required double revenue,
    String currency = 'USD',
    String? precision,
    String? networkName,
    String? demandSource,
  }) async {
    if (!revenue.isFinite || revenue < 0) {
      throw ArgumentError('Invalid revenue.');
    }
    final code = currency.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
      throw ArgumentError('Invalid currency.');
    }
    await _channel.invokeMethod<void>('report', {
      'placement': _required(placement, 'placement'),
      'revenue': revenue,
      'currency': code,
      'precision': ?precision,
      'networkName': ?networkName,
      'demandSource': ?demandSource,
    });
  }
}
