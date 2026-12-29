import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_dock_scope.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/raqim_toast.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shared/mode_switcher.dart';
import '../../../../shared/permissions.dart';
import '../../../admin/data/admin_repository.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_shell.dart';
import '../../../admin/presentation/widgets/selection_action_bar.dart';
import '../../../admin/presentation/widgets/student_selection.dart';
import '../../../barcodes/domain/barcode_student.dart';
import '../../../barcodes/presentation/barcode_export_sheet.dart';
import '../../../whatsapp/presentation/sheets/custom_message_sheet.dart';
import '../../../whatsapp/presentation/sheets/student_phones_sheet.dart';
import '../../data/teacher_roster_service.dart';
import '../../domain/teacher_models.dart';
import '../teacher_navigation.dart';

/// C3 — طلابي (teacher root tab, prototype `c3-students`).
///
/// The prototype frame: green cover (height 306) with the «طلابي» greeting,
/// ONE meta line (team names with counts) and the waving `wave-book`
/// character, then the rounded sheet with search + scan, team filter chips,
/// the alphabetical count row and the lazy roster. The no-results empty state
/// carries the `think` character, exactly like the prototype.
///
/// The page has a single data source (the teacher roster), so it is exactly
/// one [AsyncSection] (`teacher-students-roster`) that owns the filter chips,
/// the result count and the list; loading and errors render inside the same
/// cover frame. The search field lives in the sheet header, is interactive
/// from the first frame and keeps its text while the roster revalidates.
class TeacherStudentsScreen extends StatefulWidget {
  const TeacherStudentsScreen({super.key});

  @override
  State<TeacherStudentsScreen> createState() => _TeacherStudentsScreenState();
}

class _TeacherStudentsScreenState extends State<TeacherStudentsScreen> {
  final _search = TextEditingController();
  int? _teamFilter;

  /// Multi-select over the visible roster; keyed by student id so a search or
  /// team filter never drops a hidden pick.
  final _selection = StudentSelectionController();

  /// Bumped by pull-to-refresh; the section keeps painting its cached roster.
  int _revision = 0;

  AdminRepository get _repo => AdminRepositoryScope.of(context);

  @override
  void initState() {
    super.initState();
    _selection.addListener(_onSelectionChanged);
  }

