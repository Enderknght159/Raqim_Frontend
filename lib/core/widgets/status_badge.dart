import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_contrast.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';

/// Semantic tone of a [StatusBadge].
enum StatusBadgeTone { green, teal, amber, danger, neutral, solid }

/// Flat status pill: tinted squircle fill (identity radius [RaqimRadii.r1] =
/// 16.8) + dark-hue content, no border, no shadow and no alpha. When [tone]
/// is null the tone is derived from [color] (brand/info/reward/danger/neutral).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.iconName,
    this.tone,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final String? iconName;
  final StatusBadgeTone? tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _pair(tone ?? _toneForColor(color));
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(RaqimRadii.r1),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 28),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (iconName != null) ...[
                RaqimIcon(iconName!, size: 13, color: fg),
                const SizedBox(width: 4),
              ] else if (icon != null) ...[
                Icon(icon, size: 13, color: fg),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: RaqimType.styleOf(RaqimType.label, color: fg),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static StatusBadgeTone _toneForColor(Color color) {
    if (color == AppColors.danger || color == AppColors.dangerText) {
      return StatusBadgeTone.danger;
    }
    if (color == AppColors.reward ||
        color == AppColors.amber ||
        color == AppColors.rewardText ||
        color == AppColors.sun) {
      return StatusBadgeTone.amber;
    }
    if (color == AppColors.info ||
        color == AppColors.teal ||
        color == AppColors.infoLight ||
        color == AppColors.tealLight ||
        color == AppColors.cta) {
      return StatusBadgeTone.teal;
    }
    if (color == AppColors.brand ||
        color == AppColors.greenDeep ||
        color == AppColors.greenFab ||
        color == AppColors.brandPressed) {
      return StatusBadgeTone.green;
    }
    return StatusBadgeTone.neutral;
  }

  static (Color bg, Color fg) _pair(StatusBadgeTone tone) {
    switch (tone) {
      case StatusBadgeTone.green:
        return (AppColors.greenTint, AppColors.greenDeep);
      case StatusBadgeTone.teal:
        return (AppColors.tealTint, AppColors.teal);
      case StatusBadgeTone.amber:
        return (AppColors.amberTint, AppColors.rewardText);
      case StatusBadgeTone.danger:
        return (AppColors.dangerTint, AppColors.danger);
      case StatusBadgeTone.neutral:
        return (AppColors.neutralFill, AppColors.textMuted);
      case StatusBadgeTone.solid:
        return (RaqimSurface.greenDeep.fill, RaqimSurface.greenDeep.on);
    }
  }
}
