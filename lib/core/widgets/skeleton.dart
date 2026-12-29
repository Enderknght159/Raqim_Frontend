import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';

/// Flat skeleton placeholder (loading): a single base tint
/// ([AppColors.line2]) with a gentle opacity pulse 1 ↔ 0.45 — no gradient
/// shimmer, no colour morph.
///
/// Motion (`ui-lab/haraka.js` «الهياكل العظمية»): `opacity 1 ↔ 0.45` over
/// 1.4 s `ease-in-out`. The loop is decorative/ambient, so it runs only when
/// [RaqimMotion.ambient] is true (off under reduced motion and off in widget
/// tests unless `RaqimMotion.debugAmbientInTests = true`); otherwise the
/// skeleton is shown still at its rest state (opacity 1) with no ticker.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 16, this.width, this.radius});

  final double height;
  final double? width;
  final double? radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  /// Literal prototype pulse period (`skPulse 1.4s ease-in-out infinite`).
  static const Duration _pulseDuration = Duration(milliseconds: 1400);
  static const double _restOpacity = 1;
  static const double _lowOpacity = 0.45;

  AnimationController? _controller;
  Animation<double>? _opacity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    if (!RaqimMotion.ambient(context)) {
      _controller?.dispose();
      _controller = null;
      _opacity = null;
      return;
    }
    if (_controller != null) return;
    final controller = _controller = AnimationController(
      vsync: this,
      duration: _pulseDuration,
    );
    _opacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: _restOpacity,
          end: _lowOpacity,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: _lowOpacity,
          end: _restOpacity,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(controller);
    controller.repeat();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: widget.width,
      height: widget.height,
      decoration: ShapeDecoration(
        color: AppColors.line2,
        shape: RaqimRadii.squircle(widget.radius ?? RaqimRadii.r1),
      ),
    );
    final controller = _controller;
    final opacity = _opacity;
    if (controller == null || opacity == null) {
      // Static rest state: full opacity, no ticker.
      return Opacity(opacity: _restOpacity, child: box);
    }
    return AnimatedBuilder(
      animation: opacity,
      child: box,
      builder: (context, child) =>
          Opacity(opacity: opacity.value, child: child),
    );
  }
}

/// Column of skeleton rows, e.g. `[SkeletonBlock(rows: 4)]` for card lists.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, this.rows = 4, this.height = 16});

  final int rows;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Skeleton(height: height),
          ),
      ],
    );
  }
}
