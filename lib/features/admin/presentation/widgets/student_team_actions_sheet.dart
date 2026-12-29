import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../data/admin_repository.dart';
import '../../domain/admin_models.dart';

/// Result of a bulk team membership action performed from the sheet.
class StudentTeamActionResult {
  const StudentTeamActionResult({required this.team, required this.result});

  final AdminTeamRow team;
  final AdminBulkStudentResult result;
}

/// Picks one team and runs the bulk add/remove for [studentIds].
///
/// The sheet owns the single `POST /students/bulk/teams` call, so the caller
/// never loops per student. [confirm] runs after the team tap (remove asks
/// before writing) and a `false` answer leaves the sheet open. Returns the
/// team + [`AdminBulkStudentResult`] (with `skipped` reasons) or `null` when
/// dismissed or the request failed.
Future<StudentTeamActionResult?> showStudentTeamActionsSheet(
  BuildContext context, {
  required String title,
  required String actionLabel,
  required List<AdminTeamRow> teams,
  required AdminRepository repository,
  required List<int> studentIds,
  required bool add,
  Future<bool> Function(AdminTeamRow team)? confirm,
  String? subtitle,
}) {
  return showAppSheet<StudentTeamActionResult>(
    context: context,
    maxWidth: 480,
    builder: (sheetContext) => _StudentTeamActionsSheet(
      title: title,
      actionLabel: actionLabel,
      teams: teams,
      repository: repository,
      studentIds: studentIds,
      add: add,
      confirm: confirm,
      subtitle: subtitle,
    ),
  );
}

class _StudentTeamActionsSheet extends StatefulWidget {
  const _StudentTeamActionsSheet({
    required this.title,
    required this.actionLabel,
    required this.teams,
    required this.repository,
    required this.studentIds,
    required this.add,
    this.confirm,
    this.subtitle,
  });

  final String title;
  final String actionLabel;
  final List<AdminTeamRow> teams;
  final AdminRepository repository;
  final List<int> studentIds;
  final bool add;
  final Future<bool> Function(AdminTeamRow team)? confirm;
  final String? subtitle;

  @override
  State<_StudentTeamActionsSheet> createState() =>
      _StudentTeamActionsSheetState();
}

class _StudentTeamActionsSheetState extends State<_StudentTeamActionsSheet> {
  int? _pendingTeamId;
  String _error = '';

  Future<void> _apply(AdminTeamRow team) async {
    if (_pendingTeamId != null) return;
    final confirm = widget.confirm;
    if (confirm != null) {
      final ok = await confirm(team);
      if (!ok || !mounted) return;
    }
    setState(() {
      _pendingTeamId = team.id;
      _error = '';
    });
    try {
      final result = widget.add
          ? await widget.repository.bulkAddStudentsToTeam(
              team.id,
              widget.studentIds,
            )
          : await widget.repository.bulkRemoveStudentsFromTeam(
              team.id,
              widget.studentIds,
            );
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(StudentTeamActionResult(team: team, result: result));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pendingTeamId = null;
        _error = 'تعذّر التنفيذ: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final busy = _pendingTeamId != null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (widget.subtitle != null)
                          Text(
                            widget.subtitle!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('student-team-sheet-close'),
                    tooltip: 'إغلاق',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 6),
                child: Text(
                  _error,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: tokens.dangerText,
                  ),
                ),
              ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 12),
                itemCount: widget.teams.length,
                itemBuilder: (context, index) {
                  final team = widget.teams[index];
                  final pending = _pendingTeamId == team.id;
                  return ListTile(
                    key: Key('student-team-option-${team.id}'),
                    shape: RaqimRadii.squircle(RaqimRadii.r5),
                    leading: Icon(
                      Icons.groups_outlined,
                      size: 20,
                      color: tokens.brandText,
                    ),
                    title: Text(team.name),
                    subtitle: Text(
                      '${team.typeName} · ${team.studentsCount} طالب',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: tokens.textMuted,
                      ),
                    ),
                    trailing: pending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            widget.actionLabel,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: busy
                                      ? tokens.textMuted
                                      : tokens.brandText,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                    enabled: !busy,
                    onTap: () => _apply(team),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
