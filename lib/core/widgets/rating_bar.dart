import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';

/// One level of a [RatingBar].
class RatingLevel {
  const RatingLevel({
    required this.value,
    required this.label,
    required this.icon,
    this.color,
  });

  final int value;
  final String label;
  final IconData icon;
  final Color? color;
}

/// Default memorization rating levels (BR-512): جيد / جيد جدًا / ممتاز.
const List<RatingLevel> kMemorizationRatingLevels = [
  RatingLevel(value: 1, label: 'جيد', icon: Icons.sentiment_satisfied_alt),
  RatingLevel(
    value: 2,
    label: 'جيد جدًا',
    icon: Icons.sentiment_very_satisfied,
  ),
  RatingLevel(value: 3, label: 'ممتاز', icon: Icons.emoji_events_outlined),
];

/// Interactive segmented rating bar (replaces multi-select rating inputs).
///
/// Segments are squircles ([RaqimRadii.r2]) whose colour/border animate over
/// [RaqimMotion.t2] (200 ms) with [RaqimMotion.soft]; under
/// [RaqimMotion.reduced] they switch instantly without an animation
/// controller.
class RatingBar extends StatelessWidget {
  const RatingBar({
    super.key,
    required this.levels,
    required this.value,
    required this.onChanged,
  });

  final List<RatingLevel> levels;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < levels.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: _segment(context, levels[i])),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          levels
              .firstWhere((l) => l.value == value, orElse: () => levels.first)
              .label,
          textAlign: TextAlign.center,
          style: RaqimType.styleOf(RaqimType.bodySm, color: AppColors.teal),
        ),
      ],
    );
  }

  Widget _segment(BuildContext context, RatingLevel level) {
    final selected = level.value == value;
    final custom = level.color;
    final background = selected
        ? (custom == null ? AppColors.amberTint : AppColors.soft)
        : AppColors.paper;
    final borderColor = selected
        ? (custom ?? AppColors.starGold)
        : AppColors.line2;
    final content = selected
        ? (custom ?? AppColors.rewardText)
        : AppColors.textSecondary;
    final shape = RaqimRadii.squircle(
      RaqimRadii.r2,
      side: BorderSide(color: borderColor, width: selected ? 2 : 1),
    );
    final decoration = ShapeDecoration(color: background, shape: shape);
    final reduced = RaqimMotion.reduced(context);
    final child = Column(
      children: [
        Icon(level.icon, size: RaqimType.iconMd, color: content),
        const SizedBox(height: 2),
        Text(
          '${level.value}',
          style: RaqimType.styleOf(RaqimType.bodySm, color: content),
        ),
      ],
    );
    return InkWell(
      onTap: () => onChanged(level.value),
      customBorder: shape,
      child: reduced
          ? Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: decoration,
              child: child,
            )
          : AnimatedContainer(
              duration: RaqimMotion.duration(context, RaqimMotion.t2),
              curve: RaqimMotion.soft,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: decoration,
              child: child,
            ),
    );
  }
}
