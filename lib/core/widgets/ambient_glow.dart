import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Flat decorative tinted circle tucked behind card corners.
/// Identity «و»: no glow, blur, shadow or gradient — a flat tint only.
class AmbientGlow extends StatelessWidget {
  const AmbientGlow({
    super.key,
    required this.color,
    this.size = 160,
    this.alignment = Alignment.topLeft,
    this.opacity = 0.12,
    this.enabled = true,
  });

  final Color color;
  final double size;
  final Alignment alignment;
  final double opacity;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled || size <= 0) return const SizedBox.shrink();
    final tint = color == AppColors.brand || color == AppColors.greenDeep
        ? AppColors.greenTint
        : color == AppColors.teal || color == AppColors.tealLight
        ? AppColors.tealTint
        : color;
    return IgnorePointer(
      child: Align(
        alignment: alignment,
        child: Opacity(
          opacity: opacity.clamp(0.0, 0.5),
          child: SizedBox(
            width: size,
            height: size,
            child: DecoratedBox(
              decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
            ),
          ),
        ),
      ),
    );
  }
}
