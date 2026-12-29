import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../student/presentation/widgets/transaction_type_badge.dart';
import '../../domain/teacher_models.dart';

/// Full «ماذا سُجّل لهذا الطالب في الجلسة؟» sheet, opened from the compact
/// summary strip on the teacher's roster row.
Future<void> showTeacherSessionRecordsSheet(
  BuildContext context, {
  required TeacherRosterEntry entry,
  required List<AdminSessionRecord> records,
}) {
  return showAppSheet<void>(
    context: context,
    maxWidth: 640,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _TeacherSessionRecordsSheet(entry: entry, records: records),
  );
}

class _TeacherSessionRecordsSheet extends StatelessWidget {
  const _TeacherSessionRecordsSheet({
    required this.entry,
    required this.records,
  });

  final TeacherRosterEntry entry;
  final List<AdminSessionRecord> records;

  @override
  Widget build(BuildContext context) {
    final summary = TeacherSessionSummary.fromRecords(records);
    final mems = records.where((r) => r.kind == 'memorization').toList();
    final matns = records.where((r) => r.kind == 'matn').toList();
    final txs = records.where((r) => r.kind == 'transaction').toList();
    final others = records
        .where(
          (r) =>
              r.kind != 'memorization' &&
              r.kind != 'matn' &&
              r.kind != 'transaction',
        )
        .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.greenTint,
                child: Text(
                  entry.student.name.trim().isEmpty
                      ? '?'
                      : entry.student.name.trim().characters.first,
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'سجلات ${entry.student.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.h3,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(
                          label: '${records.length} سجل',
                          color: AppColors.tealLight,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'في هذه الجلسة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.caption,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!summary.isEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (summary.pages > 0)
                  AppChip(
                    label: summary.pagesLabel,
                    iconName: RaqimIcons.book,
                    tone: ChipTone.green,
                  ),
                if (summary.matnLabel != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 230),
                    child: AppChip(
                      label: summary.matnLabel!,
                      iconName: RaqimIcons.scroll,
                      tone: ChipTone.teal,
                    ),
                  ),
                if (summary.pointsLabel != null)
                  AppChip(
                    label: summary.pointsLabel!,
                    iconName: RaqimIcons.star,
                    tone: ChipTone.amber,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (records.isEmpty)
            AppCard(
              radius: RaqimRadii.r5,
              color: AppColors.soft,
              borderColor: AppColors.borderStructural,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: AppColors.greenTint,
                      shape: RaqimRadii.squircle(RaqimRadii.r4),
                    ),
                    child: const Icon(
                      Icons.playlist_add_check_circle_outlined,
                      size: 30,
                      color: AppColors.greenDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'لا سجلات لهذا الطالب في هذه الجلسة بعد.',
                    textAlign: TextAlign.center,
                    style: RaqimType.styleOf(
                      RaqimType.body,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'استخدم أزرار الإضافة تحت اسمه في قائمة اليوم.',
                    textAlign: TextAlign.center,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            _group(
              title: 'تسميع القرآن',
              iconName: RaqimIcons.book,
              color: AppColors.greenDeep,
              tone: StatusBadgeTone.green,
              items: mems,
            ),
            _group(
              title: 'المتون',
              iconName: RaqimIcons.scroll,
              color: AppColors.teal,
              tone: StatusBadgeTone.teal,
              items: matns,
            ),
            _group(
              title: 'النقاط',
              iconName: RaqimIcons.star,
              color: AppColors.rewardText,
              tone: StatusBadgeTone.amber,
              items: txs,
            ),
            _group(
              title: 'سجلات أخرى',
              iconName: RaqimIcons.clipboard,
              color: AppColors.textSecondary,
              tone: StatusBadgeTone.neutral,
              items: others,
            ),
          ],
        ],
      ),
    );
  }

  Widget _group({
    required String title,
    required String iconName,
    required Color color,
    required StatusBadgeTone tone,
    required List<AdminSessionRecord> items,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                RaqimIcon(iconName, size: 16, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.label,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(label: '${items.length}', color: color, tone: tone),
              ],
            ),
          ),
          for (final record in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _RecordRow(record: record),
            ),
        ],
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.record});

  final AdminSessionRecord record;

  /// Tinted tile (fill, content) and icon by record kind.
  static (String, Color, Color) _toneFor(String kind) {
    switch (kind) {
      case 'memorization':
      case 'recitation':
        return (RaqimIcons.book, AppColors.greenTint, AppColors.greenDeep);
      case 'matn':
        return (RaqimIcons.scroll, AppColors.tealTint, AppColors.teal);
      case 'transaction':
        return (RaqimIcons.wallet, AppColors.amberTint, AppColors.rewardText);
      default:
        return (RaqimIcons.clipboard, AppColors.soft, AppColors.textSecondary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (iconName, tileBg, tileFg) = _toneFor(record.kind);
    final pages = record.pages;
    return AppCard(
      radius: RaqimRadii.r5,
      color: AppColors.surfaceCard,
      borderColor: AppColors.borderStructural,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: tileBg,
              shape: RaqimRadii.squircle(RaqimRadii.r1),
            ),
            child: RaqimIcon(iconName, size: 18, color: tileFg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (record.transactionType != null)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TransactionTypeBadge(
                        type: record.transactionType!,
                        compact: true,
                      ),
                      if (record.pointsValue != null)
                        PointsValue(
                          type: record.transactionType!,
                          value: record.pointsValue!,
                          fontSize: 12,
                        ),
                    ],
                  )
                else
                  Text(
                    record.title,
                    maxLines: 1,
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
                    maxLines: 1,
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pages != null && pages > 0) ...[
                Text(
                  '$pages صفحة',
                  maxLines: 1,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.greenDeep,
                  ).copyWith(fontFeatures: RaqimType.tabularFigures),
                ),
                const SizedBox(height: 2),
              ],
              Text(
                formatTime(record.when),
                textDirection: TextDirection.ltr,
                maxLines: 1,
                style: RaqimType.styleOf(
                  RaqimType.label,
                  color: AppColors.textSecondary,
                ).copyWith(fontFeatures: RaqimType.tabularFigures),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
