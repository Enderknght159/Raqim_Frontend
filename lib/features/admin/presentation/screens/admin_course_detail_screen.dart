import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/state/section_loader.dart';
import '../../../../core/storage/screen_cache.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/icon_toggle_group.dart';
import '../../../../core/widgets/search_picker_field.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/admin_repository.dart';
import '../../domain/admin_capabilities.dart';
import '../../domain/admin_models.dart';
import '../../domain/student_filters.dart';
import '../../../../shared/permissions.dart';
import '../admin_shell.dart';
import '../widgets/certificate_editor_sheet.dart';
import '../widgets/course_editor_sheet.dart';
import '../widgets/course_metrics_panel.dart';
import '../widgets/selection_action_bar.dart';
import '../widgets/session_index_slider.dart';
import '../widgets/session_setup_sheet.dart';
import '../widgets/sort_sheet.dart';
import '../widgets/student_selection.dart';
import '../widgets/student_tile.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_course_message_builder.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/message_template.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/custom_message_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_send_sheet.dart';
import 'package:raqim/features/barcodes/domain/barcode_student.dart';
import 'package:raqim/features/barcodes/presentation/barcode_export_sheet.dart';

class AdminCourseDetailScreen extends StatefulWidget {
  const AdminCourseDetailScreen({super.key, required this.courseId});

  final int courseId;

  @override
  State<AdminCourseDetailScreen> createState() =>
      _AdminCourseDetailScreenState();
}

class _AdminCourseDetailScreenState extends State<AdminCourseDetailScreen> {
  static const double _railReservedWidth = 36;

  int _revision = 0;

  late Future<AdminCourseSummary?> _briefFuture;

  bool _openingEditor = false;

  bool _selecting = false;
  final Set<int> _selectedSessions = {};

  bool _loadingMessages = false;

  bool _exportingBarcodes = false;

  final StudentSelectionController _studentSelection =
      StudentSelectionController();

  final TextEditingController _studentSearch = TextEditingController();

  CourseStudentFilter _courseStudentFilters = const CourseStudentFilter();

  _CourseStudentSort _studentSort = _CourseStudentSort.points;

  List<AdminTeamRow> _studentTeamChoices = const [];

  final ScrollController _sessionsScroll = ScrollController();

  final Map<int, GlobalKey> _sessionKeys = {};

  String get _briefKey => 'admin-course-brief-${widget.courseId}';

  String get _overviewKey => 'admin-course-overview-${widget.courseId}';

  @override
  void initState() {
    super.initState();
    _briefFuture = _loadBrief();
  }

  @override
  void dispose() {
    _sessionsScroll.dispose();
    _studentSearch.dispose();
    _studentSelection.dispose();
    super.dispose();
  }

  Future<AdminCourseSummary?> _loadBrief() async {
    final cached = ScreenCache.instance.read<AdminCourseSummary>(_briefKey);
    try {
      final repo = AdminRepositoryScope.of(context);
      final briefs = await repo.courseBriefs();
      for (final c in briefs) {
        if (c.id == widget.courseId) {
          ScreenCache.instance.write(_briefKey, c);
          return c;
        }
      }
    } catch (_) {}
    return cached;
  }

  GlobalKey _sessionKey(int sessionId) => _sessionKeys.putIfAbsent(
    sessionId,
    () => GlobalKey(debugLabel: 'session-$sessionId'),
  );

