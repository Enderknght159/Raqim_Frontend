import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/storage/screen_cache.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_button.dart';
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
import '../../../../core/widgets/raqim_fab.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/permissions.dart';
import '../../../admin/data/admin_repository.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_shell.dart';
import '../../../admin/presentation/screens/record_entry_sheet.dart';
import '../../data/teacher_roster_service.dart';
import '../../domain/teacher_models.dart';
import '../teacher_navigation.dart';
import '../widgets/teacher_roster_row.dart';
import '../widgets/teacher_session_picker.dart';
import '../widgets/teacher_session_records_sheet.dart';
import '../widgets/teacher_student_actions_sheet.dart';

/// Prototype c1-today sheet literals: tinted session card (#F3FAF7 on
/// #B7E3D2) and the green-l chip fill (#E1F5ED).
const Color _sessionCardBg = Color(0xFFF3FAF7);
const Color _sessionCardLine = Color(0xFFB7E3D2);
const Color _greenL = Color(0xFFE1F5ED);

/// Teacher home (root tab, prototype `c1-today`): course → session → my
/// students → records.
///
/// The screen owns its full prototype frame: the green cover with the
/// `clipboard` and `think` characters, the floating app bar (account switch +
/// avatar), the sheet, the teacher dock (`TeacherDock`, index 0) on compact
/// windows and the «إضافة سجل» FAB with its two actions.
///
/// The shell (session card, summary, bulk actions, filters) paints as soon as
/// the roster is known; the selected-session data then fills in through two
/// independent [AsyncSection]s, so a slow attendance or records query never
/// hides the other one:
///
/// * `teacher-today-attendance-<sessionId>` — the roster rows + attendance.
/// * `teacher-today-records-<sessionId>` — the session summary stats, driven
///   by the records request (kept above the fold so «متبقّون» and the row
///   strips are correct without scrolling).
///
/// Both requests are filtered to the teacher's roster ids, and their joined
/// maps live in state so a toggle repaints the row immediately instead of
/// waiting for the section to revalidate.
class TeacherTodayScreen extends StatefulWidget {
  const TeacherTodayScreen({super.key});

  @override
  State<TeacherTodayScreen> createState() => _TeacherTodayScreenState();
}

class _TeacherTodayScreenState extends State<TeacherTodayScreen> {
  /// Session-only key: survives tab switches, cleared when the account changes
  /// (the auth cubit clears [ScreenCache]).
  static const String _selectionCacheKey = 'teacher-today-selection';

  TeacherSessionSelection? _selection;

  /// Page-level: bulk actions, filters, the picker and the row summaries all
  /// depend on it, so it is loaded once for the page.
  List<TeacherRosterEntry> _roster = const [];

  /// Roster-scoped joins of the two session requests below.
  Map<int, AdminAttendanceRow> _attendance = const {};
  Map<int, List<AdminSessionRecord>> _records = const {};
  bool _attendanceReady = false;

  final Set<int> _attendanceBusy = <int>{};
  int? _teamFilter;
  bool _remainingOnly = false;
  bool _loadingRoster = true;
  String? _rosterError;

  /// Bumped after a write so the matching section refetches on its own.
  int _attendanceRevision = 0;
  int _recordsRevision = 0;

  AdminRepository get _repo => AdminRepositoryScope.of(context);

  String _attendanceKey(int sessionId) => 'teacher-today-attendance-$sessionId';

  String _recordsKey(int sessionId) => 'teacher-today-records-$sessionId';

  Set<int> get _rosterIds => {for (final entry in _roster) entry.student.id};

  Map<int, AdminAttendanceRow> _attendanceByStudent(
    Iterable<AdminAttendanceRow> rows,
  ) {
    final ids = _rosterIds;
    return {
      for (final row in rows)
        if (ids.contains(row.studentId)) row.studentId: row,
    };
  }

  Map<int, List<AdminSessionRecord>> _recordsByStudent(
    Iterable<AdminSessionRecord> records,
  ) {
    final ids = _rosterIds;
    final byStudent = <int, List<AdminSessionRecord>>{};
    for (final record in records) {
      if (!ids.contains(record.studentId)) continue;
      byStudent.putIfAbsent(record.studentId, () => []).add(record);
    }
    return byStudent;
  }

  @override
  void initState() {
    super.initState();
    _selection = ScreenCache.instance.read<TeacherSessionSelection>(
      _selectionCacheKey,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadRoster());
  }

