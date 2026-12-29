import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/raqim_scan_line.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../shared/permissions.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_shell.dart';
import '../../../admin/presentation/widgets/selection_action_bar.dart';
import '../../../admin/presentation/widgets/student_selection.dart';
import '../../../admin/presentation/widgets/student_tile.dart';
import '../../../barcodes/domain/barcode_student.dart';
import '../../../barcodes/presentation/barcode_export_sheet.dart';
import '../../../whatsapp/presentation/sheets/custom_message_sheet.dart';
import '../../../whatsapp/presentation/sheets/student_phones_sheet.dart';
import '../cubits/session_attendance_cubit.dart';

/// Unified session attendance (prototype `d4-scan`): deep-green 266 cover
/// «سجّل الحضور بسرعة», scan stage, search + roster + selection in the sheet.
/// Tap a name = register attendance; the undo banner offers «تراجع» and
/// «ضبط الزمن»; long-press opens time adjust / remove with undo window.
class SessionAttendanceScreen extends StatelessWidget {
  const SessionAttendanceScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SessionAttendanceCubit(
        AdminRepositoryScope.of(context),
        sessionId: sessionId,
      )..load(),
      child: const _SessionAttendanceView(),
    );
  }
}

class _SessionAttendanceView extends StatefulWidget {
  const _SessionAttendanceView();

  @override
  State<_SessionAttendanceView> createState() => _SessionAttendanceViewState();
}