  void _onSelectionChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _selection
      ..removeListener(_onSelectionChanged)
      ..dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _revision++);
  }

  List<TeacherRosterEntry> _visible(List<TeacherRosterEntry> roster) {
    return roster
        .where((entry) => entry.matchesTeam(_teamFilter))
        .where((entry) => entry.matchesQuery(_search.text))
        .toList();
  }

  List<({int id, String name})> _teams(List<TeacherRosterEntry> roster) {
    final byId = <int, String>{};
    for (final entry in roster) {
      for (final team in entry.teams) {
        byId[team.id] = team.name;
      }
    }
    final items = byId.entries.map((e) => (id: e.key, name: e.value)).toList();
    items.sort((a, b) => a.name.compareTo(b.name));
    return items;
  }

  void _showScanHint() {
    RaqimToast.show(context, 'المسح متاح من شاشة الجلسة (تسجيل الحضور)');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back cancels the current selection before it leaves the roster.
      canPop: !_selection.active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selection.active) _selection.end();
      },
      child: AsyncSection<List<TeacherRosterEntry>>(
        cacheKey: 'teacher-students-roster',
        revision: _revision,
        skeleton: _frame(context, slivers: _loadingSlivers()),
        errorBuilder: (context, retry) =>
            _frame(context, slivers: _errorSlivers(retry)),
        load: () => TeacherRosterService(_repo).load(),
        builder: _body,
      ),
    );
  }

  /// The prototype frame: green cover, floating bar actions, dock on compact
  /// and the pull-to-refresh scroll that hosts every sheet sliver.
  Widget _frame(
    BuildContext context, {
    required List<Widget> slivers,
    List<TeacherRosterEntry>? roster,
  }) {
    final compact = ResponsiveScope.of(context).isCompact;
    final hostedDock = compact && RaqimDockHost.isHosted(context);
    return RaqimCoverScaffold(
      coverHeight: 306,
      backdrop: RaqimBackdropVariant.green,
      title: 'طلابي',
      actions: [
        const ModeSwitcher(),
        RaqimBarButton(
          iconName: RaqimIcons.calendarCheck,
          tooltip: 'اليوم',
          onTap: () => context.go('/teacher/today'),
        ),
        RaqimBarAvatar(
          label: 'م',
          tooltip: 'حسابي',
          onTap: () => context.go('/teacher/account'),
        ),
      ],
      cover: _StudentsCover(roster: roster),
      onRefresh: _refresh,
      bottomBar: _bottomBar(context, compact, hostedDock),
      reserveDock: hostedDock,
      slivers: slivers,
    );
  }

  /// The multi-select action bar (when it has anything to show) above the
  /// dock on compact windows.
  Widget? _bottomBar(BuildContext context, bool compact, bool hostedDock) {
    final bar = _selectionBar(context);
    // When the shell hosts the dock, only the selection bar is local and the
    // scaffold lifts it above the hosted dock lane.
    final dock = compact && !hostedDock
        ? const TeacherDock(selectedIndex: 1)
        : null;
    if (bar == null) return dock;
    if (dock == null) return bar;
    return Column(mainAxisSize: MainAxisSize.min, children: [bar, dock]);
  }

  List<Widget> _loadingSlivers() => [
    const SliverToBoxAdapter(child: ConnectivityBanner()),
    SliverToBoxAdapter(child: _header()),
    const SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(top: 26),
        child: Column(
          children: [
            AppLoadingView(compact: true),
            SizedBox(height: 20),
            Skeleton(width: 180, height: 24, radius: 999),
            SizedBox(height: 12),
            SectionSkeleton(height: 56, lines: 2),
            SizedBox(height: 8),
            SectionSkeleton(height: 56, lines: 2),
          ],
        ),
      ),
    ),
  ];

  List<Widget> _errorSlivers(VoidCallback retry) => [
    const SliverToBoxAdapter(child: ConnectivityBanner()),
    SliverToBoxAdapter(child: _header()),
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 24),
        child: SectionError(onRetry: retry),
      ),
    ),
  ];

  /// Sheet header: search + scan row, the team filter chips and the footer
  /// (selection header or count + alphabetical note + «تحديد»).
  Widget _header({
    List<({int id, String name})> teams = const <({int id, String name})>[],
    Widget? footer,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'ابحث بالاسم أو المعرّف أو الباركود',
                  prefixIcon: const RaqimIcon(
                    RaqimIcons.search,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'مسح',
                          onPressed: () {
                            _search.clear();
                            setState(() {});
                          },
                          icon: const RaqimIcon(
                            RaqimIcons.close,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _ScanButton(onTap: _showScanHint),
          ],
        ),
        if (teams.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AppChip(
                label: 'الكل',
                selected: _teamFilter == null,
                onTap: () => setState(() => _teamFilter = null),
              ),
              for (final team in teams)
                AppChip(
                  label: team.name,
                  iconName: RaqimIcons.team,
                  selected: _teamFilter == team.id,
                  onTap: () => setState(() => _teamFilter = team.id),
                ),
            ],
          ),
        ],
        if (footer != null) ...[const SizedBox(height: 8), footer],
      ],
    );
  }

  Widget _body(BuildContext context, List<TeacherRosterEntry> roster) {
    return _frame(
      context,
      slivers: _dataSlivers(context, roster),
      roster: roster,
    );
  }

  List<Widget> _dataSlivers(
    BuildContext context,
    List<TeacherRosterEntry> roster,
  ) {
    final teams = _teams(roster);
    final visible = _visible(roster);
    final visibleRows = [for (final entry in visible) entry.student];
    final query = _search.text.trim();
    ({int id, String name})? selectedTeam;
    for (final team in teams) {
      if (team.id == _teamFilter) selectedTeam = team;
    }
    final countLabel = selectedTeam == null
        ? '${formatNumber(visible.length)} طالبًا'
        : '${formatNumber(visible.length)} طالبًا · ${selectedTeam.name}';

    final footer = _selection.active
        ? Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: StudentSelectionHeader(
              controller: _selection,
              visible: visibleRows,
            ),
          )
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: RaqimFadePop(
                    key: ValueKey(
                      'teacher-count-$query-${selectedTeam?.id ?? 'all'}-'
                      '${visible.length}',
                    ),
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      countLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.label,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                const _SortNote(),
                if (visible.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  TextButton(
                    key: const Key('teacher-select-toggle'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.greenDeep,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _enterSelection(visibleRows),
                    child: const Text('تحديد'),
                  ),
                ],
              ],
            ),
          );

    return [
      const SliverToBoxAdapter(child: ConnectivityBanner()),
      SliverToBoxAdapter(
        child: _header(teams: teams, footer: footer),
      ),
      if (roster.isEmpty)
        const SliverToBoxAdapter(
          child: _ScrollableEmpty(
            title: 'لا حلقات مرتبطة بك',
            message: 'تواصل مع إدارة المسجد لتعيين حلقاتك.',
            icon: Icons.groups_outlined,
          ),
        )
      else if (visible.isEmpty)
        SliverToBoxAdapter(
          child: _ScrollableEmpty(
            title: query.isEmpty ? 'لا نتائج' : 'لا طالب بهذا الاسم',
            message: query.isEmpty
                ? 'جرّب اسمًا آخر أو غيّر فلتر الحلقة.'
                : 'جرّب كتابة جزء من الاسم أو رقم الطالب.',
            icon: Icons.search_off,
            character: true,
          ),
        )
      else ...[
        SliverList.builder(
          itemCount: visible.length,
          itemBuilder: (context, index) {
            final entry = visible[index];
            final selecting = _selection.active;
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == visible.length - 1 ? 0 : 8,
              ),
              child: RaqimReveal(
                index: index,
                child: _StudentCard(
                  entry: entry,
                  selecting: selecting,
                  selected: _selection.contains(entry.student.id),
                  onTap: selecting
                      ? () => _selection.toggle(entry.student.id, entry.student)
                      : () => context.push(
                          '/teacher/students/${entry.student.id}',
                        ),
                  onLongPress: selecting
                      ? () {}
                      : () => _selection.begin(entry.student.id, entry.student),
                ),
              ),
            );
          },
        ),
        if (_selectionBar(context) != null)
          const SliverToBoxAdapter(child: SizedBox(height: 56)),
      ],
    ];
  }

  /// «تحديد» is a mode switch, not a select-all; long-press enters with one row.
  void _enterSelection(List<AdminStudentRow> visible) {
    if (_selection.active || visible.isEmpty) return;
    final first = visible.first;
    _selection
      ..begin(first.id, first)
      ..deselect(first.id);
  }

  Widget? _selectionBar(BuildContext context) {
    if (!_selection.active || _selection.count == 0) return null;
    final canBarcode = hasAnyAbility(context, const ['barcodeExport']);
    final canMessage = hasAnyAbility(context, const ['messagesExport']);
    if (!canBarcode && !canMessage) return null;
    return SelectionActionBar(
      barcode: canBarcode
          ? SelectionAction(
              label: 'باركود',
              icon: Icons.qr_code_2,
              onPressed: _exportSelectedBarcodes,
            )
          : null,
      message: canMessage
          ? SelectionAction(
              label: 'رسالة',
              icon: Icons.chat_bubble_outline,
              onPressed: _showSelectedPhones,
            )
          : null,
      more: [
        if (canMessage)
          SelectionAction(
            label: 'رسالة مخصصة',
            subtitle: 'اكتب نصًا وأرسله للمحددين',
            icon: Icons.edit_note,
            onPressed: _messageSelected,
          ),
      ],
    );
  }

  Future<void> _exportSelectedBarcodes() async {
    final rows = _selection.selectedRows;
    if (rows.isEmpty) return;
    final repo = AdminRepositoryScope.of(context);
    try {
      final missing = [
        for (final row in rows)
          if (!row.hasBarcode) row.id,
      ];
      final codes = missing.isEmpty
          ? const <int, String>{}
          : await repo.barcodesFor(missing);
      if (!mounted) return;
      await showBarcodeExportSheet(
        context,
        title: 'الطلاب المحددون',
        students: [
          for (final row in rows)
            BarcodeStudent(
              id: row.id,
              name: row.name,
              code: row.hasBarcode ? row.barcode : (codes[row.id] ?? ''),
            ),
        ],
      );
    } catch (_) {
      if (!mounted) return;
      RaqimToast.show(context, 'تعذّر تحميل باركودات المحددين');
    }
  }

  Future<void> _showSelectedPhones() async {
    final rows = _selection.selectedRows;
    if (rows.isEmpty) return;
    await showStudentPhonesSheet(
      context,
      AdminRepositoryScope.of(context),
      rows,
    );
  }

  Future<void> _messageSelected() async {
    final rows = _selection.selectedRows;
    if (rows.isEmpty) return;
    await showCustomMessageSheet(
      context,
      repository: AdminRepositoryScope.of(context),
      students: rows,
      scopeLabel: 'طلابي',
    );
  }
}

