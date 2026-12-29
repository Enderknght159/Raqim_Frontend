import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/models/student_models.dart';
import '../../domain/quran_units.dart';
import 'rating_stars.dart';

/// Full tasmi' (memorization) log sheet - shared by the student Quran tab (B2)
/// and the admin student profile (E7).
///
/// Identity «و»: soft squircle rows with a medal tile, readable ink/ink2 text
/// and an LTR tabular date. Logic and keys are unchanged.
void showTasmiLogSheet(BuildContext context, List<Memorization> mems) {
  showAppSheet<void>(
    context: context,
    maxWidth: 720,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView.builder(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        // Lazy list: scales to thousands of records without jank.
        itemCount: mems.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'سجل التسميع',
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
                    label: '${mems.length} تسجيلة',
                    color: AppColors.tealLight,
                    icon: Icons.menu_book,
                  ),
                ],
              ),
            );
          }
          final m = mems[i - 1];
          final mastered = m.rating >= 3;
          final date = '${m.date.day}/${m.date.month}/${m.date.year}';
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: AppColors.soft,
                shape: RaqimRadii.squircle(
                  RaqimRadii.r1,
                  side: const BorderSide(color: AppColors.borderStructural),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: ShapeDecoration(
                        color: mastered
                            ? AppColors.greenTint
                            : AppColors.amberTint,
                        shape: RaqimRadii.squircle(RaqimRadii.r1),
                      ),
                      child: Center(
                        child: RaqimIcon(
                          RaqimIcons.medal,
                          size: 20,
                          color: mastered
                              ? AppColors.greenDeep
                              : AppColors.rewardText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'صفحة ${m.page} — ${quranDisplaySurah(m.page, m.partIndex, m.surah)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.bodySm,
                              color: AppColors.textPrimary,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'المسمِّع: ${m.reciterName}',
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
                    const SizedBox(width: 8),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        RatingStars(rating: m.rating),
                        const SizedBox(height: 2),
                        Text(
                          date,
                          textDirection: TextDirection.ltr,
                          style: RaqimType.styleOf(
                            RaqimType.caption,
                            color: AppColors.textSecondary,
                          ).copyWith(
                            fontFeatures: RaqimType.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
