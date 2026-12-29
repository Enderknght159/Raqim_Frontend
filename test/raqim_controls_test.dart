import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_chip.dart';
import 'package:raqim/core/widgets/empty_state.dart';
import 'package:raqim/core/widgets/stat_tile.dart';
import 'package:raqim/core/widgets/status_badge.dart';

const TextScaler _scale13 = TextScaler.linear(1.3);

/// Pumps [body] in an RTL scaffold at 320 logical px with text scale 1.3.
Future<void> _pumpNarrow(WidgetTester tester, Widget body) async {
  tester.view.physicalSize = const Size(320, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: _scale13),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
      home: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: body,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('AppButton primary + success hold 320px at 1.3x', (tester) async {
    await _pumpNarrow(
      tester,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(
            key: const Key('btn-primary'),
            label: 'حفظ ومتابعة إلى الخطوة التالية',
            icon: Icons.check,
            onPressed: () {},
          ),
          const SizedBox(height: 12),
          AppButton(
            key: const Key('btn-success'),
            label: 'تم بنجاح',
            icon: Icons.check,
            variant: AppButtonVariant.success,
            onPressed: () {},
          ),
          const SizedBox(height: 12),
          AppButton(
            key: const Key('btn-amber'),
            label: 'تنبيه',
            variant: AppButtonVariant.amber,
            loading: true,
            onPressed: () {},
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);

    final primaryLabel = tester.widget<Text>(
      find.text('حفظ ومتابعة إلى الخطوة التالية'),
    );
    expect(primaryLabel.style?.color, Colors.white);
    expect(primaryLabel.style?.fontWeight, FontWeight.w800);

    final primary = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byKey(const Key('btn-primary')),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect(
      (primary.decoration! as ShapeDecoration).color,
      AppColors.cta,
    );

    final successLabel = tester.widget<Text>(find.text('تم بنجاح'));
    expect(successLabel.style?.color, Colors.white);
    final success = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byKey(const Key('btn-success')),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect(
      (success.decoration! as ShapeDecoration).color,
      AppColors.greenDeep,
    );

    final amber = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byKey(const Key('btn-amber')),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect((amber.decoration! as ShapeDecoration).color, AppColors.amber);
  });

  testWidgets('StatusBadge derives brand and danger tones at 320px 1.3x', (
    tester,
  ) async {
    await _pumpNarrow(
      tester,
      const Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          StatusBadge(label: 'نشط', color: AppColors.brand, icon: Icons.check),
          StatusBadge(
            label: 'متأخر',
            color: AppColors.danger,
            icon: Icons.warning_amber,
          ),
          StatusBadge(label: 'قيد الانتظار', color: AppColors.textMuted),
        ],
      ),
    );
    expect(tester.takeException(), isNull);

    final brand = tester.widget<Text>(find.text('نشط'));
    expect(brand.style?.color, AppColors.greenDeep);
    expect(brand.style?.fontWeight, FontWeight.w700);

    final danger = tester.widget<Text>(find.text('متأخر'));
    expect(danger.style?.color, AppColors.danger);

    final neutral = tester.widget<Text>(find.text('قيد الانتظار'));
    expect(neutral.style?.color, AppColors.textMuted);
  });

  testWidgets('AppChip tones and selection fit 320px at 1.3x', (tester) async {
    await _pumpNarrow(
      tester,
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          AppChip(label: 'الكل', selected: true, onTap: () {}),
          const AppChip(
            label: 'حلقة تحفيظ القرآن الكريم',
            tone: ChipTone.teal,
            icon: Icons.menu_book,
          ),
          AppChip(label: 'مكافأة', tone: ChipTone.amber, onTap: () {}),
          const AppChip(label: 'متأخر', color: AppColors.danger),
          const AppChip(label: 'مثبت', tone: ChipTone.solid),
        ],
      ),
    );
    expect(tester.takeException(), isNull);

    final selectedLabel = tester.widget<Text>(find.text('الكل'));
    expect(selectedLabel.style?.color, AppColors.greenDeep);
    final selected = tester.widget<Material>(
      find
          .ancestor(of: find.text('الكل'), matching: find.byType(Material))
          .first,
    );
    expect(selected.color, AppColors.greenTint);
    expect(
      (selected.shape! as OutlinedBorder).side.color,
      AppColors.brandBorder,
    );

    expect(
      tester.widget<Text>(find.text('حلقة تحفيظ القرآن الكريم')).style?.color,
      AppColors.teal,
    );
    expect(
      tester.widget<Text>(find.text('متأخر')).style?.color,
      AppColors.danger,
    );
  });

  testWidgets('StatTile keeps ink value colour at 320px and 1.3x', (
    tester,
  ) async {
    await _pumpNarrow(
      tester,
      const Row(
        children: [
          Expanded(
            child: StatTile(label: 'الطلاب', value: 42, icon: Icons.groups),
          ),
          SizedBox(width: 10),
          Expanded(
            child: StatTile(
              label: 'الحلقات',
              value: 1234,
              icon: Icons.menu_book,
              color: AppColors.info,
            ),
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);

    // StatTile counts up 0 -> value over 900 ms (RaqimMotion.countUp).
    await tester.pump(const Duration(milliseconds: 950));

    final value = tester.widget<Text>(find.text('42'));
    expect(value.style?.color, AppColors.textPrimary);
    expect(value.style?.fontWeight, FontWeight.w800);
    final longValue = tester.widget<Text>(find.text('1,234'));
    expect(longValue.style?.color, AppColors.textPrimary);
  });

  testWidgets('EmptyState fits 320px at 1.3x with identity type and action', (
    tester,
  ) async {
    await _pumpNarrow(
      tester,
      EmptyState(
        title: 'لا توجد إعلانات بعد',
        message: 'عندما ينشر المشرف إعلانًا جديدًا ستجده هنا مباشرة.',
        icon: Icons.campaign_outlined,
        actionLabel: 'إضافة إعلان',
        onAction: () {},
      ),
    );
    expect(tester.takeException(), isNull);

    final title = tester.widget<Text>(find.text('لا توجد إعلانات بعد'));
    expect(title.style?.color, AppColors.textPrimary);
    final message = tester.widget<Text>(
      find.text('عندما ينشر المشرف إعلانًا جديدًا ستجده هنا مباشرة.'),
    );
    expect(message.style?.color, AppColors.textSecondary);
    expect(
      find.widgetWithText(AppButton, 'إضافة إعلان'),
      findsOneWidget,
    );
  });
}
