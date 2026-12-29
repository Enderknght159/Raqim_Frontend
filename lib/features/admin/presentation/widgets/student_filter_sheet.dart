import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/search_picker_field.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/admin_capabilities.dart';
import '../../domain/admin_models.dart';
import '../../domain/student_filters.dart';

/// Staged student filter sheet: quick chips first, advanced fields collapsed.
///
/// [showCounters] defaults to [AdminCapabilities.current.studentCounters]; the
/// screen overrides it with “counters actually arrived” so a new server can be
/// used before the flag flips, and an old server keeps the honest
/// «غير متاحة بعد» note. When false every counter control is omitted (never
/// disabled zeros).
/// Returns the applied [StudentFilter] (sort included) or `null`.
Future<StudentFilter?> showStudentFilterSheet(
  BuildContext context, {
  required StudentFilter filter,
  required List<AdminTeamRow> teams,
  bool? showCounters,
}) {
  final counters = showCounters ?? AdminCapabilities.current.studentCounters;
  return showAppSheet<StudentFilter>(
    context: context,
    maxWidth: 560,
    builder: (context) => _StudentFilterSheet(
      filter: filter,
      teams: teams,
      showCounters: counters,
    ),
  );
}

class _StudentFilterSheet extends StatefulWidget {
  const _StudentFilterSheet({
    required this.filter,
    required this.teams,
    required this.showCounters,
  });

  final StudentFilter filter;
  final List<AdminTeamRow> teams;
  final bool showCounters;

  @override
  State<_StudentFilterSheet> createState() => _StudentFilterSheetState();
}

/// One option of the team picker: all teams, a named team, or «بلا حلقة».
class _TeamChoice {
  const _TeamChoice({this.id, required this.label, this.noTeam = false});

  final int? id;
  final String label;
  final bool noTeam;
}