  void _bumpRevision() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = AdminRepositoryScope.of(context);
    final canEdit = canEditModule(context, 'courses');
    final canDelete = canDeleteModule(context, 'courses');
    final canMessages = hasAnyAbility(context, const ['messagesExport']);
    return DefaultTabController(
      length: 4,
      child: ListenableBuilder(
        listenable: _studentSelection,
        builder: (context, _) => PopScope(
          // Back cancels student selection instead of leaving the course.
          canPop: !_studentSelection.active,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && _studentSelection.active) {
              _studentSelection.end();
            }
          },
          child: Scaffold(
            appBar: AppBar(
              title: FutureBuilder<AdminCourseSummary?>(
                future: _briefFuture,
                initialData: ScreenCache.instance.read<AdminCourseSummary>(
                  _briefKey,
                ),
                builder: (context, snapshot) =>
                    Text(snapshot.data?.name ?? 'الدورة'),
              ),
              actions: [
                if (hasAnyAbility(context, const ['barcodeExport']))
                  _exportingBarcodes
                      ? const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 18),
                          child: Center(
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        )
                      : IconButton(
                          tooltip: 'طباعة الباركودات',
                          icon: const Icon(Icons.qr_code_2),
                          onPressed: _exportBarcodes,
                        ),
                // Rare bulk action: a compact AppBar icon, never a FAB over the
                // list, and hidden while the user is selecting students.
                if (canMessages && !_studentSelection.active)
                  _loadingMessages
                      ? const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 18),
                          child: Center(
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        )
                      : IconButton(
                          key: const Key('course-messages-action'),
                          tooltip: 'رسائل الدورة',
                          icon: const Icon(Icons.chat_bubble_outline),
                          onPressed: _sendCourseMessages,
                        ),
                if (canEdit)
                  if (_openingEditor)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else
                    IconButton(
                      tooltip: 'تعديل الدورة',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: _editCourse,
                    ),
              ],
              bottom: const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  Tab(text: 'الجلسات'),
                  Tab(text: 'الامتحانات'),
                  Tab(text: 'الطلاب'),
                  Tab(text: 'الشهادات'),
                ],
              ),
            ),
            body: Column(
              children: [
                AsyncSection<AdminCourseSummary>(
                  cacheKey: _overviewKey,
                  cacheTtl: const Duration(seconds: 15),
                  revision: _revision,
                  load: () async {
                    final summary = await repo.courseSummary(
                      widget.courseId,
                      withSeries: true,
                    );
                    if (summary == null) throw StateError('course');
                    return summary;
                  },
                  skeleton: _overviewSkeleton(context),
                  builder: (context, summary) =>
                      _overviewCard(context, summary),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _sessionsSection(
                        context,
                        repo,
                        canEdit: canEdit,
                        canDelete: canDelete,
                      ),
                      _examsSection(context, repo),
                      _studentsSection(context, repo),
                      _certificatesSection(context, repo),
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

  Future<void> _editCourse() async {
    if (_openingEditor) return;
    var summary = ScreenCache.instance.read<AdminCourseSummary>(_overviewKey);
    if (summary == null) {
      setState(() => _openingEditor = true);
      try {
        summary = await AdminRepositoryScope.of(
          context,
        ).courseSummary(widget.courseId, withSeries: false);
      } catch (_) {
        summary = null;
      }
      if (!mounted) return;
      setState(() => _openingEditor = false);
    }
    final course = summary;
    if (course == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذر تحميل بيانات الدورة')));
      return;
    }
    final result = await showCourseEditorSheet(context, course: course);
    if (!mounted || result == null) return;
    if (result == CourseEditorResult.deleted) {
      context.pop();
      return;
    }
    setState(() {
      _briefFuture = _loadBrief();
      _revision++;
    });
  }

  Future<void> _sendCourseMessages() async {
    if (_loadingMessages) return;
    setState(() => _loadingMessages = true);
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void notify(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    try {
      final summary =
          ScreenCache.instance.read<AdminCourseSummary>(_overviewKey) ??
          await repo.courseSummary(widget.courseId, withSeries: false);
      if (summary == null) throw StateError('course');
      final settings = await WhatsAppStore.instance.loadSettings();
      final groups = await WhatsAppCourseMessageBuilder(repo).build(
        courseId: widget.courseId,
        courseName: summary.name,
        dateLabel: formatDate(DateTime.now()),
        studentIds: const [],
        linksByStudent: null,
        includeLinks: settings.linksEnabled,
        allPhones: settings.allPhonesDefault,
      );
      if (!mounted) return;
      setState(() => _loadingMessages = false);
      if (groups.isEmpty) {
        notify('لا أرقام متاحة للطلاب');
        return;
      }
      await showWhatsAppSendSheet(
        context,
        recipients: const [],
        groups: groups,
        scope: WhatsAppMessageScope.course,
        title: 'رسائل الدورة',
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMessages = false);
      notify('تعذر تحميل رسائل الدورة');
    }
  }

  Future<void> _exportBarcodes() async {
    if (_exportingBarcodes) return;
    setState(() => _exportingBarcodes = true);
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final board = await repo.leaderboard(widget.courseId);
      final codes = await repo.barcodesFor([
        for (final entry in board.entries) entry.student.id,
      ]);
      final title =
          ScreenCache.instance.read<AdminCourseSummary>(_overviewKey)?.name ??
          'الدورة';
      final students = [
        for (final entry in board.entries)
          BarcodeStudent(
            id: entry.student.id,
            name: entry.student.name,
            code: codes[entry.student.id] ?? '',
          ),
      ];
      if (!mounted) return;
      setState(() => _exportingBarcodes = false);
      await showBarcodeExportSheet(context, title: title, students: students);
    } catch (_) {
      if (!mounted) return;
      setState(() => _exportingBarcodes = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('تعذّر تحميل طلاب الدورة')),
        );
    }
  }

  Widget _overviewCard(BuildContext context, AdminCourseSummary c) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StatusBadge(
                  label: c.isActive ? 'نشطة' : 'منتهية',
                  color: c.isActive ? tokens.brand : tokens.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Tooltip(
                        message: 'مدة الدورة',
                        child: Icon(
                          Icons.calendar_today_outlined,
                          size: 14,
                          color: tokens.textMuted,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          '${formatDate(c.startDate)} – ${formatDate(c.endDate)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: tokens.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            CourseMetricsPanel(
              attendancePercent: c.attendancePercent,
              series: c.series,
              studentsCount: c.studentsCount,
              sessionsCount: c.sessionsCount,
              lastPresent: c.lastSessionTotal > 0 ? c.lastSessionPresent : null,
              lastTotal: c.lastSessionTotal > 0 ? c.lastSessionTotal : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _overviewSkeleton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Skeleton(width: 54, height: 22, radius: 8),
                Spacer(),
                Skeleton(width: 132, height: 12),
              ],
            ),
            const SizedBox(height: 12),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: Skeleton(height: 92, radius: 12)),
                SizedBox(width: 14),
                Skeleton(width: 84, height: 84, radius: 42),
              ],
            ),
            const SizedBox(height: 14),
            const Row(
              children: [
                Skeleton(width: 62, height: 14),
                SizedBox(width: 16),
                Skeleton(width: 62, height: 14),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabSkeleton({
    int rows = 3,
    bool showAction = true,
    bool reserveRail = false,
  }) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        reserveRail ? 16 + _railReservedWidth : 16,
        12,
      ),
      children: [
        if (showAction) ...[
          const Skeleton(height: 44, radius: 12),
          const SizedBox(height: 14),
        ],
        const Skeleton(height: 18, width: 120),
        const SizedBox(height: 10),
        for (var i = 0; i < rows; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          const Skeleton(height: 48, radius: 12),
        ],
      ],
    );
  }

  Widget _sessionsSection(
    BuildContext context,
    AdminRepository repo, {
    required bool canEdit,
    required bool canDelete,
  }) {
    return AsyncSection<List<AdminSessionRow>>(
      cacheKey: 'admin-course-sessions-${widget.courseId}',
      cacheTtl: const Duration(seconds: 15),
      revision: _revision,
      delay: const Duration(milliseconds: 60),
      load: () => repo.courseSessions(widget.courseId),
      skeleton: _tabSkeleton(rows: 4, showAction: canEdit, reserveRail: true),
      builder: (context, sessions) => _sessionsTab(
        context,
        sessions,
        canEdit: canEdit,
        canDelete: canDelete,
      ),
    );
  }

  Widget _sessionsTab(
    BuildContext context,
    List<AdminSessionRow> loaded, {
    required bool canEdit,
    required bool canDelete,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final sessions = loaded.reversed.toList(growable: false);
    return Stack(
      children: [
        ListView(
          controller: _sessionsScroll,
          padding: EdgeInsets.fromLTRB(16, 12, 16 + _railReservedWidth, 12),
          children: [
            if (canEdit) ...[
              AppButton(
                label: 'إنشاء جلسة اليوم',
                icon: Icons.today_outlined,
                onPressed: () => _createTodaySession(loaded),
              ),
              const SizedBox(height: 12),
            ],
            SectionHeader(
              icon: Icons.event_note_outlined,
              title: 'الجلسات',
              trailing: sessions.isNotEmpty && canDelete
                  ? TextButton(
                      onPressed: () => setState(() {
                        _selecting = !_selecting;
                        _selectedSessions.clear();
                      }),
                      child: Text(_selecting ? 'إلغاء التحديد' : 'تحديد'),
                    )
                  : null,
            ),
            const SizedBox(height: 8),
            if (sessions.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: Text('لا جلسات بعد')),
              )
            else
              for (var i = 0; i < sessions.length; i++) ...[
                _sessionCard(context, tokens, sessions[i]),
                if (i != sessions.length - 1) const SizedBox(height: 8),
              ],
            if (_selecting) ...[
              const SizedBox(height: 12),
              AppButton(
                label: 'حذف المحدد (${_selectedSessions.length})',
                icon: Icons.delete_outline,
                variant: AppButtonVariant.destructive,
                onPressed: _selectedSessions.isEmpty
                    ? null
                    : _deleteSelectedSessions,
              ),
            ],
          ],
        ),
        if (sessions.isNotEmpty)
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            child: SessionIndexSlider(
              labels: [for (final s in sessions) '${s.index}'],
              onSelected: (index) => _jumpToSession(index, sessions),
            ),
          ),
      ],
    );
  }

  void _jumpToSession(int index, List<AdminSessionRow> sessions) {
    if (index < 0 || index >= sessions.length) return;
    final key = _sessionKey(sessions[index].id);
    final target = key.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignment: 0.06,
      );
      return;
    }
    // Lazy list: jump proportionally, then settle with ensureVisible.
    if (!_sessionsScroll.hasClients) return;
    final position = _sessionsScroll.position;
    final last = sessions.length - 1;
    final fraction = last == 0 ? 0.0 : index / last;
    final guess =
        position.minScrollExtent +
        (position.maxScrollExtent - position.minScrollExtent) * fraction;
    _sessionsScroll.jumpTo(
      guess
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final built = key.currentContext;
      if (built == null) return;
      Scrollable.ensureVisible(
        built,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignment: 0.06,
      );
    });
  }

  Widget _sessionCard(
    BuildContext context,
    AppTokens tokens,
    AdminSessionRow s,
  ) {
    final selected = _selectedSessions.contains(s.id);
    final caption = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: tokens.textSecondary);
    return AppCard(
      key: _sessionKey(s.id),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: _selecting && selected ? tokens.brandTint : null,
      borderColor: _selecting && selected ? tokens.brandBorder : null,
      onTap: () {
        if (_selecting) {
          setState(() {
            if (!_selectedSessions.add(s.id)) _selectedSessions.remove(s.id);
          });
        } else {
          _openSession(s.id);
        }
      },
      onLongPress: () => setState(() {
        _selecting = true;
        _selectedSessions.add(s.id);
      }),
      child: Row(
        children: [
          if (_selecting) ...[
            Tooltip(
              message: selected ? 'إلغاء التحديد' : 'تحديد الجلسة',
              triggerMode: TooltipTriggerMode.longPress,
              child: Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 20,
                color: selected ? tokens.brand : tokens.textMuted,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: tokens.brand,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '#${s.index}',
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                height: 1.3,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: tokens.textMuted,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    formatDate(s.date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: caption?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'الحضور',
            triggerMode: TooltipTriggerMode.longPress,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.groups_outlined, size: 14, color: tokens.textMuted),
                const SizedBox(width: 4),
                Text(
                  '${s.present}/${s.total}',
                  style: caption?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_left, size: 20, color: tokens.borderStructural),
        ],
      ),
    );
  }

  Future<void> _openSession(int sessionId) async {
    await context.push('/admin/sessions/$sessionId');
    _bumpRevision();
  }

  Future<void> _createTodaySession(List<AdminSessionRow> sessions) async {
    final repo = AdminRepositoryScope.of(context);
    final last = sessions.isEmpty ? null : sessions.last;
    final setup = await showSessionSetupSheet(
      context,
      title: 'إعداد الجلسة الجديدة',
      initial: SessionSetupValues(
        earlyPoints: last?.earlyPoints ?? 3,
        midPoints: last?.midPoints ?? 2,
        latePoints: last?.latePoints ?? 1,
        earlyUntil: last?.earlyUntil ?? '16:00',
        lateFrom: last?.lateFrom ?? '16:30',
        date: DateTime.now(),
      ),
    );
    if (setup == null || !mounted) return;
    final id = await repo.addSession(widget.courseId, setup.date);
    await repo.updateSession(
      id,
      earlyPoints: setup.earlyPoints,
      midPoints: setup.midPoints,
      latePoints: setup.latePoints,
      earlyUntil: setup.earlyUntil,
      lateFrom: setup.lateFrom,
      date: setup.date,
    );
    if (!mounted) return;
    _bumpRevision();
    await context.push('/admin/sessions/$id');
    _bumpRevision();
  }

  Future<void> _deleteSelectedSessions() async {
    final ids = _selectedSessions.toList();
    if (ids.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الجلسات'),
        content: Text('حذف ${ids.length} جلسة وكل سجلاتها؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final snapshot = await repo.deleteSessionsWithRecords(ids);
    if (!mounted) return;
    setState(() {
      _selecting = false;
      _selectedSessions.clear();
    });
    _bumpRevision();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('حُذفت ${ids.length} جلسة وسجلاتها'),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: 'تراجع',
            onPressed: () async {
              await repo.restoreSessions(snapshot);
              _bumpRevision();
            },
          ),
        ),
      );
  }

  Widget _examsSection(BuildContext context, AdminRepository repo) {
    return AsyncSection<List<AdminContentItem>>(
      cacheKey: 'admin-course-exams-${widget.courseId}',
      cacheTtl: const Duration(seconds: 15),
      revision: _revision,
      delay: const Duration(milliseconds: 80),
      load: () => repo.courseExams(widget.courseId),
      skeleton: _tabSkeleton(rows: 3),
      builder: (context, exams) => _examsTab(context, exams),
    );
  }

  Widget _examsTab(BuildContext context, List<AdminContentItem> exams) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppButton(
          label: 'إضافة امتحان',
          icon: Icons.add,
          onPressed: () => _addExam(context),
        ),
        const SizedBox(height: 16),
        const SectionHeader(
          icon: Icons.assignment_outlined,
          title: 'الامتحانات',
        ),
        const SizedBox(height: 8),
        if (exams.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: Text('لا امتحانات')),
          )
        else
          for (final e in exams) ...[
            _examCard(context, tokens, e),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  (IconData, Color) _examIcon(AppTokens tokens, AdminContentItem e) {
    final haystack = '${e.name} ${e.subtitle ?? ''}';
    if (haystack.contains('نهائي')) {
      return (Icons.emoji_events_outlined, tokens.reward);
    }
    if (haystack.contains('شفهي')) {
      return (Icons.record_voice_over_outlined, tokens.infoLight);
    }
    if (haystack.contains('سبر') || haystack.contains('كتابي')) {
      return (Icons.description_outlined, tokens.accentMatn);
    }
    return (Icons.assignment_outlined, tokens.brand);
  }

  Widget _examCard(BuildContext context, AppTokens tokens, AdminContentItem e) {
    final (icon, color) = _examIcon(tokens, e);
    final subtitle = e.subtitle?.trim();
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: () => _openExam(e.id),
      child: Row(
        children: [
          IconTile(icon: icon, color: color, size: 36, iconSize: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_left, size: 20, color: tokens.borderStructural),
        ],
      ),
    );
  }

  Future<void> _openExam(int examId) async {
    await context.push('/admin/courses/${widget.courseId}/exams/$examId');
    _bumpRevision();
  }

  Future<void> _addExam(BuildContext context) async {
    final repo = AdminRepositoryScope.of(context);
    final subjects = await repo.subjects();
    if (!context.mounted) return;
    final maxMark = TextEditingController(text: '100');
    final minSuccess = TextEditingController(text: '50');
    final points = TextEditingController(text: '0');
    String subjectName = subjects.isEmpty ? '' : subjects.first.name;
    var type = 'final';
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 0,
            bottom: 28 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'امتحان جديد',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                SearchPickerField<String>(
                  label: 'اختر المادة',
                  items: subjects.map((s) => s.name).toList(),
                  titleBuilder: (name) => name,
                  subtitleBuilder: null,
                  value: subjectName.isEmpty ? null : subjectName,
                  onChanged: (name) => setSheetState(() => subjectName = name),
                ),
                const SizedBox(height: 12),
                Text(
                  'النوع',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).extension<AppTokens>()!.textMuted,
                  ),
                ),
                const SizedBox(height: 6),
                IconToggleGroup<String>(
                  value: type,
                  onChanged: (v) => setSheetState(() => type = v),
                  options: const [
                    IconToggleOption(
                      value: 'oral',
                      icon: Icons.record_voice_over_outlined,
                      label: 'شفهي',
                    ),
                    IconToggleOption(
                      value: 'writtenProbe',
                      icon: Icons.description_outlined,
                      label: 'سبر كتابي',
                    ),
                    IconToggleOption(
                      value: 'final',
                      icon: Icons.emoji_events_outlined,
                      label: 'اختبار نهائي',
                      color: Color(0xFFF59E0B),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: maxMark,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'الدرجة القصوى',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: minSuccess,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'درجة النجاح',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: points,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'النقاط'),
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: 'إنشاء',
                  onPressed: () async {
                    if (subjectName.trim().isEmpty) return;
                    await repo.addExam(
                      courseId: widget.courseId,
                      subjectName: subjectName.trim(),
                      type: type,
                      maxMark: int.tryParse(maxMark.text) ?? 100,
                      minSuccessMark: int.tryParse(minSuccess.text) ?? 50,
                      points: int.tryParse(points.text) ?? 0,
                    );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    _bumpRevision();
  }

  Widget _certificatesSection(BuildContext context, AdminRepository repo) {
    return AsyncSection<List<AdminCertificateRow>>(
      cacheKey: 'admin-course-certificates-${widget.courseId}',
      cacheTtl: const Duration(seconds: 15),
      revision: _revision,
      delay: const Duration(milliseconds: 120),
      load: () => repo.courseCertificates(widget.courseId),
      skeleton: _tabSkeleton(rows: 3),
      builder: (context, certificates) =>
          _certificatesTab(context, certificates),
    );
  }

  Widget _certificatesTab(
    BuildContext context,
    List<AdminCertificateRow> certificates,
  ) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppButton(
          label: 'إضافة شهادة قرآن',
          icon: Icons.school_outlined,
          onPressed: _addCertificate,
        ),
        const SizedBox(height: 16),
        const SectionHeader(
          icon: Icons.school_outlined,
          title: 'شهادات القرآن',
        ),
        const SizedBox(height: 8),
        if (certificates.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: Text('لا شهادات في هذه الدورة')),
          )
        else
          for (final c in certificates) ...[
            _certificateTile(context, tokens, c),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Widget _certificateTile(
    BuildContext context,
    AppTokens tokens,
    AdminCertificateRow c,
  ) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: () => _showCertificateDetails(c),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: tokens.reward.withValues(alpha: 0.15),
                child: Icon(
                  Icons.school_outlined,
                  size: 22,
                  color: tokens.reward,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.studentName.isEmpty
                          ? 'طالب #${c.studentId}'
                          : c.studentName,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'الجزء ${c.startJuz} – ${c.endJuz} • ${formatDate(c.date)}',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left, color: tokens.borderStructural),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusBadge(label: '${c.mark}/100', color: tokens.reward),
              StatusBadge(
                label: c.byHeart ? 'عن ظهر قلب' : 'عن حاضر',
                color: c.byHeart ? tokens.brand : tokens.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showCertificateDetails(AdminCertificateRow c) async {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    await showAppSheet<void>(
      context: context,
      maxWidth: 560,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: tokens.reward.withValues(alpha: 0.15),
                  child: Icon(Icons.school_outlined, color: tokens.reward),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    c.studentName.isEmpty
                        ? 'طالب #${c.studentId}'
                        : c.studentName,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                children: [
                  _detailRow(
                    context,
                    'نطاق الأجزاء',
                    '${c.startJuz} - ${c.endJuz}',
                  ),
                  _detailRow(context, 'الدرجة', '${c.mark}/100'),
                  _detailRow(
                    context,
                    'طريقة الأداء',
                    c.byHeart ? 'عن ظهر قلب' : 'عن حاضر',
                  ),
                  _detailRow(context, 'التاريخ', formatDate(c.date)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'تعديل الشهادة',
              icon: Icons.edit_outlined,
              onPressed: () {
                Navigator.of(sheetContext).pop();
                _editCertificate(c);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(BuildContext context, String label, String value) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: tokens.textMuted)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Future<int> _certificatePoints() async {
    final cached = ScreenCache.instance.read<AdminCourseSummary>(_overviewKey);
    if (cached != null) return cached.certificatePoints;
    try {
      final summary = await AdminRepositoryScope.of(
        context,
      ).courseSummary(widget.courseId, withSeries: false);
      return summary?.certificatePoints ?? 10;
    } catch (_) {
      return 10;
    }
  }

  Future<void> _addCertificate() async {
    final points = await _certificatePoints();
    if (!mounted) return;
    final saved = await showCertificateEditorSheet(
      context,
      courseId: widget.courseId,
      certificatePoints: points,
    );
    if (saved == true && mounted) _bumpRevision();
  }

  Future<void> _editCertificate(AdminCertificateRow certificate) async {
    final points = await _certificatePoints();
    if (!mounted) return;
    final saved = await showCertificateEditorSheet(
      context,
      courseId: widget.courseId,
      certificatePoints: points,
      existing: certificate,
    );
    if (saved == true && mounted) _bumpRevision();
  }

  String get _studentFilterKey {
    final query = _courseStudentFilters
        .toQuery()
        .entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('&');
    return query.isEmpty ? 'all' : query;
  }

  Widget _studentsSection(BuildContext context, AdminRepository repo) {
    return AsyncSection<_CourseStudentsData>(
      cacheKey:
          'admin-course-students-${widget.courseId}-${_studentSort.name}-'
          '$_studentFilterKey',
      cacheTtl: const Duration(seconds: 15),
      revision: _revision,
      delay: const Duration(milliseconds: 100),
      load: () => _loadCourseStudents(repo),
      skeleton: _tabSkeleton(rows: 4, showAction: false),
      builder: (context, data) => _studentsTab(context, data),
    );
  }

  /// Prefer the course-student stats endpoint (rank + points + attendance,
  /// pages and juz). When the response has no stats (old server or a
  /// 403/404/405/422 fallback already mapped by the repository), reuse the
  /// leaderboard mapping instead of ever faking zeros.
  Future<_CourseStudentsData> _loadCourseStudents(AdminRepository repo) async {
    try {
      final page = await repo.courseStudents(
        widget.courseId,
        includeStats: true,
        sort: _studentSort.serverKey,
        order: _studentSort.order,
        filters: _courseStudentFilters,
        pageSize: 200,
      );
      final rows = page.items;
      final statsPresent = rows.any((row) => row.hasStats);
      if (rows.isNotEmpty && !statsPresent) {
        return _leaderboardStudents(repo);
      }
      return _CourseStudentsData(
        rows: rows,
        hasStats:
            statsPresent ||
            (rows.isEmpty && AdminCapabilities.current.courseStudentStats),
      );
    } catch (_) {
      return _leaderboardStudents(repo);
    }
  }

  Future<_CourseStudentsData> _leaderboardStudents(AdminRepository repo) async {
    try {
      final board = await repo.leaderboard(widget.courseId);
      final rows =
          [
            for (final entry in board.entries)
              AdminCourseStudentRow(
                student: AdminStudentRow(
                  id: entry.student.id,
                  name: entry.student.name,
                  teamNames: '',
                  yearOfBirth: entry.student.yearOfBirth,
                ),
                rank: entry.rank,
                points: entry.points,
              ),
          ]..sort((a, b) {
            if (_studentSort == _CourseStudentSort.name) {
              return a.name.compareTo(b.name);
            }
            return b.points.compareTo(a.points);
          });
      return _CourseStudentsData(rows: rows, hasStats: false);
    } catch (_) {
      return const _CourseStudentsData(rows: [], hasStats: false);
    }
  }

  Future<void> _pickStudentSort({required bool withStats}) async {
    final selected = await showSortSheet<_CourseStudentSort>(
      context,
      title: 'ترتيب الطلاب',
      selected: withStats
          ? _studentSort
          : (_studentSort == _CourseStudentSort.name
                ? _CourseStudentSort.name
                : _CourseStudentSort.points),
      options: [
        (
          value: _CourseStudentSort.points,
          label: 'النقاط',
          icon: Icons.leaderboard_outlined,
        ),
        (
          value: _CourseStudentSort.name,
          label: 'الاسم',
          icon: Icons.sort_by_alpha,
        ),
        if (withStats) ...[
          (
            value: _CourseStudentSort.attendance,
            label: 'نسبة الحضور',
            icon: Icons.percent,
          ),
          (
            value: _CourseStudentSort.pages,
            label: 'صفحات القرآن',
            icon: Icons.menu_book_outlined,
          ),
          (
            value: _CourseStudentSort.juz,
            label: 'الأجزاء',
            icon: Icons.auto_stories_outlined,
          ),
        ],
      ],
    );
    if (selected != null && mounted && selected != _studentSort) {
      setState(() => _studentSort = selected);
    }
  }

  Future<void> _openStudentFilters({required bool withStats}) async {
    var teams = _studentTeamChoices;
    if (withStats && teams.isEmpty) {
      try {
        teams = await AdminRepositoryScope.of(context).teams();
      } catch (_) {
        teams = const [];
      }
      if (!mounted) return;
      if (teams.isNotEmpty) setState(() => _studentTeamChoices = teams);
    }
    if (!mounted) return;
    final result = await showAppSheet<CourseStudentFilter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _CourseStudentFilterSheet(
        initial: _courseStudentFilters,
        teams: withStats ? teams : const [],
        withStats: withStats,
      ),
    );
    if (result != null && mounted) {
      setState(() => _courseStudentFilters = result);
    }
  }

  List<AdminCourseStudentRow> _visibleStudents(_CourseStudentsData data) {
    final query = _studentSearch.text.trim().toLowerCase();
    return [
      for (final row in data.rows)
        if (_matchesCourseFilters(row, data.hasStats, query)) row,
    ];
  }

  bool _matchesCourseFilters(
    AdminCourseStudentRow row,
    bool withStats,
    String query,
  ) {
    if (query.isNotEmpty && !row.name.toLowerCase().contains(query)) {
      return false;
    }
    final filters = _courseStudentFilters;
    if (filters.minPoints != null && row.points < filters.minPoints!) {
      return false;
    }
    if (filters.hasPoints != null && (row.points > 0) != filters.hasPoints) {
      return false;
    }
    if (filters.teamIds.isNotEmpty) {
      final ids = row.student.teamIds;
      if (ids.isEmpty || !ids.any(filters.teamIds.contains)) return false;
    }
    if (!withStats) return true;
    if (filters.minAttendance != null &&
        (row.attendancePercent ?? -1) < filters.minAttendance!) {
      return false;
    }
    if (filters.minPages != null &&
        (row.memorizedPages ?? -1) < filters.minPages!) {
      return false;
    }
    if (filters.minJuz != null && (row.testedJuz ?? -1) < filters.minJuz!) {
      return false;
    }
    return true;
  }

  /// Explicit «تحديد» entry point: opens selection mode with nothing picked,
  /// so a tap on a row is an intentional choice.
  void _startCourseSelection(AdminStudentRow first) {
    _studentSelection.begin(first.id, first);
    _studentSelection.clear();
  }

  Widget _courseSelectionHeader(
    AppTokens tokens,
    List<AdminStudentRow> visible, {
    VoidCallback? onSort,
    bool sortActive = false,
  }) {
    final allSelected =
        visible.isNotEmpty &&
        visible.every((row) => _studentSelection.contains(row.id));
    return Container(
      color: tokens.brandTint,
      padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 8, 0),
      child: Row(
        children: [
          IconButton(
            key: const Key('course-selection-close'),
            tooltip: 'إنهاء التحديد',
            icon: const Icon(Icons.close, size: 20),
            color: tokens.brandText,
            onPressed: _studentSelection.end,
          ),
          Expanded(
            child: Text(
              '${_studentSelection.count} محدد',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.brandText,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          TextButton(
            key: const Key('course-selection-all'),
            onPressed: visible.isEmpty
                ? null
                : () {
                    if (allSelected) {
                      _studentSelection.deselectVisible(
                        visible.map((row) => row.id),
                      );
                    } else {
                      _studentSelection.selectAllVisible(visible);
                    }
                  },
            child: Text(
              allSelected ? 'إلغاء التحديد' : 'تحديد الكل',
              style: TextStyle(color: tokens.brandText),
            ),
          ),
          if (onSort != null)
            IconButton(
              key: const Key('course-selection-sort'),
              tooltip: 'ترتيب',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.sort,
                size: 20,
                color: tokens.brandText.withValues(
                  alpha: sortActive ? 1 : 0.75,
                ),
              ),
              onPressed: onSort,
            ),
        ],
      ),
    );
  }

  String _teamName(int id) {
    for (final team in _studentTeamChoices) {
      if (team.id == id) return team.name;
    }
    return 'فريق $id';
  }

  List<Widget> _activeCourseFilterChips(AppTokens tokens, bool withStats) {
    final filters = _courseStudentFilters;
    final chips = <Widget>[];
    void add(Key key, String label, CourseStudentFilter next) {
      chips.add(
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 6),
          child: AppChip(
            key: key,
            label: label,
            icon: Icons.close,
            color: tokens.brandText,
            onTap: () => setState(() => _courseStudentFilters = next),
          ),
        ),
      );
    }

    if (filters.hasPoints != null) {
      add(
        const ValueKey('course-filter-chip-has-points'),
        filters.hasPoints! ? 'له نقاط' : 'بلا نقاط',
        filters.copyWith(clearHasPoints: true),
      );
    }
    if (filters.minPoints != null) {
      add(
        const ValueKey('course-filter-chip-points'),
        'النقاط ≥ ${filters.minPoints}',
        filters.copyWith(clearPoints: true),
      );
    }
    if (withStats && filters.minAttendance != null) {
      add(
        const ValueKey('course-filter-chip-attendance'),
        'الحضور ≥ ${filters.minAttendance}%',
        filters.copyWith(clearAttendance: true),
      );
    }
    if (withStats && filters.minPages != null) {
      add(
        const ValueKey('course-filter-chip-pages'),
        'الصفحات ≥ ${filters.minPages}',
        filters.copyWith(clearPages: true),
      );
    }
    if (withStats && filters.minJuz != null) {
      add(
        const ValueKey('course-filter-chip-juz'),
        'الأجزاء ≥ ${filters.minJuz}',
        filters.copyWith(clearJuz: true),
      );
    }
    if (filters.teamIds.isNotEmpty) {
      final label = filters.teamIds.length == 1
          ? _teamName(filters.teamIds.first)
          : '${filters.teamIds.length} فرق';
      add(
        const ValueKey('course-filter-chip-team'),
        label,
        filters.copyWith(teamIds: const []),
      );
    }
    if (chips.length > 1) {
      chips.add(
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 6),
          child: AppChip(
            key: const ValueKey('course-filter-chip-clear'),
            label: 'مسح الكل',
            icon: Icons.filter_alt_off_outlined,
            color: tokens.textMuted,
            onTap: () => setState(
              () => _courseStudentFilters = const CourseStudentFilter(),
            ),
          ),
        ),
      );
    }
    return chips;
  }

  Widget _rankBadge(AppTokens tokens, int rank, int studentId) {
    final top = rank >= 1 && rank <= 3;
    final color = switch (rank) {
      1 => tokens.reward,
      2 => const Color(0xFF9AA5B1),
      3 => const Color(0xFFB08968),
      _ => tokens.textMuted,
    };
    return Container(
      key: ValueKey('course-rank-$studentId'),
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: top ? color.withValues(alpha: 0.16) : tokens.brandTint,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$rank',
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: top ? color : tokens.textMuted,
        ),
      ),
    );
  }

  String _studentMeta(AdminCourseStudentRow row, bool withStats) {
    final parts = <String>['${row.points} نقطة'];
    if (withStats) {
      final attended = row.attendedSessions;
      final total = row.sessionsCount;
      final percent = row.attendancePercent;
      if (attended != null && total != null) {
        parts.add(
          percent == null
              ? 'حضر $attended/$total'
              : 'حضر $attended/$total (${_percentLabel(percent)})',
        );
      } else if (percent != null) {
        parts.add('حضور ${_percentLabel(percent)}');
      }
      if (row.memorizedPages != null) {
        parts.add('${row.memorizedPages} صفحة');
      }
      if (row.testedJuz != null) parts.add('${row.testedJuz} جزء');
    }
    if (row.student.yearOfBirth != null) {
      parts.add('ميلاد ${row.student.yearOfBirth}');
    }
    return parts.join(' • ');
  }

  /// While a filter is active, the row shows only the metric(s) that filter is
  /// about, as icon + number, so the filtered value is never pushed out of the
  /// line by the other counters. Returns null when no metric filter is active
  /// (the default text meta is used instead).
  Widget? _filteredStudentMeta(AdminCourseStudentRow row, bool withStats) {
    final filters = _courseStudentFilters;
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final style = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(fontSize: 12, color: tokens.textMuted);
    final parts = <Widget>[];

    void add(IconData icon, String value, String label) {
      parts.add(
        Semantics(
          label: '$label $value',
          container: true,
          excludeSemantics: true,
          child: Tooltip(
            message: label,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13, color: tokens.textMuted),
                const SizedBox(width: 3),
                Text(value, style: style, textDirection: TextDirection.ltr),
              ],
            ),
          ),
        ),
      );
    }

    if (filters.minPoints != null || filters.hasPoints != null) {
      add(Icons.star_rounded, '${row.points}', 'النقاط');
    }
    if (withStats && filters.minAttendance != null) {
      final percent = row.attendancePercent;
      if (percent != null) {
        add(Icons.percent_rounded, _percentLabel(percent), 'الحضور');
      }
    }
    if (withStats && filters.minPages != null) {
      final pages = row.memorizedPages;
      if (pages != null) add(Icons.menu_book_outlined, '$pages', 'الصفحات');
    }
    if (withStats && filters.minJuz != null) {
      final juz = row.testedJuz;
      if (juz != null) add(Icons.auto_stories_outlined, '$juz', 'الأجزاء');
    }
    if (parts.isEmpty) return null;
    return Wrap(spacing: 10, runSpacing: 2, children: parts);
  }

  String _percentLabel(double value) {
    final rounded = value.roundToDouble();
    final text = (value - rounded).abs() < 0.05
        ? rounded.toInt().toString()
        : value.toStringAsFixed(1);
    return '$text%';
  }

  Future<void> _showBarcodesFor(List<({int id, String name})> students) async {
    if (students.isEmpty || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final codes = await repo.barcodesFor([
        for (final student in students) student.id,
      ]);
      if (!mounted) return;
      final title =
          ScreenCache.instance.read<AdminCourseSummary>(_overviewKey)?.name ??
          'الدورة';
      await showBarcodeExportSheet(
        context,
        title: title,
        students: [
          for (final student in students)
            BarcodeStudent(
              id: student.id,
              name: student.name,
              code: codes[student.id] ?? '',
            ),
        ],
      );
    } catch (_) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('تعذّر تحميل بيانات الطلاب')),
        );
    }
  }

  Future<void> _showSelectedPhones(List<AdminStudentRow> students) async {
    if (students.isEmpty || !mounted) return;
    await showStudentPhonesSheet(
      context,
      AdminRepositoryScope.of(context),
      students,
    );
  }

  Future<void> _messageStudents(
    List<AdminStudentRow> students, {
    required String courseName,
    required Map<int, int> pointsById,
  }) async {
    if (students.isEmpty || !mounted) return;
    await showCustomMessageSheet(
      context,
      repository: AdminRepositoryScope.of(context),
      students: students,
      scopeLabel: 'الطلاب',
      dataFor: (row) => MessageTemplateData.fromStudent(
        row,
        course: courseName,
        points: pointsById[row.id],
      ),
    );
  }

  Widget _studentsTab(BuildContext context, _CourseStudentsData data) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final canBarcode = hasAnyAbility(context, const ['barcodeExport']);
    final canMessages = hasAnyAbility(context, const ['messagesExport']);
    final courseName =
        ScreenCache.instance.read<AdminCourseSummary>(_overviewKey)?.name ??
        'الدورة';
    final pointsById = {for (final row in data.rows) row.id: row.points};
    final filterCount = _courseStudentFilters.activeCount;
    return ListenableBuilder(
      listenable: _studentSelection,
      builder: (context, _) {
        final visible = _visibleStudents(data);
        final rows = [for (final row in visible) row.student];
        final selecting = _studentSelection.active;
        final chips = _activeCourseFilterChips(tokens, data.hasStats);
        return Column(
          children: [
            SizedBox(
              height: 60,
              child: selecting
                  ? _courseSelectionHeader(
                      tokens,
                      rows,
                      onSort: () => _pickStudentSort(withStats: data.hasStats),
                      sortActive: _studentSort != _CourseStudentSort.points,
                    )
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'الطلاب (${visible.length})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (visible.isNotEmpty)
                            TextButton(
                              key: const Key('course-selection-start'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () =>
                                  _startCourseSelection(rows.first),
                              child: const Text('تحديد'),
                            ),
                          if (canMessages)
                            IconButton(
                              key: const Key('course-message-all'),
                              tooltip: 'مراسلة الكل',
                              icon: const Icon(Icons.campaign_outlined),
                              onPressed: visible.isEmpty
                                  ? null
                                  : () => _messageStudents(
                                      rows,
                                      courseName: courseName,
                                      pointsById: pointsById,
                                    ),
                            ),
                          IconButton(
                            tooltip: 'ترتيب',
                            icon: Icon(
                              Icons.sort,
                              color: _studentSort == _CourseStudentSort.points
                                  ? null
                                  : tokens.brandText,
                            ),
                            onPressed: () =>
                                _pickStudentSort(withStats: data.hasStats),
                          ),
                        ],
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
              child: TextField(
                controller: _studentSearch,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'ابحث باسم الطالب',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: IconButton(
                    key: const Key('course-filter-open'),
                    tooltip: 'تصفية الطلاب',
                    icon: Badge(
                      isLabelVisible: filterCount > 0,
                      label: Text('$filterCount'),
                      child: Icon(
                        Icons.filter_alt_outlined,
                        size: 20,
                        color: filterCount > 0
                            ? tokens.brandText
                            : tokens.textMuted,
                      ),
                    ),
                    onPressed: () =>
                        _openStudentFilters(withStats: data.hasStats),
                  ),
                ),
              ),
            ),
            if (chips.isNotEmpty)
              SizedBox(
                height: 40,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: chips),
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: visible.isEmpty
                        ? Center(
                            child: Text(
                              data.rows.isEmpty
                                  ? 'لا طلاب في هذه الدورة'
                                  : 'لا نتائج',
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                            itemCount: visible.length,
                            itemBuilder: (context, index) {
                              final stat = visible[index];
                              final row = stat.student;
                              final filteredMeta = _filteredStudentMeta(
                                stat,
                                data.hasStats,
                              );
                              return AdminStudentTile(
                                key: ValueKey('course-student-${row.id}'),
                                student: row,
                                leading: _rankBadge(tokens, stat.rank, row.id),
                                meta: filteredMeta == null
                                    ? _studentMeta(stat, data.hasStats)
                                    : null,
                                metaWidget: filteredMeta,
                                selecting: selecting,
                                selected: _studentSelection.contains(row.id),
                                onTap: () {
                                  if (_studentSelection.active) {
                                    _studentSelection.toggle(row.id, row);
                                  } else {
                                    context.push(
                                      '/admin/students/${row.id}/courses/'
                                      '${widget.courseId}',
                                    );
                                  }
                                },
                                onLongPress: () =>
                                    _studentSelection.begin(row.id, row),
                                onBarcode: canBarcode
                                    ? () => _showBarcodesFor([
                                        (id: row.id, name: row.name),
                                      ])
                                    : null,
                                onWhatsApp: canMessages
                                    ? () => _messageStudents(
                                        [row],
                                        courseName: courseName,
                                        pointsById: pointsById,
                                      )
                                    : null,
                              );
                            },
                          ),
                  ),
                  if (selecting)
                    PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      child: SelectionActionBar(
                        barcode: canBarcode
                            ? SelectionAction(
                                label: 'باركود',
                                icon: Icons.qr_code_2,
                                onPressed: () => _showBarcodesFor([
                                  for (final row
                                      in _studentSelection.selectedRows)
                                    (id: row.id, name: row.name),
                                ]),
                              )
                            : null,
                        message: canMessages
                            ? SelectionAction(
                                label: 'رسالة',
                                icon: Icons.chat_bubble_outline,
                                onPressed: () => _showSelectedPhones(
                                  _studentSelection.selectedRows,
                                ),
                              )
                            : null,
                        more: [
                          if (canMessages)
                            SelectionAction(
                              label: 'رسالة مخصصة',
                              subtitle: 'اكتب نصًا وأرسله للمحددين',
                              icon: Icons.edit_note,
                              onPressed: () => _messageStudents(
                                _studentSelection.selectedRows,
                                courseName: courseName,
                                pointsById: pointsById,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Course-tab payload: rows plus whether the advanced stats are real.
class _CourseStudentsData {
  const _CourseStudentsData({required this.rows, required this.hasStats});

  final List<AdminCourseStudentRow> rows;
  final bool hasStats;
}

/// Sort keys understood by `GET /courses/{id}/students`.
enum _CourseStudentSort {
  points('points', 'desc'),
  name('name', 'asc'),
  attendance('attendance', 'desc'),
  pages('pages', 'desc'),
  juz('juz', 'desc');

  const _CourseStudentSort(this.serverKey, this.order);

  final String serverKey;
  final String order;
}

/// Staged sheet: every facet is edited locally and applied in one request.
class _CourseStudentFilterSheet extends StatefulWidget {
  const _CourseStudentFilterSheet({
    required this.initial,
    required this.teams,
    required this.withStats,
  });

  final CourseStudentFilter initial;
  final List<AdminTeamRow> teams;
  final bool withStats;

  @override
  State<_CourseStudentFilterSheet> createState() =>
      _CourseStudentFilterSheetState();
}

class _CourseStudentFilterSheetState extends State<_CourseStudentFilterSheet> {
  late final TextEditingController _points;
  late final TextEditingController _attendance;
  late final TextEditingController _pages;
  late final TextEditingController _juz;
  late bool? _hasPoints;
  late Set<int> _teamIds;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _points = TextEditingController(text: initial.minPoints?.toString() ?? '');
    _attendance = TextEditingController(
      text: initial.minAttendance?.toString() ?? '',
    );
    _pages = TextEditingController(text: initial.minPages?.toString() ?? '');
    _juz = TextEditingController(text: initial.minJuz?.toString() ?? '');
    _hasPoints = initial.hasPoints;
    _teamIds = {...initial.teamIds};
  }

  @override
  void dispose() {
    _points.dispose();
    _attendance.dispose();
    _pages.dispose();
    _juz.dispose();
    super.dispose();
  }

  int? _value(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  CourseStudentFilter get _result => CourseStudentFilter(
    query: widget.initial.query,
    teamIds: _teamIds.toList(),
    minPoints: _value(_points),
    minAttendance: widget.withStats ? _value(_attendance) : null,
    minPages: widget.withStats ? _value(_pages) : null,
    minJuz: widget.withStats ? _value(_juz) : null,
    hasPoints: _hasPoints,
  );

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final labelStyle = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted);
    Widget numberField(String label, Key key, TextEditingController value) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          key: key,
          controller: value,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(isDense: true, labelText: label),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'تصفية الطلاب',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      key: const Key('course-filter-close'),
                      tooltip: 'إغلاق',
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                numberField(
                  'الحد الأدنى للنقاط',
                  const Key('course-filter-min-points'),
                  _points,
                ),
                if (widget.withStats) ...[
                  numberField(
                    'الحد الأدنى لنسبة الحضور (%)',
                    const Key('course-filter-min-attendance'),
                    _attendance,
                  ),
                  numberField(
                    'الحد الأدنى لصفحات القرآن',
                    const Key('course-filter-min-pages'),
                    _pages,
                  ),
                  numberField(
                    'الحد الأدنى للأجزاء',
                    const Key('course-filter-min-juz'),
                    _juz,
                  ),
                ],
                Text('النقاط', style: labelStyle),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      key: const Key('course-filter-has-points-any'),
                      label: const Text('الكل'),
                      selected: _hasPoints == null,
                      onSelected: (_) => setState(() => _hasPoints = null),
                    ),
                    ChoiceChip(
                      key: const Key('course-filter-has-points-yes'),
                      label: const Text('له نقاط'),
                      selected: _hasPoints == true,
                      onSelected: (_) => setState(() => _hasPoints = true),
                    ),
                    ChoiceChip(
                      key: const Key('course-filter-has-points-no'),
                      label: const Text('بلا نقاط'),
                      selected: _hasPoints == false,
                      onSelected: (_) => setState(() => _hasPoints = false),
                    ),
                  ],
                ),
                if (widget.teams.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('الفريق', style: labelStyle),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final team in widget.teams)
                        FilterChip(
                          key: Key('course-filter-team-${team.id}'),
                          label: Text(team.name),
                          selected: _teamIds.contains(team.id),
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              _teamIds.add(team.id);
                            } else {
                              _teamIds.remove(team.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        key: const Key('course-filter-clear'),
                        onPressed: () => Navigator.of(
                          context,
                        ).pop(const CourseStudentFilter()),
                        child: const Text('مسح الكل'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppButton(
                        key: const Key('course-filter-apply'),
                        label: 'تطبيق',
                        onPressed: () => Navigator.of(context).pop(_result),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