  /// Paints the last session payload from the section cache before the network
  /// answers, so returning to the tab never shows an empty attendance list.
  void _restoreCachedSessionData() {
    final selection = _selection;
    if (selection == null) return;
    final sessionId = selection.session.id;
    if (!_attendanceReady) {
      final cached = ScreenCache.instance.read<List<AdminAttendanceRow>>(
        _attendanceKey(sessionId),
      );
      if (cached != null) {
        _attendance = _attendanceByStudent(cached);
        _attendanceReady = true;
      }
    }
    if (_records.isEmpty) {
      final cached = ScreenCache.instance.read<List<AdminSessionRecord>>(
        _recordsKey(sessionId),
      );
      if (cached != null) _records = _recordsByStudent(cached);
    }
  }

  Future<void> _loadRoster() async {
    if (!mounted) return;
    setState(() {
      _loadingRoster = true;
      _rosterError = null;
    });
    try {
      final roster = await TeacherRosterService(_repo).load();
      if (!mounted) return;
      setState(() {
        _roster = roster;
        _loadingRoster = false;
        _restoreCachedSessionData();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingRoster = false;
        _rosterError = '$error';
      });
    }
  }

  /// Pull-to-refresh: the roster is page-level, the session data belongs to the
  /// two sections and revalidates through their revisions.
  Future<void> _refresh() async {
    await _loadRoster();
    if (!mounted) return;
    setState(() {
      _attendanceRevision++;
      _recordsRevision++;
    });
  }

  Future<void> _selectSession() async {
    final result = await showTeacherSessionPicker(
      context,
      repository: _repo,
      current: _selection,
    );
    if (result == null || !mounted) return;
    ScreenCache.instance.write(_selectionCacheKey, result);
    setState(() {
      _selection = result;
      _teamFilter = null;
      _remainingOnly = false;
      // The sections remount on the new cache key; never show the previous
      // session's attendance or records in the meantime.
      _attendance = const {};
      _records = const {};
      _attendanceReady = false;
      _restoreCachedSessionData();
    });
  }

  /// Attendance request owned by the attendance section. The filtered map is
  /// published to state because row actions, the bulk action and the summary
  /// stats read it outside that section.
  Future<List<AdminAttendanceRow>> _loadAttendance(int sessionId) async {
    final rows = await _repo.sessionAttendance(sessionId);
    if (!mounted || _selection?.session.id != sessionId) return rows;
    setState(() {
      _attendance = _attendanceByStudent(rows);
      _attendanceReady = true;
    });
    return rows;
  }

  /// Records request owned by the records section; same roster-id filter and
  /// the same state hand-off as [_loadAttendance].
  Future<List<AdminSessionRecord>> _loadRecords(int sessionId) async {
    final records = await _repo.sessionRecords(sessionId);
    if (!mounted || _selection?.session.id != sessionId) return records;
    setState(() {
      _records = _recordsByStudent(records);
    });
    return records;
  }

  Future<void> _toggleAttendance(
    TeacherRosterEntry entry, {
    bool revalidate = true,
  }) async {
    final selection = _selection;
    if (selection == null || _attendanceBusy.contains(entry.student.id)) return;
    final removing = _attendance.containsKey(entry.student.id);
    _attendanceBusy.add(entry.student.id);
    setState(() {});
    try {
      if (removing) {
        await _repo.removeAttendance(selection.session.id, entry.student.id);
      } else {
        await _repo.addManualAttendance(selection.session.id, entry.student.id);
      }
      final rows = await _repo.sessionAttendance(selection.session.id);
      if (!mounted || _selection?.session.id != selection.session.id) return;
      AdminAttendanceRow? added;
      if (!removing) {
        added = rows
            .where((row) => row.studentId == entry.student.id)
            .firstOrNull;
      }
      setState(() {
        _attendance = _attendanceByStudent(rows);
        _attendanceReady = true;
        if (revalidate) _attendanceRevision++;
      });
      if (removing) {
        _notice('أُلغي حضور ${entry.student.name}');
      } else if (added != null) {
        _showAttendanceBanner(entry, added);
      }
    } catch (error) {
      if (!mounted) return;
      _notice('تعذّر تسجيل الحضور: $error');
    } finally {
      _attendanceBusy.remove(entry.student.id);
      if (mounted) setState(() {});
    }
  }

