import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_shadows.dart';
import '../theme/raqim_type.dart';
import '../utils/numeral_utils.dart';
import 'app_card.dart';
import 'icon_tile.dart';

/// A compact dashboard stat card: the icon and its label share the top row,
/// and the numeric value sits large and centred underneath.
///
/// Uses the floating stat identity: squircle radius [RaqimRadii.r4] (28) and
/// the lighter [RaqimShadows.stat] shadow (not the card shadow).
///
/// The value is wrapped in a [FittedBox] so a long number can never collide
/// with (or push out) the header row.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.iconName,
    this.color,
    this.onTap,
  });

  final String label;
  final int value;
  final IconData? icon;
  final String? iconName;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      onTap: onTap,
      radius: RaqimRadii.r4,
      shadow: RaqimShadows.stat,
      padding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icon != null || iconName != null) ...[
                  IconTile(
                    icon: icon,
                    iconName: iconName,
                    color: color ?? AppColors.greenDeep,
                    size: 30,
                    iconSize: 16,
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Tooltip(
                    message: label,
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: tokens.textSecondary,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatNumber(value),
                  style: RaqimType.styleOf(
                    RaqimType.stat,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
