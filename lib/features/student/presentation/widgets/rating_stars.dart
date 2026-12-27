import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_type.dart';

/// Rating display (1–3 for memorization) as colored stars.
/// Used in the tasmi' logs (Quran + course detail).
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.iconSize = 14});

  final int rating; // 1..3
  final double iconSize;

  static Color colorFor(int rating, AppTokens tokens) => switch (rating) {
    1 => tokens.reward,
    2 => tokens.infoLight,
    _ => tokens.brand,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final filled = rating.clamp(0, 3);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$rating',
          style: RaqimType.styleOf(
            RaqimType.label,
            color: colorFor(rating, tokens),
          ),
        ),
        const SizedBox(width: 4),
        for (var i = 0; i < 3; i++)
          Icon(
            Icons.star_rounded,
            size: iconSize,
            color: i < filled ? AppColors.amber : AppColors.line3,
          ),
      ],
    );
  }
}
