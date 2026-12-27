import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/responsive_grid.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/stat_tile.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/permissions.dart';
import '../../data/admin_repository.dart';
import '../admin_shell.dart';
import '../../domain/admin_models.dart';
import '../widgets/course_create_sheet.dart';
import '../widgets/course_metrics_panel.dart';

/// Last session + a brief course list (to resolve the course name).
typedef _LastSessionData = ({
  AdminSessionRow? session,
  List<AdminCourseSummary> courses,
});

/// Course cards for the grid. `inline` means they came from the aggregate,
/// so no per-card summary request is needed.
typedef _CourseCards = ({List<AdminCourseSummary> courses, bool inline});

/// E1 — Admin home: general stats + course cards + last-session shortcut.
///
/// The page shell (Scaffold/RefreshIndicator/ListView) paints immediately and
/// every block loads on its own [AsyncSection]. The happy path shares one
/// `/admin/overview?include=courses` request; older backends fall back to the
/// per-block reads and per-card metrics.
class AdminCoursesScreen extends StatefulWidget {
  const AdminCoursesScreen({super.key});

  @override
  State<AdminCoursesScreen> createState() => _AdminCoursesScreenState();
}

class _AdminCoursesScreenState extends State<AdminCoursesScreen> {
  /// Bumped by pull-to-refresh and after writes so every section reloads.
  int _revision = 0;

  /// One `/courses` request shared by the last-session card and the grid.
  Future<List<AdminCourseSummary>>? _briefs;

  /// One `/admin/overview?include=courses` request shared by all three blocks.
  Future<AdminHomeData?>? _home;

  Future<void> _refresh() async {
    if (!mounted) return;
    _bump();
  }

  void _bump() {
    _briefs = null;
    _home = null;
    setState(() => _revision++);
  }

  Future<AdminHomeData?> _loadHome(AdminRepository repo) =>
      _home ??= repo.home();

  Future<List<AdminCourseSummary>> _loadBriefs(AdminRepository repo) =>
      _briefs ??= repo.courseBriefs();

  Future<GeneralStats> _loadStats(AdminRepository repo) async {
    final home = await _loadHome(repo);
    return home?.stats ?? await repo.generalStats();
  }

  Future<_LastSessionData> _loadLast(AdminRepository repo) async {
    final home = await _loadHome(repo);
    if (home != null) return (session: home.last, courses: home.courses);
    return _loadLastSession(repo);
  }

  Future<_CourseCards> _loadCards(AdminRepository repo) async {
    final home = await _loadHome(repo);
    if (home != null) return (courses: home.courses, inline: true);
    return (courses: await _loadBriefs(repo), inline: false);
  }

