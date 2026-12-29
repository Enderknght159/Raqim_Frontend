import 'package:flutter/material.dart';

import '../theme/raqim_motion.dart';

/// Prototype page-entry motion family (`.pa-page.is-entering`, `opts.mode` in
/// `tajriba.js`).
///
/// * [push] — detail pages pushed on top of a root: from `translateX(-26px)
///   scale(.984)` + opacity 0 to identity, 500 ms ([RaqimMotion.page])
///   [RaqimMotion.soft] on opacity and transform alike. Pop reverses with
///   [RaqimMotion.inCurve].
/// * [tab] — dock-root tab switches (`opts.mode === 'tab'`): from
///   `translateY(14px) scale(.988)` + opacity 0 to identity, 380 ms
///   ([RaqimMotion.tab]) [RaqimMotion.soft].
///
/// A [PageTransitionsBuilder] cannot lengthen the route's own duration, so the
/// curve runs on the route's `animation` (`MaterialPageRoute` is 300 ms;
/// `CustomTransitionPage` uses [duration]).
enum RaqimPageTransitionMode {
  /// Detail-page push (default): slide from the inline side + scale + fade.
  push(RaqimMotion.page),

  /// Dock-root tab switch: rise 14 px + scale .988 + fade.
  tab(RaqimMotion.tab);

  const RaqimPageTransitionMode(this.duration);

  /// Forward and reverse route duration for this mode.
  final Duration duration;
}

/// The [PageTransitionsBuilder] that renders [mode].
///
/// [RaqimPageTransitionMode.push] → [RaqimPageTransitionsBuilder],
/// [RaqimPageTransitionMode.tab] → [RaqimTabTransitionsBuilder].
RaqimPageTransitionsBuilder raqimPageTransitionsBuilderFor(
  RaqimPageTransitionMode mode,
) {
  return switch (mode) {
    RaqimPageTransitionMode.push => const RaqimPageTransitionsBuilder(),
    RaqimPageTransitionMode.tab => const RaqimTabTransitionsBuilder(),
  };
}

/// Prototype page-entry motion (`.pa-page.is-entering`, push mode).
///
/// Push: from `translateX(-26px) scale(.984)` + opacity 0 to identity, 500 ms
/// [RaqimMotion.soft] on opacity and transform alike (`page.animate` in
/// `tajriba.js`); pop reverses with [RaqimMotion.inCurve].
///
/// Registered for every platform in `AppTheme` (`pageTransitionsTheme`).
class RaqimPageTransitionsBuilder extends PageTransitionsBuilder {
  const RaqimPageTransitionsBuilder({
    this.mode = RaqimPageTransitionMode.push,
  });

  /// Which prototype page-entry motion this builder renders.
  final RaqimPageTransitionMode mode;

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _RaqimRouteEntry(animation: animation, mode: mode, child: child);
  }
}

/// Dock-root tab-switch page transition (`opts.mode === 'tab'`).
///
/// Rises from `translateY(14px) scale(.988)` + opacity 0 over 380 ms
/// [RaqimMotion.soft]; pair with
/// `transitionDuration: RaqimPageTransitionMode.tab.duration` (380 ms) on the
/// route. Under [RaqimMotion.reduced] the child renders immediately.
class RaqimTabTransitionsBuilder extends RaqimPageTransitionsBuilder {
  const RaqimTabTransitionsBuilder()
    : super(mode: RaqimPageTransitionMode.tab);
}

class _RaqimRouteEntry extends StatefulWidget {
  const _RaqimRouteEntry({
    required this.animation,
    required this.mode,
    required this.child,
  });

  final Animation<double> animation;
  final RaqimPageTransitionMode mode;
  final Widget child;

  @override
  State<_RaqimRouteEntry> createState() => _RaqimRouteEntryState();
}

class _RaqimRouteEntryState extends State<_RaqimRouteEntry> {
  static const double _pushSlide = 26;
  static const double _pushFromScale = 0.984;
  static const double _tabRise = 14;
  static const double _tabFromScale = 0.988;

  late CurvedAnimation _progress;

  CurvedAnimation _curveFor(Animation<double> parent) => CurvedAnimation(
    parent: parent,
    curve: RaqimMotion.soft,
    reverseCurve: RaqimMotion.inCurve,
  );

  @override
  void initState() {
    super.initState();
    _progress = _curveFor(widget.animation);
  }

  @override
  void didUpdateWidget(covariant _RaqimRouteEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _progress.dispose();
      _progress = _curveFor(widget.animation);
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (RaqimMotion.reduced(context)) return widget.child;
    return AnimatedBuilder(
      animation: _progress,
      child: widget.child,
      builder: (context, child) {
        if (widget.animation.status == AnimationStatus.completed) {
          return child!;
        }
        final t = _progress.value;
        final (dx, dy, fromScale) = switch (widget.mode) {
          RaqimPageTransitionMode.push => (
            -_pushSlide * (1 - t),
            0.0,
            _pushFromScale,
          ),
          RaqimPageTransitionMode.tab => (
            0.0,
            _tabRise * (1 - t),
            _tabFromScale,
          ),
        };
        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.scale(
            scale: fromScale + (1 - fromScale) * t,
            child: Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Prototype tab entrance (`opts.mode === 'tab'`): from `translateY(14px)
/// scale(.988)` + opacity 0 to identity over 380ms with [RaqimMotion.soft]
/// on opacity and transform alike.
///
/// Plays once on first mount; give it a new key to replay. Under
/// [RaqimMotion.reduced] the child is rendered immediately with no controller
/// or ticker.
class RaqimTabEntrance extends StatefulWidget {
  const RaqimTabEntrance({super.key, required this.child});

  final Widget child;

  @override
  State<RaqimTabEntrance> createState() => _RaqimTabEntranceState();
}

class _RaqimTabEntranceState extends State<RaqimTabEntrance>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = RaqimMotion.tab;
  static const double _rise = 14;
  static const double _fromScale = 0.988;

  AnimationController? _controller;
  CurvedAnimation? _curve;
  Animation<double>? _fade;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (RaqimMotion.reduced(context)) {
      _disposeController();
      return;
    }
    if (_controller != null) return;
    final controller = AnimationController(vsync: this, duration: _duration);
    final curve = CurvedAnimation(parent: controller, curve: RaqimMotion.soft);
    _controller = controller;
    _curve = curve;
    // Opacity runs on the same overshooting soft curve; the browser clamps
    // opacity at 1, so keep it inside 0..1 for [FadeTransition].
    _fade = AnimationMin<double>(curve, kAlwaysCompleteAnimation);
    controller.forward();
  }

  void _disposeController() {
    _curve?.dispose();
    _curve = null;
    _fade = null;
    _controller?.dispose();
    _controller = null;
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = _curve;
    final fade = _fade;
    if (curve == null || fade == null) return widget.child;
    return FadeTransition(
      opacity: fade,
      child: AnimatedBuilder(
        animation: curve,
        child: widget.child,
        builder: (context, child) {
          final t = curve.value;
          return Transform.translate(
            offset: Offset(0, _rise * (1 - t)),
            child: Transform.scale(
              scale: _fromScale + (1 - _fromScale) * t,
              child: child,
            ),
          );
        },
      ),
    );
  }
}
