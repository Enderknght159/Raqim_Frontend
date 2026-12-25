import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/models/student_models.dart';
import '../../domain/transaction_type_style.dart';

/// Coloured icon + Arabic label for a transaction type, with an accessible
/// tooltip that also states whether the type adds or deducts points.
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
    final semantics = '${style.label} · ${style.isAddition ? 'إضافة' : 'خصم'}';
    return Tooltip(
      message: semantics,
      triggerMode: TooltipTriggerMode.longPress,
      child: Semantics(
        label: semantics,
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(style.icon, size: compact ? 14 : 18, color: style.color),
            const SizedBox(width: 4),
            Text(
              style.label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ],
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
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color: style.textColor,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}
