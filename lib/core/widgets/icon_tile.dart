import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_radii.dart';
import 'raqim_icon.dart';

/// Rounded squircle icon container with a tinted fill and dark-hue glyph
/// (no border, no alpha, no shadow). Defaults to the identity inner-icon
/// radius [RaqimRadii.r1] (16.8); callers may pass a smaller override.
/// Uses a Raqim identity glyph when [iconName] is given, otherwise the
/// Material [icon].
class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    this.icon,
    this.iconName,
    this.color,
    this.size = 40,
    this.iconSize = 20,
    this.borderRadius = RaqimRadii.r1,
  });

  final IconData? icon;
  final String? iconName;
  final Color? color;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _pair(color);
    final Widget? glyph = iconName != null
        ? RaqimIcon(iconName!, size: iconSize, color: fg)
        : icon != null
        ? Icon(icon, size: iconSize, color: fg)
        : null;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(borderRadius),
      ),
      child: glyph,
    );
  }

  static (Color bg, Color fg) _pair(Color? color) {
    if (color == null) return (AppColors.tealTint, AppColors.tealLight);
    if (color == AppColors.danger || color == AppColors.dangerText) {
      return (AppColors.dangerTint, AppColors.danger);
    }
    if (color == AppColors.reward ||
        color == AppColors.amber ||
        color == AppColors.rewardText ||
        color == AppColors.sun) {
      return (AppColors.amberTint, AppColors.rewardText);
    }
    if (color == AppColors.info ||
        color == AppColors.teal ||
        color == AppColors.infoLight ||
        color == AppColors.tealLight ||
        color == AppColors.cta ||
        color == AppColors.accentMatn ||
        color == AppColors.accentMatnText) {
      return (AppColors.tealTint, AppColors.teal);
    }
    if (color == AppColors.brand ||
        color == AppColors.greenDeep ||
        color == AppColors.greenFab ||
        color == AppColors.brandPressed) {
      return (AppColors.greenTint, AppColors.greenDeep);
    }
    return (AppColors.tealTint, AppColors.tealLight);
  }
}
