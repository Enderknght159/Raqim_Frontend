import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/icons/raqim_icons.dart';
import '../../../admin/domain/admin_models.dart';
import '../../domain/teacher_models.dart';

/// Second write entry point: the teacher taps a student and records for that
/// student directly (attendance + permitted record types).
Future<void> showTeacherStudentActionsSheet(
  BuildContext context, {
  required TeacherRosterEntry entry,
  required AdminAttendanceRow? attendance,
  required List<AdminSessionRecord> records,
  required Future<void> Function() onToggleAttendance,
  required ValueChanged<TeacherRecordKind> onRecord,
  required VoidCallback onShowRecords,
  required ValueChanged<DateTime?> onAdjustAttendanceTime,
  required VoidCallback onOpenProfile,
}) {
  return showAppSheet<void>(
    context: context,
    maxWidth: 560,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _TeacherStudentActionsSheet(
      entry: entry,
      attendance: attendance,
      records: records,
      onToggleAttendance: onToggleAttendance,
      onRecord: onRecord,
      onShowRecords: onShowRecords,
      onAdjustAttendanceTime: onAdjustAttendanceTime,
      onOpenProfile: onOpenProfile,
    ),
  );
}

class _TeacherStudentActionsSheet extends StatefulWidget {
  const _TeacherStudentActionsSheet({
    required this.entry,
    required this.attendance,
    required this.records,
    required this.onToggleAttendance,
    required this.onRecord,
    required this.onShowRecords,
    required this.onAdjustAttendanceTime,
    required this.onOpenProfile,
  });

  final TeacherRosterEntry entry;
  final AdminAttendanceRow? attendance;
  final List<AdminSessionRecord> records;
  final Future<void> Function() onToggleAttendance;
  final ValueChanged<TeacherRecordKind> onRecord;
  final VoidCallback onShowRecords;
  final ValueChanged<DateTime?> onAdjustAttendanceTime;
  final VoidCallback onOpenProfile;

  @override
  State<_TeacherStudentActionsSheet> createState() =>
      _TeacherStudentActionsSheetState();
}

