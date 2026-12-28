import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/permissions.dart';
import '../../data/admin_refresh.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import '../widgets/selection_action_bar.dart';
import '../widgets/student_selection.dart';
import '../widgets/student_tile.dart';
import '../widgets/team_manager_sheet.dart';
import 'package:raqim/features/barcodes/domain/barcode_student.dart';
import 'package:raqim/features/barcodes/presentation/barcode_export_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/custom_message_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';

/// Full team (halaqa) page: summary, teacher management, and members.
///
/// Opened from E8, the unified teacher page, and the account teaching page so
/// the old bottom sheet is replaced by a normal page with an AppBar/back.
///
/// Wears the admin detail frame (prototype `d2-course`/`d6-student`/`s3-user`
/// language): deep-green cover 274 with the team name, type/teacher chips and
/// the students metric, a floating back bar and the `clipboard` character
/// (bob slow, xs), then the rounded sheet with the summary, teacher and
/// members sections.
class AdminTeamScreen extends StatefulWidget {
  const AdminTeamScreen({
    super.key,
    required this.teamId,
    this.initialName,
    this.initialTypeName,
    this.initialStudentsCount,
  });

  final int teamId;
  final String? initialName;
  final String? initialTypeName;
  final int? initialStudentsCount;

  @override
  State<AdminTeamScreen> createState() => _AdminTeamScreenState();
}

class _AdminTeamScreenState extends State<AdminTeamScreen> {
  /// Bumped after writes and org changes so both sections reload together.
  int _revision = 0;

  /// Last team payload, mirrored for the cover, bar and the teacher actions.
  AdminTeamRow? _team;
  bool _saving = false;
  bool _exportingBarcodes = false;
  bool _removingMembers = false;

  /// Multi-select for the members list. Keyed by student id, so a selection
  /// survives the local search and every page refresh.
  final _selection = StudentSelectionController();
  final _memberSearch = TextEditingController();
  String _memberQuery = '';
  List<AdminStudentRow> _members = const [];

  @override
  void initState() {
    super.initState();
    AdminRefresh.instance.addListener(_onOrgChanged);
    _selection.addListener(_onSelectionChanged);
    _memberSearch.addListener(_onMemberSearchChanged);
  }

