import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_shadows.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/raqim_count_up.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/models/student_models.dart';
import '../../domain/student_stats.dart';
import '../../domain/transaction_type_style.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

/// Full-page «محصلة النقاط» (student + admin student view): two hero
/// balances, a colored icon grid for every points source, and the latest
/// transactions with «عرض الكل».
class PointsBreakdownView extends StatelessWidget {
  const PointsBreakdownView({super.key, required this.bundle});

  final StudentCourseBundle bundle;

  /// Preview size before «عرض الكل».
  static const int _previewTransactions = 5;

  @override
  Widget build(BuildContext context) {
    return ResponsivePage(
      maxWidth: 1100,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: _buildChildren(context),
      ),
    );
  }

  /// The visual sections in order (used by the page and by
  /// [PointsBreakdownSliver]).
  List<Widget> _buildChildren(BuildContext context) {
    final b = bundle.breakdown;
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final transactions = [...bundle.transactions]
      ..sort((a, b) => b.date.compareTo(a.date));
    final expanded = ResponsiveScope.of(context).isExpanded;
    final rewardStyle = TransactionTypeStyle.of(TransactionType.reward, tokens);
    final penaltyStyle = TransactionTypeStyle.of(
      TransactionType.penalty,
      tokens,
    );
    final purchaseStyle = TransactionTypeStyle.of(
      TransactionType.purchase,
      tokens,
    );
    final collectionStyle = TransactionTypeStyle.of(
      TransactionType.collection,
      tokens,
    );
    final preview = transactions.take(_previewTransactions).toList();

    final children = <Widget>[
      RaqimReveal(index: 0, child: _hero(b)),
      const SizedBox(height: 16),
      const SectionHeader(icon: Icons.insights_outlined, title: 'تفصيل النقاط'),
      const SizedBox(height: 8),
      GridView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: expanded ? 4 : 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          mainAxisExtent: 124,
        ),
        children: [
          RaqimReveal(
            index: 1,
            child: _PointTile(
              icon: Icons.schedule,
              background: AppColors.tealTint,
              foreground: AppColors.teal,
              positiveColor: AppColors.greenDeep,
              label: 'الحضور',
              value: b.attendance,
            ),
          ),
          RaqimReveal(
            index: 2,
            child: _PointTile(
              icon: Icons.menu_book,
              background: AppColors.greenTint,
              foreground: AppColors.greenDeep,
              positiveColor: AppColors.greenDeep,
              label: 'القرآن الكريم',
              value: b.memorization,
            ),
          ),
          RaqimReveal(
            index: 3,
            child: _PointTile(
              icon: Icons.school_outlined,
              background: AppColors.amberTint,
              foreground: AppColors.rewardText,
              positiveColor: AppColors.rewardText,
              label: 'شهادات القرآن',
              value: b.certificates,
            ),
          ),
          RaqimReveal(
            index: 4,
            child: _PointTile(
              icon: Icons.assignment_turned_in_outlined,
              background: AppColors.tealTint,
              foreground: AppColors.teal,
              positiveColor: AppColors.greenDeep,
              label: 'الاختبارات العلمية',
              value: b.exams,
            ),
          ),
          RaqimReveal(
            index: 5,
            child: _PointTile(
              icon: Icons.format_quote_outlined,
              background: AppColors.soft,
              foreground: AppColors.textSecondary,
              positiveColor: AppColors.greenDeep,
              label: 'المتون',
              value: b.matn,
            ),
          ),
          RaqimReveal(
            index: 6,
            child: _PointTile(
              icon: rewardStyle.icon,
              background: AppColors.greenTint,
              foreground: AppColors.greenDeep,
              positiveColor: AppColors.greenDeep,
              label: 'المكافآت',
              // دخل/صرف يُجمع هنا (لا يظهر بندًا منفصلًا).
              value: b.reward + b.incomeExpense,
            ),
          ),
          RaqimReveal(
            index: 7,
            child: _PointTile(
              icon: penaltyStyle.icon,
              background: AppColors.dangerTint,
              foreground: AppColors.danger,
              positiveColor: AppColors.greenDeep,
              label: 'العقوبات',
              value: -b.penalty,
            ),
          ),
          RaqimReveal(
            index: 8,
            child: _PointTile(
              icon: purchaseStyle.icon,
              background: AppColors.dangerTint,
              foreground: AppColors.danger,
              positiveColor: AppColors.greenDeep,
              label: 'الشراء',
              // دخل/صرف يُجمع هنا أيضًا (لا يظهر بندًا منفصلًا).
              value: -(b.purchase + b.incomeExpense),
            ),
          ),
          RaqimReveal(
            index: 9,
            child: _PointTile(
              icon: collectionStyle.icon,
              background: AppColors.amberTint,
              foreground: AppColors.rewardText,
              positiveColor: AppColors.rewardText,
              label: 'التحصيل',
              value: b.collection,
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      SectionHeader(
        icon: Icons.receipt_long_outlined,
        title: 'المعاملات',
        trailing: transactions.length > _previewTransactions
            ? TextButton(
                onPressed: () => _showAllTransactions(context, transactions),
                child: const Text('عرض الكل'),
              )
            : null,
      ),
      const SizedBox(height: 4),
      if (preview.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'لا توجد معاملات',
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: AppColors.textSecondary,
            ),
          ),
        )
      else
        Column(
          children: [
            for (var i = 0; i < preview.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.borderStructural,
                ),
              _transactionRow(context, preview[i]),
            ],
          ],
        ),
      const SizedBox(height: 24),
    ];
    return children;
  }

  Widget _hero(PointsBreakdown b) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: ShapeDecoration(
        color: AppColors.surfaceCard,
        shape: RaqimRadii.squircle(
          RaqimRadii.r5,
          side: const BorderSide(color: AppColors.borderStructural),
        ),
        shadows: RaqimShadows.card,
      ),
      child: Row(
        children: [
          Expanded(
            child: _balance(
              label: 'المحصلة',
              value: b.total,
              color: b.total < 0 ? AppColors.danger : AppColors.rewardText,
              icon: Icons.emoji_events,
            ),
          ),
          Container(width: 1, height: 56, color: AppColors.borderStructural),
          Expanded(
            child: _balance(
              label: 'المتاح للشراء',
              value: b.purchaseBalance,
              color: AppColors.teal,
              icon: Icons.account_balance_wallet_outlined,
            ),
          ),
        ],
      ),
    );
  }

  Widget _balance({
    required String label,
    required int value,
    required Color color,
    required IconData icon,
  }) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: RaqimCountUp(
            value: value,
            countOnce: true,
            style: RaqimType.styleOf(RaqimType.stat, color: color),
          ),
        ),
        Text(
          'نقطة',
          style: RaqimType.styleOf(
            RaqimType.caption,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _transactionRow(BuildContext context, StudentTransaction t) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final style = TransactionTypeStyle.of(t.type, tokens);
    final amount = style.signed(t.pointsValue);
    final trimmed = amount.trimLeft();
    final negative = trimmed.startsWith('-') || trimmed.startsWith('−');
    final neutral = t.pointsValue == 0;
    final tileColor = neutral
        ? AppColors.soft
        : (negative ? AppColors.dangerTint : AppColors.greenTint);
    final hueColor = neutral
        ? AppColors.textSecondary
        : (negative ? AppColors.danger : AppColors.greenDeep);
    final amountColor = neutral
        ? AppColors.ink
        : (negative ? AppColors.danger : AppColors.greenDeep);
    final semantics = '${style.label}: $amount نقطة';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: ShapeDecoration(
              color: tileColor,
              shape: RaqimRadii.squircle(RaqimRadii.r1),
            ),
            child: Icon(style.icon, size: 20, color: hueColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  style.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.ink,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '${t.description == null || t.description!.isEmpty ? formatDate(t.date) : t.description!} · ${formatDate(t.date)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: semantics,
            triggerMode: TooltipTriggerMode.longPress,
            child: Semantics(
              label: semantics,
              excludeSemantics: true,
              child: Text(
                amount,
                textDirection: TextDirection.ltr,
                style: RaqimType.styleOf(
                  RaqimType.buttonSm,
                  color: amountColor,
                ).copyWith(fontFeatures: RaqimType.tabularFigures),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAllTransactions(
    BuildContext context,
    List<StudentTransaction> transactions,
  ) {
    showAppSheet<void>(
      context: context,
      maxWidth: 720,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView.builder(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          itemCount: transactions.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Text(
                      'كل المعاملات',
                      style: RaqimType.styleOf(
                        RaqimType.title,
                        color: AppColors.ink,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${transactions.length}',
                      textDirection: TextDirection.ltr,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.teal,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              );
            }
            return Column(
              children: [
                if (i > 1)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.borderStructural,
                  ),
                _transactionRow(context, transactions[i - 1]),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PointTile extends StatelessWidget {
  const _PointTile({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.positiveColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final Color positiveColor;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final valueColor = value < 0
        ? AppColors.danger
        : (value > 0 ? positiveColor : AppColors.textPrimary);
    final valueStyle = RaqimType.styleOf(RaqimType.stat, color: valueColor);
    final labelStyle = RaqimType.styleOf(
      RaqimType.caption,
      color: AppColors.textSecondary,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: ShapeDecoration(
        color: AppColors.surfaceCard,
        shape: RaqimRadii.squircle(
          RaqimRadii.r4,
          side: const BorderSide(color: AppColors.borderStructural),
        ),
        shadows: RaqimShadows.card,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: constraints.maxWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: ShapeDecoration(
                      color: background,
                      shape: RaqimRadii.squircle(RaqimRadii.r1),
                    ),
                    child: Icon(icon, size: 20, color: foreground),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value > 0 ? '+$value' : '$value',
                      maxLines: 1,
                      textDirection: TextDirection.ltr,
                      style: valueStyle,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: labelStyle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sliver form of [PointsBreakdownView] for the cover scaffold sheet:
/// sections are inflated lazily by [SliverList] (exactly like the former
/// full-page ListView) and the sheet supplies the 16 px gutter.
class PointsBreakdownSliver extends StatelessWidget {
  const PointsBreakdownSliver({super.key, required this.bundle});

  final StudentCourseBundle bundle;

  @override
  Widget build(BuildContext context) {
    final children = PointsBreakdownView(
      bundle: bundle,
    )._buildChildren(context);
    return SliverList(delegate: SliverChildListDelegate(children));
  }
}
