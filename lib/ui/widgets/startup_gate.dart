import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/app_state.dart';
import '../theme.dart';
import 'cardamom_art.dart';

// Start-up splash (Android and web): the bee flies to the cardamom flower over the app, then
// fades away. The app is built underneath from the start, so it is ready when the bee lands;
// if prices are still loading by then, the page shows its skeleton.

class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.child});

  final Widget child;

  /// On in the app and on the web. Widget tests turn it off.
  @visibleForTesting
  static bool enabled = true;

  /// Start the bee anyway if the "first frame on screen" signal hasn't come by then, so the
  /// splash can never stay over the app.
  static const firstFrameWait = Duration(seconds: 2);

  /// Shown at least until the bee has landed…
  static const minShow = Duration(milliseconds: 1800);

  /// …and no longer than this, even if prices haven't arrived (the skeleton takes over).
  static const maxShow = Duration(milliseconds: 2500);

  /// With "reduce motion" on, a brief still image instead.
  static const reducedShow = Duration(milliseconds: 600);

  static const fade = Duration(milliseconds: 350);

  /// Completes when the app's first frame is on screen. Widget tests have no screen, so they
  /// replace it.
  @visibleForTesting
  static Future<void> Function() firstFrameShown = () => WidgetsBinding.instance.waitUntilFirstFrameRasterized;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> with SingleTickerProviderStateMixin {
  late final AnimationController _opacity = AnimationController(vsync: this, duration: StartupGate.fade, value: 1)
    ..addStatusListener((status) {
      if (status == AnimationStatus.dismissed && mounted) setState(() => _visible = false);
    });
  late bool _visible = StartupGate.enabled;
  bool _started = false, _minDone = false, _hiding = false;
  Timer? _min, _max;
  Future<void>? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_visible || _started) return;
    _started = true;
    final reduced = MediaQuery.of(context).disableAnimations;
    // Count from when the first frame is on screen: until then Android's own launch screen
    // covers the app, and on a slow start the bee would land unseen.
    _shown = StartupGate.firstFrameShown().timeout(StartupGate.firstFrameWait, onTimeout: () {})
      ..then((_) {
        if (mounted) _startTimers(reduced);
      });
  }

  void _startTimers(bool reduced) {
    _min = Timer(reduced ? StartupGate.reducedShow : StartupGate.minShow, () {
      _minDone = true;
      if (!mounted) return;
      if (reduced || AppScope.of(context).load != LoadState.loading) _hide();
    });
    _max = Timer(reduced ? StartupGate.reducedShow : StartupGate.maxShow, _hide);
  }

  void _hide() {
    if (_hiding || !mounted) return;
    _min?.cancel();
    _max?.cancel();
    setState(() => _hiding = true);
    _opacity.reverse();
  }

  @override
  void dispose() {
    _min?.cancel();
    _max?.cancel();
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilt when the app state changes: leave as soon as prices are in and the bee has landed.
    if (_visible && _minDone && !_hiding && AppScope.of(context).load != LoadState.loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _hide());
    }
    // The app stays first in the stack, so removing the splash never rebuilds it.
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_visible)
          IgnorePointer(
            ignoring: _hiding,
            child: FadeTransition(opacity: _opacity, child: _Splash(startAfter: _shown)),
          ),
      ],
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash({this.startAfter});

  final Future<void>? startAfter;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBarsFor(Theme.of(context).brightness),
      child: Material(
        color: context.c.page,
        child: Center(child: BeeSplash(once: true, startAfter: startAfter)),
      ),
    );
  }
}
