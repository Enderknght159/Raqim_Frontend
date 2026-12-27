import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../domain/models/student_models.dart';
import '../../domain/transaction_type_style.dart';

/// Opaque identity tone pair (fill, content) for each transaction type.
(Color, Color) _toneFor(TransactionType type) => switch (type) {
  TransactionType.reward => (AppColors.amberTint, AppColors.rewardText),
  TransactionType.penalty => (AppColors.dangerTint, AppColors.danger),
  TransactionType.purchase => (AppColors.soft, AppColors.textSecondary),
  TransactionType.collection => (AppColors.greenTint, AppColors.greenDeep),
  TransactionType.incomeExpense => (AppColors.tealTint, AppColors.teal),
};

/// Tinted squircle chip with the Arabic label for a transaction type, and an
/// accessible tooltip that also states whether the type adds or deducts points.
class TransactionTypeBadge extends StatelessWidget {
  const TransactionTypeBadge({
    super.key,
    required this.type,
    this.compact = false,
  });

  final TransactionType type;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final style = TransactionTypeStyle.of(type, tokens);
    final (bg, fg) = _toneFor(type);
    final semantics = '${style.label} · ${style.isAddition ? 'إضافة' : 'خصم'}';
    return Tooltip(
      message: semantics,
      triggerMode: TooltipTriggerMode.longPress,
      child: Semantics(
        label: semantics,
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: bg,
            shape: RaqimRadii.squircle(compact ? 10 : 12),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 10,
              vertical: compact ? 3 : 5,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(style.icon, size: compact ? 14 : 16, color: fg),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    style.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      compact ? RaqimType.label : RaqimType.buttonSm,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact icon-only transaction type for table cells.
class TransactionTypeIcon extends StatelessWidget {
  const TransactionTypeIcon({super.key, required this.type, this.size = 16});

  final TransactionType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final style = TransactionTypeStyle.of(type, tokens);
    return Tooltip(
      message: style.label,
      triggerMode: TooltipTriggerMode.longPress,
      child: Semantics(
        label: style.label,
        excludeSemantics: true,
        child: Icon(style.icon, size: size, color: style.color),
      ),
    );
  }
}

/// Signed, coloured points value for a transaction type. The sign is always
/// textual (never colour-only) and its semantics carry the Arabic type name.
class PointsValue extends StatelessWidget {
  const PointsValue({
    super.key,
    required this.type,
    required this.value,
    this.fontSize = 15,
  });

  final TransactionType type;
  final int value;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final style = TransactionTypeStyle.of(type, tokens);
    final text = style.signed(value);
    final semantics = '${style.label}: $text نقطة';
    return Tooltip(
      message: semantics,
      triggerMode: TooltipTriggerMode.longPress,
      child: Semantics(
        label: semantics,
        excludeSemantics: true,
        child: Text(
          text,
          textDirection: TextDirection.ltr,
          style: RaqimType.styleOf(
            fontSize <= 12 ? RaqimType.buttonSm : RaqimType.button,
            color: style.textColor,
          ).copyWith(height: 1.1),
        ),
      ),
    );
  }
}
