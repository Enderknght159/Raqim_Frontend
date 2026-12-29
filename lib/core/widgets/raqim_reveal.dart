import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/raqim_motion.dart';

/// Staggered scroll-reveal entrance for `[data-reveal]` blocks.
///
/// Mirrors the prototype: from `opacity: 0; translateY(16px); scale(.988)` to
/// `opacity: 1; none`, with opacity fading over [RaqimMotion.revealOpacity]
/// (500 ms) on [RaqimMotion.out] and the transform settling over
/// [RaqimMotion.revealMove] (580 ms) on [RaqimMotion.soft]. The start is
/// delayed by `min(index, 5) * [RaqimMotion.stagger]` (42 ms steps) unless
/// [delay] is given.
///
/// Under reduced motion, or while [play] is false, the child is shown
/// immediately with no timer or ticker.
class RaqimReveal extends StatefulWidget {
  const RaqimReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.delay,
    this.play = true,
  });

  final Widget child;
  final int index;
  final Duration? delay;
  final bool play;

  @override
  State<RaqimReveal> createState() => _RaqimRevealState();
}

class _RaqimRevealState extends State<RaqimReveal>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = RaqimMotion.revealMove;

  /// Opacity finishes at [RaqimMotion.revealOpacity] (500 ms) of the
  /// [RaqimMotion.revealMove] (580 ms) transform timeline.
  static const double _fadeEnd = 500 / 580;
  static const double _rise = 16;
  static const double _fromScale = 0.988;

  AnimationController? _controller;
  CurvedAnimation? _move;
  Animation<double>? _fade;
  Timer? _timer;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _halt();
    } else if (widget.play && (_controller == null || wasReduced)) {
      _begin();
    }
  }

  @override
  void didUpdateWidget(covariant RaqimReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.play == widget.play) return;
    if (!widget.play) {
      _halt();
    } else if (!_reduced) {
      _begin();
    }
  }

  void _begin() {
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: _duration,
    );
    _move ??= CurvedAnimation(parent: controller, curve: RaqimMotion.soft);
    _fade ??= CurveTween(
      curve: const Interval(0, _fadeEnd, curve: RaqimMotion.out),
    ).animate(controller);
    _timer?.cancel();
    _timer = null;
    controller.value = 0;
    final delay =
        widget.delay ?? RaqimMotion.stagger * math.min(widget.index, 5);
    if (delay <= Duration.zero) {
      controller.forward();
      return;
    }
    _timer = Timer(delay, () {
      _timer = null;
      if (mounted && !_reduced && widget.play) controller.forward();
    });
  }

  void _halt() {
    _timer?.cancel();
    _timer = null;
    _controller?.stop();
  }

  @override
  void dispose() {
    _halt();
    _move?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = _fade;
    final move = _move;
    if (_reduced || !widget.play || fade == null || move == null) {
      return widget.child;
    }
    return FadeTransition(
      opacity: fade,
      child: AnimatedBuilder(
        animation: move,
        child: widget.child,
        builder: (context, child) {
          final t = move.value;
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
