import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/router/route_guards.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/metric_charts.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../auth/presentation/cubits/auth_cubit.dart';
import '../../../auth/presentation/cubits/auth_state.dart';
import '../../../student/domain/models/student_models.dart';
import '../../domain/admin_models.dart';
import '../../../../shared/permissions.dart';
import '../admin_shell.dart';
import '../widgets/absence_notice_sheet.dart';
import '../widgets/attendance_status_chip.dart';
import '../widgets/course_metrics_panel.dart';
import '../widgets/selection_action_bar.dart';
import '../widgets/session_record_actions.dart';
import '../widgets/session_records_section.dart';
import '../sheets/session_record_edit_sheet.dart';
import '../sheets/student_session_records_sheet.dart';
import '../widgets/session_setup_sheet.dart';
import '../widgets/sort_sheet.dart';
import '../widgets/student_selection.dart';
import 'record_entry_sheet.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_session_message_builder.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/custom_message_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_send_sheet.dart';
import 'package:raqim/features/barcodes/domain/barcode_student.dart';
import 'package:raqim/features/barcodes/presentation/barcode_export_sheet.dart';

typedef _AttendanceData = ({
  List<AdminAttendanceRow> attendance,
  List<AdminSessionMember> members,
  List<AdminSessionRecord> records,
  SessionSummary? summary,
  SessionPermissions? permissions,
});

/// Local (bottom-sheet) filter state for the session list.
typedef _SessionFilters = ({
  AttendanceCategory? category,
  SessionPointsFilter points,
  SessionPagesFilter pages,
});

class AdminSessionScreen extends StatefulWidget {
  const AdminSessionScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  State<AdminSessionScreen> createState() => _AdminSessionScreenState();
}

class _AdminSessionScreenState extends State<AdminSessionScreen> {
  final Set<int> _pendingMembers = {};

  final StudentSelectionController _selection = StudentSelectionController();

  int _revision = 0;

  DateTime? _sessionDate;

  AdminSessionRow? _sessionData;

  var _sessionSummaryLoading = false;

  var _exportingBarcodes = false;

  late Future<AdminSessionRow> _sessionFuture;

  /// One memoized bundle future: the session row, roster, attendance and
  /// records all come from it, so the screen issues a single request.
  Future<SessionBundle>? _bundle;