  Future<_LastSessionData> _loadLastSession(AdminRepository repo) async {
    // Both reads are independent; one wave instead of two.
    final results = await Future.wait<Object?>([
      repo.lastSession(),
      _loadBriefs(repo),
    ]);
    return (
      session: results[0] as AdminSessionRow?,
      courses: results[1] as List<AdminCourseSummary>,
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = AdminRepositoryScope.of(context);
    return Scaffold(
      floatingActionButton: canEditModule(context, 'courses')
          ? FloatingActionButton.extended(
              onPressed: _addCourse,
              elevation: 0,
              shape: RaqimRadii.squircle(RaqimRadii.lg),
              backgroundColor: AppColors.greenDeep,
              foregroundColor: AppColors.surfaceCard,
              icon: const RaqimIcon(
                RaqimIcons.plus,
                size: 20,
                color: AppColors.surfaceCard,
              ),
              label: Text(
                'دورة',
                style: RaqimType.styleOf(
                  RaqimType.button,
                  color: AppColors.surfaceCard,
                ),
              ),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            AsyncSection<GeneralStats>(
              cacheKey: 'admin-home-stats',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              load: () => _loadStats(repo),
              skeleton: _statsSkeleton(context),
              builder: (context, stats) => _statsStrip(context, stats),
            ),
            const SizedBox(height: 16),
            AsyncSection<_LastSessionData>(
              cacheKey: 'admin-home-last',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              delay: const Duration(milliseconds: 40),
              load: () => _loadLast(repo),
              skeleton: _lastSessionSkeleton(context),
              builder: (context, data) {
                final session = data.session;
                if (session == null) return const SizedBox.shrink();
                return _lastSessionCard(context, session, data.courses);
              },
            ),
            const SizedBox(height: 16),
            const SectionHeader(iconName: RaqimIcons.book, title: 'الدورات'),
            const SizedBox(height: 8),
            AsyncSection<_CourseCards>(
              cacheKey: 'admin-course-briefs',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              delay: const Duration(milliseconds: 40),
              load: () => _loadCards(repo),
              skeleton: _courseGridSkeleton(),
              builder: (context, data) {
                if (data.courses.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: EmptyState(
                      title: 'لا دورات — أنشئ أول دورة',
                      iconName: RaqimIcons.book,
                    ),
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: data.courses.length,
                  itemBuilder: (context, i) {
                    final brief = data.courses[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: data.inline
                          ? _courseCard(context, brief)
                          : _courseCardSection(context, repo, brief, i),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// One independently-loading course card: the name/status header paints as
  /// soon as the brief list arrives, the metrics fill in when they are ready.
  Widget _courseCardSection(
    BuildContext context,
    AdminRepository repo,
    AdminCourseSummary brief,
    int index,
  ) {
    final staggerMs = 60 * index;
    return AsyncSection<AdminCourseSummary>(
      key: ValueKey('course-${brief.id}'),
      cacheKey: 'admin-course-${brief.id}',
      cacheTtl: const Duration(seconds: 15),
      revision: _revision,
      delay: Duration(milliseconds: staggerMs > 300 ? 300 : staggerMs),
      load: () async {
        // The landing card does not need the 8-point history: skip it and
        // fetch only the detail + totals. The course page still loads the
        // full series.
        final summary = await repo.courseSummary(
          brief.id,
          withSeries: false,
          base: brief,
        );
        if (summary == null) throw StateError('course');
        return summary;
      },
      skeleton: _courseCardSkeleton(context, brief),
      builder: (context, summary) => _courseCard(context, summary),
    );
  }

  Widget _statsStrip(BuildContext context, GeneralStats s) {
    final items = <({String label, int value, String icon, Color color})>[
      (
        label: 'طلاب',
        value: s.students,
        icon: RaqimIcons.users,
        color: AppColors.teal,
      ),
      (
        label: 'حلقات',
        value: s.teams,
        icon: RaqimIcons.team,
        color: AppColors.greenDeep,
      ),
      (
        label: 'معلمون',
        value: s.teachers,
        icon: RaqimIcons.teacher,
        color: AppColors.tealLight,
      ),
      (
        label: 'دورات',
        value: s.courses,
        icon: RaqimIcons.book,
        color: AppColors.greenDeep,
      ),
      (
        label: 'طلبات معلّقة',
        value: s.pendingRequests,
        icon: RaqimIcons.hourglass,
        color: AppColors.amber,
      ),
      (
        label: 'صفحات مسمّعة',
        value: s.memorizedPages,
        icon: RaqimIcons.scroll,
        color: AppColors.teal,
      ),
    ];
    if (!ResponsiveScope.of(context).isCompact) {
      return ResponsiveGrid(
        minItemWidth: 100,
        maxColumns: 6,
        spacing: 8,
        children: [
          for (final item in items)
            StatTile(
              label: item.label,
              value: item.value,
              iconName: item.icon,
              color: item.color,
            ),
        ],
      );
    }
    return _statsCompactWrap(context, [
      for (final item in items)
        StatTile(
          label: item.label,
          value: item.value,
          iconName: item.icon,
          color: item.color,
        ),
    ]);
  }

  /// Two-column stats grid for compact widths so labels never squeeze into a
  /// horizontal scroller.
  Widget _statsCompactWrap(BuildContext context, List<Widget> tiles) {
    const spacing = 10.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? ((constraints.maxWidth - spacing) / 2).floorToDouble()
            : ((MediaQuery.sizeOf(context).width - 32 - spacing) / 2)
                  .floorToDouble();
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }

  /// Shape-matched placeholder for the stats strip so nothing jumps when the
  /// numbers land.
  Widget _statsSkeleton(BuildContext context) {
    if (!ResponsiveScope.of(context).isCompact) {
      return ResponsiveGrid(
        minItemWidth: 100,
        maxColumns: 6,
        spacing: 8,
        children: [
          for (var i = 0; i < 6; i++)
            const Skeleton(height: 118, radius: RaqimRadii.lg),
        ],
      );
    }
    return _statsCompactWrap(context, [
      for (var i = 0; i < 6; i++)
        const Skeleton(height: 118, radius: RaqimRadii.lg),
    ]);
  }

  Widget _lastSessionSkeleton(BuildContext context) {
    return const AppCard(
      child: Row(
        children: [
          Skeleton(width: 48, height: 48, radius: 16),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(height: 15, width: 160),
                SizedBox(height: 8),
                Skeleton(height: 12, width: 110),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _lastSessionCard(
    BuildContext context,
    AdminSessionRow session,
    List<AdminCourseSummary> courses,
  ) {
    final course = courses.where((c) => c.id == session.courseId).firstOrNull;
    final courseName =
        (session.courseName.isNotEmpty ? session.courseName : course?.name) ??
        'الدورة';
    final card = course;
    final present = session.total > 0
        ? session.present
        : (card?.lastSessionPresent ?? 0);
    final total = session.total > 0
        ? session.total
        : (card?.lastSessionTotal ?? 0);
    return AppCard(
      borderColor: AppColors.borderStructural,
      onTap: () => context.push('/admin/sessions/${session.id}'),
      child: Row(
        children: [
          const Tooltip(
            message: 'آخر جلسة',
            triggerMode: TooltipTriggerMode.longPress,
            child: IconTile(
              iconName: RaqimIcons.play,
              color: AppColors.greenDeep,
              size: 48,
              iconSize: 24,
              borderRadius: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  courseName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    StatusBadge(
                      label: '#${session.index}',
                      color: AppColors.greenDeep,
                      tone: StatusBadgeTone.solid,
                    ),
                    if (session.date.year > 1970) ...[
                      const SizedBox(width: 8),
                      const RaqimIcon(
                        RaqimIcons.calendar,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          formatDate(session.date),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (total > 0) ...[
                  const SizedBox(height: 6),
                  IconCount(
                    icon: Icons.fact_check_outlined,
                    value: present,
                    fraction: total,
                    tooltip: 'حضور آخر جلسة',
                    color: AppColors.tealLight,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 4),
          const RaqimIcon(
            RaqimIcons.chevLeft,
            size: 20,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }

  /// Placeholder list with the same card rhythm as the real course list.
  Widget _courseGridSkeleton() {
    return const Column(
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: SectionSkeleton(height: 60, lines: 2),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: SectionSkeleton(height: 60, lines: 2),
        ),
        SectionSkeleton(height: 60, lines: 2),
      ],
    );
  }

  Widget _courseHeader(BuildContext context, AdminCourseSummary c) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const IconTile(
          iconName: RaqimIcons.book,
          color: AppColors.greenDeep,
          size: 48,
          iconSize: 24,
          borderRadius: 16,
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
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.title,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: c.isActive ? 'نشطة' : 'منتهية',
                    color: c.isActive
                        ? AppColors.greenDeep
                        : AppColors.textMuted,
                    tone: c.isActive
                        ? StatusBadgeTone.green
                        : StatusBadgeTone.neutral,
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                '${formatNumber(c.sessionsCount)} جلسة · '
                '${formatNumber(c.studentsCount)} طالب',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textSecondary,
                ),
              ),
              if (c.hasDates) ...[
                const SizedBox(height: 2),
                Text(
                  '${formatDate(c.startDate)} – ${formatDate(c.endDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 4),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: RaqimIcon(
            RaqimIcons.chevLeft,
            size: 20,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  /// Header + a metrics-shaped placeholder, so the grid keeps its final size.
  Widget _courseCardSkeleton(BuildContext context, AdminCourseSummary brief) {
    return AppCard(
      borderColor: AppColors.borderStructural,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _courseHeader(context, brief),
          const SizedBox(height: 14),
          const SectionSkeleton(showCard: false, height: 60),
        ],
      ),
    );
  }

  Widget _courseCard(BuildContext context, AdminCourseSummary c) {
    return AppCard(
      borderColor: AppColors.borderStructural,
      padding: const EdgeInsets.all(14),
      // Refresh on return so edits/deletions on the course page are reflected.
      onTap: () async {
        await context.push('/admin/courses/${c.id}');
        if (mounted) _bump();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _courseHeader(context, c),
          const SizedBox(height: 12),
          CourseMetricsPanel(
            attendancePercent: c.attendancePercent,
            series: c.series,
            studentsCount: c.studentsCount,
            sessionsCount: c.sessionsCount,
            lastPresent: c.lastSessionTotal > 0 ? c.lastSessionPresent : null,
            lastTotal: c.lastSessionTotal > 0 ? c.lastSessionTotal : null,
          ),
        ],
      ),
    );
  }

  Future<void> _addCourse() async {
    final created = await showCourseCreateSheet(context);
    if (created != null && mounted) _bump();
  }
}
