import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_type.dart';

/// Rating display (1–3 for memorization) as colored stars.
/// Used in the tasmi' logs (Quran + course detail).
///
/// Haraka `stars`: each filled star pulses to 1.3× in sequence with a 90 ms
/// stagger (360 ms up, 360 ms back). The pulse plays on first build and
/// whenever [rating] changes. Under [RaqimMotion.reduced] the stars render
/// statically with no controller or ticker.
class RatingStars extends StatefulWidget {
  const RatingStars({super.key, required this.rating, this.iconSize = 14});

  final int rating; // 1..3
  final double iconSize;

  /// Peak scale of each star pulse (`كل نجمة تنبض 1.3×`).
  static const double popScale = 1.3;

  /// Delay between consecutive star pulses (`بالتتابع 90ms`).
  static const Duration stagger = Duration(milliseconds: 90);

  /// Time to reach the peak (and to settle back) — `.36s` spring transition.
  static const Duration pop = Duration(milliseconds: 360);

  static Color colorFor(int rating, AppTokens tokens) => switch (rating) {
    1 => tokens.reward,
    2 => tokens.infoLight,
    _ => tokens.brand,
  };

  @override
  State<RatingStars> createState() => _RatingStarsState();
}

class _RatingStarsState extends State<RatingStars>
    with SingleTickerProviderStateMixin {
  /// Up + down for the last star plus the two 90 ms stagger steps.
  static final Duration _total =
      RatingStars.pop * 2 + RatingStars.stagger * 2;

  AnimationController? _controller;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _controller?.stop();
    } else if (_controller == null || wasReduced) {
      _play();
    }
  }

  @override
  void didUpdateWidget(covariant RatingStars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rating == widget.rating) return;
    if (_reduced) return;
    _play();
  }

  void _play() {
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: _total,
    );
    controller.value = 0;
    controller.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final filled = widget.rating.clamp(0, 3);
    final controller = _reduced ? null : _controller;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${widget.rating}',
          style: RaqimType.styleOf(
            RaqimType.label,
            color: RatingStars.colorFor(widget.rating, tokens),
          ),
        ),
        const SizedBox(width: 4),
        for (var i = 0; i < 3; i++)
          _star(i, filled: filled, controller: controller),
      ],
    );
  }

  Widget _star(int i, {required int filled, AnimationController? controller}) {
    final icon = Icon(
      Icons.star_rounded,
      size: widget.iconSize,
      color: i < filled ? AppColors.amber : AppColors.line3,
    );
    if (controller == null || i >= filled) return icon;
    final totalUs = _total.inMicroseconds;
    final delayUs = RatingStars.stagger.inMicroseconds * i;
    final popUs = (RatingStars.pop * 2).inMicroseconds;
    return AnimatedBuilder(
      animation: controller,
      child: icon,
      builder: (context, child) {
        final local = popUs <= 0
            ? 1.0
            : ((controller.value * totalUs - delayUs) / popUs)
                  .clamp(0.0, 1.0)
                  .toDouble();
        final scale =
            1 + (RatingStars.popScale - 1) * math.sin(math.pi * local);
        return Transform.scale(
          key: ValueKey('rating-star-$i'),
          scale: scale,
          child: child,
        );
      },
    );
  }
}
