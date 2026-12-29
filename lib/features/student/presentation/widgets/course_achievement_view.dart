import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/progress_bar.dart';
import '../../../../core/widgets/raqim_count_up.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/sparkline.dart';
import '../../domain/models/student_models.dart';
import '../../domain/quran_units.dart';
import '../../domain/student_stats.dart';
import 'attendance_day_cell.dart';
import 'rating_stars.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

/// The student's full achievement inside one course (B1x content): points,
/// attendance, tasmi', matn and the leaderboard. Reused by the student course
/// detail screen and by the admin student profile (E7 → course tap).
class CourseAchievementView extends StatelessWidget {
  const CourseAchievementView({
    super.key,
    required this.bundle,
    required this.leaderboard,
    required this.onPointsTap,
    this.leaderboardLoading = false,
    this.leaderboardFailed = false,
    this.padding = const EdgeInsets.all(16),
    this.showLeaderboard = true,
    this.scrollable = true,
  });

  final StudentCourseBundle bundle;
  final List<StudentLeaderboardEntry> leaderboard;
  final bool leaderboardLoading;
  final bool leaderboardFailed;

  /// Opens the full-page points breakdown (student route or admin route).
  final VoidCallback onPointsTap;
  final EdgeInsetsGeometry padding;

  /// When false the leaderboard card is omitted, so the caller can load it in
  /// its own [AsyncSection] (the student course detail does this).
  final bool showLeaderboard;

  /// When false the view renders a plain [Column] instead of its own
  /// [ListView] and drops [ResponsivePage]/[padding], so it can be embedded in
  /// a page-level scroll view made of independent sections.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final course = bundle.course;

    final children = <Widget>[
      // Header
      RaqimReveal(
        index: 0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              course.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(RaqimType.h2, color: AppColors.teal),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Flexible(
                  child: Text(
                    '${formatDate(course.startDate)} – ${formatDate(course.endDate)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(
                  label: course.isActive ? 'نشطة' : 'منتهية',
                  color: course.isActive
                      ? AppColors.brand
                      : AppColors.textMuted,
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      // Points hero
      RaqimReveal(
        index: 1,
        child: _PointsCard(bundle: bundle, onTap: onPointsTap),
      ),
      const SizedBox(height: 12),

      // Attendance
      RaqimReveal(index: 2, child: _AttendanceCard(bundle: bundle)),
      const SizedBox(height: 12),

      // Tasmi'
      RaqimReveal(index: 3, child: _TasmiCard(bundle: bundle)),
      const SizedBox(height: 12),

      // Matn
      RaqimReveal(index: 4, child: _MatnCard(bundle: bundle)),

      // Leaderboard
      if (showLeaderboard) ...[
        const SizedBox(height: 12),
        RaqimReveal(
          index: 5,
          child: StudentLeaderboardCard(
            entries: leaderboard,
            loading: leaderboardLoading,
            failed: leaderboardFailed,
          ),
        ),
      ],
    ];

    if (!scrollable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }
    return ResponsivePage(
      maxWidth: 1100,
      child: ListView(padding: padding, children: children),
    );
  }
}

class _PointsCard extends StatelessWidget {
  const _PointsCard({required this.bundle, required this.onTap});

  final StudentCourseBundle bundle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = bundle.breakdown;
    final series = bundle.cumulativeSeries();
    return AppCard(
      onTap: onTap,
      color: AppColors.amberTint,
      borderColor: AppColors.amber,
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: RaqimCountUp(
                              value: b.total,
                              countOnce: true,
                              style: RaqimType.styleOf(
                                RaqimType.stat,
                                color: b.total < 0
                                    ? AppColors.danger
                                    : AppColors.rewardText,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              'نقطة',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: RaqimType.styleOf(
                                RaqimType.bodySm,
                                color: AppColors.rewardText,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'متاح للشراء: ${b.purchaseBalance}',
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.rewardText,
                      ),
                    ),
                  ],
                ),
              ),
              if (series.length >= 2) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 120,
                  height: 48,
                  child: Sparkline(values: series, color: AppColors.rewardText),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _AttendanceCard extends StatelessWidget {
  const _AttendanceCard({required this.bundle});

  final StudentCourseBundle bundle;

  @override
  Widget build(BuildContext context) {
    final summary = bundle.attendanceSummary;
    final attBySession = {for (final a in bundle.attendance) a.sessionId: a};
    return AppCard(
      onTap: () => _showDays(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'الحضور ${summary.percentage}%',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const Icon(Icons.chevron_left, color: AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusBadge(
                label: 'مبكر ${summary.early}',
                color: AppColors.brand,
              ),
              StatusBadge(
                label: 'في الوقت ${summary.onTime}',
                color: AppColors.tealLight,
              ),
              StatusBadge(
                label: 'متأخر ${summary.late}',
                color: AppColors.danger,
              ),
              StatusBadge(
                label: 'غياب ${summary.absent}',
                color: AppColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            children: [
              for (final s in bundle.sessions)
                AttendanceDayCell(category: _categoryOf(s, attBySession)),
            ],
          ),
        ],
      ),
    );
  }

  AttendanceCategory _categoryOf(Session s, Map<int, AttendanceRecord> map) {
    final a = map[s.id];
    if (a?.arrivalTime == null) return AttendanceCategory.absent;
    return s.categoryFor(a!.arrivalTime!);
  }

  void _showDays(BuildContext context) {
    final attBySession = {for (final a in bundle.attendance) a.sessionId: a};
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              'سجل الحضور اليومي',
              style: RaqimType.styleOf(
                RaqimType.h2,
                color: AppColors.textPrimary,
              ),
            ),
            for (final s in bundle.sessions)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  switch (_categoryOf(s, attBySession)) {
                    AttendanceCategory.early => Icons.schedule,
                    AttendanceCategory.onTime => Icons.check_circle_outline,
                    AttendanceCategory.late => Icons.alarm,
                    AttendanceCategory.absent => Icons.remove_circle_outline,
                  },
                  color: switch (_categoryOf(s, attBySession)) {
                    AttendanceCategory.early => AppColors.brand,
                    AttendanceCategory.onTime => AppColors.tealLight,
                    AttendanceCategory.late => AppColors.danger,
                    AttendanceCategory.absent => AppColors.textMuted,
                  },
                ),
                title: Text(formatDate(s.date)),
                trailing: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      _labelFor(s, attBySession),
                      maxLines: 1,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: switch (_categoryOf(s, attBySession)) {
                          AttendanceCategory.absent => AppColors.textMuted,
                          _ => AppColors.textPrimary,
                        },
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _labelFor(Session s, Map<int, AttendanceRecord> map) {
    final a = map[s.id];
    if (a?.arrivalTime == null) return 'غائب';
    return switch (s.categoryFor(a!.arrivalTime!)) {
      AttendanceCategory.early => 'مبكر ${formatTime(a.arrivalTime!)}',
      AttendanceCategory.onTime => 'في الوقت ${formatTime(a.arrivalTime!)}',
      AttendanceCategory.late => 'متأخر ${formatTime(a.arrivalTime!)}',
      AttendanceCategory.absent => 'غائب',
    };
  }
}

class _TasmiCard extends StatelessWidget {
  const _TasmiCard({required this.bundle});

