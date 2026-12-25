import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/number_stepper.dart';
import '../../../../core/widgets/section_header.dart';

/// Course points criteria shared by the create and edit course sheets.
///
/// The four values are intentionally unbounded (`max: null`): an admin can
/// award any number of points, and every value is a real text field
/// ([NumberStepper.editable]) so it can be typed or pasted with the keyboard
/// instead of being limited to the −/+ buttons.
class CourseCriteriaFields extends StatelessWidget {
  const CourseCriteriaFields({
    super.key,
    required this.goodPoints,
    required this.veryGoodPoints,
    required this.excellentPoints,
    required this.certificatePoints,
    required this.onGoodPointsChanged,
    required this.onVeryGoodPointsChanged,
    required this.onExcellentPointsChanged,
    required this.onCertificatePointsChanged,
  });

  final int goodPoints;
  final int veryGoodPoints;
  final int excellentPoints;
  final int certificatePoints;

  final ValueChanged<int> onGoodPointsChanged;
  final ValueChanged<int> onVeryGoodPointsChanged;
  final ValueChanged<int> onExcellentPointsChanged;
  final ValueChanged<int> onCertificatePointsChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(icon: Icons.stars_outlined, title: 'معايير النقاط'),
        const SizedBox(height: 4),
        Text(
          'نقاط الحفظ حسب تقييم التسميع ونقاط الشهادة لكل جزء.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 8),
        _row(
          context,
          label: 'تقييم جيد',
          value: goodPoints,
          onChanged: onGoodPointsChanged,
        ),
        _row(
          context,
          label: 'تقييم جيد جدًا',
          value: veryGoodPoints,
          onChanged: onVeryGoodPointsChanged,
        ),
        _row(
          context,
          label: 'تقييم ممتاز',
          value: excellentPoints,
          onChanged: onExcellentPointsChanged,
        ),
        _row(
          context,
          label: 'نقاط الشهادة',
          value: certificatePoints,
          onChanged: onCertificatePointsChanged,
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          NumberStepper(
            value: value,
            min: 0,
            max: null,
            editable: true,
            color: tokens.brandText,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
