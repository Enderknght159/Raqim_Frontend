import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_type.dart';

/// Thin rounded progress bar (4–8px); optional split into two segments for
/// partial mastery (battery style).
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.color,
    this.height = 6,
    this.trackColor,
    this.label,
  });

  /// 0–1.
  final double value;
  final Color? color;
  final double height;
  final Color? trackColor;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.greenDeep;
    final clamped = value.clamp(0.0, 1.0);
    final track =
        trackColor ??
        (accent == AppColors.tealLight || accent == AppColors.teal
            ? AppColors.tealTint
            : AppColors.greenTint);
    final bar = Container(
      height: height,
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(height),
      ),
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: clamped,
        child: Container(
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(height),
          ),
        ),
      ),
    );
    return label == null
        ? bar
        : Row(
            children: [
              Expanded(child: bar),
              const SizedBox(width: 8),
              Text(
                label!,
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          );
  }
}

/// Battery-style two-segment bar (partial unit mastery). Each segment shows
/// its fraction via [filledA]/[filledB] in [0..1].
class SplitProgressBar extends StatelessWidget {
  const SplitProgressBar({
    super.key,
    required this.filledA,
    required this.filledB,
    this.colorA,
    this.colorB,
    this.height = 8,
  });

  final double filledA;
  final double filledB;
  final Color? colorA;
  final Color? colorB;
  final double height;

  @override
  Widget build(BuildContext context) {
    final accentA = colorA ?? AppColors.greenDeep;
    final accentB = colorB ?? AppColors.tealLight;

    Widget segment(double filled, Color accent, Color track) {
      return Expanded(
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: track,
            borderRadius: BorderRadius.circular(height),
          ),
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: filled.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        segment(filledA, accentA, AppColors.greenTint),
        const SizedBox(width: 4),
        segment(filledB, accentB, AppColors.tealTint),
      ],
    );
  }
}