  /// Small floating snackbar showing the recorded time plus a one-tap
  /// «تعديل الوقت» action (same affordance as the supervisor attendance mode).
  void _showAttendanceBanner(TeacherRosterEntry entry, AdminAttendanceRow row) {
    final time = row.arrivalTime;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 8),
          content: Text(
            time == null
                ? 'سُجّل حضور ${entry.student.name}'
                : 'سُجّل حضور ${entry.student.name} · ${formatTime(time)}',
          ),
          action: SnackBarAction(
            label: 'تعديل الوقت',
            onPressed: () => _editAttendanceTime(entry, current: time),
          ),
        ),
      );
  }

  Future<void> _editAttendanceTime(
    TeacherRosterEntry entry, {
    DateTime? current,
  }) async {
    final selection = _selection;
    if (selection == null || _attendanceBusy.contains(entry.student.id)) {
      return;
    }
    final time = current ?? _attendance[entry.student.id]?.arrivalTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: time == null
          ? TimeOfDay.now()
          : TimeOfDay.fromDateTime(time),
    );
    if (picked == null || !mounted) return;
    final active = _selection;
    if (active == null) return;
    final at = DateTime(
      active.session.date.year,
      active.session.date.month,
      active.session.date.day,
      picked.hour,
      picked.minute,
    );
    _attendanceBusy.add(entry.student.id);
    setState(() {});
    try {
      if (_attendance.containsKey(entry.student.id)) {
        await _repo.updateAttendanceTime(
          active.session.id,
          entry.student.id,
          at,
        );
      } else {
        await _repo.addManualAttendance(
          active.session.id,
          entry.student.id,
          time: at,
        );
      }
      final rows = await _repo.sessionAttendance(active.session.id);
      if (!mounted || _selection?.session.id != active.session.id) return;
      setState(() {
        _attendance = _attendanceByStudent(rows);
        _attendanceReady = true;
        _attendanceRevision++;
      });
      _notice('وقت حضور ${entry.student.name}: ${formatTime(at)}');
    } catch (error) {
      if (!mounted) return;
      _notice('تعذّر تعديل وقت الحضور: $error');
    } finally {
      _attendanceBusy.remove(entry.student.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _openComposer({
    TeacherRosterEntry? entry,
    TeacherRecordKind? kind,
  }) async {
    final selection = _selection;
    if (selection == null) {
      _notice('اختر الدورة والجلسة أولًا');
      return;
    }
    final kinds = <RecordEntryKind>[];
    if (entry != null) {
      final allowed = kind == null ? entry.recordKinds : [kind];
      for (final item in allowed) {
        final mapped = _toEntryKind(item);
        if (mapped != null) kinds.add(mapped);
      }
    } else {
      final profile = currentProfile(context);
      final caps = profile?.capabilitiesForMode(teacher: true);
      bool allowed(String key) => caps?[key]?.canEdit == true;
      if (kind != null) {
        final mapped = _toEntryKind(kind);
        final permitted = switch (kind) {
          TeacherRecordKind.quranTasmi => allowed('memorization'),
          TeacherRecordKind.matn => allowed('matn'),
          TeacherRecordKind.points => allowed('points'),
          TeacherRecordKind.attendance => false,
        };
        if (mapped != null && permitted) kinds.add(mapped);
      }
      if (kinds.isEmpty) {
        if (allowed('memorization')) kinds.add(RecordEntryKind.memorization);
        if (allowed('matn')) kinds.add(RecordEntryKind.matn);
        if (allowed('points')) kinds.add(RecordEntryKind.transaction);
      }
    }
    if (kinds.isEmpty) {
      _notice('لا توجد صلاحية كتابة لهذا الطالب/النوع');
      return;
    }
    await showRecordEntrySheet(
      context,
      selection.session.id,
      initialStudent: entry?.student,
      allowedKinds: kinds,
      teacherMode: true,
      onSaved: _reloadRecords,
    );
  }

  /// A record write only changes the records section; the attendance rows keep
  /// their data and simply repaint with the new summaries.
  void _reloadRecords() {
    if (!mounted) return;
    setState(() => _recordsRevision++);
  }

  RecordEntryKind? _toEntryKind(TeacherRecordKind kind) => switch (kind) {
    TeacherRecordKind.quranTasmi => RecordEntryKind.memorization,
    TeacherRecordKind.matn => RecordEntryKind.matn,
    TeacherRecordKind.points => RecordEntryKind.transaction,
    TeacherRecordKind.attendance => null,
  };

  void _openStudentActions(TeacherRosterEntry entry) {
    final selection = _selection;
    if (selection == null) return;
    showTeacherStudentActionsSheet(
      context,
      entry: entry,
      attendance: _attendance[entry.student.id],
      records: _records[entry.student.id] ?? const [],
      onToggleAttendance: () => _toggleAttendance(entry),
      onRecord: (kind) => _openComposer(entry: entry, kind: kind),
      onShowRecords: () => _showRecords(entry),
      onAdjustAttendanceTime: (current) =>
          _editAttendanceTime(entry, current: current),
      onOpenProfile: () =>
          context.push('/teacher/students/${entry.student.id}'),
    );
  }

  void _showRecords(TeacherRosterEntry entry) {
    showTeacherSessionRecordsSheet(
      context,
      entry: entry,
      records: _records[entry.student.id] ?? const [],
    );
  }

  void _notice(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  List<TeacherRosterEntry> get _visibleRoster {
    return _roster.where((entry) {
      if (!entry.matchesTeam(_teamFilter)) return false;
      if (_remainingOnly &&
          (_records[entry.student.id] ?? const []).isNotEmpty) {
        return false;
      }
      return true;
    }).toList();
  }

  List<({int id, String name})> get _teams {
    final byId = <int, String>{};
    for (final entry in _roster) {
      for (final team in entry.teams) {
        byId[team.id] = team.name;
      }
    }
    final items = byId.entries.map((e) => (id: e.key, name: e.value)).toList();
    items.sort((a, b) => a.name.compareTo(b.name));
    return items;
  }

  // ── Prototype frame (c1-today, coverH 258, green) ───────────────────────

  Widget _frame({required List<Widget> slivers}) {
    final compact = ResponsiveScope.of(context).isCompact;
    final selection = _selection;
    final teacherName = _teacherFirstName(context);
    final barSub = selection == null
        ? 'اختر الدورة والجلسة'
        : '${selection.courseName} · الجلسة ${selection.session.index}';
    return RaqimCoverScaffold(
      coverHeight: 258,
      backdrop: RaqimBackdropVariant.green,
      title: 'اليوم',
      subtitle: barSub,
      actions: [
        RaqimBarButton(
          iconName: RaqimIcons.switchIcon,
          tooltip: 'حسابي',
          onTap: () => context.go('/teacher/account'),
        ),
        RaqimBarAvatar(
          label: teacherName.characters.first,
          tooltip: 'الحساب',
          onTap: () => context.go('/teacher/account'),
        ),
      ],
      cover: _TodayCover(
        teacherName: teacherName,
        roster: _roster,
        rosterLoaded: !_loadingRoster && _rosterError == null,
      ),
      onRefresh: _refresh,
      bottomBar: compact ? const TeacherDock(selectedIndex: 0) : null,
      floatingActionButton: RaqimFab(
        tooltip: 'إضافة سجل',
        actions: [
          RaqimFabAction(
            label: 'تسميع حفظ',
            iconName: RaqimIcons.book,
            onPressed: () =>
                _openComposer(kind: TeacherRecordKind.quranTasmi),
          ),
          RaqimFabAction(
            label: 'معاملة',
            iconName: RaqimIcons.star,
            onPressed: () => _openComposer(kind: TeacherRecordKind.points),
          ),
        ],
      ),
      slivers: slivers,
    );
  }

  List<Widget> _slivers(BuildContext context) {
    final selection = _selection;
    final slivers = <Widget>[
      const SliverToBoxAdapter(child: ConnectivityBanner()),
      SliverToBoxAdapter(child: _sessionCard(context)),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
    ];
    if (selection == null) {
      slivers.add(SliverToBoxAdapter(child: _chooseSessionEmpty(context)));
      slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 24)));
      return slivers;
    }
    if (_roster.isEmpty) {
      if (_loadingRoster) {
        slivers.add(
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: AppLoadingView(compact: true)),
            ),
          ),
        );
      } else if (_rosterError != null) {
        slivers.add(SliverToBoxAdapter(child: _errorCard(context)));
      } else {
        slivers.add(
          const SliverToBoxAdapter(
            child: EmptyState(
              title: 'لا حلقات مرتبطة بك',
              message: 'تواصل مع إدارة المسجد لتعيين حلقاتك.',
              icon: Icons.groups_outlined,
            ),
          ),
        );
      }
      slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 24)));
      return slivers;
    }
    slivers.addAll([
      SliverToBoxAdapter(child: _summarySection(context, selection)),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
      SliverToBoxAdapter(child: _bulkRow(context)),
      const SliverToBoxAdapter(child: SizedBox(height: 10)),
      SliverToBoxAdapter(child: _filters(context)),
      const SliverToBoxAdapter(child: SizedBox(height: 10)),
      SliverToBoxAdapter(child: _rosterBody(context, selection.session.id)),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ]);
    return slivers;
  }

  @override
  Widget build(BuildContext context) {
    return _frame(slivers: _slivers(context));
  }

  /// Records request, rendered above the fold as the session summary stats:
  /// the attendance figure comes from the attendance section (published to
  /// state) so neither request blocks the other. It must stay in the first
  /// screenful — rows, the «المتبقّون» filter and the row strips all read its
  /// result.
  Widget _summarySection(
    BuildContext context,
    TeacherSessionSelection selection,
  ) {
    return AsyncSection<List<AdminSessionRecord>>(
      cacheKey: _recordsKey(selection.session.id),
      cacheTtl: Duration.zero,
      revision: _recordsRevision,
      skeleton: _summarySkeletonCard(),
      load: () => _loadRecords(selection.session.id),
      builder: (context, records) {
        // Until the roster is known the counts would lie (0 students).
        if (_roster.isEmpty) {
          return _loadingRoster
              ? _summarySkeletonCard()
              : const SizedBox.shrink();
        }
        return _summary(
          records: [
            for (final record in records)
              if (_rosterIds.contains(record.studentId)) record,
          ],
        );
      },
      errorBuilder: (context, retry) =>
          _summary(records: const [], retry: retry),
    );
  }

  Widget _summarySkeletonCard() => const Row(
    children: [
      Expanded(child: Skeleton(height: 88, radius: 22)),
      SizedBox(width: 8),
      Expanded(child: Skeleton(height: 88, radius: 22)),
      SizedBox(width: 8),
      Expanded(child: Skeleton(height: 88, radius: 22)),
    ],
  );

  Widget _summary({
    required List<AdminSessionRecord> records,
    VoidCallback? retry,
  }) {
    if (retry != null) {
      return AppCard(
        padding: const EdgeInsets.all(12),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppChip(
            label: 'تعذّرت السجلات · إعادة',
            icon: Icons.refresh,
            tone: ChipTone.danger,
            onTap: retry,
          ),
        ),
      );
    }
    final total = _roster.length;
    final present = _attendance.length;
    final pending = (total - present).clamp(0, total).toInt();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _StatTile(
            iconName: RaqimIcons.users,
            label: 'حاضر',
            tone: _StatTone.green,
            value: formatNumber(present),
            suffix: '/${formatNumber(total)}',
            ready: _attendanceReady,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            iconName: RaqimIcons.mic,
            label: 'سجلات اليوم',
            tone: _StatTone.teal,
            value: formatNumber(records.length),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            iconName: RaqimIcons.hourglass,
            label: 'متبقّون',
            tone: _StatTone.amber,
            value: formatNumber(pending),
            ready: _attendanceReady,
          ),
        ),
      ],
    );
  }

  /// Roster shell: background section skeleton then the lazy rows, each inside
  /// the attendance [AsyncSection] keyed by the selected session.
  Widget _rosterBody(BuildContext context, int sessionId) {
    return AsyncSection<List<AdminAttendanceRow>>(
      cacheKey: _attendanceKey(sessionId),
      cacheTtl: Duration.zero,
      revision: _attendanceRevision,
      skeleton: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionSkeleton(height: 48, lines: 2),
          SizedBox(height: 8),
          SectionSkeleton(height: 48, lines: 2),
        ],
      ),
      load: () => _loadAttendance(sessionId),
      builder: (context, rows) {
        // Filter by the roster ids. Once the request has published, state is
        // the freshest copy (toggles update it before the section revalidates).
        final byStudent = _attendanceReady
            ? _attendance
            : _attendanceByStudent(rows);
        final visible = _visibleRoster;
        if (visible.isEmpty) {
          return const _RosterEmpty();
        }
        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: visible.length,
          itemBuilder: (context, index) {
            final entry = visible[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: RaqimReveal(
                index: index,
                child: TeacherRosterRow(
                  entry: entry,
                  attendance: byStudent[entry.student.id],
                  records: _records[entry.student.id] ?? const [],
                  attendanceBusy: _attendanceBusy.contains(entry.student.id),
                  onOpen: () => _openStudentActions(entry),
                  onToggleAttendance: () => _toggleAttendance(entry),
                  onRecord: (kind) => _openComposer(entry: entry, kind: kind),
                  onShowRecords: () => _showRecords(entry),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Session card (prototype `data-session-card`): calendar-check tile, session
  /// title + course/date, status pill «مفتوحة», the early/late attendance
  /// thresholds, and the full-width ghost «تبديل الدورة أو الجلسة» button.
  Widget _sessionCard(BuildContext context) {
    final selection = _selection;
    final session = selection?.session;
    final isToday = session != null && _sameDay(session.date, DateTime.now());
    final title = selection == null
        ? 'اختر الدورة والجلسة'
        : 'الجلسة ${session!.index}${isToday ? ' · اليوم' : ''}';
    return AppCard(
      onTap: _selectSession,
      color: _sessionCardBg,
      borderColor: _sessionCardLine,
      borderWidth: 1.5,
      radius: 22.4,
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: AppColors.greenTint,
                  shape: RaqimRadii.squircle(16),
                ),
                child: const RaqimIcon(
                  RaqimIcons.calendarCheck,
                  size: 21,
                  color: AppColors.greenDeep,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    if (selection == null)
                      Text(
                        'الدورة أولًا، ثم الجلسة',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      Text.rich(
                        TextSpan(
                          style: RaqimType.styleOf(
                            RaqimType.caption,
                            color: AppColors.textSecondary,
                          ),
                          children: [
                            TextSpan(text: '${selection.courseName} · '),
                            TextSpan(
                              text: selection.dateLabel,
                              style: const TextStyle(
                                fontFeatures: RaqimType.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: selection == null ? 'اختيار' : 'مفتوحة',
                iconName: selection == null
                    ? RaqimIcons.switchIcon
                    : RaqimIcons.play,
                color: AppColors.brand,
                tone: StatusBadgeTone.green,
              ),
            ],
          ),
          if (session != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (session.earlyUntil.trim().isNotEmpty)
                  _AttChip(
                    iconName: RaqimIcons.sunrise,
                    label:
                        'إبكار حتى ${_clockLabel(session.earlyUntil)} · '
                        '+${session.earlyPoints}',
                    tone: _AttChipTone.green,
                  ),
                if (session.lateFrom.trim().isNotEmpty)
                  _AttChip(
                    iconName: RaqimIcons.clockAlert,
                    label:
                        'تأخير من ${_clockLabel(session.lateFrom)} · '
                        '+${session.latePoints}',
                    tone: _AttChipTone.late,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          _SheetButton(
            label: 'تبديل الدورة أو الجلسة',
            iconName: RaqimIcons.switchIcon,
            onTap: _selectSession,
          ),
        ],
      ),
    );
  }

  Widget _chooseSessionEmpty(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: ShapeDecoration(
              color: AppColors.tealTint,
              shape: RaqimRadii.squircle(RaqimRadii.md),
            ),
            child: const Icon(
              Icons.today_outlined,
              size: 32,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'ابدأ باختيار الدورة والجلسة',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.h3,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'سنعرض بعدها طلابك وأزرار التسجيل المسموحة فقط.',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'اختر الدورة والجلسة',
            icon: Icons.arrow_forward,
            variant: AppButtonVariant.success,
            expand: false,
            onPressed: _selectSession,
          ),
        ],
      ),
    );
  }

  /// Prototype bulk row: «الكل حاضر» outline button at the start and the
  /// live «N حاضر · M متبقٍّ» hint at the end (plus «عرض الكل» while the
  /// remaining-only filter is active).
  Widget _bulkRow(BuildContext context) {
    final visible = _visibleRoster;
    // Never offer a bulk write before attendance is known: the targets are
    // derived from the already-present map.
    final canBulkAttendance =
        _attendanceReady &&
        visible.isNotEmpty &&
        visible.any((entry) => entry.attendanceAllowed);
    final total = _roster.length;
    final present = _attendance.length;
    final pending = (total - present).clamp(0, total).toInt();
    final hint = _attendanceReady
        ? '${formatNumber(present)} حاضر · ${formatNumber(pending)} متبقٍّ'
        : '';
    return Row(
      children: [
        _SheetButton(
          label: 'الكل حاضر',
          iconName: RaqimIcons.checkCircle,
          ghost: false,
          expand: false,
          onTap: canBulkAttendance ? _markAllPresent : null,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (_remainingOnly) ...[
                AppChip(
                  label: 'عرض الكل',
                  icon: Icons.filter_alt_off_outlined,
                  onTap: () => setState(() => _remainingOnly = false),
                ),
                const SizedBox(width: 6),
              ],
              if (hint.isNotEmpty)
                Flexible(
                  child: Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _markAllPresent() async {
    final selection = _selection;
    if (selection == null) return;
    final targets = _visibleRoster
        .where((entry) => entry.attendanceAllowed)
        .where((entry) => !_attendance.containsKey(entry.student.id))
        .toList();
    if (targets.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الكل حاضر'),
        content: Text(
          'سيتم تسجيل حضور ${targets.length} طالبًا في هذه الجلسة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    for (final entry in targets) {
      // Each write updates the local attendance map; one revalidation at the
      // end is enough for the whole batch.
      await _toggleAttendance(entry, revalidate: false);
    }
    if (!mounted) return;
    setState(() => _attendanceRevision++);
  }

  Widget _filters(BuildContext context) {
    final teams = _teams;
    // Wrap (not a horizontal scroller) so the «المتبقّون» filter is never
    // hidden off-screen when the teacher has several teams.
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        AppChip(
          label: 'الكل',
          tone: ChipTone.neutral,
          selected: _teamFilter == null,
          onTap: () => setState(() => _teamFilter = null),
        ),
        for (final team in teams)
          AppChip(
            label: team.name,
            tone: ChipTone.neutral,
            selected: _teamFilter == team.id,
            onTap: () => setState(() => _teamFilter = team.id),
          ),
        AppChip(
          label: 'المتبقّون',
          icon: Icons.pending_actions_outlined,
          tone: _remainingOnly ? ChipTone.amber : ChipTone.neutral,
          onTap: () => setState(() => _remainingOnly = !_remainingOnly),
        ),
      ],
    );
  }

  Widget _errorCard(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _rosterError ?? 'تعذّر التحميل',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          TextButton(onPressed: _loadRoster, child: const Text('إعادة')),
        ],
      ),
    );
  }
}

// ── Cover (prototype c1-today) ─────────────────────────────────────────────

/// Green cover: date kicker, «أهلًا يا أستاذ …» greeting with the sun-coloured
/// first name, the «جلسة اليوم جاهزة» line, the team/type chips, and the
/// `clipboard` (start) + `think` (end) bobbing characters.
class _TodayCover extends StatelessWidget {
  const _TodayCover({
    required this.teacherName,
    required this.roster,
    required this.rosterLoaded,
  });

  final String teacherName;
  final List<TeacherRosterEntry> roster;
  final bool rosterLoaded;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final teams = <String>[];
    final types = <String>[];
    for (final entry in roster) {
      for (final team in entry.teams) {
        final name = team.name.trim();
        if (name.isNotEmpty && !teams.contains(name)) teams.add(name);
        final type = team.typeName.trim();
        if (type.isNotEmpty && !types.contains(type)) types.add(type);
      }
    }
    final chips = <Widget>[
      if (rosterLoaded && roster.isNotEmpty)
        RaqimCoverChip(
          iconName: RaqimIcons.team,
          label:
              '${teams.isEmpty ? 'طلابي' : teams.join(' · ')} · '
              '${formatNumber(roster.length)} طالبًا',
        ),
      RaqimCoverChip(
        iconName: RaqimIcons.book,
        label: types.isEmpty ? 'قرآن كريم' : types.join(' · '),
      ),
    ];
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
                  RaqimCoverHello(
                    kicker: _todayLabel(DateTime.now()),
                    kickerIcon: RaqimIcons.calendar,
                    title: 'أهلًا يا أستاذ $teacherName',
                    highlight: teacherName,
                    subtitle:
                        'جلسة اليوم جاهزة — سجّل الحضور والتسميع لطلاب حلقتك.',
                  ),
                  RaqimCoverChips(children: chips),
                ],
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.clipboard,
          width: 118,
          bottom: 30,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم',
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.think,
          size: RaqimCoverCharSize.sm,
          atEnd: true,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

// ── Prototype sheet pieces ─────────────────────────────────────────────────

enum _AttChipTone { green, late }

/// `.r-attchip`: 30px pill with a 15px icon, 12px w800 label.
class _AttChip extends StatelessWidget {
  const _AttChip({
    required this.iconName,
    required this.label,
    required this.tone,
  });

  final String iconName;
  final String label;
  final _AttChipTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      _AttChipTone.green => (_greenL, AppColors.greenDeep),
      _AttChipTone.late => (AppColors.amberTint, AppColors.rewardText),
    };
    return Container(
      height: 30,
      padding: const EdgeInsets.fromLTRB(9, 0, 9, 1),
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(16.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RaqimIcon(iconName, size: 15, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.label,
                color: fg,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.r-btn--sm` sheet button: 44 min height, 2px border, r2 22.4 squircle.
/// [ghost] is white with teal content (session switch); otherwise white with
/// greenDeep content and the brand border (outline bulk action).
class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.iconName,
    required this.onTap,
    this.ghost = true,
    this.expand = true,
  });

  final String label;
  final String iconName;
  final VoidCallback? onTap;
  final bool ghost;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final fg = ghost ? AppColors.teal : AppColors.greenDeep;
    final border = ghost ? AppColors.line3 : AppColors.brandBorder;
    final shape = RaqimRadii.squircle(
      22.4,
      side: BorderSide(color: border, width: 2),
    );
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RaqimIcon(iconName, size: 16, color: fg),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final content = Material(
      color: AppColors.surfaceCard,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? body
          : InkWell(onTap: onTap, customBorder: shape, child: body),
    );
    return onTap == null ? Opacity(opacity: 0.42, child: content) : content;
  }
}

enum _StatTone { green, teal, amber }

/// `.t-stat`: session stat tile — 30px icon tile over an 18px w800 LTR value
/// (with optional small `/total` suffix) and a 10.5px w700 label.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.iconName,
    required this.label,
    required this.tone,
    this.value,
    this.suffix,
    this.ready = true,
  });

  final String iconName;
  final String label;
  final _StatTone tone;
  final String? value;
  final String? suffix;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final (bg, border, iconBg, iconFg) = switch (tone) {
      _StatTone.green => (
        AppColors.paper,
        AppColors.borderStructural,
        AppColors.brand,
        Colors.white,
      ),
      _StatTone.teal => (
        AppColors.tealTint,
        null,
        AppColors.paper,
        AppColors.tealLight,
      ),
      _StatTone.amber => (
        AppColors.amberTint,
        null,
        AppColors.paper,
        AppColors.rewardText,
      ),
    };
    final showValue = ready && value != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 9, 4, 8),
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(
          22.4,
          side: border == null
              ? BorderSide.none
              : BorderSide(color: border, width: 1.5),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: iconBg,
              shape: RaqimRadii.squircle(12),
            ),
            child: RaqimIcon(iconName, size: 18, color: iconFg),
          ),
          const SizedBox(height: 4),
          if (showValue)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: RaqimType.styleOf(
                        RaqimType.h3,
                        color: AppColors.textPrimary,
                      ).copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: RaqimType.tabularFigures,
                      ),
                    ),
                    if (suffix != null)
                      TextSpan(
                        text: suffix,
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                textDirection: TextDirection.ltr,
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Skeleton(width: 38, height: 16, radius: 6),
            ),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: RaqimType.styleOf(
                RaqimType.micro,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.pa-empty` for the roster: the `think` character (96px, bob) over the bold
/// title and the soft hint.
class _RosterEmpty extends StatelessWidget {
  const _RosterEmpty();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
      child: Column(
        children: [
          const RaqimCharacter(
            pose: RaqimPose.think,
            size: 96,
            motion: RaqimCharacterMotion.bob,
            semanticLabel: 'لا نتائج',
          ),
          const SizedBox(height: 4),
          Text(
            'لا طلاب في هذا التصنيف',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.title,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Text(
              'غيّر التصنيف أو أعد ضبط الحضور.',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Helpers ────────────────────────────────────────────────────────────────

const List<String> _arabicWeekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const List<String> _arabicMonths = [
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

/// Prototype `D.today.label` shape: «الأحد 27 ديسمبر 2026».
String _todayLabel(DateTime date) =>
    '${_arabicWeekdays[date.weekday - 1]} ${date.day} '
    '${_arabicMonths[date.month - 1]} ${date.year}';

/// Converts a 24h `HH:MM[:SS]` threshold into «4:00 م» / «9:30 ص».
String _clockLabel(String value) {
  final pieces = value.trim().split(':');
  if (pieces.isEmpty) return value;
  final hour24 = int.tryParse(pieces.first);
  if (hour24 == null) return value;
  final minute = pieces.length > 1 ? int.tryParse(pieces[1]) ?? 0 : 0;
  final period = hour24 < 12 ? 'ص' : 'م';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return '$hour12:${minute.toString().padLeft(2, '0')} $period';
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Teacher's display first name (prototype «محمود»), falling back to «محمود»
/// when no profile is mounted (standalone tests).
String _teacherFirstName(BuildContext context) {
  final raw = currentProfile(context)?.name.trim() ?? '';
  var cleaned = raw
      .replaceFirst(RegExp(r'^(?:أ\.|الأستاذ|الاستاذ|الشيخ|د\.)\s*'), '')
      .trim();
  if (cleaned.isEmpty) cleaned = raw;
  if (cleaned.isEmpty) return 'محمود';
  final first = cleaned.split(RegExp(r'\s+')).first;
  return first.isEmpty ? 'محمود' : first;
}
