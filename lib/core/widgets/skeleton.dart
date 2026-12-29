import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';

/// Flat skeleton placeholder (loading): soft base with a gentle opacity pulse
/// between [AppColors.soft] and [AppColors.line2] — no gradient shimmer.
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
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: RaqimMotion.t4,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (RaqimMotion.reduced(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Opacity(
          opacity: 1.0 - 0.45 * t,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: ShapeDecoration(
              color: Color.lerp(AppColors.soft, AppColors.line2, t),
              shape: RaqimRadii.squircle(widget.radius ?? RaqimRadii.r1),
            ),
          ),
        );
      },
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