  @override
  void dispose() {
    AdminRefresh.instance.removeListener(_onOrgChanged);
    _selection
      ..removeListener(_onSelectionChanged)
      ..dispose();
    _memberSearch
      ..removeListener(_onMemberSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _onSelectionChanged() {
    if (mounted) setState(() {});
  }

  void _onMemberSearchChanged() {
    setState(() => _memberQuery = _memberSearch.text.trim());
  }

  void _onOrgChanged() {
    if (!mounted) return;
    _reload();
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _revision++);
  }

  /// Summary section loader; also keeps [_team] in sync for the cover/bar.
  Future<AdminTeamRow?> _loadTeam() async {
    final team = await AdminRepositoryScope.of(context).team(widget.teamId);
    if (mounted) setState(() => _team = team);
    return team;
  }

  bool get _canEdit => canEditModule(context, 'teams');

  Future<void> _editTeacher() async {
    if (_saving || _team == null || !_canEdit) return;
    final repo = AdminRepositoryScope.of(context);
    final List<TeacherCandidate> candidates;
    try {
      candidates = await repo.teacherCandidates();
    } catch (error) {
      if (!mounted) return;
      _notice('تعذّر تحميل قائمة المعلمين: $error');
      return;
    }
    if (!mounted) return;
    final result = await showTeamTeacherPicker(
      context,
      repository: repo,
      candidates: candidates,
      selected: _team!.teacherName,
    );
    if (result == null || !mounted) return;
    setState(() => _saving = true);
    try {
      if (result is String && result.isEmpty) {
        await repo.removeTeamTeacher(widget.teamId);
      } else if (result is TeacherCandidate) {
        await repo.setTeamTeacherById(widget.teamId, result.userId);
      } else {
        return;
      }
      if (!mounted) return;
      _notice(
        result is String ? 'أُزيل معلم الحلقة.' : 'تم تعيين معلم الحلقة.',
      );
      AdminRefresh.instance.teamsChanged();
      _reload();
    } catch (error) {
      if (!mounted) return;
      _notice('تعذّر تعديل معلم الحلقة: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _removeTeacher() async {
    final team = _team;
    if (_saving || team == null || team.teacherName.isEmpty || !_canEdit) {
      return;
    }
    final confirmed = await _confirm(
      title: 'إزالة معلم الحلقة',
      message:
          'ستُزال حلقة «${team.name}» من المدرس ${team.teacherName} فقط. '
          'لن يُحذف حساب المدرس ولن يُحذف طلاب الحلقة.',
      confirmLabel: 'إزالة',
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await AdminRepositoryScope.of(context).removeTeamTeacher(widget.teamId);
      if (!mounted) return;
      _notice('تمت إزالة معلم الحلقة.');
      AdminRefresh.instance.teamsChanged();
      _reload();
    } catch (error) {
      if (!mounted) return;
      _notice('تعذّر إزالة معلم الحلقة: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _manageMembers() async {
    final team = _team;
    if (team == null || !_canEdit) return;
    await showTeamManagerSheet(
      context,
      team,
      repository: AdminRepositoryScope.of(context),
    );
    if (!mounted) return;
    _reload();
  }

  Future<void> _exportBarcodes() async {
    if (_exportingBarcodes) return;
    setState(() => _exportingBarcodes = true);
    final repo = AdminRepositoryScope.of(context);
    try {
      final members = await repo.teamStudents(widget.teamId);
      final missing = members.any((m) => m.barcode.trim().isEmpty);
      final codes = missing
          ? await repo.barcodesFor([for (final m in members) m.id])
          : const <int, String>{};
      final title = _team?.name ?? widget.initialName ?? 'الحلقة';
      final students = [
        for (final member in members)
          BarcodeStudent(
            id: member.id,
            name: member.name,
            code: member.barcode.trim().isNotEmpty
                ? member.barcode
                : codes[member.id] ?? '',
          ),
      ];
      if (!mounted) return;
      setState(() => _exportingBarcodes = false);
      await showBarcodeExportSheet(context, title: title, students: students);
    } catch (_) {
      if (!mounted) return;
      setState(() => _exportingBarcodes = false);
      _notice('تعذّر تحميل أعضاء الحلقة');
    }
  }

  Future<void> _openTeacher() async {
    final team = _team;
    if (team == null || team.teacherName.isEmpty) return;
    await context.push(
      '/admin/teachers/${Uri.encodeComponent(team.teacherName)}',
    );
    if (!mounted) return;
    _reload();
  }

  List<AdminStudentRow> get _visibleMembers {
    if (_memberQuery.isEmpty) return _members;
    return [
      for (final member in _members)
        if (studentMatchesQuery(member, _memberQuery)) member,
    ];
  }

  /// Enters selection without pre-picking a row; the plan's «تحديد» action is
  /// a mode switch, not a select-all. Long-press still enters with one row.
  void _enterSelection(List<AdminStudentRow> visible) {
    if (_selection.active) {
      _selection.end();
      return;
    }
    if (visible.isEmpty) return;
    final first = visible.first;
    _selection
      ..begin(first.id, first)
      ..deselect(first.id);
  }

  /// Keeps the controller's visible set in sync with the rendered members
  /// without notifying listeners during build.
  void _syncVisible(List<AdminStudentRow> visible) {
    if (!_selection.active) return;
    final ids = {for (final row in visible) row.id};
    final current = _selection.visibleIds;
    if (ids.length == current.length && ids.every(current.contains)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _selection.syncVisible(ids);
    });
  }

  Future<void> _exportSelectedBarcodes() async {
    if (_exportingBarcodes) return;
    final rows = _selection.selectedRows;
    if (rows.isEmpty) return;
    setState(() => _exportingBarcodes = true);
    final repo = AdminRepositoryScope.of(context);
    try {
      final missing = rows.any((row) => !row.hasBarcode);
      final codes = missing
          ? await repo.barcodesFor([for (final row in rows) row.id])
          : const <int, String>{};
      final students = [
        for (final row in rows)
          BarcodeStudent(
            id: row.id,
            name: row.name,
            code: row.hasBarcode ? row.barcode : codes[row.id] ?? '',
          ),
      ];
      if (!mounted) return;
      setState(() => _exportingBarcodes = false);
      await showBarcodeExportSheet(
        context,
        title: '${_team?.name ?? widget.initialName ?? 'الحلقة'} — المحددون',
        students: students,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _exportingBarcodes = false);
      _notice('تعذّر تحميل باركودات الطلاب المحددين');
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
      scopeLabel: _team?.name ?? widget.initialName,
    );
  }

  Future<void> _removeSelectedMembers() async {
    if (_removingMembers || !_canEdit) return;
    final rows = _selection.selectedRows;
    final team = _team;
    if (rows.isEmpty || team == null) return;
    final confirmed = await _confirm(
      title: 'إزالة من الحلقة',
      message:
          'إزالة ${rows.length} طالب من حلقة «${team.name}»؟ '
          'لن تُحذف حساباتهم.',
      confirmLabel: 'إزالة',
    );
    if (confirmed != true || !mounted) return;
    setState(() => _removingMembers = true);
    try {
      await AdminRepositoryScope.of(
        context,
      ).removeStudentsFromTeam(widget.teamId, [for (final row in rows) row.id]);
      if (!mounted) return;
      _selection.end();
      _notice('أُزيل ${rows.length} طالب من الحلقة.');
      AdminRefresh.instance.teamsChanged();
      _reload();
    } catch (error) {
      if (!mounted) return;
      _notice('تعذّر إزالة الطلاب من الحلقة: $error');
    } finally {
      if (mounted) setState(() => _removingMembers = false);
    }
  }

  /// Shared detail frame: deep cover 274, floating back bar, `clipboard`
  /// character and the page slivers.
  Widget _frame({
    required BuildContext context,
    required String title,
    required String? subtitle,
    required List<Widget> actions,
    required Widget cover,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return RaqimCoverScaffold(
      coverHeight: 274,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: title,
      subtitle: subtitle,
      actions: actions,
      onRefresh: _refresh,
      cover: cover,
      slivers: _slivers(context, tokens),
    );
  }

  @override
  Widget build(BuildContext context) {
    final team = _team;
    final title = team?.name ?? widget.initialName ?? 'الحلقة';
    final typeName = (team?.typeName ?? widget.initialTypeName ?? '').trim();
    final canBarcode = hasAnyAbility(context, const ['barcodeExport']);
    final teacherName = (team?.teacherName ?? '').trim();
    return PopScope<void>(
      canPop: !_selection.active,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selection.active) _selection.end();
      },
      child: _frame(
        context: context,
        title: title,
        subtitle: typeName.isEmpty ? null : typeName,
        actions: [
          if (canBarcode)
            if (_exportingBarcodes)
              const _BarSpinner()
            else
              RaqimBarButton(
                iconName: RaqimIcons.qr,
                tooltip: 'طباعة الباركودات',
                onTap: _exportBarcodes,
              ),
          if (team != null && teacherName.isNotEmpty && _canEdit)
            RaqimBarButton(
              iconName: RaqimIcons.userX,
              tooltip: 'إزالة معلم الحلقة',
              onTap: _saving ? null : _removeTeacher,
            ),
        ],
        cover: _TeamCover(
          name: title,
          typeName: typeName,
          teacherName: teacherName,
          studentsCount: team?.studentsCount ?? widget.initialStudentsCount,
        ),
      ),
    );
  }

  List<Widget> _slivers(BuildContext context, AppTokens tokens) {
    return [
      const SliverToBoxAdapter(child: ConnectivityBanner()),
      // Summary + teacher card share the team request; members load
      // independently so a slow roster never hides the header.
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: 0,
          child: AsyncSection<AdminTeamRow?>(
            cacheKey: 'admin-team-${widget.teamId}',
            revision: _revision,
            skeleton: const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: AppLoadingView(compact: true)),
            ),
            errorBuilder: (context, retry) => SectionError(
              onRetry: retry,
              message: 'تعذر تحميل بيانات الحلقة',
            ),
            load: _loadTeam,
            builder: (context, team) {
              if (team == null) {
                return const EmptyState(
                  title: 'الحلقة غير موجودة',
                  message: 'ربما حُذفت أو لم تعد متاحة لحسابك.',
                  icon: Icons.hub_outlined,
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _summaryCard(context, team),
                  const SizedBox(height: 16),
                  const SectionHeader(
                    icon: Icons.school_outlined,
                    title: 'معلم الحلقة',
                  ),
                  const SizedBox(height: 8),
                  _teacherCard(context, team),
                  if (_saving) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(color: tokens.brand),
                  ],
                ],
              );
            },
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 16)),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: 1,
          child: AsyncSection<List<AdminStudentRow>>(
            cacheKey: 'admin-team-students-${widget.teamId}',
            cacheTtl: const Duration(seconds: 15),
            revision: _revision,
            delay: const Duration(milliseconds: 80),
            skeleton: const SectionSkeleton(height: 52, lines: 3),
            errorBuilder: (context, retry) => SectionError(
              onRetry: retry,
              message: 'تعذر تحميل طلاب الحلقة',
            ),
            load: () =>
                AdminRepositoryScope.of(context).teamStudents(widget.teamId),
            builder: (context, members) {
              _members = members;
              final visible = _visibleMembers;
              _syncVisible(visible);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(
                    icon: Icons.groups_outlined,
                    title: 'الطلاب (${members.length})',
                    trailing: _selection.active
                        ? null
                        : _membersTrailing(context, visible),
                  ),
                  if (_selection.active) ...[
                    const SizedBox(height: 8),
                    _selectionHeader(context, visible),
                  ],
                  if (members.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _memberSearchField(context),
                  ],
                  const SizedBox(height: 8),
                  if (members.isEmpty)
                    const EmptyState(
                      title: 'لا طلاب في الحلقة',
                      message: 'أضف طلابًا من «إدارة الطلاب».',
                      icon: Icons.person_add_alt_1_outlined,
                    )
                  else if (visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'لا نتائج',
                        textAlign: TextAlign.center,
                        style: RaqimType.styleOf(
                          RaqimType.body,
                          color: tokens.textMuted,
                        ),
                      ),
                    )
                  else
                    for (final student in visible)
                      AdminStudentTile(
                        key: ValueKey('team-member-${student.id}'),
                        student: student,
                        selecting: _selection.active,
                        selected: _selection.contains(student.id),
                        onTap: () {
                          if (_selection.active) {
                            _selection.toggle(student.id, student);
                          } else {
                            context.push('/admin/students/${student.id}');
                          }
                        },
                        onLongPress: () =>
                            _selection.begin(student.id, student),
                      ),
                  if (_selection.active && _selection.count > 0) ...[
                    const SizedBox(height: 8),
                    _selectionBar(context),
                  ],
                ],
              );
            },
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ];
  }

  Widget _summaryCard(BuildContext context, AdminTeamRow team) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: tokens.brandTint,
                child: Icon(Icons.hub, color: tokens.brandText),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      team.name.isEmpty ? 'حلقة بدون اسم' : team.name,
                      style: RaqimType.styleOf(
                        RaqimType.h3,
                        color: tokens.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      team.typeName.isEmpty ? 'حلقة' : team.typeName,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: tokens.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.school_outlined, size: 18, color: tokens.accentMatn),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  team.teacherName.isEmpty
                      ? 'لا يوجد معلم معيّن لهذه الحلقة'
                      : 'المعلم: ${team.teacherName}',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: team.teacherName.isEmpty
                        ? tokens.textMuted
                        : tokens.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (team.teacherName.isNotEmpty)
                TextButton(
                  onPressed: _openTeacher,
                  child: const Text('ملف المعلم'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _teacherCard(BuildContext context, AdminTeamRow team) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: tokens.infoTint,
                child: Icon(Icons.school, color: tokens.info),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  team.teacherName.isEmpty ? 'بلا معلم' : team.teacherName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              if (_canEdit)
                TextButton.icon(
                  onPressed: _saving ? null : _editTeacher,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(team.teacherName.isEmpty ? 'تعيين' : 'تغيير'),
                ),
            ],
          ),
          if (team.teacherName.isNotEmpty && _canEdit) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                label: 'إزالة الحلقة من المدرس',
                icon: Icons.person_remove_outlined,
                variant: AppButtonVariant.dangerOutline,
                onPressed: _saving ? null : _removeTeacher,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _membersTrailing(BuildContext context, List<AdminStudentRow> visible) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (visible.isNotEmpty)
          TextButton(
            key: const Key('team-select-toggle'),
            onPressed: () => _enterSelection(visible),
            child: const Text('تحديد'),
          ),
        if (_canEdit)
          IconButton(
            tooltip: 'إدارة الطلاب',
            icon: const Icon(Icons.manage_accounts_outlined, size: 20),
            onPressed: _saving || _team == null ? null : _manageMembers,
          ),
      ],
    );
  }

  /// Shared header on roomy widths; a compact 320px-safe variant below 480.
  Widget _selectionHeader(BuildContext context, List<AdminStudentRow> visible) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 480) {
          return StudentSelectionHeader(
            controller: _selection,
            visible: visible,
          );
        }
        final tokens = Theme.of(context).extension<AppTokens>()!;
        final all =
            visible.isNotEmpty &&
            visible.every((row) => _selection.contains(row.id));
        return Container(
          decoration: ShapeDecoration(
            color: tokens.brandTint,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              IconButton(
                key: StudentSelectionHeader.closeKey,
                tooltip: 'إنهاء التحديد',
                icon: const Icon(Icons.close, size: 20),
                color: tokens.brandText,
                onPressed: _selection.end,
              ),
              Expanded(
                child: Text(
                  '${_selection.count} محدد',
                  key: StudentSelectionHeader.countKey,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: tokens.brandText,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (visible.isNotEmpty)
                Flexible(
                  child: TextButton(
                    key: StudentSelectionHeader.selectAllKey,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: () {
                      if (all) {
                        _selection.deselectVisible(
                          visible.map((row) => row.id),
                        );
                      } else {
                        _selection.selectAllVisible(visible);
                      }
                    },
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        all ? 'إلغاء' : 'تحديد الكل (${visible.length})',
                        style: TextStyle(color: tokens.brandText),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _memberSearchField(BuildContext context) {
    return TextField(
      key: const Key('team-member-search'),
      controller: _memberSearch,
      decoration: InputDecoration(
        hintText: 'ابحث في أعضاء الحلقة',
        isDense: true,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: _memberQuery.isEmpty
            ? null
            : IconButton(
                tooltip: 'مسح',
                icon: const Icon(Icons.close, size: 18),
                onPressed: _memberSearch.clear,
              ),
      ),
    );
  }

  Widget _selectionBar(BuildContext context) {
    final canBarcode = hasAnyAbility(context, const ['barcodeExport']);
    final canMessage = hasAnyAbility(context, const ['messagesExport']);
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
        if (_canEdit)
          SelectionAction(
            label: 'إزالة من الحلقة',
            icon: Icons.group_remove_outlined,
            danger: true,
            onPressed: _removeSelectedMembers,
          ),
      ],
    );
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: tokens.dangerText),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Cover content for the team detail page (prototype `d2-course`/`d6-student`
/// detail language): team name, type + teacher chips and the students metric
/// with the `clipboard` character (`.cv-char xs`, bob slow). Scrolls
/// internally so 320 px + textScale 1.3 clips instead of overflowing.
class _TeamCover extends StatelessWidget {
  const _TeamCover({
    required this.name,
    required this.typeName,
    required this.teacherName,
    required this.studentsCount,
  });

  final String name;
  final String typeName;
  final String teacherName;
  final int? studentsCount;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final displayName = name.trim().isEmpty ? 'حلقة بدون اسم' : name.trim();
    final type = typeName.trim().isEmpty ? 'حلقة' : typeName.trim();
    final teacher = teacherName.trim().isEmpty
        ? 'بلا معلم'
        : teacherName.trim();
    final count = studentsCount;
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RaqimCoverTitle(text: displayName, maxLines: 2),
                  RaqimCoverChips(
                    children: [
                      RaqimCoverChip(
                        iconName: RaqimIcons.layers,
                        label: type,
                      ),
                      RaqimCoverChip(
                        iconName: RaqimIcons.teacher,
                        label: teacher,
                      ),
                    ],
                  ),
                  if (count != null)
                    RaqimCoverMetrics(
                      children: [
                        Tooltip(
                          message: 'عدد الطلاب',
                          child: RaqimCoverMetric(
                            value: formatNumber(count),
                            label: 'طالبًا',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.clipboard,
          size: RaqimCoverCharSize.xs,
          motion: RaqimCharacterMotion.bob,
          slow: true,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

/// Branded compact spinner shown in the cover bar while barcodes are loading.
class _BarSpinner extends StatelessWidget {
  const _BarSpinner();

  @override
  Widget build(BuildContext context) {
    final s = (RaqimCoverBarState.maybeOf(context)?.solid ?? 0).clamp(
      0.0,
      1.0,
    );
    final color = Color.lerp(Colors.white, AppColors.textPrimary, s)!;
    return Tooltip(
      message: 'طباعة الباركودات',
      child: SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: color),
          ),
        ),
      ),
    );
  }
}
