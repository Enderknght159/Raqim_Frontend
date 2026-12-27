import 'package:flutter/material.dart';

import '../theme/raqim_motion.dart';

/// Subtle one-shot entrance animation (fade + small rise).
///
/// Follows identity «و»: entries use [RaqimMotion.out] and short durations.
/// When reduced motion is requested, the child is returned directly and no
/// controller or ticker is created.
class AnimatedEntrance extends StatefulWidget {
  const AnimatedEntrance({
    super.key,
    required this.child,
    this.duration = RaqimMotion.t4,
    this.delay = Duration.zero,
    this.fromScale = 0.94,
  });

  final Widget child;
  final Duration duration;
  final Duration delay;
  final double fromScale;

  @override
  State<AnimatedEntrance> createState() => _AnimatedEntranceState();
}

class _AnimatedEntranceState extends State<AnimatedEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _progress;
  bool _reduced = false;
  bool _started = false;

  /// Rise distance in logical pixels (identity «و» allows 8–16px).
  static const double _rise = 12;

  void _ensureController() {
    if (_controller != null) return;
    final controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _progress = CurvedAnimation(parent: controller, curve: RaqimMotion.out);
    _controller = controller;
  }

  void _disposeController() {
    _progress = null;
    _controller?.dispose();
    _controller = null;
    _started = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (RaqimMotion.reduced(context)) {
      _reduced = true;
      _disposeController();
      return;
    }
    _reduced = false;
    _ensureController();
    if (!_started) _play();
  }

  @override
  void didUpdateWidget(covariant AnimatedEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration == widget.duration &&
        oldWidget.delay == widget.delay) {
      return;
    }
    final controller = _controller;
    if (controller == null) return;
    controller.duration = widget.duration;
    _started = false;
    _play();
  }

  void _play() {
    final controller = _controller;
    if (controller == null || _started) return;
    _started = true;
    controller.duration = RaqimMotion.duration(context, widget.duration);
    controller.value = 0;
    final delay = RaqimMotion.duration(context, widget.delay);
    if (delay == Duration.zero) {
      controller.forward();
      return;
    }
    Future<void>.delayed(delay, () {
      if (mounted && _controller == controller) controller.forward();
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final progress = _progress;
    if (_reduced || controller == null || progress == null) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: progress,
      child: widget.child,
      builder: (context, child) {
        final t = progress.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * _rise),
            child: child,
          ),
        );
      },
    );
  }
}
