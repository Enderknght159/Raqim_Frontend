import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/raqim_motion.dart';

/// Per-item stagger step used by [RaqimGrow.index] (growDelay + index * 30 ms).
const Duration kRaqimGrowStaggerStep = Duration(milliseconds: 30);

/// Bar growth for `[data-grow]` blocks.
///
/// Grows from `scaleX(0)` to `scaleX([value])` over [duration]
/// ([RaqimMotion.grow], 780 ms) on [RaqimMotion.soft] after [delay], anchored
/// at the direction's start edge (right in RTL). Under reduced motion, or when
/// [duration] is zero, [value] is shown immediately with no timer or ticker.
///
/// Stagger lists of bars without hand-computing delays: leave [delay] null and
/// pass [index] (0, 1, 2 …) to start each bar at
/// `RaqimMotion.growDelay + index * 30 ms` (capped at index 8).
class RaqimGrow extends StatefulWidget {
  const RaqimGrow({
    super.key,
    required this.child,
    this.value = 1.0,
    this.delay,
    this.index = 0,
    this.duration = RaqimMotion.grow,
  });

  final Widget child;
  final double value;

  /// Explicit start delay. When null the delay is derived from [index]:
  /// `RaqimMotion.growDelay + index * 30 ms`.
  final Duration? delay;

  /// Stagger position when [delay] is null (clamped to 0..8).
  final int index;
  final Duration duration;

  /// Delay actually used before the grow starts.
  Duration get effectiveDelay =>
      delay ??
      RaqimMotion.growDelay + kRaqimGrowStaggerStep * index.clamp(0, 8);

  @override
  State<RaqimGrow> createState() => _RaqimGrowState();
}

class _RaqimGrowState extends State<RaqimGrow>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  CurvedAnimation? _grow;
  Timer? _timer;
  bool _reduced = false;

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
      _begin();
    }
  }

  @override
  void didUpdateWidget(covariant RaqimGrow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final timingChanged =
        oldWidget.duration != widget.duration ||
        oldWidget.effectiveDelay != widget.effectiveDelay;
    if (!timingChanged) return;
    if (_instant) {
      _halt();
    } else if (_controller == null) {
      _begin();
    } else {
      _controller!.duration = widget.duration;
    }
  }

  void _begin() {
    _timer?.cancel();
    _timer = null;
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _grow ??= CurvedAnimation(parent: controller, curve: RaqimMotion.soft);
    controller.duration = widget.duration;
    controller.value = 0;
    final delay = widget.effectiveDelay;
    if (delay <= Duration.zero) {
      controller.forward();
      return;
    }
    _timer = Timer(delay, () {
      _timer = null;
      if (mounted && !_reduced) controller.forward();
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
    _grow?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grow = _grow;
    final controller = _controller;
    if (_instant || grow == null || controller == null) {
      return Transform.scale(
        alignment: AlignmentDirectional.centerStart,
        scaleX: widget.value,
        child: widget.child,
      );
    }
    return AnimatedBuilder(
      animation: grow,
      child: widget.child,
      builder: (context, child) => Transform.scale(
        alignment: AlignmentDirectional.centerStart,
        scaleX: grow.value * widget.value,
        child: child,
      ),
    );
  }
}
