part of '../sdk_ads.dart';

/// A native 50-point banner. Give it a bounded width.
/// The slot reserves space to avoid moving controls during loading.
/// Use [onNoFill] to remove the slot, or [onNetwork] to show a network banner.
class SdkAdsBanner extends StatelessWidget {
  const SdkAdsBanner({
    super.key,
    required this.placement,
    this.onNoFill,
    this.onNetwork,
  });
  final String placement;
  final VoidCallback? onNoFill;
  final ValueChanged<String>? onNetwork;

  @override
  Widget build(BuildContext context) {
    final id = _required(placement, 'placement');
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: _NativeBanner(
        key: ValueKey(id),
        placement: id,
        onNoFill: onNoFill,
        onNetwork: onNetwork,
      ),
    );
  }
}

class _NativeBanner extends StatefulWidget {
  const _NativeBanner({
    super.key,
    required this.placement,
    this.onNoFill,
    this.onNetwork,
  });
  final String placement;
  final VoidCallback? onNoFill;
  final ValueChanged<String>? onNetwork;

  @override
  State<_NativeBanner> createState() => _NativeBannerState();
}

class _NativeBannerState extends State<_NativeBanner> {
  static const _type = 'online.sdkads/banner';
  MethodChannel? _events;

  Future<void> _created(int id) async {
    if (!mounted) return;
    _events?.setMethodCallHandler(null);
    final channel = MethodChannel('$_type/$id');
    _events = channel;
    channel.setMethodCallHandler((call) async {
      if (!mounted) return;
      if (call.method == 'network' && widget.onNetwork != null) {
        widget.onNetwork!(call.arguments as String? ?? widget.placement);
      } else if (call.method == 'network' || call.method == 'noFill') {
        widget.onNoFill?.call();
      }
    });
    try {
      await channel.invokeMethod<void>('load', widget.placement);
    } on PlatformException {
      if (mounted) widget.onNoFill?.call();
    } on MissingPluginException {
      if (mounted) widget.onNoFill?.call();
    }
  }

  @override
  void dispose() {
    _events?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const SizedBox.shrink();
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidView(
        viewType: _type,
        onPlatformViewCreated: _created,
      ),
      TargetPlatform.iOS => UiKitView(
        viewType: _type,
        onPlatformViewCreated: _created,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}
