import 'package:flutter/material.dart';

import '../theme/raqim_motion.dart';

/// Entrance pop for small floating tokens — prototype `.fade-pop`:
/// `opacity 0 → 1`, `scale .9 → 1`, `translateY 8 → 0` over
/// [RaqimMotion.fadePop] (450 ms) on [RaqimMotion.spring], after an optional
/// [delay]. Both the delay and the animation are carried by one controller
/// (no timers).
///
/// Replay: give the widget a new `Key` (for example
/// `key: ValueKey('selection-${count}')`) or an explicit [delay]; a key change
/// creates a fresh state and plays the entrance again.
///
/// This is a finite entrance, so [RaqimMotion.reduced] renders [child] at its
/// final frame immediately with no controller or ticker. There is no
/// "aggressive" variant: use [RaqimShake] for errors.
class RaqimFadePop extends StatefulWidget {
  const RaqimFadePop({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = RaqimMotion.fadePop,
    this.alignment = Alignment.center,
    this.fromScale = 0.9,
    this.rise = 8,
  });

  final Widget child;

  /// Extra wait before the pop starts (part of the same controller timeline).
  final Duration delay;

  /// Pop duration; defaults to [RaqimMotion.fadePop] (450 ms).
  final Duration duration;

  /// Scale origin — e.g. `Alignment.bottomRight` for a bubble near the edge.
  final AlignmentGeometry alignment;

  /// Starting scale (prototype `.9`).
  final double fromScale;

  /// Starting vertical offset in logical px (prototype `8px`).
  final double rise;

  @override
  State<RaqimFadePop> createState() => _RaqimFadePopState();
}

class _RaqimFadePopState extends State<RaqimFadePop>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _reduced = false;

  double get _delayFraction {
    final total = widget.delay + widget.duration;
    if (total <= Duration.zero) return 0;
    return widget.delay.inMicroseconds / total.inMicroseconds;
  }

  bool get _instant => _reduced || widget.duration <= Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _halt();
    } else if (!_instant && (_controller == null || wasReduced)) {
      _play();
    }
  }

  @override
  void didUpdateWidget(covariant RaqimFadePop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.delay != widget.delay ||
        oldWidget.duration != widget.duration) {
      if (_instant) {
        _halt();
      } else {
        _play();
      }
    }
  }

  void _play() {
    final total = widget.delay + widget.duration;
    final controller = _controller ??= AnimationController(vsync: this);
    controller.duration = total;
    controller.value = 0;
    controller.forward();
  }

  void _halt() {
    _controller?.stop();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_instant || controller == null) return widget.child;
    final delayFraction = _delayFraction;
    final span = 1 - delayFraction;
    return AnimatedBuilder(
      animation: controller,
      child: widget.child,
      builder: (context, child) {
        final raw = controller.value;
        final local = span <= 0
            ? 1.0
            : ((raw - delayFraction) / span).clamp(0.0, 1.0).toDouble();
        final t = RaqimMotion.spring.transform(local);
        return Opacity(
          opacity: local,
          child: Transform.translate(
            offset: Offset(0, widget.rise * (1 - t)),
            child: Transform.scale(
              scale: widget.fromScale + (1 - widget.fromScale) * t,
              alignment: widget.alignment,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Horizontal error shake — prototype `.shake-x` / `@keyframes shakeX`:
/// `0 → -6 → 5 → -4 → 3 → 0 px` over [RaqimMotion.shake] (420 ms), each 20%
/// segment eased with [Curves.ease].
///
/// Trigger it by changing [trigger] (increment an `int` counter, or pass a new
/// `ValueKey`/value whenever validation fails):
///
/// ```dart
/// RaqimShake(trigger: _errorTick, child: field)
/// ```
///
/// The first build does not shake. Under [RaqimMotion.reduced] the shake is
/// skipped entirely and no controller is created; set [enabled] to false to
/// mute it temporarily (e.g. while the field is already showing an error).
class RaqimShake extends StatefulWidget {
  const RaqimShake({
    super.key,
    required this.child,
    this.trigger,
    this.amplitude = 6,
    this.enabled = true,
  });

  final Widget child;

  /// Any value whose change (by `!=`) triggers one shake. `null` never
  /// triggers; pass an incrementing `int` or a `ValueKey`.
  final Object? trigger;

  /// Peak displacement in logical px (prototype 6 → keyframes -6, 5, -4, 3).
  final double amplitude;

  /// When false, [trigger] changes are ignored.
  final bool enabled;

  @override
  State<RaqimShake> createState() => _RaqimShakeState();
}

class _RaqimShakeState extends State<RaqimShake>
    with SingleTickerProviderStateMixin {
  /// Keyframe offsets for amplitude 6; scaled by `amplitude / 6`.
  static final Animatable<double> _shake = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      _item(0, -6),
      _item(-6, 5),
      _item(5, -4),
      _item(-4, 3),
      _item(3, 0),
    ],
  );

  static TweenSequenceItem<double> _item(double from, double to) {
    return TweenSequenceItem<double>(
      tween: Tween<double>(
        begin: from,
        end: to,
      ).chain(CurveTween(curve: Curves.ease)),
      weight: 20,
    );
  }

  AnimationController? _controller;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = RaqimMotion.reduced(context);
    if (_reduced) {
      _controller?.stop();
      if (_controller != null) _controller!.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant RaqimShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trigger != widget.trigger && widget.enabled) {
      if (_reduced) return;
      final controller = _controller ??= AnimationController(
        vsync: this,
        duration: RaqimMotion.shake,
      );
      controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_reduced || controller == null) return widget.child;
    final scale = widget.amplitude / 6;
    return AnimatedBuilder(
      animation: controller,
      child: widget.child,
      builder: (context, child) => Transform.translate(
        offset: Offset(_shake.transform(controller.value) * scale, 0),
        child: child,
      ),
    );
  }
}