  final StudentCourseBundle bundle;

  @override
  Widget build(BuildContext context) {
    final mems = bundle.memorizations;
    return AppCard(
      onTap: () => _showLog(context),
      child: Row(
        children: [
          const IconTile(
            icon: Icons.record_voice_over_outlined,
            color: AppColors.brand,
            size: 44,
            iconSize: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'التسميع',
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${mems.length} تسجيلة حفظ',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_left, color: AppColors.textMuted),
        ],
      ),
    );
  }

  void _showLog(BuildContext context) {
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text('سجل التسميع', style: Theme.of(context).textTheme.titleLarge),
            if (bundle.memorizations.isEmpty)
              Text(
                'لا توجد تسجيلات',
                style: Theme.of(context).textTheme.bodyMedium,
              )
            else
              for (final m in bundle.memorizations)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.menu_book,
                    color: RatingStars.colorFor(
                      m.rating,
                      Theme.of(context).extension<AppTokens>()!,
                    ),
                  ),
                  title: Text('صفحة ${m.page}'),
                  subtitle: Text(
                    '${quranDisplaySurah(m.page, m.partIndex, m.surah)} · المسمِّع: ${m.reciterName}',
                  ),
                  trailing: RatingStars(rating: m.rating),
                ),
          ],
        ),
      ),
    );
  }
}

class _MatnCard extends StatelessWidget {
  const _MatnCard({required this.bundle});

  final StudentCourseBundle bundle;

