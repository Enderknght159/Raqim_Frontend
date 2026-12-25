import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/numeral_utils.dart';
import 'models/student_models.dart';

/// One source of truth for how a [TransactionType] is shown everywhere:
/// icon, colour, sign and Arabic label.
class TransactionTypeStyle {
  const TransactionTypeStyle._(
    this.type, {
    required this.icon,
    required this.color,
    required this.textColor,
    required this.sign,
  });

  final TransactionType type;
  final IconData icon;

  /// Accent colour for icons, tiles and chips.
  final Color color;

  /// Accessible tone for signed numbers.
  final Color textColor;

  /// '+' when the type adds to the balance, '−' when it deducts.
  final String sign;

  String get label => type.arabic;

  bool get isAddition => sign == '+';

  /// Formats [value] with the type's sign, e.g. `+5` or `−5`.
  String signed(int value) => '$sign${formatNumber(value.abs())}';

  static TransactionTypeStyle of(TransactionType type, AppTokens tokens) =>
      switch (type) {
        TransactionType.reward => TransactionTypeStyle._(
          type,
          icon: Icons.add_circle_outline,
          color: tokens.reward,
          textColor: tokens.rewardText,
          sign: '+',
        ),
        TransactionType.penalty => TransactionTypeStyle._(
          type,
          icon: Icons.remove_circle_outline,
          color: tokens.danger,
          textColor: tokens.dangerText,
          sign: '−',
        ),
        TransactionType.purchase => TransactionTypeStyle._(
          type,
          icon: Icons.shopping_bag_outlined,
          color: tokens.rewardText,
          textColor: tokens.rewardText,
          sign: '−',
        ),
        TransactionType.collection => TransactionTypeStyle._(
          type,
          icon: Icons.savings_outlined,
          color: tokens.brand,
          textColor: tokens.brandText,
          sign: '+',
        ),
        TransactionType.incomeExpense => TransactionTypeStyle._(
          type,
          icon: Icons.swap_horiz,
          color: tokens.info,
          textColor: tokens.info,
          sign: '+',
        ),
      };
}
