import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';
import 'package:raqim/features/student/domain/transaction_type_style.dart';
import 'package:raqim/features/student/presentation/widgets/transaction_type_badge.dart';

const _tokens = AppTokens.light;

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  group('TransactionTypeStyle', () {
    test('defines icon, colour, sign and Arabic label for all 5 types', () {
      final reward = TransactionTypeStyle.of(TransactionType.reward, _tokens);
      expect(reward.icon, Icons.add_circle_outline);
      expect(reward.color, _tokens.reward);
      expect(reward.textColor, _tokens.rewardText);
      expect(reward.sign, '+');
      expect(reward.label, 'مكافأة');
      expect(reward.signed(5), '+5');
      expect(reward.isAddition, isTrue);

      final penalty = TransactionTypeStyle.of(TransactionType.penalty, _tokens);
      expect(penalty.icon, Icons.remove_circle_outline);
      expect(penalty.color, _tokens.danger);
      expect(penalty.textColor, _tokens.dangerText);
      expect(penalty.sign, '−');
      expect(penalty.label, 'عقوبة');
      expect(penalty.signed(7), '−7');
      expect(penalty.isAddition, isFalse);

      final purchase = TransactionTypeStyle.of(
        TransactionType.purchase,
        _tokens,
      );
      expect(purchase.icon, Icons.shopping_bag_outlined);
      expect(purchase.color, _tokens.rewardText);
      expect(purchase.sign, '−');
      expect(purchase.label, 'شراء');
      expect(purchase.signed(1000), '−1,000');

      final collection = TransactionTypeStyle.of(
        TransactionType.collection,
        _tokens,
      );
      expect(collection.icon, Icons.savings_outlined);
      expect(collection.color, _tokens.brand);
      expect(collection.textColor, _tokens.brandText);
      expect(collection.sign, '+');
      expect(collection.label, 'تحصيل');
      expect(collection.signed(20), '+20');

      final income = TransactionTypeStyle.of(
        TransactionType.incomeExpense,
        _tokens,
      );
      expect(income.icon, Icons.swap_horiz);
      expect(income.color, _tokens.info);
      expect(income.sign, '+');
      expect(income.label, 'دخل صرف');
      expect(income.signed(3), '+3');

      // Exhaustive: every enum value has a style.
      expect(TransactionType.values, hasLength(5));
    });
  });

  group('TransactionTypeBadge', () {
    const cases = {
      TransactionType.reward: (
        'مكافأة',
        Icons.add_circle_outline,
        'مكافأة · إضافة',
      ),
      TransactionType.penalty: (
        'عقوبة',
        Icons.remove_circle_outline,
        'عقوبة · خصم',
      ),
      TransactionType.purchase: (
        'شراء',
        Icons.shopping_bag_outlined,
        'شراء · خصم',
      ),
      TransactionType.collection: (
        'تحصيل',
        Icons.savings_outlined,
        'تحصيل · إضافة',
      ),
      TransactionType.incomeExpense: (
        'دخل صرف',
        Icons.swap_horiz,
        'دخل صرف · إضافة',
      ),
    };

    for (final entry in cases.entries) {
      final (label, icon, semantics) = entry.value;
      testWidgets('shows ${entry.key.value} icon, Arabic label, tooltip', (
        tester,
      ) async {
        await tester.pumpWidget(_wrap(TransactionTypeBadge(type: entry.key)));

        expect(find.byIcon(icon), findsOneWidget);
        expect(find.text(label), findsOneWidget);
        expect(find.byTooltip(semantics), findsOneWidget);
        expect(find.bySemanticsLabel(semantics), findsOneWidget);
      });
    }
  });

  group('TransactionTypeIcon', () {
    testWidgets('is icon-only with Arabic tooltip and semantics', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const TransactionTypeIcon(type: TransactionType.penalty)),
      );

      expect(find.byIcon(Icons.remove_circle_outline), findsOneWidget);
      expect(find.text('عقوبة'), findsNothing);
      expect(find.byTooltip('عقوبة'), findsOneWidget);
      expect(find.bySemanticsLabel('عقوبة'), findsOneWidget);
    });
  });

  group('PointsValue', () {
    final cases = {
      TransactionType.reward: ('+5', 'مكافأة: +5 نقطة', _tokens.rewardText),
      TransactionType.penalty: ('−7', 'عقوبة: −7 نقطة', _tokens.dangerText),
      TransactionType.purchase: ('−12', 'شراء: −12 نقطة', _tokens.rewardText),
      TransactionType.collection: ('+20', 'تحصيل: +20 نقطة', _tokens.brandText),
      TransactionType.incomeExpense: ('+3', 'دخل صرف: +3 نقطة', _tokens.info),
    };

    for (final entry in cases.entries) {
      final (text, semantics, color) = entry.value;
      testWidgets('shows ${entry.key.value} signed value, colour, semantics', (
        tester,
      ) async {
        final value = switch (entry.key) {
          TransactionType.reward => 5,
          TransactionType.penalty => 7,
          TransactionType.purchase => 12,
          TransactionType.collection => 20,
          TransactionType.incomeExpense => 3,
        };
        await tester.pumpWidget(
          _wrap(PointsValue(type: entry.key, value: value)),
        );

        expect(find.text(text), findsOneWidget);
        final rendered = tester.widget<Text>(find.text(text));
        expect(rendered.style?.color, color);
        expect(find.byTooltip(semantics), findsOneWidget);
        expect(find.bySemanticsLabel(semantics), findsOneWidget);
      });
    }

    testWidgets('sign is textual, not colour-only (negative sign present)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const PointsValue(type: TransactionType.purchase, value: 30)),
      );

      expect(find.text('−30'), findsOneWidget);
      expect(find.text('30'), findsNothing);
    });
  });
}
