part of '../sdk_ads.dart';

/// What the player gets for the task in an interactive ad.
@immutable
class SdkAdsReward {
  const SdkAdsReward({
    required this.id,
    required this.type,
    required this.amount,
    this.test = false,
  });

  /// Give the reward once for each id: the same one can arrive again.
  final String id;
  final String type;
  final int amount;

  /// The reward of a test ad.
  final bool test;
}

/// What happens to an interactive ad. Override the methods you need.
/// A rewarded game can grant a reward before [onAdClosed]. Interstitial
/// games report their events without granting a reward.
abstract class SdkAdsInteractiveListener {
  /// The game is loaded and is about to be shown.
  void onAdLoaded(String placement) {}

  /// The game could not be shown; the slot goes to the networks as usual.
  void onAdFailed(String placement, String reason) {}

  void onAdShown(String placement) {}

  /// The first move in the game. It is not a click.
  void onAdInteraction(String placement) {}

  /// The player went to the advertiser's site.
  void onAdClicked(String placement) {}

  /// Give the reward and call [SdkAds.confirmReward] with its id. It can also come
  /// after the ad, even at a later start of the app, until it is confirmed.
  void onUserEarnedReward(String placement, SdkAdsReward reward) {}

  /// [reason]: completed, timeout, user_skip, close_request or error.
  void onAdClosed(String placement, String reason) {}
}