class _TeacherStudentActionsSheetState
    extends State<_TeacherStudentActionsSheet> {
  late bool _present = widget.attendance != null;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final summary = TeacherSessionSummary.fromRecords(widget.records);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.greenTint,
                  child: Text(
                    entry.student.name.isEmpty
                        ? '?'
                        : entry.student.name.characters.first,
                    style: RaqimType.styleOf(
                      RaqimType.title,
                      color: AppColors.greenDeep,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.student.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.h3,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          entry.typeNames,
                          entry.teamNames,
                        ].where((s) => s.trim().isNotEmpty).join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    tooltip: 'إغلاق',
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const RaqimIcon(
                      RaqimIcons.close,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (entry.attendanceAllowed) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: StatusBadge(
                  label: _present
                      ? (widget.attendance?.arrivalTime == null
                            ? 'حاضر'
                            : 'حاضر · ${formatTime(widget.attendance!.arrivalTime!)}')
                      : 'غائب',
                  color: _present ? AppColors.brand : AppColors.textMuted,
                  tone: _present
                      ? StatusBadgeTone.green
                      : StatusBadgeTone.neutral,
                ),
              ),
              const SizedBox(height: 10),
              AppButton(
                label: _busy
                    ? 'جارٍ الحفظ…'
                    : _present
                    ? 'إلغاء تسجيل الحضور'
                    : 'تسجيل حاضر',
                iconName: _present ? RaqimIcons.userX : RaqimIcons.userCheck,
                variant: _present
                    ? AppButtonVariant.secondary
                    : AppButtonVariant.primary,
                loading: _busy,
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        try {
                          await widget.onToggleAttendance();
                          if (!mounted) return;
                          setState(() => _present = !_present);
                        } finally {
                          if (mounted) setState(() => _busy = false);
                        }
                      },
              ),
              if (_present)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => widget.onAdjustAttendanceTime(
                            widget.attendance?.arrivalTime,
                          ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.cta,
                      textStyle: RaqimType.styleOf(RaqimType.buttonSm),
                      minimumSize: const Size(48, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    icon: const RaqimIcon(
                      RaqimIcons.clock,
                      size: 18,
                      color: AppColors.cta,
                    ),
                    label: const Text('تعديل وقت الحضور'),
                  ),
                ),
              const SizedBox(height: 8),
            ],
            if (entry.recordKinds.isNotEmpty) ...[
              Text(
                'إضافة سجل',
                style: RaqimType.styleOf(
                  RaqimType.title,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < entry.recordKinds.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _KindActionRow(
                      label: 'إضافة ${entry.recordKinds[i].label}',
                      iconName: _icon(entry.recordKinds[i]),
                      background: _tone(entry.recordKinds[i]).$1,
                      foreground: _tone(entry.recordKinds[i]).$2,
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onRecord(entry.recordKinds[i]);
                      },
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
            ],
            if (!entry.canWriteAnything)
              AppCard(
                color: AppColors.surfaceCard,
                borderColor: AppColors.borderStructural,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const _IconTile(
                      iconName: RaqimIcons.lock,
                      background: AppColors.soft,
                      foreground: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'قراءة فقط — لا يمنح نوع حلقتك كتابة سجلات لهذا الطالب.',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (widget.records.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'سجلات هذه الجلسة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.title,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onShowRecords();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.cta,
                      textStyle: RaqimType.styleOf(RaqimType.buttonSm),
                      minimumSize: const Size(48, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text('عرض الكل'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (summary.pages > 0)
                    AppChip(
                      iconName: RaqimIcons.book,
                      label: summary.pagesLabel,
                      tone: ChipTone.green,
                    ),
                  if (summary.matnLabel != null)
                    AppChip(
                      iconName: RaqimIcons.scroll,
                      label: summary.matnLabel!,
                      tone: ChipTone.teal,
                    ),
                  if (summary.pointsLabel != null)
                    AppChip(
                      iconName: RaqimIcons.star,
                      label: summary.pointsLabel!,
                      tone: ChipTone.amber,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              for (final record in widget.records.take(6))
                _RecordLine(record: record),
              if (widget.records.length > 6)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onShowRecords();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.cta,
                      textStyle: RaqimType.styleOf(RaqimType.buttonSm),
                      minimumSize: const Size(48, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(
                      'عرض بقية السجلات (${widget.records.length - 6})',
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            AppButton(
              label: 'فتح الملف الكامل',
              iconName: RaqimIcons.externalIcon,
              variant: AppButtonVariant.secondary,
              onPressed: () {
                Navigator.of(context).pop();
                widget.onOpenProfile();
              },
            ),
          ],
        ),
      ),
    );
  }

  String _icon(TeacherRecordKind kind) => switch (kind) {
    TeacherRecordKind.attendance => RaqimIcons.userCheck,
    TeacherRecordKind.quranTasmi => RaqimIcons.book,
    TeacherRecordKind.matn => RaqimIcons.scroll,
    TeacherRecordKind.points => RaqimIcons.star,
  };

  (Color, Color) _tone(TeacherRecordKind kind) => switch (kind) {
    TeacherRecordKind.attendance => (
      AppColors.greenTint,
      AppColors.greenDeep,
    ),
    TeacherRecordKind.quranTasmi => (AppColors.greenTint, AppColors.greenDeep),
    TeacherRecordKind.matn => (AppColors.tealTint, AppColors.teal),
    TeacherRecordKind.points => (AppColors.amberTint, AppColors.rewardText),
  };
}

/// Flat tinted action row: leading 40px tone tile, bold label and a trailing
/// chevron. Replaces the old alpha-tinted action chips.
class _KindActionRow extends StatelessWidget {
  const _KindActionRow({
    required this.label,
    required this.iconName,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String label;
  final String iconName;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: AppColors.surfaceCard,
      borderColor: AppColors.borderStructural,
      radius: RaqimRadii.md,
      child: Row(
        children: [
          _IconTile(
            iconName: iconName,
            background: background,
            foreground: foreground,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          const RaqimIcon(
            RaqimIcons.chevLeft,
            size: 18,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

/// Tinted squircle tile carrying a single [RaqimIcon].
class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.iconName,
    required this.background,
    required this.foreground,
    this.size = 40,
    this.radius = 12,
  });

  final String iconName;
  final Color background;
  final Color foreground;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(radius),
      ),
      child: RaqimIcon(iconName, size: size * 0.5, color: foreground),
    );
  }
}

class _RecordLine extends StatelessWidget {
  const _RecordLine({required this.record});

  final AdminSessionRecord record;

  String get _icon => switch (record.kind) {
    'memorization' => RaqimIcons.book,
    'matn' => RaqimIcons.scroll,
    'transaction' => RaqimIcons.wallet,
    _ => RaqimIcons.clipboard,
  };

  (Color, Color) get _tone => switch (record.kind) {
    'memorization' => (AppColors.greenTint, AppColors.greenDeep),
    'matn' => (AppColors.tealTint, AppColors.teal),
    'transaction' => (AppColors.amberTint, AppColors.rewardText),
    _ => (AppColors.soft, AppColors.textSecondary),
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconTile(
            iconName: _icon,
            background: _tone.$1,
            foreground: _tone.$2,
            size: 32,
            radius: 10,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                if (record.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    record.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              formatTime(record.when),
              textDirection: TextDirection.ltr,
              style: RaqimType.styleOf(
                RaqimType.buttonSm,
                color: AppColors.textSecondary,
              ).copyWith(fontFeatures: RaqimType.tabularFigures),
            ),
          ),
        ],
      ),
    );
  }
}
