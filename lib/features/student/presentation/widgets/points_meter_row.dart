import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_type.dart';

/// A label/value row used in the points breakdown sheet (per source).
///
/// Identity «و»: flat row, readable label (`ink2`) and a tabular value in a
/// contrast-safe accent (negative values use `danger`).
class PointsMeterRow extends StatelessWidget {
  const PointsMeterRow({
    super.key,
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final int value;
  final Color? color;

  Color get _accent {
    if (value < 0) return AppColors.danger;
    final c = color;
    if (c == null || c == AppColors.brand) {
      return AppColors.greenDeep;
    }
    if (c == AppColors.tealLight || c == AppColors.infoLight) {
      return AppColors.teal;
    }
    if (c == AppColors.reward || c == AppColors.amber) {
      return AppColors.rewardText;
    }
    return c;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value.toString(),
            textDirection: TextDirection.ltr,
            style: RaqimType.styleOf(
              RaqimType.buttonSm,
              color: _accent,
            ).copyWith(fontFeatures: RaqimType.tabularFigures),
          ),
        ],
      ),
    );
  }
}
