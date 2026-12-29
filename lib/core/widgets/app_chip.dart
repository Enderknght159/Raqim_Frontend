import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_contrast.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';

/// Tone of an [AppChip]. `solid` is the deep-green fill with white content.
enum ChipTone { neutral, green, teal, amber, danger, solid }

/// A small rounded chip with optional icon and tone: identity squircle
/// radius [RaqimRadii.r1] (16.8), min-height 36, single-line label, flat
/// (no shadow). Tints carry dark-hue content; no alpha.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.icon,
    this.iconName,
    this.color,
    this.onTap,
    this.selected = false,
    this.tone,
  });

  final String label;
  final IconData? icon;
  final String? iconName;
  final Color? color;
  final VoidCallback? onTap;
  final bool selected;
  final ChipTone? tone;

  @override
  Widget build(BuildContext context) {
    final resolved = _resolveTone();
    final (bg, fg) = _pair(resolved);
    final highlighted = selected && resolved == ChipTone.green;
    final shape = RaqimRadii.squircle(
      RaqimRadii.r1,
      side: highlighted
          ? const BorderSide(color: AppColors.brandBorder, width: 1.2)
          : BorderSide.none,
    );

    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (iconName != null) ...[
              RaqimIcon(iconName!, size: 15, color: fg),
              const SizedBox(width: 5),
            ] else if (icon != null) ...[
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Material(
      color: bg,
      shape: shape,
      child: onTap == null
          ? body
          : InkWell(onTap: onTap, customBorder: shape, child: body),
    );
  }

  ChipTone _resolveTone() {
    if (tone != null) {
      return selected && tone == ChipTone.neutral ? ChipTone.green : tone!;
    }
    if (selected) return ChipTone.green;
    if (color == null) return ChipTone.neutral;
    return _toneForColor(color!);
  }

  static ChipTone _toneForColor(Color color) {
    if (color == AppColors.danger || color == AppColors.dangerText) {
      return ChipTone.danger;
    }
    if (color == AppColors.reward ||
        color == AppColors.amber ||
        color == AppColors.rewardText ||
        color == AppColors.sun) {
      return ChipTone.amber;
    }
    if (color == AppColors.info ||
        color == AppColors.teal ||
        color == AppColors.infoLight ||
        color == AppColors.tealLight ||
        color == AppColors.cta) {
      return ChipTone.teal;
    }
    if (color == AppColors.brand ||
        color == AppColors.greenDeep ||
        color == AppColors.greenFab ||
        color == AppColors.brandPressed) {
      return ChipTone.green;
    }
    return ChipTone.neutral;
  }

  static (Color bg, Color fg) _pair(ChipTone tone) {
    switch (tone) {
      case ChipTone.neutral:
        return (AppColors.soft, AppColors.textSecondary);
      case ChipTone.green:
        return (AppColors.greenTint, AppColors.greenDeep);
      case ChipTone.teal:
        return (AppColors.tealTint, AppColors.teal);
      case ChipTone.amber:
        return (AppColors.amberTint, AppColors.rewardText);
      case ChipTone.danger:
        return (AppColors.dangerTint, AppColors.danger);
      case ChipTone.solid:
        return (RaqimSurface.greenDeep.fill, RaqimSurface.greenDeep.on);
    }
  }
}
