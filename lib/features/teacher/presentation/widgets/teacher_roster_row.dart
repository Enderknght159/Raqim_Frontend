import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../admin/domain/admin_models.dart';
import '../../domain/teacher_models.dart';

/// One student row in the teacher's daily roster: attendance toggle, compact
/// add-record actions, and a summary of everything already recorded today.
class TeacherRosterRow extends StatelessWidget {
  const TeacherRosterRow({
    super.key,
    required this.entry,
    required this.attendance,
    required this.records,
    required this.onOpen,
    required this.onToggleAttendance,
    required this.onRecord,
    required this.onShowRecords,
    this.attendanceBusy = false,
  });

  final TeacherRosterEntry entry;
  final AdminAttendanceRow? attendance;
  final List<AdminSessionRecord> records;
  final VoidCallback onOpen;
  final VoidCallback onToggleAttendance;
  final ValueChanged<TeacherRecordKind> onRecord;
  final VoidCallback onShowRecords;
  final bool attendanceBusy;

  bool get _present => attendance != null;

  @override
  Widget build(BuildContext context) {
    final summary = TeacherSessionSummary.fromRecords(records);
    final trimmed = entry.student.name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first;
    final (avatarBg, avatarFg) = _avatarTone(entry.student.id);

    return AppCard(
      radius: RaqimRadii.r5,
      borderColor: AppColors.line2,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: onOpen,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.student.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.title,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (!summary.isEmpty)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 6),
                        child: Tooltip(
                          message: 'سُجّل له في هذه الجلسة',
                          child: RaqimIcon(
                            RaqimIcons.checkCircle,
                            size: 18,
                            color: AppColors.greenDeep,
                          ),
                        ),
                      ),
                  ],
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
                if (entry.recordKinds.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final kind in entry.recordKinds)
                        _QuickAddChip(
                          label: kind.label,
                          tooltip: 'إضافة ${kind.label}',
                          iconName: RaqimIcons.plus,
                          tone: _tone(kind),
                          onTap: () => onRecord(kind),
                        ),
                    ],
                  ),
                ],
                if (!summary.isEmpty) ...[
                  const SizedBox(height: 8),
                  _SessionSummaryStrip(
                    summary: summary,
                    onTap: onShowRecords,
                  ),
                ],
                if (!entry.canWriteAnything) ...[
                  const SizedBox(height: 6),
                  Text(
                    'قراءة فقط',
                    style: RaqimType.styleOf(
                      RaqimType.label,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (entry.attendanceAllowed)
            _AttendanceButton(
              present: _present,
              busy: attendanceBusy,
              onTap: onToggleAttendance,
            ),
        ],
      ),
    );
  }

  /// Opaque tint pair per record kind — dark-hue content on the tint only.
  (Color bg, Color fg) _tone(TeacherRecordKind kind) => switch (kind) {
    TeacherRecordKind.quranTasmi => (AppColors.greenTint, AppColors.greenDeep),
    TeacherRecordKind.matn => (AppColors.tealTint, AppColors.teal),
    TeacherRecordKind.points => (AppColors.amberTint, AppColors.rewardText),
    TeacherRecordKind.attendance => (AppColors.tealTint, AppColors.teal),
  };
}

/// Compact, tinted add action — the plus icon makes the write intent explicit.
class _QuickAddChip extends StatelessWidget {
  const _QuickAddChip({
    required this.label,
    required this.tooltip,
    required this.iconName,
    required this.tone,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final String iconName;
  final (Color bg, Color fg) tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tone;
    final shape = RaqimRadii.squircle(RaqimRadii.r2);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RaqimIcon(iconName, size: 14, color: fg),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One tappable strip that answers «ماذا سُجّل لهذا الطالب؟» at a glance and
/// opens the full details on tap.
class _SessionSummaryStrip extends StatelessWidget {
  const _SessionSummaryStrip({required this.summary, required this.onTap});

  final TeacherSessionSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(
      RaqimRadii.r2,
      side: const BorderSide(color: AppColors.line2),
    );
    return Tooltip(
      message: 'عرض سجلات هذه الجلسة',
      child: Material(
        color: AppColors.soft,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Row(
                children: [
                  const RaqimIcon(
                    RaqimIcons.clipboard,
                    size: 16,
                    color: AppColors.teal,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (summary.pages > 0)
                          _SummaryPill(
                            iconName: RaqimIcons.book,
                            label: summary.pagesLabel,
                            tone: (AppColors.greenTint, AppColors.greenDeep),
                          ),
                        if (summary.matnLabel != null)
                          _SummaryPill(
                            iconName: RaqimIcons.scroll,
                            label: summary.matnLabel!,
                            tone: (AppColors.tealTint, AppColors.teal),
                          ),
                        if (summary.pointsLabel != null)
                          _SummaryPill(
                            iconName: RaqimIcons.star,
                            label: summary.pointsLabel!,
                            tone: (AppColors.amberTint, AppColors.rewardText),
                          ),
                        if (summary.otherCount > 0)
                          _SummaryPill(
                            iconName: RaqimIcons.receipt,
                            label: '${summary.otherCount} سجل',
                            tone: (AppColors.tealTint, AppColors.teal),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const RaqimIcon(
                    RaqimIcons.chevLeft,
                    size: 16,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.iconName,
    required this.label,
    required this.tone,
  });

  final String iconName;
  final String label;
  final (Color bg, Color fg) tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tone;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(RaqimRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RaqimIcon(iconName, size: 12, color: fg),
          const SizedBox(width: 3),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 170),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(RaqimType.label, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceButton extends StatelessWidget {
  const _AttendanceButton({
    required this.present,
    required this.busy,
    required this.onTap,
  });

  final bool present;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    final shape = RaqimRadii.squircle(RaqimRadii.r1);
    final bg = present ? AppColors.greenDeep : AppColors.greenTint;
    final fg = present ? RaqimSurface.greenDeep.on : AppColors.greenDeep;
    return Tooltip(
      message: present ? 'إلغاء الحضور' : 'تسجيل حاضر',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: RaqimFadePop(
                key: ValueKey(present ? 'present' : 'absent'),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(color: bg, shape: shape),
                  child: RaqimIcon(RaqimIcons.checkCircle, size: 20, color: fg),
                ),
              ),
            ),
          ),
        ),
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