  AttendanceCategory? _filter;
  SessionListSort _sort = SessionListSort.roster;
  SessionPointsFilter _pointsFilter = SessionPointsFilter.all;
  SessionPagesFilter _pagesFilter = SessionPagesFilter.all;
  final TextEditingController _searchController = TextEditingController();
  static const int _previewCount = 6;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _loadSessionRow();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _selection.dispose();
    super.dispose();
  }

  Future<SessionBundle> _loadBundle() {
    return _bundle ??= AdminRepositoryScope.of(
      context,
    ).sessionBundle(widget.sessionId);
  }

  Future<AdminSessionRow> _loadSessionRow() async {
    final row = (await _loadBundle()).session;
    _sessionDate = row.date;
    _sessionData = row;
    return row;
  }

  Future<_AttendanceData> _loadAttendance() async {
    final bundle = await _loadBundle();
    return (
      attendance: bundle.attendance,
      members: bundle.roster,
      records: bundle.records,
      summary: bundle.summary,
      permissions: bundle.permissions,
    );
  }

  /// Record-only supervisors get a 200 with empty roster/attendance and
  /// `permissions.attendance == false`. Old servers omit `permissions`; their
  /// 403 fallback leaves the profile capability as the only signal.
  static bool _recordOnly(_AttendanceData data, bool canViewAttendance) =>
      data.permissions != null
      ? !data.permissions!.attendance
      : !canViewAttendance;

  void _reload() {
    if (!mounted) return;
    _selection.end();
    setState(() {
      _bundle = null;
      _revision++;
      _sessionFuture = _loadSessionRow();
    });
  }

  bool _canSendAbsenceNotice(BuildContext context) {
    AuthState? state;
    try {
      state = context.watch<AuthCubit>().state;
    } on Object {
      state = null;
    }
    if (state is! AuthAuthenticated) return false;
    final profile = state.profile;
    if (profile.isDemo) return true;
    return canEdit(profile, 'attendance');
  }

  Future<void> _refresh() async {
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final canSendAbsence = _canSendAbsenceNotice(context);
    final canViewAttendance = canViewModule(context, 'attendance');
    final canViewRecords =
        canViewModule(context, 'memorization') ||
        canViewModule(context, 'matn') ||
        canViewModule(context, 'points');
    return AsyncView<AdminSessionRow>(
      future: _sessionFuture,
      cacheKey: 'admin-session-row-${widget.sessionId}',
      onRetry: _reload,
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) => _frame(
        context,
        session: null,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.all(24), child: child),
          ),
        ],
      ),
      builder: (context, session) => ListenableBuilder(
        listenable: _selection,
        builder: (context, _) => PopScope(
          // Back cancels selection instead of leaving the session.
          canPop: !_selection.active,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && _selection.active) _selection.end();
          },
          child: _frame(
            context,
            session: session,
            bottomBar: _selectionBottomBar(context),
            slivers: _sessionSlivers(
              context,
              session,
              canSendAbsence: canSendAbsence,
              canViewAttendance: canViewAttendance,
              canViewRecords: canViewRecords,
            ),
          ),
        ),
      ),
    );
  }

  /// Prototype `d3-session` frame: a 272 deep-green cover (no character) with
  /// the floating back bar, the session pill and the staff avatar. Loading and
  /// error states render inside this same frame through [AsyncView.frame].
  Widget _frame(
    BuildContext context, {
    required AdminSessionRow? session,
    required List<Widget> slivers,
    Widget? bottomBar,
  }) {
    final profile = currentProfile(context);
    final isAdmin = profile == null || profile.isAdmin;
    final rawName = profile?.name.trim() ?? '';
    final letter = rawName.isEmpty
        ? (isAdmin ? 'ع' : 'س')
        : rawName.characters.first;
    final index = session?.index;
    final courseName = session?.courseName.trim() ?? '';
    return RaqimCoverScaffold(
      coverHeight: 272,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: index == null ? 'الجلسة' : 'الجلسة $index',
      subtitle: courseName.isEmpty ? null : courseName,
      actions: [
        RaqimBarPill(
          label: index == null ? 'جلسة' : 'جلسة #$index',
          iconName: RaqimIcons.calendarCheck,
        ),
        RaqimBarAvatar(
          label: letter,
          tooltip: 'حسابي',
          onTap: () => context.push('/admin/account'),
        ),
      ],
      cover: _SessionCover(session: session),
      onRefresh: _refresh,
      bottomBar: bottomBar,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        ...slivers,
      ],
    );
  }

  List<Widget> _sessionSlivers(
    BuildContext context,
    AdminSessionRow session, {
    required bool canSendAbsence,
    required bool canViewAttendance,
    required bool canViewRecords,
  }) {
    final showAttendance = canViewAttendance || canViewRecords;
    return [
      if (showAttendance) ...[
        SliverToBoxAdapter(
          child: AsyncSection<_AttendanceData>(
            cacheKey: 'admin-session-attendance-${widget.sessionId}',
            cacheTtl: Duration.zero,
            revision: _revision,
            skeleton: const SectionSkeleton(height: 96, lines: 3),
            load: _loadAttendance,
            builder: (context, data) => RaqimReveal(
              index: 0,
              child: _recordOnly(data, canViewAttendance)
                  ? _recordOnlySection(context, data, session)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _attendanceBar(
                          context,
                          data,
                          session: session,
                          canSendAbsence: canSendAbsence,
                          canRegister: canEditModule(context, 'attendance'),
                        ),
                        const SizedBox(height: 12),
                        _attendanceList(context, data),
                        const SizedBox(height: 12),
                        _summarySection(context, data),
                      ],
                    ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
      ],
      SliverToBoxAdapter(
        child: RaqimReveal(index: 1, child: _recordSection(context)),
      ),
      if (showAttendance) ...[
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        SliverToBoxAdapter(
          child: AsyncSection<List<AdminSessionRecord>>(
            cacheKey: 'admin-session-records-${widget.sessionId}',
            cacheTtl: Duration.zero,
            revision: _revision,
            delay: const Duration(milliseconds: 80),
            skeleton: const SectionSkeleton(height: 64, lines: 2),
            load: () => _loadBundle().then((bundle) => bundle.records),
            builder: (context, records) => RaqimReveal(
              index: 2,
              child: SessionRecordsSection(
                records: records,
                onEdit: _editRecord,
                onDelete: _deleteRecord,
              ),
            ),
          ),
        ),
      ],
    ];
  }

  /// Selection action bar shown as the scaffold's bottom bar while selecting;
  /// null otherwise so the sheet keeps the prototype bottom padding.
  Widget? _selectionBottomBar(BuildContext context) {
    if (!_selection.active) return null;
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

  /// Compact sheet actions that used to live in the old app bar (edit the
  /// session setup, print the session barcodes), gated by the same
  /// capabilities so no existing action is lost in the cover frame.
  List<Widget> _sessionActions(BuildContext context, AdminSessionRow? session) {
    if (session == null) return const [];
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final canBarcode = hasAnyAbility(context, const ['barcodeExport']);
    final canEdit = canEditModule(context, 'courses');
    return [
      if (canBarcode)
        _exportingBarcodes
            ? const Padding(
                padding: EdgeInsetsDirectional.only(start: 6),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : _SheetIconAction(
                key: const ValueKey('session-barcode-action'),
                tooltip: 'طباعة الباركودات',
                icon: Icons.qr_code_2,
                color: tokens.textMuted,
                onTap: _exportBarcodes,
              ),
      if (canEdit)
        _SheetIconAction(
          key: const ValueKey('session-edit-action'),
          tooltip: 'تعديل الجلسة',
          icon: Icons.edit_outlined,
          color: tokens.textMuted,
          onTap: () => _editSession(context, session),
        ),
    ];
  }

  List<AdminSessionMember> _roster(_AttendanceData data) =>
      data.members.isEmpty ? _fallbackMembers(data) : data.members;

  // The roster is the source of truth; session.total can read 0.
  int _absentCount(_AttendanceData data) =>
      _roster(data).where((m) => !m.present).length;

  /// Record-only supervisor (G7): the bundle is a 200 with empty
  /// roster/attendance, so the attendance UI is replaced by a quiet state and
  /// the session records. No retry, no 403, no empty-looking roster.
  Widget _recordOnlySection(
    BuildContext context,
    _AttendanceData data,
    AdminSessionRow session,
  ) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final counts = data.summary?.records;
    final entries = <({String label, int count})>[
      if (counts != null) ...[
        (label: 'حفظ', count: counts.memorizations),
        (label: 'متون', count: counts.matn),
        (label: 'معاملات', count: counts.transactions),
        (label: 'تلاوات', count: counts.recitations),
        (label: 'تجويد', count: counts.tajweed),
        (label: 'اختبارات', count: counts.tests),
      ],
    ].where((entry) => entry.count > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          key: const ValueKey('session-attendance-denied'),
          color: tokens.surfaceSubtle,
          child: Row(
            children: [
              Icon(Icons.lock_outline, size: 20, color: tokens.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'لا صلاحية للحضور',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'يمكنك الاطلاع على سجلات الجلسة فقط',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                    ),
                  ],
                ),
              ),
              ..._sessionActions(context, session),
            ],
          ),
        ),
        if (entries.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(
                  icon: Icons.summarize_outlined,
                  title: 'ملخص السجلات',
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in entries)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.surfaceSubtle,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: tokens.borderStructural),
                        ),
                        child: Text(
                          '${entry.label} ${formatNumber(entry.count)}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: tokens.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static Color _categoryColor(AppTokens tokens, AttendanceCategory c) =>
      switch (c) {
        AttendanceCategory.early => tokens.brand,
        AttendanceCategory.onTime => tokens.infoLight,
        AttendanceCategory.late => tokens.danger,
        AttendanceCategory.absent => tokens.textMuted,
      };

  /// Prototype `d3-session` attendance block: `.r-attbar` tiles (early ·
  /// on-time · late · absent), the `att-line` + attendance-percent note and the
  /// two action buttons (scan attendance · absence notices), plus the WhatsApp
  /// session summary action kept from the existing flow.
  Widget _attendanceBar(
    BuildContext context,
    _AttendanceData data, {
    required AdminSessionRow session,
    required bool canSendAbsence,
    required bool canRegister,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final roster = _roster(data);
    int countOf(AttendanceCategory c) =>
        roster.where((m) => _categoryOf(m, data) == c).length;
    final early = countOf(AttendanceCategory.early);
    final onTime = countOf(AttendanceCategory.onTime);
    final late = countOf(AttendanceCategory.late);
    final absent = _absentCount(data);
    final absentees = roster.where((m) => !m.present).toList();
    final total = roster.length;
    final present = early + onTime + late;
    final none = math.max(0, total - present - absent);
    final percent = total == 0 ? 0 : ((present / total) * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: SectionHeader(
                icon: Icons.how_to_reg_outlined,
                title: 'الحضور اللحظي',
              ),
            ),
            ..._sessionActions(context, session),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _attTile(
                context,
                iconName: RaqimIcons.sunrise,
                background: AppColors.greenTint,
                iconColor: AppColors.greenDeep,
                count: early,
                label: 'مبكر',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _attTile(
                context,
                iconName: RaqimIcons.checkCircle,
                background: AppColors.tealTint,
                iconColor: AppColors.tealLight,
                count: onTime,
                label: 'في الوقت',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _attTile(
                context,
                iconName: RaqimIcons.clockAlert,
                background: AppColors.amberTint,
                iconColor: AppColors.rewardText,
                count: late,
                label: 'متأخر',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _attTile(
                context,
                iconName: RaqimIcons.absent,
                background: AppColors.dangerTint,
                iconColor: AppColors.danger,
                count: absent,
                label: 'غائب',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'حاضر $present · لم يُسجَّل $none · من أصل $total طالبًا',
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: tokens.textMuted,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              'نسبة الحضور $percent%',
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: AppColors.greenDeep,
              ).copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: RaqimType.tabularFigures,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'تسجيل الحضور (مسح + يدوي)',
                icon: Icons.qr_code_scanner,
                variant: AppButtonVariant.success,
                onPressed: !canRegister
                    ? null
                    : () async {
                        await context.push(
                          '/admin/sessions/${widget.sessionId}/attendance',
                        );
                        if (!mounted) return;
                        _reload();
                      },
              ),
            ),
            if (canSendAbsence) ...[
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  label: 'إشعارات الغياب (${absentees.length})',
                  icon: Icons.campaign_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => _sendAbsenceNotices(absentees, data),
                ),
              ),
            ],
          ],
        ),
        if (canSendAbsence) ...[
          const SizedBox(height: 8),
          AppButton(
            label: _sessionSummaryLoading ? 'جارِ التجهيز…' : 'ملخص الجلسة',
            icon: Icons.chat_bubble_outline,
            variant: AppButtonVariant.secondary,
            loading: _sessionSummaryLoading,
            onPressed: () => _sendSessionSummaryWhatsApp(data),
          ),
        ],
      ],
    );
  }

  /// One `.r-att` tile: icon in a white squircle chip, tabular count and label.
  Widget _attTile(
    BuildContext context, {
    required String iconName,
    required Color background,
    required Color iconColor,
    required int count,
    required String label,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 9),
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(RaqimRadii.md),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: Colors.white,
                shape: RaqimRadii.squircle(RaqimRadii.xs),
              ),
              child: RaqimIcon(iconName, size: 18, color: iconColor),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatNumber(count),
            maxLines: 1,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: RaqimType.styleOf(
              RaqimType.h3,
              color: AppColors.textPrimary,
            ).copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: RaqimType.tabularFigures,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: tokens.textSecondary,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Future<void> _sendAbsenceNotices(
    List<AdminSessionMember> absentees,
    _AttendanceData data,
  ) async {
    if (absentees.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('لا غياب في هذه الجلسة')));
      return;
    }
    final repo = AdminRepositoryScope.of(context);
    final count = await showAbsenceNoticeSheet(
      context,
      sessionId: widget.sessionId,
      absentees: absentees,
      repository: repo,
      sessionRow: _sessionData,
      members: _roster(data),
    );
    if (count == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('أُرسل $count إشعار غياب')));
  }

  Future<void> _exportBarcodes() async {
    if (_exportingBarcodes) return;
    setState(() => _exportingBarcodes = true);
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bundle = await _loadBundle();
      final members = bundle.roster;
      final missing = members.any((m) => m.barcode.trim().isEmpty);
      final codes = missing
          ? await repo.barcodesFor([for (final m in members) m.studentId])
          : const <int, String>{};
      final row = _sessionData;
      final title = row == null || row.courseName.trim().isEmpty
          ? 'الجلسة'
          : '${row.courseName} · جلسة ${row.index}';
      final students = [
        for (final member in members)
          BarcodeStudent(
            id: member.studentId,
            name: member.name,
            code: member.barcode.trim().isNotEmpty
                ? member.barcode
                : codes[member.studentId] ?? '',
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
          const SnackBar(content: Text('تعذّر تحميل طلاب الجلسة')),
        );
    }
  }

  Future<void> _sendSessionSummaryWhatsApp(_AttendanceData data) async {
    if (_sessionSummaryLoading) return;
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sessionSummaryLoading = true);
    try {
      final row = _sessionData ?? (await _loadBundle()).session;
      final settings = await WhatsAppStore.instance.loadSettings();
      final courseName = row.courseName.trim();
      final groups = await WhatsAppSessionMessageBuilder(repo).build(
        sessionId: widget.sessionId,
        courseName: courseName.isEmpty ? 'الجلسة' : courseName,
        dateLabel: formatDate(row.date),
        members: _roster(data),
        attendance: data.attendance,
        records: const [],
        linksByStudent: null,
        includeLinks: settings.linksEnabled,
        allPhones: settings.allPhonesDefault,
      );
      if (!mounted) return;
      if (groups.isEmpty) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('لا يوجد رقم مؤهل')));
        return;
      }
      setState(() => _sessionSummaryLoading = false);
      await showWhatsAppSendSheet(
        context,
        recipients: const [],
        groups: groups,
        scope: WhatsAppMessageScope.session,
        title: 'ملخص الجلسة',
      );
    } on Object catch (error) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('تعذر تجهيز ملخص واتساب: $error')),
        );
    } finally {
      if (mounted && _sessionSummaryLoading) {
        setState(() => _sessionSummaryLoading = false);
      }
    }
  }

  Widget _attendanceList(BuildContext context, _AttendanceData data) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final members = _roster(data);
    final views = buildSessionMemberViews(
      roster: members,
      records: data.records,
      attendance: data.attendance,
    );
    final visible = composeSessionMemberViews(
      views,
      category: _filter,
      pointsFilter: _pointsFilter,
      pagesFilter: _pagesFilter,
      sort: _sort,
      query: _searchController.text,
    );
    final hasPages =
        views.any((view) => view.hasStats) || data.records.isNotEmpty;
    final visibleRows = [for (final view in visible) _memberAsRow(view.member)];
    int countOf(AttendanceCategory c) =>
        members.where((m) => _categoryOf(m, data) == c).length;

    return ListenableBuilder(
      listenable: _selection,
      builder: (context, _) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 48,
              child: _selection.active
                  ? LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth >= 420) {
                          return StudentSelectionHeader(
                            controller: _selection,
                            visible: visibleRows,
                            onClose: () {},
                          );
                        }
                        return _sessionSelectionHeader(context, visibleRows);
                      },
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 420;
                        return Row(
                          children: [
                            const Expanded(
                              child: SectionHeader(
                                icon: Icons.people_outline,
                                title: 'قائمة اليوم',
                              ),
                            ),
                            if (visibleRows.isNotEmpty)
                              if (constraints.maxWidth >= 360)
                                TextButton(
                                  key: const ValueKey(
                                    'session-selection-start',
                                  ),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () =>
                                      _startSelection(visibleRows.first),
                                  child: const Text('تحديد'),
                                )
                              else
                                IconButton(
                                  key: const ValueKey(
                                    'session-selection-start',
                                  ),
                                  tooltip: 'تحديد',
                                  icon: const Icon(Icons.checklist, size: 20),
                                  onPressed: () =>
                                      _startSelection(visibleRows.first),
                                ),
                            IconButton(
                              key: const ValueKey('session-sort-button'),
                              tooltip: 'ترتيب',
                              onPressed: () => _openSort(context),
                              icon: Icon(
                                Icons.sort,
                                size: 20,
                                color: _sort == SessionListSort.roster
                                    ? tokens.textMuted
                                    : tokens.brandText,
                              ),
                            ),
                            IconButton(
                              key: const ValueKey('session-filter-button'),
                              tooltip: 'تصفية',
                              onPressed: () =>
                                  _openFilter(context, hasPages: hasPages),
                              icon: Badge(
                                isLabelVisible: _filterCount > 0,
                                label: Text('$_filterCount'),
                                child: Icon(
                                  Icons.filter_list,
                                  size: 20,
                                  color: _filterCount > 0
                                      ? tokens.brandText
                                      : tokens.textMuted,
                                ),
                              ),
                            ),
                            if (wide)
                              TextButton(
                                onPressed: () => _showAll(context, data),
                                child: const Text('عرض الكل'),
                              )
                            else
                              IconButton(
                                key: const ValueKey('session-show-all-button'),
                                tooltip: 'عرض الكل',
                                onPressed: () => _showAll(context, data),
                                icon: const Icon(Icons.open_in_full, size: 20),
                              ),
                          ],
                        );
                      },
                    ),
            ),
            const SizedBox(height: 6),
            _filterGroup(tokens, countOf),
            const SizedBox(height: 4),
            _rosterSearchField(),
            const SizedBox(height: 6),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'لا نتائج',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else
              for (final view in visible.take(_previewCount))
                _memberRow(context, data, view),
            if (visible.length > _previewCount)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: TextButton(
                  onPressed: () => _showAll(context, data),
                  child: Text('عرض الكل (${visible.length})'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  int get _filterCount =>
      (_filter == null ? 0 : 1) +
      (_pointsFilter == SessionPointsFilter.all ? 0 : 1) +
      (_pagesFilter == SessionPagesFilter.all ? 0 : 1);

  /// Narrow-width selection header. The U1 header is used from 420px up; at
  /// 320px its fixed close/count/select-all row overflows, so this compact
  /// variant keeps the same controls with flexible text.
  Widget _sessionSelectionHeader(
    BuildContext context,
    List<AdminStudentRow> visibleRows,
  ) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final all =
        visibleRows.isNotEmpty &&
        visibleRows.every((row) => _selection.contains(row.id));
    return Container(
      color: tokens.brandTint,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('session-selection-close'),
            tooltip: 'إنهاء التحديد',
            icon: const Icon(Icons.close, size: 20),
            color: tokens.brandText,
            onPressed: _selection.end,
          ),
          Flexible(
            flex: 1,
            child: Text(
              '${_selection.count} محدد',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.brandText,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Flexible(
            flex: 2,
            child: TextButton(
              key: const ValueKey('session-selection-all'),
              onPressed: () {
                if (all) {
                  _selection.deselectVisible(visibleRows.map((row) => row.id));
                } else {
                  _selection.selectAllVisible(visibleRows);
                }
              },
              child: Text(
                all ? 'إلغاء' : 'تحديد الكل (${visibleRows.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: tokens.brandText),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rosterSearchField() {
    final hasQuery = _searchController.text.isNotEmpty;
    return TextField(
      key: const ValueKey('session-search-field'),
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'ابحث في قائمة اليوم',
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: hasQuery
            ? IconButton(
                key: const ValueKey('session-search-clear'),
                tooltip: 'مسح البحث',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
              )
            : null,
      ),
    );
  }

  Widget _filterGroup(
    AppTokens tokens,
    int Function(AttendanceCategory) countOf,
  ) {
    return Wrap(
      key: const ValueKey('session-attendance-filters'),
      alignment: WrapAlignment.start,
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _FilterIconChip(
          icon: Icons.apps,
          label: 'الكل',
          selected: _filter == null,
          color: tokens.textSecondary,
          onTap: () => setState(() => _filter = null),
        ),
        for (final c in const [
          AttendanceCategory.early,
          AttendanceCategory.onTime,
          AttendanceCategory.late,
          AttendanceCategory.absent,
        ])
          _FilterIconChip(
            icon: AttendanceStatusChip.iconOf(c),
            label: AttendanceStatusChip.labelOf(c),
            selected: _filter == c,
            color: _categoryColor(tokens, c),
            count: countOf(c),
            onTap: () => setState(() => _filter = _filter == c ? null : c),
          ),
      ],
    );
  }

  Future<void> _openSort(BuildContext context) async {
    final selected = await showSortSheet<SessionListSort>(
      context,
      title: 'ترتيب الطلاب',
      options: const [
        (
          value: SessionListSort.roster,
          label: 'الافتراضي',
          icon: Icons.format_list_numbered,
        ),
        (
          value: SessionListSort.name,
          label: 'الاسم',
          icon: Icons.sort_by_alpha,
        ),
        (
          value: SessionListSort.arrival,
          label: 'وقت الوصول',
          icon: Icons.schedule,
        ),
        (
          value: SessionListSort.category,
          label: 'حالة الحضور',
          icon: Icons.how_to_reg_outlined,
        ),
        (
          value: SessionListSort.points,
          label: 'النقاط',
          icon: Icons.stars_outlined,
        ),
        (
          value: SessionListSort.records,
          label: 'تسميعات',
          icon: Icons.menu_book_outlined,
        ),
        (
          value: SessionListSort.recitations,
          label: 'التلاوات',
          icon: Icons.record_voice_over_outlined,
        ),
        (
          value: SessionListSort.tests,
          label: 'الاختبارات',
          icon: Icons.fact_check_outlined,
        ),
      ],
      selected: _sort,
    );
    if (selected == null || !mounted) return;
    setState(() => _sort = selected);
  }

  Future<void> _openFilter(
    BuildContext context, {
    required bool hasPages,
  }) async {
    final applied = await showAppSheet<_SessionFilters>(
      context: context,
      maxWidth: 480,
      builder: (sheetContext) => _SessionFilterSheet(
        category: _filter,
        points: _pointsFilter,
        pages: _pagesFilter,
        hasPages: hasPages,
      ),
    );
    if (applied == null || !mounted) return;
    setState(() {
      _filter = applied.category;
      _pointsFilter = applied.points;
      _pagesFilter = applied.pages;
    });
  }

  AdminStudentRow _memberAsRow(AdminSessionMember member) => AdminStudentRow(
    id: member.studentId,
    name: member.name,
    teamNames: '',
    barcode: member.barcode,
  );

  void _beginSelection(SessionMemberView view) {
    _selection.begin(view.member.studentId, _memberAsRow(view.member));
  }

  /// Explicit «تحديد» entry point: opens selection mode with nothing picked.
  /// [first] only supplies a row shape; it is cleared right after entering.
  void _startSelection(AdminStudentRow first) {
    _selection.begin(first.id, first);
    _selection.clear();
  }

  Future<void> _exportSelectedBarcodes() async {
    final rows = _selection.selectedRows;
    if (rows.isEmpty) return;
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final missing = [
        for (final row in rows)
          if (row.barcode.trim().isEmpty) row.id,
      ];
      final codes = missing.isEmpty
          ? const <int, String>{}
          : await repo.barcodesFor(missing);
      final students = [
        for (final row in rows)
          BarcodeStudent(
            id: row.id,
            name: row.name,
            code: row.barcode.trim().isNotEmpty
                ? row.barcode
                : codes[row.id] ?? '',
          ),
      ];
      if (!mounted) return;
      await showBarcodeExportSheet(
        context,
        title: 'الطلاب المحددون',
        students: students,
      );
    } catch (_) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('تعذّر تحميل باركودات المحددين')),
        );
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
    final repo = AdminRepositoryScope.of(context);
    await showCustomMessageSheet(
      context,
      repository: repo,
      students: rows,
      scopeLabel: 'الجلسة',
    );
  }

  List<AdminSessionMember> _fallbackMembers(_AttendanceData data) => [
    for (final a in data.attendance)
      AdminSessionMember(
        studentId: a.studentId,
        name: a.name,
        arrivalTime: a.arrivalTime,
      ),
  ];

  AttendanceCategory? _categoryOf(AdminSessionMember m, _AttendanceData data) {
    if (!m.present) return AttendanceCategory.absent;
    if (m.category != null) return m.category;
    for (final a in data.attendance) {
      if (a.studentId == m.studentId) return a.category;
    }
    return null;
  }

  Widget _memberRow(
    BuildContext context,
    _AttendanceData data,
    SessionMemberView view, {
    VoidCallback? onLongPressOverride,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final m = view.member;
    final category = view.category ?? _categoryOf(m, data);
    final absent = !m.present;
    final canEdit = canEditModule(context, 'attendance');
    final pending = _pendingMembers.contains(m.studentId);
    final selecting = _selection.active;
    final selected = _selection.contains(m.studentId);
    final showStats =
        _sort == SessionListSort.points ||
        _sort == SessionListSort.records ||
        _sort == SessionListSort.recitations ||
        _sort == SessionListSort.tests ||
        _pointsFilter != SessionPointsFilter.all ||
        _pagesFilter != SessionPagesFilter.all;
    final statParts = [
      if (view.points > 0) '${formatNumber(view.points)} نقطة',
      if (view.pages > 0) '${formatNumber(view.pages)} تسميع',
      if (view.recitations > 0) '${formatNumber(view.recitations)} تلاوة',
      if (view.tests > 0) '${formatNumber(view.tests)} اختبار',
    ];
    final statLine = statParts.isEmpty ? 'لا سجلات' : statParts.join(' · ');
    final record = _memberAsRow(m);
    final canViewRecords =
        canViewModule(context, 'memorization') ||
        canViewModule(context, 'recitation') ||
        canViewModule(context, 'matn') ||
        canViewModule(context, 'points');

    void toggle() => _selection.toggle(m.studentId, record);

    return InkWell(
      key: ValueKey('session-member-${m.studentId}'),
      borderRadius: BorderRadius.circular(tokens.radiusSmall),
      onTap: selecting
          ? toggle
          : (canViewRecords
                ? () => _openStudentRecords(data, m)
                : (canEdit && !pending
                      ? () => _editAttendance(data, m)
                      : null)),
      onLongPress: selecting
          ? toggle
          : (onLongPressOverride ?? () => _beginSelection(view)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            if (selecting) ...[
              SizedBox(
                width: 32,
                height: 44,
                child: Checkbox(
                  key: ValueKey('session-member-check-${m.studentId}'),
                  value: selected,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (_) => toggle(),
                ),
              ),
              const SizedBox(width: 6),
            ] else ...[
              Icon(
                absent ? Icons.person_off_outlined : Icons.person,
                size: 18,
                color: absent ? tokens.textMuted : tokens.brandText,
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: absent ? tokens.textMuted : tokens.textPrimary,
                      decoration: absent ? TextDecoration.lineThrough : null,
                      fontWeight: absent ? FontWeight.w400 : FontWeight.w600,
                    ),
                  ),
                  if (showStats) ...[
                    const SizedBox(height: 2),
                    Text(
                      statLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.label,
                        color: tokens.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!selecting) ...[
              if (pending) ...[
                const SizedBox(width: 8),
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ] else ...[
                if (m.arrivalTime != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    formatTime(m.arrivalTime!),
                    textDirection: TextDirection.ltr,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                ],
                const SizedBox(width: 8),
                AttendanceStatusChip(
                  category: category ?? AttendanceCategory.absent,
                  dense: true,
                ),
                const SizedBox(width: 4),
                if (canEdit && !pending)
                  SizedBox(
                    width: 28,
                    height: 20,
                    child: IconButton(
                      key: ValueKey(
                        'session-member-attendance-${m.studentId}',
                      ),
                      tooltip: 'تعديل الحضور',
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        minimumSize: const Size(28, 20),
                        maximumSize: const Size(28, 20),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: Icon(
                        Icons.how_to_reg_outlined,
                        size: 18,
                        color: tokens.textMuted,
                      ),
                      onPressed: () => _editAttendance(data, m),
                    ),
                  )
                else
                  Icon(
                    Icons.chevron_left,
                    size: 16,
                    color: tokens.borderStructural,
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openStudentRecords(
    _AttendanceData data,
    AdminSessionMember m,
  ) async {
    final records = data.records
        .where((r) => r.studentId == m.studentId)
        .toList();
    await showStudentSessionRecordsSheet(
      context,
      sessionId: widget.sessionId,
      studentId: m.studentId,
      studentName: m.name,
      initialRecords: records,
      onChanged: _reload,
      attendancePresent: m.present,
    );
  }

  Future<void> _editRecord(AdminSessionRecord record) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showSessionRecordEditSheet(context, record: record);
    if (saved != true || !mounted) return;
    _reload();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('تم تعديل السجل')));
  }

  Future<void> _deleteRecord(AdminSessionRecord record) async {
    final confirmed = await confirmDeleteSessionRecord(context, record);
    if (!confirmed || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await deleteSessionRecord(repo, record);
      if (!mounted) return;
      _reload();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('تم حذف السجل')));
    } catch (error) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(sessionRecordErrorText(error))),
        );
    }
  }

  Future<void> _editAttendance(
    _AttendanceData data,
    AdminSessionMember m,
  ) async {
    if (!canEditModule(context, 'attendance') ||
        _pendingMembers.contains(m.studentId)) {
      return;
    }
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final present = m.present;
    final action = await showAppSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: tokens.brandTint,
                    child: Text(
                      m.name.characters.first,
                      style: TextStyle(
                        color: tokens.brandText,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          present
                              ? 'مسجّل حضور${m.arrivalTime == null ? '' : ' · ${formatTime(m.arrivalTime!)}'}'
                              : 'غائب عن هذه الجلسة',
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
            ),
            const Divider(height: 1),
            if (present) ...[
              ListTile(
                leading: Icon(Icons.schedule, color: tokens.info),
                title: const Text('ضبط وقت الحضور'),
                onTap: () => Navigator.pop(context, 'time'),
              ),
              ListTile(
                leading: Icon(
                  Icons.remove_circle_outline,
                  color: tokens.danger,
                ),
                title: const Text('إزالة الحضور'),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            ] else
              ListTile(
                leading: Icon(Icons.check_circle_outline, color: tokens.brand),
                title: const Text('تسجيل الحضور الآن'),
                onTap: () => Navigator.pop(context, 'add'),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _pendingMembers.add(m.studentId));
    try {
      switch (action) {
        case 'add':
          await repo.addManualAttendance(widget.sessionId, m.studentId);
          if (!mounted) return;
          _reload();
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text('سُجّل حضور ${m.name}')));
        case 'time':
          final base = m.arrivalTime ?? _sessionDate ?? DateTime.now();
          final picked = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(base),
          );
          if (picked == null || !mounted) return;
          final at = DateTime(
            base.year,
            base.month,
            base.day,
            picked.hour,
            picked.minute,
          );
          await repo.updateAttendanceTime(widget.sessionId, m.studentId, at);
          if (!mounted) return;
          _reload();
        case 'remove':
          final oldTime = m.arrivalTime;
          await repo.removeAttendance(widget.sessionId, m.studentId);
          if (!mounted) return;
          _reload();
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('أُزيل حضور ${m.name}'),
                duration: const Duration(seconds: 6),
                action: SnackBarAction(
                  label: 'تراجع',
                  onPressed: () async {
                    await repo.addManualAttendance(
                      widget.sessionId,
                      m.studentId,
                      time: oldTime,
                    );
                    _reload();
                  },
                ),
              ),
            );
      }
    } catch (error) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('تعذر تحديث الحضور: $error')));
    } finally {
      if (mounted) {
        setState(() => _pendingMembers.remove(m.studentId));
      }
    }
  }

  void _showAll(BuildContext context, _AttendanceData data) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final members = _roster(data);
    final views = buildSessionMemberViews(
      roster: members,
      records: data.records,
      attendance: data.attendance,
    );
    final visible = composeSessionMemberViews(
      views,
      category: _filter,
      pointsFilter: _pointsFilter,
      pagesFilter: _pagesFilter,
      sort: _sort,
      query: _searchController.text,
    );
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => ListenableBuilder(
        listenable: _selection,
        builder: (context, _) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          builder: (context, controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'قائمة اليوم (${visible.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconCount(
                    icon: Icons.how_to_reg_outlined,
                    value: visible.where((m) => m.member.present).length,
                    tooltip: 'الحاضرون في القائمة',
                    color: tokens.brandText,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final view in visible)
                _memberRow(
                  context,
                  data,
                  view,
                  onLongPressOverride: () {
                    Navigator.of(context).pop();
                    _beginSelection(view);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recordSection(BuildContext context) {
    if (!canEditModule(context, 'memorization') &&
        !canEditModule(context, 'points') &&
        !canEditModule(context, 'matn')) {
      return const SizedBox.shrink();
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(icon: Icons.edit_note, title: 'التسجيل'),
          const SizedBox(height: 12),
          AppButton(
            label: 'تسجيل (حفظ · متون · معاملة)',
            icon: Icons.add,
            variant: AppButtonVariant.secondary,
            onPressed: () async {
              await showRecordEntrySheet(context, widget.sessionId);
              if (!mounted) return;
              _reload();
            },
          ),
        ],
      ),
    );
  }

  Widget _summarySection(BuildContext context, _AttendanceData data) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final roster = _roster(data);
    final present = roster.where((m) => m.present).length;
    final total = math.max(math.max(roster.length, present), 0);
    final absent = _absentCount(data);
    final percent = total == 0 ? 0.0 : (present / total) * 100;
    final summary = data.summary;
    final points = summary == null
        ? const <String>[]
        : [
            if (summary.earlyPoints != null)
              'مبكر ${formatNumber(summary.earlyPoints!)}',
            if (summary.midPoints != null)
              'في الوقت ${formatNumber(summary.midPoints!)}',
            if (summary.latePoints != null)
              'متأخر ${formatNumber(summary.latePoints!)}',
          ];
    final windows = summary == null
        ? const <String>[]
        : [
            if ((summary.earlyUntil ?? '').trim().isNotEmpty)
              'مبكر حتى ${_clock(summary.earlyUntil!)}',
            if ((summary.lateFrom ?? '').trim().isNotEmpty)
              'متأخر من ${_clock(summary.lateFrom!)}',
          ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            icon: Icons.summarize_outlined,
            title: 'محصلة اليوم',
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        IconCount(
                          icon: Icons.how_to_reg_outlined,
                          value: present,
                          fraction: total > 0 ? total : null,
                          tooltip: 'الحاضرون من إجمالي القائمة',
                          color: tokens.brandText,
                        ),
                        IconCount(
                          icon: Icons.person_off_outlined,
                          value: absent,
                          tooltip: 'الغائبون',
                          color: tokens.dangerText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _attendanceRatioBar(
                      tokens: tokens,
                      present: present,
                      absent: absent,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Tooltip(
                message: 'نسبة الحضور',
                triggerMode: TooltipTriggerMode.longPress,
                child: PercentDonut(percent: percent, size: 88, strokeWidth: 8),
              ),
            ],
          ),
          if (points.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'نقاط الحضور: ${points.join(' · ')}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (windows.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'وقت الحضور: ${windows.join(' · ')}',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
            ),
          ],
        ],
      ),
    );
  }

  /// `HH:mm:ss` / `HH:mm` → `HH:mm`; anything else is left untouched.
  static String _clock(String value) {
    final trimmed = value.trim();
    return trimmed.length >= 5 ? trimmed.substring(0, 5) : trimmed;
  }

  Widget _attendanceRatioBar({
    required AppTokens tokens,
    required int present,
    required int absent,
  }) {
    final empty = present <= 0 && absent <= 0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Tooltip(
        message: 'حضور $present · غياب $absent',
        triggerMode: TooltipTriggerMode.longPress,
        child: SizedBox(
          height: 8,
          child: Row(
            children: [
              if (present > 0)
                Expanded(
                  flex: present,
                  child: ColoredBox(color: tokens.brand),
                ),
              if (absent > 0)
                Expanded(
                  flex: absent,
                  child: ColoredBox(
                    color: tokens.textMuted.withValues(alpha: 0.22),
                  ),
                ),
              if (empty)
                Expanded(child: ColoredBox(color: tokens.surfaceSubtle)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editSession(BuildContext context, AdminSessionRow s) async {
    final repo = AdminRepositoryScope.of(context);
    final setup = await showSessionSetupSheet(
      context,
      initial: SessionSetupValues(
        earlyPoints: s.earlyPoints,
        midPoints: s.midPoints,
        latePoints: s.latePoints,
        earlyUntil: s.earlyUntil,
        lateFrom: s.lateFrom,
        date: s.date,
      ),
    );
    if (setup == null || !mounted) return;
    await repo.updateSession(
      s.id,
      earlyPoints: setup.earlyPoints,
      midPoints: setup.midPoints,
      latePoints: setup.latePoints,
      earlyUntil: setup.earlyUntil,
      lateFrom: setup.lateFrom,
      date: setup.date,
    );
    if (!mounted) return;
    HapticFeedback.lightImpact();
    _reload();
  }
}

const List<String> _arWeekdays = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const List<String> _arMonths = <String>[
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

/// Prototype `D.today.label`: «الأحد 27 ديسمبر 2026».
String _arabicDate(DateTime date) =>
    '${_arWeekdays[date.weekday - 1]} ${date.day} '
    '${_arMonths[date.month - 1]} ${date.year}';

/// `16:00[:00]` → «4:00 م» (prototype clock spans inside the cover subtitle).
String _arabicClock(String value) {
  final trimmed = value.trim();
  final parts = trimmed.split(':');
  final hour = parts.isEmpty ? null : int.tryParse(parts[0]);
  final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
  if (hour == null || minute == null) {
    return trimmed.length >= 5 ? trimmed.substring(0, 5) : trimmed;
  }
  final period = hour < 12 ? 'ص' : 'م';
  final hour12 = hour % 12 == 0 ? 12 : hour % 12;
  return '$hour12:${minute.toString().padLeft(2, '0')} $period';
}

/// Cover content for `d3-session`: date badge, «الجلسة N · الدورة» title,
/// the thresholds subtitle (early until · on-time until · late after) and the
/// three attendance-point chips. Wrapped in a non-scrollable view so 320px +
/// textScale 1.3 clips inside the fixed 272 cover instead of overflowing.
class _SessionCover extends StatelessWidget {
  const _SessionCover({this.session});

  final AdminSessionRow? session;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final s = session;
    final courseName = s?.courseName.trim() ?? '';
    final title = s == null
        ? 'صفحة الجلسة'
        : courseName.isEmpty
        ? 'الجلسة ${s.index}'
        : 'الجلسة ${s.index} · $courseName';
    final hasEarly = s != null && s.earlyUntil.trim().isNotEmpty;
    final hasLate = s != null && s.lateFrom.trim().isNotEmpty;
    final subParts = <String>[
      if (hasEarly) 'إبكار حتى ${_arabicClock(s.earlyUntil)}',
      if (hasLate) 'في الوقت حتى ${_arabicClock(s.lateFrom)}',
      if (hasEarly || hasLate) 'تأخير بعدها',
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RaqimCoverBadge(
              iconName: RaqimIcons.calendar,
              label: _arabicDate(s?.date ?? DateTime.now()),
            ),
            const SizedBox(height: 8),
            RaqimCoverTitle(text: title, maxLines: 2),
            if (subParts.isNotEmpty)
              RaqimCoverSub(text: subParts.join(' · '), maxLines: 3),
            if (s != null)
              RaqimCoverChips(
                children: [
                  RaqimCoverChip(
                    iconName: RaqimIcons.sunrise,
                    label: 'مبكر +${formatNumber(s.earlyPoints)}',
                  ),
                  RaqimCoverChip(
                    iconName: RaqimIcons.checkCircle,
                    label: 'في الوقت +${formatNumber(s.midPoints)}',
                  ),
                  RaqimCoverChip(
                    iconName: RaqimIcons.clockAlert,
                    label: 'متأخر +${formatNumber(s.latePoints)}',
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Compact 36px icon action used inside the sheet (the old app-bar actions).
class _SheetIconAction extends StatelessWidget {
  const _SheetIconAction({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.color,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 20, color: color),
    );
  }
}

class _FilterIconChip extends StatelessWidget {
  const _FilterIconChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final foreground = selected ? tokens.surfaceCard : color;
    final count = this.count;
    return Tooltip(
      message: label,
      triggerMode: TooltipTriggerMode.longPress,
      waitDuration: const Duration(milliseconds: 250),
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 44,
            child: Center(
              widthFactor: 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: selected ? tokens.brand : tokens.surfaceCard,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? tokens.brand : tokens.borderStructural,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 15, color: foreground),
                    if (count != null && count > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        formatNumber(count),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sort options for the session attendance list.
///
/// `records` is the backend roster `pages` field: memorization **records** in
/// this session (not distinct page units), labelled «تسميعات».
enum SessionListSort {
  roster,
  name,
  arrival,
  category,
  points,
  records,
  recitations,
  tests,
}

/// Points filter for the session attendance list.
enum SessionPointsFilter { all, withPoints, withoutPoints }

/// Memorization-records filter («تسميعات») for the session list.
enum SessionPagesFilter { all, withPages, withoutPages }

/// One roster row enriched with session stats from the single bundle payload.
///
/// The phase-3 bundle sends `roster[].pages/recitations/tests` (real zeros).
/// When a row predates that contract, the same values are derived from
/// `records[].kind`; no extra reads and no N+1 either way.
@visibleForTesting
class SessionMemberView {
  const SessionMemberView({
    required this.member,
    required this.category,
    required this.points,
    required this.pages,
    required this.recitations,
    required this.tests,
    required this.hasStats,
  });

  final AdminSessionMember member;
  final AttendanceCategory? category;
  final int points;

  /// Memorization records in this session (backend `pages`). A zero is real.
  final int pages;
  final int recitations;
  final int tests;

  /// True when the backend delivered roster stats for this row.
  final bool hasStats;
}

/// Builds the per-student stats from the bundle roster/records/attendance.
@visibleForTesting
List<SessionMemberView> buildSessionMemberViews({
  required List<AdminSessionMember> roster,
  required List<AdminSessionRecord> records,
  required List<AdminAttendanceRow> attendance,
}) {
  final recordsByStudent = <int, List<AdminSessionRecord>>{};
  for (final record in records) {
    recordsByStudent.putIfAbsent(record.studentId, () => []).add(record);
  }
  final categoryByStudent = <int, AttendanceCategory>{
    for (final row in attendance) row.studentId: row.category,
  };
  int countKind(List<AdminSessionRecord> list, String kind) =>
      list.where((record) => record.kind == kind).length;

  return [
    for (final member in roster)
      () {
        final list = recordsByStudent[member.studentId] ?? const [];
        return SessionMemberView(
          member: member,
          category: member.category ?? categoryByStudent[member.studentId],
          points: member.points,
          // Backend stats win; null means «not sent», so derive from the
          // records the bundle already carries (mirrors the server rules).
          pages: member.pages ?? countKind(list, 'memorization'),
          recitations: member.recitations ?? countKind(list, 'recitation'),
          tests: member.tests ?? countKind(list, 'test'),
          hasStats: member.hasStats,
        );
      }(),
  ];
}

/// Applies the text search, category/points/pages filters and the chosen sort
/// in one pass. The sort is stable: ties keep the roster order.
@visibleForTesting
List<SessionMemberView> composeSessionMemberViews(
  List<SessionMemberView> views, {
  AttendanceCategory? category,
  SessionPointsFilter pointsFilter = SessionPointsFilter.all,
  SessionPagesFilter pagesFilter = SessionPagesFilter.all,
  SessionListSort sort = SessionListSort.roster,
  String query = '',
}) {
  final needle = query.trim().toLowerCase();
  bool passes(SessionMemberView view) {
    if (needle.isNotEmpty &&
        !view.member.name.toLowerCase().contains(needle) &&
        !view.member.barcode.toLowerCase().contains(needle)) {
      return false;
    }
    if (category != null && view.category != category) return false;
    switch (pointsFilter) {
      case SessionPointsFilter.withPoints:
        if (view.points <= 0) return false;
      case SessionPointsFilter.withoutPoints:
        if (view.points > 0) return false;
      case SessionPointsFilter.all:
        break;
    }
    switch (pagesFilter) {
      case SessionPagesFilter.withPages:
        if (view.pages <= 0) return false;
      case SessionPagesFilter.withoutPages:
        if (view.pages > 0) return false;
      case SessionPagesFilter.all:
        break;
    }
    return true;
  }

  final indexed = <({int index, SessionMemberView view})>[];
  for (var i = 0; i < views.length; i++) {
    if (passes(views[i])) indexed.add((index: i, view: views[i]));
  }

  int categoryRank(AttendanceCategory? value) => switch (value) {
    AttendanceCategory.early => 0,
    AttendanceCategory.onTime => 1,
    AttendanceCategory.late => 2,
    AttendanceCategory.absent => 3,
    null => 4,
  };

  int compare(SessionMemberView a, SessionMemberView b) {
    switch (sort) {
      case SessionListSort.roster:
        return 0;
      case SessionListSort.name:
        return a.member.name.compareTo(b.member.name);
      case SessionListSort.arrival:
        final aTime = a.member.arrivalTime;
        final bTime = b.member.arrivalTime;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;
        return aTime.compareTo(bTime);
      case SessionListSort.category:
        return categoryRank(a.category).compareTo(categoryRank(b.category));
      case SessionListSort.points:
        return b.points.compareTo(a.points);
      case SessionListSort.records:
        return b.pages.compareTo(a.pages);
      case SessionListSort.recitations:
        return b.recitations.compareTo(a.recitations);
      case SessionListSort.tests:
        return b.tests.compareTo(a.tests);
    }
  }

  indexed.sort((a, b) {
    final byValue = compare(a.view, b.view);
    return byValue != 0 ? byValue : a.index.compareTo(b.index);
  });
  return [for (final entry in indexed) entry.view];
}

class _SessionFilterSheet extends StatefulWidget {
  const _SessionFilterSheet({
    required this.category,
    required this.points,
    required this.pages,
    required this.hasPages,
  });

  final AttendanceCategory? category;
  final SessionPointsFilter points;
  final SessionPagesFilter pages;
  final bool hasPages;

  @override
  State<_SessionFilterSheet> createState() => _SessionFilterSheetState();
}

class _SessionFilterSheetState extends State<_SessionFilterSheet> {
  AttendanceCategory? _category;
  SessionPointsFilter _points = SessionPointsFilter.all;
  SessionPagesFilter _pages = SessionPagesFilter.all;

  @override
  void initState() {
    super.initState();
    _category = widget.category;
    _points = widget.points;
    _pages = widget.pages;
  }

  int get _count =>
      (_category == null ? 0 : 1) +
      (_points == SessionPointsFilter.all ? 0 : 1) +
      (_pages == SessionPagesFilter.all ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'تصفية القائمة',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: const Key('session-filter-close'),
                    tooltip: 'إغلاق',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              _label(context, 'الحضور'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _choice(
                    key: const ValueKey('session-filter-category-all'),
                    label: 'الكل',
                    selected: _category == null,
                    onSelected: () => setState(() => _category = null),
                  ),
                  for (final c in const [
                    AttendanceCategory.early,
                    AttendanceCategory.onTime,
                    AttendanceCategory.late,
                    AttendanceCategory.absent,
                  ])
                    _choice(
                      key: ValueKey('session-filter-category-${c.name}'),
                      label: AttendanceStatusChip.labelOf(c),
                      selected: _category == c,
                      onSelected: () => setState(() => _category = c),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _label(context, 'النقاط'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _choice(
                    key: const ValueKey('session-filter-points-all'),
                    label: 'الكل',
                    selected: _points == SessionPointsFilter.all,
                    onSelected: () =>
                        setState(() => _points = SessionPointsFilter.all),
                  ),
                  _choice(
                    key: const ValueKey('session-filter-points-with'),
                    label: 'له نقاط',
                    selected: _points == SessionPointsFilter.withPoints,
                    onSelected: () => setState(
                      () => _points = SessionPointsFilter.withPoints,
                    ),
                  ),
                  _choice(
                    key: const ValueKey('session-filter-points-without'),
                    label: 'بلا نقاط',
                    selected: _points == SessionPointsFilter.withoutPoints,
                    onSelected: () => setState(
                      () => _points = SessionPointsFilter.withoutPoints,
                    ),
                  ),
                ],
              ),
              if (widget.hasPages) ...[
                const SizedBox(height: 14),
                _label(context, 'تسميعات'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _choice(
                      key: const ValueKey('session-filter-pages-all'),
                      label: 'الكل',
                      selected: _pages == SessionPagesFilter.all,
                      onSelected: () =>
                          setState(() => _pages = SessionPagesFilter.all),
                    ),
                    _choice(
                      key: const ValueKey('session-filter-pages-with'),
                      label: 'له تسميعات',
                      selected: _pages == SessionPagesFilter.withPages,
                      onSelected: () =>
                          setState(() => _pages = SessionPagesFilter.withPages),
                    ),
                    _choice(
                      key: const ValueKey('session-filter-pages-without'),
                      label: 'بلا تسميعات',
                      selected: _pages == SessionPagesFilter.withoutPages,
                      onSelected: () => setState(
                        () => _pages = SessionPagesFilter.withoutPages,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        key: const ValueKey('session-filter-reset'),
                        onPressed: () => setState(() {
                          _category = null;
                          _points = SessionPointsFilter.all;
                          _pages = SessionPagesFilter.all;
                        }),
                        child: Text(
                          'إعادة تعيين',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: tokens.textSecondary),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 132,
                    child: AppButton(
                      key: const ValueKey('session-filter-apply'),
                      label: 'تطبيق ($_count)',
                      onPressed: () => Navigator.of(context).pop((
                        category: _category,
                        points: _points,
                        pages: _pages,
                      )),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: tokens.textMuted,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _choice({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      key: key,
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}
