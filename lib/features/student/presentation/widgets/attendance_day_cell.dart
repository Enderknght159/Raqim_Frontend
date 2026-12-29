import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../domain/models/student_models.dart';

/// Small colored day cell in the course-attendance grid. Color and glyph
/// derive from the attendance category (early/on-time/late/absent): solid
/// green with a white glyph for early, tints with dark-hue content otherwise.
class AttendanceDayCell extends StatelessWidget {
  const AttendanceDayCell({super.key, required this.category, this.size = 22});

  final AttendanceCategory category;
  final double size;

  /// Fill color of the cell for [category].
  static Color colorFor(AttendanceCategory category, AppTokens tokens) =>
      switch (category) {
        AttendanceCategory.early => AppColors.greenDeep,
        AttendanceCategory.onTime => AppColors.tealTint,
        AttendanceCategory.late => AppColors.amberTint,
        AttendanceCategory.absent => AppColors.dangerTint,
      };

  /// Content color (glyph) that sits on [colorFor]; never white on a tint.
  static Color contentFor(AttendanceCategory category) => switch (category) {
    AttendanceCategory.early => RaqimSurface.greenDeep.on,
    AttendanceCategory.onTime => AppColors.teal,
    AttendanceCategory.late => AppColors.rewardText,
    AttendanceCategory.absent => AppColors.danger,
  };

  static IconData _iconFor(AttendanceCategory category) => switch (category) {
    AttendanceCategory.early => Icons.done_rounded,
    AttendanceCategory.onTime => Icons.check_rounded,
    AttendanceCategory.late => Icons.schedule_rounded,
    AttendanceCategory.absent => Icons.close_rounded,
  };

  /// Category name — the cell is color-only, so it must never rely on color
  /// alone to carry meaning.
  static String labelFor(AttendanceCategory category) => switch (category) {
    AttendanceCategory.early => 'حضور مبكر',
    AttendanceCategory.onTime => 'حضور في الوقت',
    AttendanceCategory.late => 'حضور متأخر',
    AttendanceCategory.absent => 'غياب',
  };

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Tooltip(
      message: labelFor(category),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: colorFor(category, tokens),
          shape: RaqimRadii.squircle(RaqimRadii.r1),
        ),
        child: Icon(
          _iconFor(category),
          size: size * 0.6,
          color: contentFor(category),
        ),
      ),
    );
  }
}