  @override
  Widget build(BuildContext context) {
    final latest = <int, MatnRecitation>{
      for (final r in bundle.matnRecitations) r.matnId: r,
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            icon: Icons.menu_book,
            title: 'المتون',
            color: AppColors.accentMatn,
          ),
          const SizedBox(height: 10),
          if (bundle.matns.isEmpty)
            Text(
              'لا توجد متون',
              style: RaqimType.styleOf(
                RaqimType.body,
                color: AppColors.textMuted,
              ),
            )
          else
            for (final matn in bundle.matns)
              _matnRow(context, matn, latest[matn.id]),
        ],
      ),
    );
  }

  Widget _matnRow(BuildContext context, Matn matn, MatnRecitation? latest) {
    final reached = latest?.lastVerse ?? 0;
    final percent = matn.totalVerses == 0 ? 0.0 : reached / matn.totalVerses;
    return InkWell(
      onTap: () => _showMatnRecitations(context, matn),
      customBorder: RaqimRadii.squircle(RaqimRadii.r3),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    matn.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodyLg,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'الأبيات المحفوظة / إجمالي الأبيات',
                  child: Text(
                    '$reached / ${matn.totalVerses}',
                    maxLines: 1,
                    textDirection: TextDirection.ltr,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textMuted,
                    ).copyWith(fontFeatures: RaqimType.tabularFigures),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_left,
                  size: 16,
                  color: AppColors.mutedDecorative,
                ),
              ],
            ),
            const SizedBox(height: 6),
            ProgressBar(
              value: percent,
              color: AppColors.accentMatn,
              trackColor: AppColors.tealTint,
              height: 6,
            ),
          ],
        ),
      ),
    );
  }

  /// Latest tasmi' records of this matn within this course.
  void _showMatnRecitations(BuildContext context, Matn matn) {
    final sessionById = {for (final s in bundle.sessions) s.id: s};
    final records = bundle.matnRecitations
        .where((r) => r.matnId == matn.id)
        .toList();
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              '${matn.name} — التسميعات في هذه الدورة',
              style: RaqimType.styleOf(
                RaqimType.title,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            if (records.isEmpty)
              Text(
                'لا توجد تسميعات لهذا المتن في هذه الدورة',
                style: RaqimType.styleOf(
                  RaqimType.body,
                  color: AppColors.textMuted,
                ),
              )
            else
              for (final r in records)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.menu_book,
                    color: AppColors.accentMatn,
                  ),
                  title: Text('البيت الأخير: ${r.lastVerse}'),
                  subtitle: Text(
                    '${r.teacherName} · '
                    '${formatDate(sessionById[r.sessionId]?.date ?? DateTime.now())}',
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Course leaderboard card. Public so a page can load it in its own
/// independently-loading section.
class StudentLeaderboardCard extends StatelessWidget {
  const StudentLeaderboardCard({
    super.key,
    required this.entries,
    this.loading = false,
    this.failed = false,
  });

  final List<StudentLeaderboardEntry> entries;
  final bool loading;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final top = entries.take(5).toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(icon: Icons.leaderboard, title: 'الطلاب الأوائل'),
          const SizedBox(height: 2),
          Text(
            'ترتيب الطلاب على هذه الدورة',
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.greenDeep,
                  ),
                ),
              ),
            )
          else if (failed)
            Text(
              'تعذّر تحميل الترتيب. اسحب لتحديث الصفحة.',
              style: RaqimType.styleOf(
                RaqimType.body,
                color: AppColors.textPrimary,
              ),
            )
          else if (entries.isEmpty)
            Text(
              'لا يوجد طلاب بعد',
              style: RaqimType.styleOf(
                RaqimType.body,
                color: AppColors.textMuted,
              ),
            )
          else ...[
            for (final e in top) _LeaderboardRow(entry: e),
            if (entries.length > top.length)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => _showAll(context),
                  style: TextButton.styleFrom(foregroundColor: AppColors.cta),
                  icon: const Icon(Icons.list_alt, size: 18),
                  label: Text(
                    'عرض الكل (${entries.length})',
                    style: RaqimType.styleOf(
                      RaqimType.buttonSm,
                      color: AppColors.cta,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  void _showAll(BuildContext context) {
    showAppSheet<void>(
      context: context,
      maxWidth: 520,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'كل الطلاب في ترتيب الدورة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, i) =>
                      _LeaderboardRow(entry: entries[i]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({required this.entry});

  final StudentLeaderboardEntry entry;

  /// 1st amber tint → 2nd soft with a stronger outline → 3rd soft; the rest
  /// plain paper. All fills are opaque identity pairs (no alpha).
  (Color, Color?) _highlight() {
    switch (entry.rank) {
      case 1:
        return (AppColors.amberTint, AppColors.amber);
      case 2:
        return (AppColors.soft, AppColors.line3);
      case 3:
        return (AppColors.soft, AppColors.borderStructural);
      default:
        return (AppColors.surfaceCard, null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (tint, border) = _highlight();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ShapeDecoration(
        color: tint,
        shape: RaqimRadii.squircle(
          RaqimRadii.r4,
          side: border == null
              ? BorderSide.none
              : BorderSide(color: border, width: 1.5),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${entry.rank}',
                textDirection: TextDirection.ltr,
                style: RaqimType.styleOf(
                  RaqimType.stat,
                  color: entry.rank <= 3
                      ? AppColors.rewardText
                      : AppColors.textMuted,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.greenTint,
            child: Text(
              entry.student.name.characters.first,
              style: RaqimType.styleOf(
                RaqimType.buttonSm,
                color: AppColors.greenDeep,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              entry.student.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.bodyLg,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Icon + number: «نقطة» is not repeated on every row.
          Tooltip(
            message: 'النقاط',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.emoji_events,
                  size: 14,
                  color: AppColors.rewardText,
                ),
                const SizedBox(width: 3),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 76),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      '${entry.points}',
                      textDirection: TextDirection.ltr,
                      style: RaqimType.styleOf(
                        RaqimType.stat,
                        color: AppColors.rewardText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
