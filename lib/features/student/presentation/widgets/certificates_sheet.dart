import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/status_badge.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

/// One immutable certificate entry for the shared full-list sheet.
typedef CertificateEntry = ({
  int startJuz,
  int endJuz,
  int mark,
  bool byHeart,
  DateTime date,
});

/// Full Quran-certificates sheet — shared by the student Quran tab (B2) and
/// the admin student profile (E7).
void showCertificatesSheet(BuildContext context, List<CertificateEntry> certs) {
  showAppSheet<void>(
    context: context,
    maxWidth: 720,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView.builder(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        itemCount: certs.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'شهادات القرآن',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: '${certs.length} شهادة',
                    color: AppColors.reward,
                    tone: StatusBadgeTone.amber,
                  ),
                ],
              ),
            );
          }
          final c = certs[i - 1];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            // Soft rows on the sheet's paper surface (no nested white card).
            child: AppCard(
              color: AppColors.soft,
              borderColor: AppColors.line3,
              radius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const IconTile(
                    icon: Icons.workspace_premium_outlined,
                    color: AppColors.greenDeep,
                    size: 44,
                    iconSize: 22,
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
                                'الجزء ${c.startJuz} – ${c.endJuz}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: RaqimType.styleOf(
                                  RaqimType.title,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            StatusBadge(
                              label: c.byHeart ? 'عن ظهر قلب' : 'عن حاضر',
                              color: c.byHeart
                                  ? AppColors.greenDeep
                                  : AppColors.textMuted,
                              tone: c.byHeart
                                  ? StatusBadgeTone.green
                                  : StatusBadgeTone.neutral,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'الدرجة: ${c.mark} · ${c.date.day}/${c.date.month}/${c.date.year}',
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
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
