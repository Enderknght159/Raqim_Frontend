import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/empty_state.dart';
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

/// Unified session attendance: camera scan + tolerant auto-search in the same
/// page. Tap a name = register attendance; the undo snackbar offers «تراجع»
/// and «ضبط الزمن»; long-press opens time adjust / remove with undo window.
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
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                state.session == null
                    ? 'الحضور'
                    : 'جلسة #${state.session!.index} — '
                          '${formatDate(state.session!.date)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            body: Stack(
              children: [
                _body(context, state),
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
      ),
    );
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
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          for (final action in _bannerActions)
            TextButton(onPressed: action.onTap, child: Text(action.label)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, SessionAttendanceState state) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    if (state.loading) return const AppLoadingView();
    if (state.error != null) {
      return AppErrorView(error: state.error, onRetry: _cubit.load);
    }
    final data = ResponsiveScope.of(context);
    final camera = _cameraPanel(tokens, state);
    final list = _listPane(context, tokens, state);

    if (data.isCompact) {
      return Column(
        children: [
          SizedBox(height: data.dense ? 150 : 190, child: camera),
          Expanded(child: list),
        ],
      );
    }

    return Row(
      children: [
        Expanded(flex: 5, child: camera),
        VerticalDivider(width: 1, thickness: 1, color: tokens.borderStructural),
        Expanded(flex: 6, child: list),
      ],
    );
  }

  Widget _cameraPanel(AppTokens tokens, SessionAttendanceState state) {
    return Stack(
      alignment: Alignment.center,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final barcode = capture.barcodes.firstOrNull;
            final value = barcode?.rawValue;
            if (value != null) _cubit.handleScan(value);
          },
          errorBuilder: (context, error) => Container(
            color: tokens.surfaceSubtle,
            alignment: Alignment.center,
            child: Text(
              'الكاميرا غير متاحة — استخدم البحث',
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textMuted),
            ),
          ),
        ),
        if (state.lastScan != null && state.lastScan!.isNotEmpty)
          Positioned(
            bottom: 10,
            left: 10,
            right: 10,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Container(
                key: ValueKey('${state.lastScan}-${state.lastScanOk}'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: state.lastScanOk ? tokens.brand : tokens.danger,
                  borderRadius: BorderRadius.circular(tokens.radiusSmall),
                ),
                child: Text(
                  state.lastScanOk
                      ? 'سُجّل: ${state.lastScan}'
                      : 'غير موجود: ${state.lastScan}',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _listPane(
    BuildContext context,
    AppTokens tokens,
    SessionAttendanceState state,
  ) {
    final compact = ResponsiveScope.of(context).isCompact;
    final results = state.visible;
    final hasQuery = state.query.trim().isNotEmpty;
    final others = state.externalOthers;
    final visibleRows = <AdminStudentRow>[
      for (final member in results) _memberAsRow(member),
      for (final student in others) student,
    ];
    final tail = hasQuery
        ? _externalTail(tokens, state, others)
        : const <Widget>[];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Flexible(
                child: Text(
                  '${results.length} طالب · سُجّل ${state.registered.length}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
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
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_selection.active) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StudentSelectionHeader(
              controller: _selection,
              visible: visibleRows,
            ),
          ),
        ],
        const SizedBox(height: 6),
        Expanded(
          child: results.isEmpty && tail.isEmpty
              ? EmptyState(
                  title: 'لا نتائج',
                  icon: Icons.person_search_outlined,
                  message: hasQuery
                      ? 'لا يوجد طالب مطابق في هذه الدورة أو في المسجد'
                      : 'لا يوجد طالب في قائمة هذه الجلسة',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: results.length + tail.length,
                  itemBuilder: (context, i) {
                    if (i < results.length) {
                      return _row(tokens, state, results[i]);
                    }
                    return tail[i - results.length];
                  },
                ),
        ),
        if (_selection.active && _selection.count > 0) _selectionBar(context),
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

  Widget _selectionBar(BuildContext context) {
    final canBarcode = hasAnyAbility(context, const ['barcodeExport']);
    final canMessage = hasAnyAbility(context, const ['messagesExport']);
    if (!canBarcode && !canMessage) return const SizedBox.shrink();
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
  List<Widget> _externalTail(
    AppTokens tokens,
    SessionAttendanceState state,
    List<AdminStudentRow> others,
  ) {
    final mutedStyle = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted);
    return [
      if (state.externalLoading)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: tokens.brandText,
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
              Icon(Icons.error_outline, size: 16, color: tokens.dangerText),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'تعذّر البحث في كل طلاب المسجد',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.dangerText),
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
              Expanded(child: Divider(color: tokens.borderStructural)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.groups_outlined,
                      size: 16,
                      color: tokens.brandText,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'طلاب آخرون',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tokens.brandText,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: Divider(color: tokens.borderStructural)),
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
    ];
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

  Widget _row(
    AppTokens tokens,
    SessionAttendanceState state,
    AdminSessionMember member,
  ) {
    final time = state.registered[member.studentId];
    final registered = time != null;
    final pending = state.pending.contains(member.studentId);
    final selecting = _selection.active;
    final selected = _selection.contains(member.studentId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        color: selected
            ? tokens.infoTint
            : (registered ? tokens.brandTint : null),
        borderColor: selected
            ? tokens.infoLight
            : (registered ? tokens.brandBorder : null),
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
              backgroundColor: registered ? tokens.brand : tokens.brandTint,
              child: pending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      registered ? Icons.check : Icons.person,
                      size: 18,
                      color: registered ? Colors.white : tokens.brandText,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.name,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    member.studentId.toString(),
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                ],
              ),
            ),
            if (pending)
              Text(
                'جارٍ التسجيل…',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              )
            else if (registered) ...[
              Text(
                formatTime(time),
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              ),
              const SizedBox(width: 8),
              Icon(Icons.schedule, size: 16, color: tokens.textMuted),
            ] else
              Icon(Icons.add_circle_outline, color: tokens.brandText),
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
                leading: Icon(
                  Icons.delete_outline,
                  color: Theme.of(context).extension<AppTokens>()!.dangerText,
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
    final confirm = await showDialog<bool>(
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
