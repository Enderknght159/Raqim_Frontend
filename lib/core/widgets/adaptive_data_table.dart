import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_radii.dart';
import 'responsive_scope.dart';

/// Switches between a dense [DataTable] and the mobile card/list rendering.
///
/// Tables are only used when [ResponsiveData.showTables] is true (tablet or
/// web), so phone landscape never gets a cramped table.
class AdaptiveDataTable extends StatelessWidget {
  const AdaptiveDataTable({
    super.key,
    required this.table,
    required this.cards,
    this.forceTable = false,
    this.onRowLongPress,
    this.tableRowCount = 0,
    this.tableHeaderHeight = 0,
    this.tableRowHeight = 56,
  });

  final Widget table;
  final Widget cards;
  final bool forceTable;

  /// Optional long-press hook for the dense table side. The row index is
  /// derived from the press position using [tableHeaderHeight] and
  /// [tableRowHeight]; omit it for interactive tables.
  final void Function(int index)? onRowLongPress;
  final int tableRowCount;
  final double tableHeaderHeight;
  final double tableRowHeight;

  @override
  Widget build(BuildContext context) {
    final data = ResponsiveScope.of(context);
    final useTable = forceTable || data.showTables;
    if (!useTable) return cards;
    if (onRowLongPress == null || tableRowCount <= 0) return table;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (details) {
        final y = details.localPosition.dy - tableHeaderHeight;
        if (y < 0) return;
        final index = y ~/ tableRowHeight;
        if (index >= 0 && index < tableRowCount) {
          onRowLongPress!(index);
        }
      },
      child: table,
    );
  }
}

/// Standard Raqim data table: flat paper surface (identity squircle radius
/// [RaqimRadii.r5] = 33.6, hairline border, no shadow), RTL-friendly, with
/// optional horizontal scrolling for genuinely dense admin tables.
class AppDataTable extends StatelessWidget {
  const AppDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.emptyLabel = 'لا بيانات',
    this.horizontalScroll = true,
    this.minWidth,
  });

  final List<DataColumn> columns;
  final List<DataRow> rows;
  final String emptyLabel;
  final bool horizontalScroll;
  final double? minWidth;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            emptyLabel,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
          ),
        ),
      );
    }

    final table = DataTable(
      columns: columns,
      rows: rows,
      horizontalMargin: 0,
      columnSpacing: 24,
      headingRowHeight: 44,
      dataRowMinHeight: 48,
      dataRowMaxHeight: 64,
      headingRowColor: const WidgetStatePropertyAll(AppColors.soft),
      headingTextStyle: textTheme.labelLarge?.copyWith(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w800,
      ),
      dataTextStyle: textTheme.bodyMedium?.copyWith(
        color: AppColors.ink,
        fontWeight: FontWeight.w600,
      ),
      dividerThickness: 1,
      border: TableBorder(
        horizontalInside: BorderSide(color: AppColors.borderStructural),
      ),
      showCheckboxColumn: false,
    );

    final Widget sized = horizontalScroll
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: minWidth ?? 0),
              child: table,
            ),
          )
        : SizedBox(width: minWidth, child: table);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shape: RaqimRadii.squircle(
          RaqimRadii.r5,
          side: BorderSide(color: AppColors.borderStructural),
        ),
      ),
      child: sized,
    );
  }
}
