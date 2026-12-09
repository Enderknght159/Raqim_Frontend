import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../domain/admin_models.dart';

/// Picks one team for a bulk student action (add/remove). Returns the chosen
/// [AdminTeamRow] or `null` when dismissed.
Future<AdminTeamRow?> showStudentTeamActionsSheet(
  BuildContext context, {
  required String title,
  required String actionLabel,
  required List<AdminTeamRow> teams,
  String? subtitle,
}) {
  return showAppSheet<AdminTeamRow>(
    context: context,
    maxWidth: 480,
    builder: (sheetContext) => _StudentTeamActionsSheet(
      title: title,
      actionLabel: actionLabel,
      teams: teams,
      subtitle: subtitle,
    ),
  );
}

class _StudentTeamActionsSheet extends StatelessWidget {
  const _StudentTeamActionsSheet({
    required this.title,
    required this.actionLabel,
    required this.teams,
    this.subtitle,
  });

  final String title;
  final String actionLabel;
  final List<AdminTeamRow> teams;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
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
                          title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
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
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 12),
                itemCount: teams.length,
                itemBuilder: (context, index) {
                  final team = teams[index];
                  return ListTile(
                    key: Key('student-team-option-${team.id}'),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(tokens.radiusSmall),
                    ),
                    leading: Icon(
                      Icons.groups_outlined,
                      size: 20,
                      color: tokens.brandText,
                    ),
                    title: Text(team.name),
                    subtitle: Text(
                      '${team.typeName} · ${team.studentsCount} طالب',
                      style: TextStyle(color: tokens.textMuted),
                    ),
                    trailing: Text(
                      actionLabel,
                      style: TextStyle(
                        color: tokens.brandText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () => Navigator.of(context).pop(team),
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
