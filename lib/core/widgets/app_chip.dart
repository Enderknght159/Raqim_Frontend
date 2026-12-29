import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_contrast.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';

/// Tone of an [AppChip]. `solid` is the deep-green fill with white content.
enum ChipTone { neutral, green, teal, amber, danger, solid }

/// A small rounded chip with optional icon and tone: identity squircle
/// radius [RaqimRadii.r1] (16.8), min-height 36, single-line label, flat
/// (no shadow). Tints carry dark-hue content; no alpha.
///
/// Motion («حركة ز» — `ui-lab/haraka.html` chips):
/// - press: scale .93 with a 340ms [RaqimMotion.spring] bounce on release;
/// - enter: scale .82→1 over 300ms [RaqimMotion.spring];
/// - reduced motion: no transform and no animation (immediate state).
class AppChip extends StatefulWidget {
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
  State<AppChip> createState() => _AppChipState();
}

class _AppChipState extends State<AppChip> with SingleTickerProviderStateMixin {
  /// Haraka chip bounce: 340ms spring.
  static const Duration bounceDuration = Duration(milliseconds: 340);

  /// Haraka chip enter: scale(.82)→1 over 300ms spring.
  static const Duration enterDuration = Duration(milliseconds: 300);

  static const double pressScale = 0.93;
  static const double enterFromScale = 0.82;

  late final AnimationController _enterController = AnimationController(
    vsync: this,
    duration: enterDuration,
  );

  late final Animation<double> _enterScale =
      Tween<double>(begin: enterFromScale, end: 1).animate(
        CurvedAnimation(parent: _enterController, curve: RaqimMotion.spring),
      );

  bool _started = false;
  bool _pressed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (RaqimMotion.reduced(context)) {
      _enterController.stop();
      _enterController.value = 1;
      _started = true;
    } else if (!_started) {
      _started = true;
      _enterController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _enterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolved = _resolveTone();
    final (bg, fg) = _pair(resolved);
    final highlighted = widget.selected && resolved == ChipTone.green;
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
            if (widget.iconName != null) ...[
              RaqimIcon(widget.iconName!, size: 15, color: fg),
              const SizedBox(width: 5),
            ] else if (widget.icon != null) ...[
              Icon(widget.icon, size: 15, color: fg),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.label,
                  maxLines: 1,
                  style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final chip = Material(
      color: bg,
      shape: shape,
      child: widget.onTap == null
          ? body
          : InkWell(
              onTap: widget.onTap,
              onTapDown: (_) => setState(() => _pressed = true),
              onTapUp: (_) => setState(() => _pressed = false),
              onTapCancel: () => setState(() => _pressed = false),
              customBorder: shape,
              child: body,
            ),
    );

    if (RaqimMotion.reduced(context)) return chip;

    return ScaleTransition(
      scale: _enterScale,
      child: AnimatedScale(
        scale: _pressed ? pressScale : 1.0,
        duration: bounceDuration,
        curve: RaqimMotion.spring,
        child: chip,
      ),
    );
  }

  ChipTone _resolveTone() {
    final tone = widget.tone;
    if (tone != null) {
      return widget.selected && tone == ChipTone.neutral
          ? ChipTone.green
          : tone;
    }
    if (widget.selected) return ChipTone.green;
    if (widget.color == null) return ChipTone.neutral;
    return _toneForColor(widget.color!);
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
