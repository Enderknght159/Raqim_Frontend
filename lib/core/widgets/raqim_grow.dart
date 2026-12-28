import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/raqim_motion.dart';

/// Bar growth for `[data-grow]` blocks.
///
/// Grows from `scaleX(0)` to `scaleX([value])` over [duration] on
/// [RaqimMotion.soft] after [delay], anchored at the direction's start edge
/// (right in RTL). Under reduced motion, or when [duration] is zero, [value]
/// is shown immediately with no timer or ticker.
class RaqimGrow extends StatefulWidget {
  const RaqimGrow({
    super.key,
    required this.child,
    this.value = 1.0,
    this.delay = const Duration(milliseconds: 100),
    this.duration = const Duration(milliseconds: 780),
  });

  final Widget child;
  final double value;
  final Duration delay;
  final Duration duration;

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
    if (oldWidget.duration == widget.duration) return;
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
    if (widget.delay <= Duration.zero) {
      controller.forward();
      return;
    }
    _timer = Timer(widget.delay, () {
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
