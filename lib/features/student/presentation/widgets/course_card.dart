import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/student_stats.dart';
import 'attendance_ring.dart';

/// B1 "smart watch" course card.
///
/// Flat paper squircle (radius 24, hairline `#E9F0EC`): a header row with the
/// course tile, the name + meta line (sessions count · short dates) and the
/// status badge; below it the attendance ring beside a tinted stat panel
/// (المحصلة with tabular stat digits + الترتيب). Tap → course detail
/// (Hero-free push).
class CourseCard extends StatelessWidget {
  const CourseCard({super.key, required this.overview});

  final CourseOverview overview;

  @override
  Widget build(BuildContext context) {
    final course = overview.course;
    final isActive = course.isActive;
    final attendance = overview.attendance;

    return AppCard(
      onTap: () => context.push('/my-progress/courses/${course.id}'),
      radius: RaqimRadii.r6,
      padding: const EdgeInsets.all(14),
      color: AppColors.surfaceCard,
      borderColor: AppColors.borderStructural,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconTile(
                iconName: RaqimIcons.book,
                color: isActive ? AppColors.greenDeep : AppColors.tealLight,
                size: 46,
                iconSize: 22,
                borderRadius: RaqimRadii.r1,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.title,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${attendance.totalSessions} جلسة · '
                      '${formatShortDate(course.startDate)} – ${formatShortDate(course.endDate)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: isActive ? 'نشطة' : 'منتهية',
                color: isActive ? AppColors.brand : AppColors.textMuted,
                tone: isActive
                    ? StatusBadgeTone.green
                    : StatusBadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              // Attendance ring: attended arcs over the course-length track.
              AttendanceRing(
                early: attendance.early,
                onTime: attendance.onTime,
                late: attendance.late,
                totalSessions: attendance.totalSessions,
                radius: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: ShapeDecoration(
                    color: isActive ? AppColors.greenTint : AppColors.soft,
                    shape: RaqimRadii.squircle(RaqimRadii.r4),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _PointsCell(points: overview.totalPoints),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: _RankCell(rank: overview.rank)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// المحصلة — points total in tabular stat figures with its "نقطة" unit.
class _PointsCell extends StatelessWidget {
  const _PointsCell({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const RaqimIcon(
                RaqimIcons.award,
                size: 13,
                color: AppColors.rewardText,
              ),
              const SizedBox(width: 4),
              Text(
                'المحصلة',
                maxLines: 1,
                style: RaqimType.styleOf(
                  RaqimType.label,
                  color: AppColors.rewardText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$points',
                maxLines: 1,
                style: RaqimType.styleOf(
                  RaqimType.stat,
                  color: points < 0 ? AppColors.danger : AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'نقطة',
                maxLines: 1,
                style: RaqimType.styleOf(
                  RaqimType.label,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// الترتيب — rank line, or "بلا ترتيب" when the student is not ranked yet.
class _RankCell extends StatelessWidget {
  const _RankCell({required this.rank});

  final int? rank;

  @override
  Widget build(BuildContext context) {
    final hasRank = rank != null;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RaqimIcon(
            RaqimIcons.trophy,
            size: 15,
            color: hasRank ? AppColors.rewardText : AppColors.textSecondary,
          ),
          const SizedBox(width: 4),
          Text(
            hasRank ? 'الترتيب #$rank' : 'بلا ترتيب',
            maxLines: 1,
            style: RaqimType.styleOf(
              hasRank ? RaqimType.title : RaqimType.bodySm,
              color: hasRank ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
