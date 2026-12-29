import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/quran_units.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

/// Reusable memorization-page picker (BR-501..513): a paged 604-page map
/// (one view per juz — lazy PageView, only nearby views are built) where
/// multi-unit (split) pages open a unit checklist. Emits selected [QuranUnit]s.
///
/// The sheet mirrors the student "خريطة الحفظ" (B2): a square juz selector +
/// 7-column square page cells with a battery-style fill for partial selection.
class QuranUnitPicker extends StatefulWidget {
  const QuranUnitPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final List<QuranUnit> selected;
  final ValueChanged<List<QuranUnit>> onChanged;

  @override
  State<QuranUnitPicker> createState() => _QuranUnitPickerState();
}

class _QuranUnitPickerState extends State<QuranUnitPicker> {
  String get _summary {
    if (widget.selected.isEmpty) return 'لم تُحدد صفحات';
    final pages = widget.selected.map((u) => u.page).toSet().toList()..sort();
    final names = pages.take(3).map((p) => 'ص$p').join(' · ');
    return '${widget.selected.length} وحدة ($names${pages.length > 3 ? ' …' : ''})';
  }

  Future<void> _open() async {
    final result = await showAppSheet<List<QuranUnit>>(
      context: context,
      maxWidth: 720,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _QuranUnitPickerSheet(initial: widget.selected),
    );
    if (result != null) widget.onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final empty = widget.selected.isEmpty;
    return AppCard(
      onTap: _open,
      color: AppColors.surfaceCard,
      borderColor: AppColors.line2,
      radius: RaqimRadii.r5,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Row(
          children: [
            const RaqimIcon(
              RaqimIcons.book,
              size: 20,
              color: AppColors.greenDeep,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    RaqimType.styleOf(
                      RaqimType.bodyLg,
                      color: empty
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ).copyWith(
                      fontWeight: empty ? FontWeight.w600 : FontWeight.w800,
                      fontFeatures: RaqimType.tabularFigures,
                    ),
              ),
            ),
            const SizedBox(width: 8),
            const RaqimIcon(
              RaqimIcons.grid,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuranUnitPickerSheet extends StatefulWidget {
  const _QuranUnitPickerSheet({required this.initial});

  final List<QuranUnit> initial;

  @override
  State<_QuranUnitPickerSheet> createState() => _QuranUnitPickerSheetState();
}

class _QuranUnitPickerSheetState extends State<_QuranUnitPickerSheet> {
  /// One view per juz (30), using the official Madinah page ranges.
  static const int _viewCount = 30;

  late Set<String> _keys = {
    for (final u in widget.initial) '${u.page}:${u.partIndex}',
  };
  late final PageController _pages = PageController(
    initialPage: _initialView(),
  );
  late int _currentView = _initialView();

  int _initialView() {
    if (widget.initial.isEmpty) return 0;
    final page = widget.initial
        .map((u) => u.page)
        .reduce((a, b) => a < b ? a : b);
    return _viewOfPage(page);
  }

  static int _viewOfPage(int page) => juzOfPage(page) - 1;

  static (int first, int last) _viewRange(int view) => juzPageRange(view + 1);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  List<QuranUnit> get _selectedUnits => quranUnits
      .where((u) => _keys.contains('${u.page}:${u.partIndex}'))
      .toList();

  bool _pageFullySelected(int page) {
    final units = quranUnitsOfPage(page);
    return units.isNotEmpty &&
        units.every((u) => _keys.contains('${u.page}:${u.partIndex}'));
  }

  int _pageSelectedCount(int page) => quranUnitsOfPage(
    page,
  ).where((u) => _keys.contains('${u.page}:${u.partIndex}')).length;

  void _togglePage(int page) {
    final units = quranUnitsOfPage(page);
    setState(() {
      if (_pageFullySelected(page)) {
        for (final u in units) {
          _keys.remove('${u.page}:${u.partIndex}');
        }
      } else {
        for (final u in units) {
          _keys.add('${u.page}:${u.partIndex}');
        }
      }
    });
  }

  Future<void> _openUnits(int page) async {
    final units = quranUnitsOfPage(page);
    final result = await showAppSheet<Set<String>>(
      context: context,
      showDragHandle: true,
      builder: (context) =>
          _UnitChecklist(page: page, units: units, selectedKeys: _keys),
    );
    if (result != null && mounted) {
      setState(() {
        _keys = result;
      });
    }
  }

  void _jumpToView(int view) {
    _pages.animateToPage(
      view,
      duration: RaqimMotion.duration(context, RaqimMotion.t3),
      curve: RaqimMotion.out,
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = _keys.length;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.92,
      builder: (context, controller) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'خريطة الحفظ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(
                  label: '$count وحدة',
                  color: count == 0 ? AppColors.textMuted : AppColors.greenDeep,
                  tone: count == 0
                      ? StatusBadgeTone.neutral
                      : StatusBadgeTone.green,
                ),
                if (count > 0) ...[
                  const SizedBox(width: 4),
                  TextButton(
                    onPressed: () => setState(_keys.clear),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.greenDeep,
                      textStyle: RaqimType.styleOf(RaqimType.buttonSm),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      minimumSize: const Size(40, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('مسح'),
                  ),
                ],
              ],
            ),
          ),
          // Juz quick navigation — same shape as the student map slider.
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              reverse: true,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _viewCount,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final isSelected = i == _currentView;
                return GestureDetector(
                  onTap: () => _jumpToView(i),
                  child: AnimatedScale(
                    scale: isSelected ? 1.0 : 0.9,
                    duration: RaqimMotion.duration(
                      context,
                      RaqimMotion.fadePop,
                    ),
                    curve: RaqimMotion.spring,
                    child: Container(
                      width: 44,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                        color: isSelected
                            ? AppColors.teal
                            : AppColors.surfaceCard,
                        shape: RaqimRadii.squircle(
                          RaqimRadii.r1,
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.teal
                                : AppColors.line2,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                      ),
                      child: Text(
                        '${i + 1}',
                        textDirection: TextDirection.ltr,
                        maxLines: 1,
                        style: RaqimType.styleOf(
                          RaqimType.label,
                          color: isSelected
                              ? RaqimSurface.teal.on
                              : AppColors.textSecondary,
                        ).copyWith(fontFeatures: RaqimType.tabularFigures),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: _viewCount,
              onPageChanged: (view) => setState(() => _currentView = view),
              itemBuilder: (context, view) => _ViewGrid(
                first: _viewRange(view).$1,
                last: _viewRange(view).$2,
                title: 'الجزء ${view + 1}',
                cellBuilder: _cell,
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: AppButton(
                label: 'تم',
                onPressed: () => Navigator.of(context).pop(_selectedUnits),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Page cell shaped like the student map cell (B2): square, page number,
  /// small surah hint and a battery bar showing the selection fraction.
  Widget _cell(BuildContext context, int page) {
    final units = quranUnitsOfPage(page);
    final total = units.length;
    final selected = _pageSelectedCount(page);
    final full = total > 0 && selected == total;
    final partial = !full && selected > 0;
    final progress = total == 0 ? 0.0 : selected / total;

    // Flat identity states: memorized = greenDeep (+white), in-progress =
    // amberTint (+rewardText), remaining = soft (+ink2).
    final bg = full
        ? AppColors.greenDeep
        : (partial ? AppColors.amberTint : AppColors.soft);
    final fg = full
        ? RaqimSurface.greenDeep.on
        : (partial ? AppColors.rewardText : AppColors.textSecondary);
    final border = full
        ? AppColors.greenDeep
        : (partial ? AppColors.reward : AppColors.line2);
    final shape = RaqimRadii.squircle(
      RaqimRadii.r1,
      side: BorderSide(color: border, width: full ? 2 : (partial ? 1.5 : 1)),
    );

    return Material(
      color: bg,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => total > 1 ? _openUnits(page) : _togglePage(page),
        customBorder: shape,
        child: Stack(
          children: [
            // Battery-style fill: selected units fraction.
            if (partial)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 4,
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: progress,
                  child: Container(height: 4, color: AppColors.reward),
                ),
              ),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$page',
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                      style: RaqimType.styleOf(RaqimType.bodySm, color: fg)
                          .copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: RaqimType.tabularFigures,
                          ),
                    ),
                    if (total > 1)
                      Text(
                        '$total سور',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.micro,
                          color: partial ? AppColors.rewardText : fg,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One lazily-built page of the map: a square grid of [first..last] shaped
/// like the student map (7 columns like a mushaf page line).
class _ViewGrid extends StatelessWidget {
  const _ViewGrid({
    required this.first,
    required this.last,
    required this.title,
    required this.cellBuilder,
  });

  final int first;
  final int last;
  final String title;
  final Widget Function(BuildContext context, int page) cellBuilder;

  @override
  Widget build(BuildContext context) {
    final count = last - first + 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.teal,
              fontFeatures: RaqimType.tabularFigures,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 900
                    ? 10
                    : constraints.maxWidth >= 550
                    ? 7
                    : 5;
                return GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: count,
                  itemBuilder: (context, i) => cellBuilder(context, first + i),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UnitChecklist extends StatefulWidget {
  const _UnitChecklist({
    required this.page,
    required this.units,
    required this.selectedKeys,
  });

  final int page;
  final List<QuranUnit> units;
  final Set<String> selectedKeys;

  @override
  State<_UnitChecklist> createState() => _UnitChecklistState();
}

class _UnitChecklistState extends State<_UnitChecklist> {
  final Set<String> _keys = {};

  String _key(QuranUnit u) => '${u.page}:${u.partIndex}';

  @override
  void initState() {
    super.initState();
    _keys.addAll(widget.selectedKeys);
  }

  void _setChecked(QuranUnit u, bool checked) {
    setState(() {
      if (checked) {
        _keys.add(_key(u));
      } else {
        _keys.remove(_key(u));
      }
    });
  }

  void _setAll(bool checked) {
    setState(() {
      for (final u in widget.units) {
        if (checked) {
          _keys.add(_key(u));
        } else {
          _keys.remove(_key(u));
        }
      }
    });
  }

  Widget _row({
    required String label,
    required bool checked,
    required VoidCallback onTap,
  }) {
    final shape = RaqimRadii.squircle(
      RaqimRadii.r5,
      side: BorderSide(
        color: checked ? AppColors.brandBorder : AppColors.line2,
      ),
    );
    return Material(
      color: checked ? AppColors.greenTint : AppColors.surfaceCard,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: RaqimType.styleOf(
                    RaqimType.bodyLg,
                    color: checked
                        ? AppColors.greenDeep
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              RaqimIcon(
                checked ? RaqimIcons.checkCircle : RaqimIcons.ring,
                size: 22,
                color: checked ? AppColors.greenDeep : AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allChecked = widget.units.every((u) => _keys.contains(_key(u)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'صفحة ${widget.page} — ${widget.units.length} وحدات',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontFeatures: RaqimType.tabularFigures,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'هذه الصفحة تضم أكثر من سورة. اختر الوحدات المطلوبة.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          _row(
            label: 'تحديد الكل',
            checked: allChecked,
            onTap: () => _setAll(!allChecked),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < widget.units.length; i++) ...[
            _row(
              label:
                  '${widget.units[i].surah} — الوحدة ${widget.units[i].partIndex}',
              checked: _keys.contains(_key(widget.units[i])),
              onTap: () => _setChecked(
                widget.units[i],
                !_keys.contains(_key(widget.units[i])),
              ),
            ),
            if (i < widget.units.length - 1) const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
          AppButton(
            label: 'تم',
            onPressed: () => Navigator.of(context).pop(_keys),
          ),
        ],
      ),
    );
  }
}
