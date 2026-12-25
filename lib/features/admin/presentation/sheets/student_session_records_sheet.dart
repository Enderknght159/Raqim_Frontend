import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/permissions.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import '../screens/record_entry_sheet.dart';
import '../widgets/session_record_actions.dart';
import '../widgets/session_records_section.dart';
import 'session_record_edit_sheet.dart';

/// Per-student records inside one session, opened by tapping a student in the
/// session roster. Lists that student's memorization / recitation / matn /
/// transaction rows with the same edit/delete actions, plus an add action
/// (via the existing record entry sheet) when the profile may write records.
///
/// After any mutation the sheet reloads its rows and calls [onChanged] so the
/// session screen refreshes its records, summary and roster.
Future<void> showStudentSessionRecordsSheet(
  BuildContext context, {
  required int sessionId,
  required int studentId,
  required String studentName,
  required List<AdminSessionRecord> initialRecords,
  VoidCallback? onChanged,
  bool? attendancePresent,
}) {
  return showAppSheet<void>(
    context: context,
    maxWidth: 720,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => _StudentSessionRecordsSheet(
      sessionId: sessionId,
      studentId: studentId,
      studentName: studentName,
      initialRecords: initialRecords,
      onChanged: onChanged,
      attendancePresent: attendancePresent,
    ),
  );
}

class _StudentSessionRecordsSheet extends StatefulWidget {
  const _StudentSessionRecordsSheet({
    required this.sessionId,
    required this.studentId,
    required this.studentName,
    required this.initialRecords,
    this.onChanged,
    this.attendancePresent,
  });

  final int sessionId;
  final int studentId;
  final String studentName;
  final List<AdminSessionRecord> initialRecords;
  final VoidCallback? onChanged;

  /// When non-null the sheet also offers the quick attendance action for this
  /// student in the session (keeps the roster's attendance shortcut working).
  final bool? attendancePresent;

  @override
  State<_StudentSessionRecordsSheet> createState() =>
      _StudentSessionRecordsSheetState();
}

class _StudentSessionRecordsSheetState
    extends State<_StudentSessionRecordsSheet> {
  late List<AdminSessionRecord> _records;
  late bool _present;
  bool _loading = false;
  bool _pendingAttendance = false;

  @override
  void initState() {
    super.initState();
    _records = _forStudent(widget.initialRecords);
    _present = widget.attendancePresent ?? true;
  }

  Future<void> _markPresent() async {
    if (_pendingAttendance) return;
    setState(() => _pendingAttendance = true);
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repo.addManualAttendance(widget.sessionId, widget.studentId);
      if (!mounted) return;
      setState(() {
        _present = true;
        _pendingAttendance = false;
      });
      await _reload();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('سُجّل حضور ${widget.studentName}')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _pendingAttendance = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('تعذر تحديث الحضور: $error')));
    }
  }

  List<AdminSessionRecord> _forStudent(List<AdminSessionRecord> all) =>
      all.where((r) => r.studentId == widget.studentId).toList();

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final repo = AdminRepositoryScope.of(context);
    try {
      final all = await repo.sessionRecords(widget.sessionId);
      if (!mounted) return;
      setState(() {
        _records = _forStudent(all);
        _loading = false;
      });
      widget.onChanged?.call();
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _addRecord() async {
    await showRecordEntrySheet(
      context,
      widget.sessionId,
      initialStudent: AdminStudentRow(
        id: widget.studentId,
        name: widget.studentName,
        teamNames: '',
        barcode: '',
      ),
      onSaved: _reload,
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _edit(AdminSessionRecord record) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showSessionRecordEditSheet(context, record: record);
    if (saved != true || !mounted) return;
    await _reload();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('تم تعديل السجل')));
  }

  Future<void> _delete(AdminSessionRecord record) async {
    final confirmed = await confirmDeleteSessionRecord(context, record);
    if (!confirmed || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await deleteSessionRecord(repo, record);
      if (!mounted) return;
      await _reload();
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

  bool get _canAdd =>
      canEditModule(context, 'memorization') ||
      canEditModule(context, 'points') ||
      canEditModule(context, 'matn');

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'سجلات ${widget.studentName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: '${_records.length}', color: tokens.info),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'في هذه الجلسة',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
          ),
          if (widget.attendancePresent != null &&
              !_present &&
              canEditModule(context, 'attendance')) ...[
            const SizedBox(height: 12),
            AppButton(
              key: const ValueKey('student-records-quick-attendance'),
              label: 'تسجيل الحضور الآن',
              icon: Icons.check_circle_outline,
              variant: AppButtonVariant.secondary,
              onPressed: _pendingAttendance ? null : _markPresent,
            ),
          ],
          if (_canAdd) ...[
            const SizedBox(height: 12),
            AppButton(
              key: const ValueKey('student-records-add'),
              label: 'إضافة سجل',
              icon: Icons.add,
              variant: AppButtonVariant.secondary,
              onPressed: _addRecord,
            ),
          ],
          if (_loading)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(
                minHeight: 2,
                color: tokens.brand,
                backgroundColor: tokens.borderStructural,
              ),
            ),
          const SizedBox(height: 12),
          SessionRecordsSection(
            records: _records,
            onEdit: _edit,
            onDelete: _delete,
            emptyText: 'لا سجلات لهذا الطالب في هذه الجلسة',
          ),
        ],
      ),
    );
  }
}