class _StudentFilterSheetState extends State<_StudentFilterSheet> {
  late StudentFilter _draft = widget.filter;
  late final int _minYear;
  late final int _maxYear;
  late final List<_TeamChoice> _teamChoices;
  bool _advanced = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().year;
    _minYear = widget.filter.yearFrom != null && widget.filter.yearFrom! < 1980
        ? widget.filter.yearFrom!
        : 1980;
    _maxYear = widget.filter.yearTo != null && widget.filter.yearTo! > now
        ? widget.filter.yearTo!
        : now;
    _teamChoices = [
      const _TeamChoice(label: 'كل الحلقات'),
      for (final team in widget.teams)
        _TeamChoice(id: team.id, label: team.name),
      const _TeamChoice(label: 'بلا حلقة', noTeam: true),
    ];
  }

  _TeamChoice get _teamValue {
    if (_draft.noTeam) return _teamChoices.last;
    final id = _draft.teamId;
    if (id == null) return _teamChoices.first;
    for (final choice in _teamChoices) {
      if (choice.id == id) return choice;
    }
    return _teamChoices.first;
  }

  void _update(StudentFilter next) => setState(() => _draft = next);

  void _resetFacets() =>
      _update(StudentFilter(query: _draft.query, sort: _draft.sort));

  void _toggleNoTeam() {
    if (_draft.noTeam) {
      _update(_draft.copyWith(noTeam: false));
    } else {
      _update(_draft.copyWith(noTeam: true, clearTeam: true));
    }
  }

  void _toggleDisabled() => _update(
    _draft.active == false
        ? _draft.copyWith(clearActive: true)
        : _draft.copyWith(active: false),
  );

  void _selectTeamChoice(_TeamChoice choice) {
    if (choice.noTeam) {
      _update(_draft.copyWith(noTeam: true, clearTeam: true));
    } else if (choice.id == null) {
      _update(_draft.copyWith(noTeam: false, clearTeam: true));
    } else {
      _update(_draft.copyWith(teamId: choice.id, noTeam: false));
    }
  }

  void _setActive(bool? value) => _update(
    value == null
        ? _draft.copyWith(clearActive: true)
        : _draft.copyWith(active: value),
  );

  void _setYearRange(RangeValues values) {
    final from = values.start.round();
    final to = values.end.round();
    if (from <= _minYear && to >= _maxYear) {
      _update(_draft.copyWith(clearYear: true));
    } else {
      _update(_draft.copyWith(yearFrom: from, yearTo: to));
    }
  }

  void _setMinPages(int? value) =>
      _update(_draft.copyWith(minPages: value, clearMinPages: value == null));

  void _setMinSessions(int? value) => _update(
    _draft.copyWith(minSessions: value, clearMinSessions: value == null),
  );

  void _setMinTestedJuz(int? value) => _update(
    _draft.copyWith(minTestedJuz: value, clearMinTestedJuz: value == null),
  );

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final count = _draft.activeCount;
    final yearValues = RangeValues(
      (_draft.yearFrom ?? _minYear).toDouble().clamp(
        _minYear.toDouble(),
        _maxYear.toDouble(),
      ),
      (_draft.yearTo ?? _maxYear).toDouble().clamp(
        _minYear.toDouble(),
        _maxYear.toDouble(),
      ),
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.86,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                'تصفية الطلاب',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: RaqimType.styleOf(
                                  RaqimType.h3,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(width: 8),
                              StatusBadge(label: '$count', color: tokens.brand),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('student-filter-close'),
                        tooltip: 'إغلاق',
                        icon: const RaqimIcon(
                          RaqimIcons.close,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      20,
                      4,
                      20,
                      12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _choice(
                              key: const Key('student-filter-quick-all'),
                              label: 'الكل',
                              selected: count == 0,
                              onTap: _resetFacets,
                            ),
                            _choice(
                              key: const Key('student-filter-quick-no-team'),
                              label: 'بلا حلقة',
                              selected: _draft.noTeam,
                              onTap: _toggleNoTeam,
                            ),
                            _choice(
                              key: const Key('student-filter-quick-disabled'),
                              label: 'معطّل',
                              selected: _draft.active == false,
                              onTap: _toggleDisabled,
                              warning: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Material(
                          color: AppColors.surfaceCard,
                          shape: RaqimRadii.squircle(
                            RaqimRadii.r1,
                            side: const BorderSide(color: AppColors.line2),
                          ),
                          child: InkWell(
                            key: const Key('student-filter-advanced-toggle'),
                            customBorder: RaqimRadii.squircle(RaqimRadii.r1),
                            onTap: () => setState(() => _advanced = !_advanced),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    const RaqimIcon(
                                      RaqimIcons.sliders,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'فلاتر متقدمة',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: RaqimType.styleOf(
                                          RaqimType.buttonSm,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      _advanced
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                      size: 20,
                                      color: AppColors.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_advanced) ...[
                          _label('الحلقة'),
                          SearchPickerField<_TeamChoice>(
                            key: const Key('student-filter-team-picker'),
                            items: _teamChoices,
                            label: 'كل الحلقات',
                            titleBuilder: (choice) => choice.label,
                            subtitleBuilder: (_) => null,
                            value: _teamValue,
                            onChanged: _selectTeamChoice,
                            emptyLabel: 'لا حلقات',
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(child: _label('سنة الميلاد')),
                              if (_draft.yearFrom != null ||
                                  _draft.yearTo != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: TextButton(
                                    key: const Key('student-filter-year-any'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.teal,
                                      textStyle: RaqimType.styleOf(
                                        RaqimType.buttonSm,
                                        color: AppColors.teal,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                    ),
                                    onPressed: () => _update(
                                      _draft.copyWith(clearYear: true),
                                    ),
                                    child: const Text('أي سنة'),
                                  ),
                                ),
                            ],
                          ),
                          RangeSlider(
                            values: yearValues,
                            min: _minYear.toDouble(),
                            max: _maxYear.toDouble(),
                            divisions: _maxYear - _minYear,
                            labels: RangeLabels(
                              '${yearValues.start.round()}',
                              '${yearValues.end.round()}',
                            ),
                            onChanged: _setYearRange,
                          ),
                          Text(
                            _draft.yearFrom == null && _draft.yearTo == null
                                ? 'أي سنة'
                                : '${yearValues.start.round()} – '
                                      '${yearValues.end.round()}',
                            style: RaqimType.styleOf(
                              RaqimType.bodySm,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _label('الحالة'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _choice(
                                key: const Key('student-filter-status-any'),
                                label: 'الكل',
                                selected: _draft.active == null,
                                onTap: () => _setActive(null),
                              ),
                              _choice(
                                key: const Key('student-filter-status-active'),
                                label: 'نشط',
                                selected: _draft.active == true,
                                onTap: () => _setActive(true),
                              ),
                              _choice(
                                key: const Key(
                                  'student-filter-status-inactive',
                                ),
                                label: 'معطّل',
                                selected: _draft.active == false,
                                onTap: () => _setActive(false),
                                warning: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (widget.showCounters) ...[
                            _label('المؤشرات (الحد الأدنى)'),
                            _counterField(
                              id: 'pages',
                              label: 'الصفحات المحفوظة',
                              value: _draft.minPages,
                              onChanged: _setMinPages,
                            ),
                            _counterField(
                              id: 'attendance',
                              label: 'الجلسات المحضورة',
                              value: _draft.minSessions,
                              onChanged: _setMinSessions,
                            ),
                            _counterField(
                              id: 'juz',
                              label: 'الأجزاء المختبرة',
                              value: _draft.minTestedJuz,
                              onChanged: _setMinTestedJuz,
                            ),
                          ] else
                            Text(
                              'فلاتر الصفحات والجلسات والأجزاء غير متاحة بعد.',
                              style: RaqimType.styleOf(
                                RaqimType.bodySm,
                                color: AppColors.textMuted,
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
                Container(
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceCard,
                    border: Border(
                      top: BorderSide(color: AppColors.borderStructural),
                    ),
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 20, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          key: const Key('student-filter-reset'),
                          label: 'إعادة تعيين',
                          variant: AppButtonVariant.secondary,
                          onPressed: _resetFacets,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: AppButton(
                          key: const Key('student-filter-apply'),
                          label: count > 0 ? 'تطبيق ($count)' : 'تطبيق',
                          variant: AppButtonVariant.success,
                          onPressed: () => Navigator.of(context).pop(_draft),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Minimum-counter field. Empty renders the «أي» hint (no minimum) and never
  /// a fake 0; the clear icon removes the minimum explicitly.
  Widget _counterField({
    required String id,
    required String label,
    required int? value,
    required ValueChanged<int?> onChanged,
  }) {
    return Padding(
      key: Key('student-filter-counter-$id'),
      padding: const EdgeInsets.only(bottom: 10),
      child: _MinValueField(
        fieldKey: Key('student-filter-counter-$id-field'),
        clearKey: Key('student-filter-counter-$id-clear'),
        label: label,
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: RaqimType.styleOf(
          RaqimType.label,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _choice({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    bool warning = false,
  }) {
    return AppChip(
      key: key,
      label: label,
      selected: selected,
      tone: selected && warning ? ChipTone.amber : null,
      iconName: selected ? RaqimIcons.checkCircle : null,
      onTap: onTap,
    );
  }
}

/// Numeric minimum field: blank = no minimum, digits only, clearable.
class _MinValueField extends StatefulWidget {
  const _MinValueField({
    required this.fieldKey,
    required this.clearKey,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Key fieldKey;
  final Key clearKey;
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  State<_MinValueField> createState() => _MinValueFieldState();
}

class _MinValueFieldState extends State<_MinValueField> {
  late final TextEditingController _controller = TextEditingController(
    text: _text(widget.value),
  );

  static String _text(int? value) => value == null ? '' : '$value';

  @override
  void didUpdateWidget(covariant _MinValueField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _text(widget.value);
    if (_controller.text != next) {
      _controller.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _commit(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      widget.onChanged(null);
      return;
    }
    final parsed = int.tryParse(trimmed);
    widget.onChanged(parsed == null || parsed <= 0 ? null : parsed);
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: widget.fieldKey,
      controller: _controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: 'أي',
        isDense: true,
        suffixIcon: widget.value == null
            ? null
            : IconButton(
                key: widget.clearKey,
                tooltip: 'مسح',
                icon: const Icon(
                  Icons.close,
                  size: 18,
                  color: AppColors.textMuted,
                ),
                onPressed: () {
                  _controller.clear();
                  widget.onChanged(null);
                },
              ),
      ),
      onChanged: _commit,
    );
  }
}