class _SessionAttendanceViewState extends State<_SessionAttendanceView> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _search = TextEditingController();

  /// Multi-select over the visible roster/«طلاب آخرون» rows. Keyed by student
  /// id, so a search or filter never drops a hidden pick.
  final _selection = StudentSelectionController();
  Timer? _bannerTimer;
  Timer? _searchDebounce;
  String? _bannerMessage;
  List<({String label, VoidCallback onTap})> _bannerActions = const [];
  int _lastEventId = 0;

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
    _bannerTimer?.cancel();
    _searchDebounce?.cancel();
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  SessionAttendanceCubit get _cubit => context.read<SessionAttendanceCubit>();

  void _onEvent(SessionAttendanceState state) {
    final event = state.event;
    if (event == null || state.eventId == _lastEventId) return;
    _lastEventId = state.eventId;
    final member = _memberFor(state, event);
    switch (event.kind) {
      case AttendanceEventKind.registered:
        _showBanner('سُجّل حضور ${event.studentName}', [
          (
            label: 'تراجع',
            onTap: () => _cubit.undo(event.studentId, previousTime: event.time),
          ),
          (
            label: 'ضبط الزمن',
            onTap: () => _pickTime(state, member, current: event.time),
          ),
        ]);
      case AttendanceEventKind.duplicate:
        _showBanner('${event.studentName} مسجّل مسبقًا', [
          (
            label: 'ضبط الزمن',
            onTap: () => _pickTime(state, member, current: event.time),
          ),
        ]);
      case AttendanceEventKind.removed:
        _showBanner('أُزيل حضور ${event.studentName}', [
          (
            label: 'تراجع',
            onTap: () => _cubit.register(member, at: event.time),
          ),
        ]);
      case AttendanceEventKind.failed:
        _hideBanner();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(event.message ?? 'تعذر تسجيل الحضور')),
          );
    }
  }

  AdminSessionMember _memberFor(
    SessionAttendanceState state,
    AttendanceEvent event,
  ) {
    return state.roster
            .where((m) => m.studentId == event.studentId)
            .firstOrNull ??
        AdminSessionMember(
          studentId: event.studentId,
          name: event.studentName,
          arrivalTime: event.time,
        );
  }

  void _showBanner(
    String message,
    List<({String label, VoidCallback onTap})> actions,
  ) {
    _bannerTimer?.cancel();
    setState(() {
      _bannerMessage = message;
      _bannerActions = actions;
    });
    _bannerTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) _hideBanner();
    });
  }

  void _hideBanner() {
    _bannerTimer?.cancel();
    if (!mounted || _bannerMessage == null) return;
    setState(() {
      _bannerMessage = null;
      _bannerActions = const [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SessionAttendanceCubit, SessionAttendanceState>(
      listener: (context, state) => _onEvent(state),
      child: BlocBuilder<SessionAttendanceCubit, SessionAttendanceState>(
        builder: (context, state) => PopScope(
          // While picking students, back closes selection instead of leaving
          // the attendance page (and never registers anything).
          canPop: !_selection.active,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _selection.active) _selection.end();
          },
          child: Stack(
            children: [
              _frame(context, state),
              if (_bannerMessage != null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: _banner(context),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// d4-scan frame: 266 deep-green cover, floating back bar «تسجيل الحضور»
  /// with the session line underneath, the «كشك» pill, and the sheet holding
  /// the scan stage + roster.
  Widget _frame(BuildContext context, SessionAttendanceState state) {
    final session = state.session;
    final courseName = session?.courseName.trim() ?? '';
    return RaqimCoverScaffold(
      coverHeight: 266,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: 'تسجيل الحضور',
      subtitle: session == null
          ? 'الحضور'
          : 'الجلسة ${session.index} · '
                '${courseName.isNotEmpty ? courseName : formatDate(session.date)}',
      actions: [
        Semantics(
          button: true,
          label: 'كشك',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.push('/admin/sync-kiosk'),
            child: const RaqimBarPill(label: 'كشك', iconName: RaqimIcons.kiosk),
          ),
        ),
      ],
      cover: const _AttendanceCover(),
      onRefresh: _cubit.load,
      bottomBar: _selection.active && _selection.count > 0
          ? _selectionBar(context)
          : null,
      slivers: _slivers(context, state),
    );
  }

  List<Widget> _slivers(BuildContext context, SessionAttendanceState state) {
    final slivers = <Widget>[
      const SliverToBoxAdapter(child: ConnectivityBanner()),
    ];
    if (state.loading) {
      slivers.add(
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: AppLoadingView(compact: true)),
          ),
        ),
      );
      return slivers;
    }
    if (state.error != null) {
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AppErrorView(error: state.error, onRetry: _cubit.load),
          ),
        ),
      );
      return slivers;
    }

    final results = state.visible;
    final hasQuery = state.query.trim().isNotEmpty;
    final others = state.externalOthers;
    final visibleRows = <AdminStudentRow>[
      for (final member in results) _memberAsRow(member),
      for (final student in others) student,
    ];
    final showExternal =
        hasQuery &&
        (state.externalLoading ||
            (state.externalError != null && !state.externalLoading) ||
            others.isNotEmpty);

    slivers.add(
      SliverToBoxAdapter(
        child: RaqimReveal(index: 0, child: _scanStage(state)),
      ),
    );
    slivers.add(
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: 1,
          child: _controls(state, results, visibleRows),
        ),
      ),
    );
    if (results.isEmpty && !showExternal) {
      final (title, message) = _emptyCopy(state);
      slivers.add(
        SliverToBoxAdapter(
          child: _AttendanceEmpty(title: title, message: message),
        ),
      );
    } else {
      if (results.isNotEmpty) {
        slivers.add(
          SliverList.builder(
            itemCount: results.length,
            itemBuilder: (context, i) =>
                RaqimReveal(index: i, child: _row(state, results[i])),
          ),
        );
      }
      if (showExternal) {
        slivers.add(SliverToBoxAdapter(child: _externalSection(state, others)));
      }
    }
    slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 8)));
    return slivers;
  }

  /// Empty-state copy: prototype search/filter wording first, existing
  /// strings kept for the plain roster-empty case.
  (String title, String message) _emptyCopy(SessionAttendanceState state) {
    if (state.query.trim().isNotEmpty) {
      return ('لا نتائج', 'لا يوجد طالب مطابق في هذه الدورة أو في المسجد');
    }
    if (state.filter != null) {
      return (
        'لا طلاب في هذا التصنيف',
        'غيّر التصنيف أو امسح البحث لعرض بقية الروستر.',
      );
    }
    return ('لا نتائج', 'لا يوجد طالب في قائمة هذه الجلسة');
  }

  Widget _banner(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      color: tokens.infoTint,
      borderColor: tokens.infoLight,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, size: 18, color: tokens.info),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _bannerMessage!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          for (final action in _bannerActions)
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: action.onTap,
              child: Text(action.label),
            ),
        ],
      ),
    );
  }

  /// Scan stage (`.scan-stage`): dark rounded tray wrapping the live camera,
  /// with the last-scan toast overlaid at the bottom. Shorter on short
  /// viewports so the roster below stays reachable without scrolling first.
  Widget _scanStage(SessionAttendanceState state) {
    final shortViewport = MediaQuery.sizeOf(context).height < 700;
    return Material(
      color: AppColors.textPrimary,
      shape: RaqimRadii.squircle(RaqimRadii.r6),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: shortViewport ? 96 : 176,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: MobileScanner(
                controller: _controller,
                onDetect: (capture) {
                  final barcode = capture.barcodes.firstOrNull;
                  final value = barcode?.rawValue;
                  if (value != null) _cubit.handleScan(value);
                },
                errorBuilder: (context, error) => Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'الكاميرا غير متاحة — استخدم البحث',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: RaqimSurface.dark.on,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),
            const Positioned.fill(child: IgnorePointer(child: RaqimScanLine())),
            if (state.lastScan != null && state.lastScan!.isNotEmpty)
              Positioned(
                bottom: 10,
                left: 10,
                right: 10,
                child: RaqimFadePop(
                  key: ValueKey('${state.lastScan}-${state.lastScanOk}'),
                  duration: RaqimMotion.duration(
                    context,
                    RaqimMotion.fadePop,
                  ),
                  alignment: Alignment.bottomCenter,
                  rise: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: ShapeDecoration(
                      color: state.lastScanOk
                          ? AppColors.greenDeep
                          : AppColors.danger,
                      shape: RaqimRadii.squircle(RaqimRadii.r2),
                    ),
                    child: Text(
                      state.lastScanOk
                          ? 'سُجّل: ${state.lastScan}'
                          : 'غير موجود: ${state.lastScan}',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.label,
                        color: state.lastScanOk
                            ? RaqimSurface.greenDeep.on
                            : RaqimSurface.danger.on,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Search field, roster count + «تحديد» toggle, selection header and the
  /// prototype filter chips.
  Widget _controls(
    SessionAttendanceState state,
    List<AdminSessionMember> results,
    List<AdminStudentRow> visibleRows,
  ) {
    final compact = ResponsiveScope.of(context).isCompact;
    final muted = RaqimType.styleOf(
      RaqimType.bodySm,
      color: AppColors.textMuted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: TextField(
            controller: _search,
            onChanged: (value) {
              setState(() {});
              _cubit.setQuery(value);
              _scheduleExternalSearch(value);
            },
            decoration: InputDecoration(
              hintText: 'بحث: اسم / معرّف / باركود',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchDebounce?.cancel();
                        _search.clear();
                        _cubit.setQuery('');
                        _cubit.searchExternal('');
                      },
                    ),
            ),
          ),
        ),
        Row(
          children: [
            Flexible(
              child: Text(
                '${results.length} طالب · سُجّل ${state.registered.length}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: muted,
              ),
            ),
            if (!_selection.active)
              TextButton(
                key: const Key('attendance-select-toggle'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: visibleRows.isEmpty
                    ? null
                    : () => _enterSelection(visibleRows),
                child: const Text('تحديد'),
              ),
            if (!compact && !_selection.active) ...[
              const Spacer(),
              Flexible(
                child: Text(
                  'اضغط للتسجيل · اضغط مطولًا للزمن',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: muted,
                ),
              ),
            ],
          ],
        ),
        if (_selection.active) ...[
          const SizedBox(height: 6),
          StudentSelectionHeader(controller: _selection, visible: visibleRows),
        ],
        const SizedBox(height: 6),
        _FilterChips(selected: state.filter, onChanged: _cubit.setFilter),
      ],
    );
  }

  AdminStudentRow _memberAsRow(AdminSessionMember member) => AdminStudentRow(
    id: member.studentId,
    name: member.name,
    teamNames: '',
    barcode: member.barcode,
  );

  /// «تحديد» is a mode switch, not a select-all; long-press still enters with
  /// that one row. Selection mode disables tap-to-register, so no accidental
  /// attendance is written while picking students.
  void _enterSelection(List<AdminStudentRow> visible) {
    if (_selection.active || visible.isEmpty) return;
    final first = visible.first;
    _selection
      ..begin(first.id, first)
      ..deselect(first.id);
  }

  Widget? _selectionBar(BuildContext context) {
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
    final messenger = ScaffoldMessenger.of(context);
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
    await showCustomMessageSheet(
      context,
      repository: AdminRepositoryScope.of(context),
      students: rows,
      scopeLabel: 'الجلسة',
    );
  }

  /// Debounces the mosque-wide search so typing does not fire one request per
  /// keystroke; the local roster filter already applies instantly.
  void _scheduleExternalSearch(String value) {
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      _cubit.searchExternal('');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _cubit.searchExternal(value);
    });
  }

  /// Loading / error line plus the «طلاب آخرون» section appended after the
  /// roster rows. Only rendered while the query is non-empty.
  Widget _externalSection(
    SessionAttendanceState state,
    List<AdminStudentRow> others,
  ) {
    final mutedStyle = RaqimType.styleOf(
      RaqimType.bodySm,
      color: AppColors.textMuted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.externalLoading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.greenDeep,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'جارٍ البحث في كل طلاب المسجد…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mutedStyle,
                  ),
                ),
              ],
            ),
          ),
        if (state.externalError != null && !state.externalLoading)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 16,
                  color: AppColors.danger,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'تعذّر البحث في كل طلاب المسجد',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.danger,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _cubit.searchExternal(state.query),
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        if (others.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const Expanded(
                  child: Divider(color: AppColors.borderStructural),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.groups_outlined,
                        size: 16,
                        color: AppColors.greenDeep,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'طلاب آخرون',
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: AppColors.greenDeep,
                        ).copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                const Expanded(
                  child: Divider(color: AppColors.borderStructural),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              _selection.active
                  ? 'من كل طلاب المسجد · اضغط لتحديد الطالب'
                  : 'من كل طلاب المسجد · اضغط لتسجيل الحضور',
              style: mutedStyle,
            ),
          ),
          for (final student in others) _otherRow(state, student),
        ],
      ],
    );
  }

  Widget _otherRow(SessionAttendanceState state, AdminStudentRow student) {
    final pending = state.pending.contains(student.id);
    final selecting = _selection.active;
    final selected = _selection.contains(student.id);
    final subtitle = [
      if (student.teamNames.isNotEmpty) student.teamNames,
      if (student.barcode.isNotEmpty) student.barcode,
    ].join(' · ');
    return AdminStudentTile(
      student: student,
      meta: subtitle.isEmpty
          ? 'غير مسجّل في هذه الدورة'
          : 'غير مسجّل في هذه الدورة · $subtitle',
      selected: selected,
      selecting: selecting,
      onTap: selecting
          ? () => _selection.toggle(student.id, student)
          : (pending ? null : () => _registerExternal(student)),
      onLongPress: selecting ? () {} : null,
      trailing: pending
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
    );
  }

  /// Registers a mosque student who never attended this course; the backend
  /// accepts any mosque student, and the cubit seeds the roster row so the
  /// normal registered/undo UI applies.
  Future<void> _registerExternal(AdminStudentRow student) async {
    await _cubit.registerExternal(student);
  }

  Widget _row(SessionAttendanceState state, AdminSessionMember member) {
    final time = state.registered[member.studentId];
    final registered = time != null;
    final pending = state.pending.contains(member.studentId);
    final selecting = _selection.active;
    final selected = _selection.contains(member.studentId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        radius: RaqimRadii.r5,
        borderWidth: 1.5,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        color: selected
            ? AppColors.infoTint
            : (registered ? AppColors.greenTint : null),
        borderColor: selected
            ? AppColors.infoLight
            : (registered ? AppColors.brandBorder : AppColors.line2),
        onTap: selecting
            ? () => _selection.toggle(member.studentId, _memberAsRow(member))
            : (registered || pending ? null : () => _cubit.register(member)),
        onLongPress: selecting
            ? () {}
            : (pending ? null : () => _longPress(member)),
        child: Row(
          children: [
            if (selecting) ...[
              SizedBox(
                width: 32,
                height: 44,
                child: Checkbox(
                  key: ValueKey('attendance-check-${member.studentId}'),
                  value: selected,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (_) =>
                      _selection.toggle(member.studentId, _memberAsRow(member)),
                ),
              ),
              const SizedBox(width: 8),
            ],
            CircleAvatar(
              radius: 18,
              backgroundColor: registered
                  ? AppColors.brand
                  : AppColors.brandTint,
              child: pending
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: registered
                            ? RaqimSurface.green.on
                            : RaqimSurface.greenTint.on,
                      ),
                    )
                  : Icon(
                      registered ? Icons.check : Icons.person,
                      size: 18,
                      color: registered
                          ? RaqimSurface.green.on
                          : AppColors.greenDeep,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    member.studentId.toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.right,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: AppColors.textMuted,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            if (pending)
              Text(
                'جارٍ التسجيل…',
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.textMuted,
                ),
              )
            else if (registered) ...[
              Text(
                formatTime(time),
                textDirection: TextDirection.ltr,
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.textMuted,
                ).copyWith(fontFeatures: RaqimType.tabularFigures),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.schedule, size: 16, color: AppColors.textMuted),
            ] else
              const Icon(Icons.add_circle_outline, color: AppColors.greenDeep),
          ],
        ),
      ),
    );
  }

  Future<void> _longPress(AdminSessionMember member) async {
    final state = context.read<SessionAttendanceCubit>().state;
    final registered = state.registered.containsKey(member.studentId);
    await showAppSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(member.name),
              subtitle: Text(
                registered
                    ? 'مسجّل ${formatTime(state.registered[member.studentId]!)}'
                    : 'غير مسجّل',
              ),
            ),
            const Divider(height: 1),
            if (registered) ...[
              ListTile(
                leading: const Icon(Icons.schedule),
                title: const Text('ضبط زمن التسجيل'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _pickTime(
                    state,
                    member,
                    current: state.registered[member.studentId],
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.danger,
                ),
                title: const Text('إزالة الحضور'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _remove(member);
                },
              ),
            ] else
              ListTile(
                leading: const Icon(Icons.add_circle_outline),
                title: const Text('تسجيل حضور بزمن مخصّص'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _pickTime(state, member);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTime(
    SessionAttendanceState state,
    AdminSessionMember member, {
    DateTime? current,
  }) async {
    final session = state.session;
    if (session == null) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: current == null
          ? TimeOfDay.now()
          : TimeOfDay.fromDateTime(current),
    );
    if (picked == null || !mounted) return;
    final at = DateTime(
      session.date.year,
      session.date.month,
      session.date.day,
      picked.hour,
      picked.minute,
    );
    await _cubit.adjustTime(member, at);
  }

  Future<void> _remove(AdminSessionMember member) async {
    final confirm = await showRaqimDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إزالة الحضور'),
        content: Text('إزالة تسجيل حضور ${member.name} من هذه الجلسة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إزالة'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _cubit.remove(member);
  }
}

/// Cover content for `d4-scan`: «سجّل الحضور بسرعة» and one meta line.
/// Guarded against short covers with a non-scrollable scroll view.
class _AttendanceCover extends StatelessWidget {
  const _AttendanceCover();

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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  RaqimCoverTitle(text: 'سجّل الحضور بسرعة', large: true),
                  RaqimCoverSub(text: 'مسح الباركود + بحث يدوي'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Prototype `.pa-empty` with the `think` character (`bob`, 84 px wide as in
/// `d4-scan`'s no-result state).
class _AttendanceEmpty extends StatelessWidget {
  const _AttendanceEmpty({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RaqimCharacter(
            pose: RaqimPose.think,
            size: 84,
            motion: RaqimCharacterMotion.bob,
            semanticLabel: title,
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.title,
              color: AppColors.textPrimary,
            ).copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 250),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w500, height: 1.7),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prototype roster filter chips (`[data-sfilter]`): الكل / مبكر / في الوقت /
/// متأخر / غائب, mapped to the cubit's `filter` values.
class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onChanged});

  final String? selected;
  final ValueChanged<String?> onChanged;

  static const List<({String key, String label, String? value})> _items = [
    (key: 'all', label: 'الكل', value: null),
    (key: 'early', label: 'مبكر', value: 'مبكر'),
    (key: 'onTime', label: 'في الوقت', value: 'في الوقت'),
    (key: 'late', label: 'متأخر', value: 'متأخر'),
    (key: 'absent', label: 'غائب', value: 'غائب'),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          for (var i = 0; i < _items.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _FilterChipButton(
              key: ValueKey('attendance-filter-${_items[i].key}'),
              label: _items[i].label,
              selected: selected == _items[i].value,
              onTap: () => onChanged(_items[i].value),
            ),
          ],
        ],
      ),
    );
  }
}

/// `.r-chip`: 38 high, soft fill; active is teal-tinted (`.on.teal`).
class _FilterChipButton extends StatefulWidget {
  const _FilterChipButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FilterChipButton> createState() => _FilterChipButtonState();
}

class _FilterChipButtonState extends State<_FilterChipButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.selected ? AppColors.teal : AppColors.textSecondary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.93 : 1,
        duration: RaqimMotion.reduced(context) ? Duration.zero : RaqimMotion.t1,
        child: Container(
          height: 38,
          padding: const EdgeInsets.fromLTRB(13, 0, 13, 1),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: widget.selected ? AppColors.tealTint : AppColors.soft,
            shape: RaqimRadii.squircle(RaqimRadii.r1),
          ),
          child: Text(
            widget.label,
            maxLines: 1,
            style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
          ),
        ),
      ),
    );
  }
}