/// Cover content for `c3-students`: «طلابي» greeting with ONE meta line (team
/// names with their student counts, or the prototype pair before the roster
/// arrives) and the `wave-book` character in the start lane. No kicker,
/// chips or end character.
class _StudentsCover extends StatelessWidget {
  const _StudentsCover({this.roster});

  final List<TeacherRosterEntry>? roster;

  /// Wave-book slot width; the greeting reserves this lane so the text never
  /// collides with the character on the left.
  static const double charWidth = 134;

  static const String _fallbackMeta = 'حلقة الصفوة: 18 · حلقة الإتقان: 12';

  String _meta() {
    final data = roster;
    if (data == null) return _fallbackMeta;
    final names = <int, String>{};
    final counts = <int, int>{};
    for (final entry in data) {
      for (final team in entry.teams) {
        names[team.id] = team.name;
        counts[team.id] = (counts[team.id] ?? 0) + 1;
      }
    }
    final items = [
      for (final e in names.entries) (name: e.value, count: counts[e.key] ?? 0),
    ];
    items.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : a.name.compareTo(b.name);
    });
    if (items.isEmpty) return 'طلابي';
    return [
      for (final item in items.take(2))
        '${item.name}: ${formatNumber(item.count)}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              topInset + kRaqimCoverTopGap,
              18,
              30,
            ),
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: RaqimCoverHello(
                endReserve: charWidth,
                title: 'طلابي',
                subtitle: _meta(),
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.waveBook,
          width: charWidth,
          bottom: 30,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

/// Prototype `.r-iconbtn.tint` scan shortcut beside the search field.
class _ScanButton extends StatelessWidget {
  const _ScanButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(RaqimRadii.r2);
    return Tooltip(
      message: 'مسح الباركود',
      child: Material(
        color: AppColors.greenTint,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: RaqimIcon(
                RaqimIcons.scan,
                size: 21,
                color: AppColors.greenDeep,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Prototype `.chip-note` alphabetical sort note.
class _SortNote extends StatelessWidget {
  const _SortNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const RaqimIcon(
          RaqimIcons.sort,
          size: 13,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: 4),
        Text(
          'أبجديًا',
          maxLines: 1,
          softWrap: false,
          style: RaqimType.styleOf(
            RaqimType.caption,
            color: AppColors.textSecondary,
          ).copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// Empty state laid out inside the sheet slivers, so pull-to-refresh keeps
/// working (and a short viewport never overflows). With [character] it mirrors
/// the prototype `.pa-empty`: the `think` character beside the message.
class _ScrollableEmpty extends StatelessWidget {
  const _ScrollableEmpty({
    required this.title,
    required this.message,
    required this.icon,
    this.character = false,
  });

  final String title;
  final String message;
  final IconData icon;
  final bool character;

  @override
  Widget build(BuildContext context) {
    if (!character) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: EmptyState(title: title, message: message, icon: icon),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 86, bottom: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 24),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
          const RaqimCoverCharacter(
            pose: RaqimPose.think,
            size: RaqimCoverCharSize.sm,
            atEnd: true,
            width: 96,
            motion: RaqimCharacterMotion.bob,
            semanticLabel: 'لا نتائج',
          ),
        ],
      ),
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({
    required this.entry,
    required this.onTap,
    this.onLongPress,
    this.selecting = false,
    this.selected = false,
  });

  final TeacherRosterEntry entry;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selecting;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final trimmed = entry.student.name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first;
    final (avatarBg, avatarFg) = _avatarTone(entry.student.id);
    return AppCard(
      onTap: onTap,
      onLongPress: onLongPress,
      color: selected ? AppColors.greenTint : null,
      borderColor: selected ? AppColors.brandBorder : AppColors.line2,
      radius: RaqimRadii.r5,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          if (selecting) ...[
            SizedBox(
              width: 32,
              height: 44,
              child: Checkbox(
                key: ValueKey('teacher-student-check-${entry.student.id}'),
                value: selected,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (_) => onTap(),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: avatarBg,
              shape: RaqimRadii.squircle(RaqimRadii.r1),
            ),
            child: Text(
              initial,
              maxLines: 1,
              style: RaqimType.styleOf(RaqimType.title, color: avatarFg),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.student.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    entry.typeNames,
                    entry.teamNames,
                  ].where((s) => s.trim().isNotEmpty).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!selecting) ...[
            if (!entry.canWriteAnything)
              const Tooltip(
                message: 'قراءة فقط',
                child: RaqimIcon(
                  RaqimIcons.lock,
                  size: 16,
                  color: AppColors.textMuted,
                ),
              ),
            const RaqimIcon(
              RaqimIcons.chevLeft,
              size: 20,
              color: AppColors.textMuted,
            ),
          ],
        ],
      ),
    );
  }
}

/// Deterministic opaque squircle avatar tints — dark-hue initial on a tint
/// (never white on a tint, never alpha).
(Color bg, Color fg) _avatarTone(int seed) {
  const pairs = [
    (AppColors.greenTint, AppColors.greenDeep),
    (AppColors.tealTint, AppColors.teal),
    (AppColors.amberTint, AppColors.rewardText),
    (AppColors.soft, AppColors.textSecondary),
  ];
  return pairs[seed.abs() % pairs.length];
}
