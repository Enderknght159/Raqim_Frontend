import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../domain/models/student_models.dart';
import '../../domain/student_stats.dart';
import '../student_shell.dart';
import '../widgets/course_achievement_view.dart';

/// B2 — Course detail (student view, prototype `b2-course`): points +
/// attendance + tasmi' + matn + peers, with expandable bottom sheets.
///
/// The prototype frame (deep-green cover, floating back bar with the bell,
/// rounded sheet) paints immediately. The achievement bundle and the
/// leaderboard load in separate [AsyncSection]s, so a slow leaderboard never
/// hides the points/attendance cards.
class CourseDetailScreen extends StatefulWidget {
  const CourseDetailScreen({super.key, required this.courseId});

  final int courseId;

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  /// Bumped by pull-to-refresh so every section refetches.
  int _revision = 0;

  Future<StudentCourseBundle>? _bundleFuture;
  Course? _course;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bundleFuture != null) return;
    final future = StudentRepositoryScope.of(
      context,
    ).courseBundle(widget.courseId);
    _bundleFuture = future;
    future.then(
      (bundle) {
        if (!mounted) return;
        setState(() => _course = bundle.course);
      },
      onError: (Object _) {
        // The sheet's AsyncSection owns the error state.
      },
    );
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = StudentRepositoryScope.of(context);
    final course = _course;
    return RaqimCoverScaffold(
      coverHeight: 270,
      backdrop: RaqimBackdropVariant.deep,
      title: course?.name ?? 'تفاصيل الدورة',
      subtitle: course == null
          ? null
          : (course.isActive ? 'دورة نشطة' : 'دورة منتهية'),
      showBack: true,
      actions: [
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات',
          onTap: () => context.push('/my-progress/notifications'),
        ),
      ],
      cover: _CourseCover(future: _bundleFuture!),
      onRefresh: _refresh,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 0,
            child: AsyncSection<StudentCourseBundle>(
              cacheKey: 'student-course-${widget.courseId}',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              load: () => repo.courseBundle(widget.courseId),
              skeleton: const _BundleSkeleton(),
              builder: (context, bundle) => CourseAchievementView(
                bundle: bundle,
                leaderboard: const [],
                showLeaderboard: false,
                scrollable: false,
                onPointsTap: () => context.push(
                  '/my-progress/courses/${widget.courseId}/points',
                ),
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 1,
            child: AsyncSection<List<StudentLeaderboardEntry>>(
              cacheKey: 'student-course-lb-${widget.courseId}',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              delay: const Duration(milliseconds: 60),
              load: () => repo.leaderboard(widget.courseId),
              skeleton: const SectionSkeleton(height: 84, lines: 2),
              builder: (context, entries) =>
                  StudentLeaderboardCard(entries: entries),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
      ],
    );
  }
}

/// Cover content (`.pa-cover`) for `b2-course`, filled from the real bundle.
class _CourseCover extends StatelessWidget {
  const _CourseCover({required this.future});

  final Future<StudentCourseBundle> future;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              topInset + kRaqimCoverTopGap,
              18,
              30,
            ),
            child: FutureBuilder<StudentCourseBundle>(
              future: future,
              builder: (context, snapshot) {
                final bundle = snapshot.data;
                final course = bundle?.course;
                final active = course?.isActive ?? true;
                return SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (bundle != null) ...[
                        RaqimCoverBadge(
                          iconName: active ? RaqimIcons.play : RaqimIcons.flag,
                          label:
                              '${active ? 'نشطة' : 'منتهية'} · ${formatNumber(bundle.sessions.length)} جلسة',
                        ),
                        const SizedBox(height: 8),
                      ],
                      RaqimCoverTitle(
                        text: course?.name ?? 'تفاصيل الدورة',
                        large: true,
                        maxLines: 2,
                      ),
                      if (course != null) ...[
                        const SizedBox(height: 3),
                        RaqimCoverSub(
                          text:
                              '${formatDate(course.startDate)} ← ${formatDate(course.endDate)}',
                          ltr: true,
                          maxLines: 1,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            RaqimCoverChip(
                              iconName: RaqimIcons.star,
                              label:
                                  '${formatNumber(bundle!.breakdown.total)} نقطة',
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.point,
          size: RaqimCoverCharSize.xs,
          motion: RaqimCharacterMotion.bob,
        ),
      ],
    );
  }
}

class _BundleSkeleton extends StatelessWidget {
  const _BundleSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Skeleton(height: 22, width: 180),
        SizedBox(height: 8),
        Skeleton(height: 12, width: 150),
        SizedBox(height: 16),
        SectionSkeleton(height: 52, lines: 1),
        SizedBox(height: 12),
        SectionSkeleton(height: 76, lines: 2),
        SizedBox(height: 12),
        SectionSkeleton(height: 44, lines: 1),
        SizedBox(height: 12),
        SectionSkeleton(height: 64, lines: 2),
      ],
    );
  }
}
