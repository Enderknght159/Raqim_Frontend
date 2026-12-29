import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/raqim_radii.dart';

/// Groups a (sorted, newest-first) list by calendar day with friendly day
/// headers (اليوم · أمس · يوم/شهر). Used by the audit log and notifications.
class DateGroupedList<T> extends StatelessWidget {
  const DateGroupedList({
    super.key,
    required this.items,
    required this.dateOf,
    required this.itemBuilder,
    this.dayLabelBuilder,
    this.horizontalPadding = 16,
    this.shrinkWrap = false,
    this.physics,
  });

  final List<T> items;
  final DateTime Function(T item) dateOf;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String Function(DateTime day)? dayLabelBuilder;

  /// Page margin applied to the whole list (rows no longer stick to the
  /// screen edges).
  final double horizontalPadding;

  /// Set with a [NeverScrollableScrollPhysics] physics when the list lives
  /// inside a parent scroll view (e.g. the cover scaffold's sheet).
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final groups = <({DateTime day, List<T> items})>[];
    for (final item in items) {
      final d = dateOf(item);
      final day = DateTime(d.year, d.month, d.day);
      if (groups.isEmpty || groups.last.day != day) {
        groups.add((day: day, items: []));
      }
      groups.last.items.add(item);
    }
    return ListView.builder(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 8),
      shrinkWrap: shrinkWrap,
      physics: physics,
      itemCount: groups.length,
      itemBuilder: (context, i) => _DayGroup<T>(
        label: (dayLabelBuilder ?? defaultDayLabel)(groups[i].day),
        items: groups[i].items,
        itemBuilder: itemBuilder,
      ),
    );
  }
}

/// Default day label: اليوم / أمس / يوم-شهر عربي.
String defaultDayLabel(DateTime day) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'أمس';
  const months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  return '${day.day} ${months[day.month - 1]}';
}

class _DayGroup<T> extends StatelessWidget {
  const _DayGroup({
    required this.label,
    required this.items,
    required this.itemBuilder,
  });

  final String label;
  final List<T> items;
  final Widget Function(BuildContext context, T item) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: ShapeDecoration(
                color: tokens.surfaceSubtle,
                shape: RaqimRadii.squircle(
                  RaqimRadii.r2,
                  side: BorderSide(color: tokens.borderStructural),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 4,
                    height: 16,
                    decoration: ShapeDecoration(
                      color: tokens.brandText,
                      shape: RaqimRadii.squircle(RaqimRadii.r1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        for (final item in items) itemBuilder(context, item),
        const SizedBox(height: 4),
      ],
    );
  }
}
