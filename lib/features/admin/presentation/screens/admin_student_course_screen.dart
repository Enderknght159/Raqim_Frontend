import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../student/domain/models/student_models.dart';
import '../../../student/domain/student_stats.dart';
import '../../../student/presentation/widgets/course_achievement_view.dart';
import '../admin_shell.dart';

/// E7x — One student's achievement inside a course: exactly what the student
/// sees in their own course detail (points + attendance + tasmi' + matn +
/// leaderboard), opened from the admin student profile's course records.
///
/// The achievement bundle names the page (cover + bar), so it stays the
/// identity request; the leaderboard loads on its own [AsyncSection] instead
/// of delaying every card behind a second round-trip. The closest prototype
/// screen is the student's own `b2-course` (coverH 270, deep backdrop, floating
/// back bar) — the «ملف الطالب» pill in the bar opens the student's full file.
class AdminStudentCourseScreen extends StatefulWidget {
  const AdminStudentCourseScreen({
    super.key,
    required this.studentId,
    required this.courseId,
  });

  final int studentId;
  final int courseId;

  @override
  State<AdminStudentCourseScreen> createState() =>
      _AdminStudentCourseScreenState();
}

class _AdminStudentCourseScreenState extends State<AdminStudentCourseScreen> {
  late Future<StudentCourseBundle> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<StudentCourseBundle> _load() => AdminRepositoryScope.of(
    context,
  ).studentCourseBundle(widget.courseId, widget.studentId);

  /// Course achievements is the landing page; the student's full file is one
  /// tap away in the floating bar instead of being the first screen.
  Widget _profileAction() {
    return GestureDetector(
      key: const Key('student-course-profile'),
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push('/admin/students/${widget.studentId}'),
      child: const RaqimBarPill(
        label: 'ملف الطالب',
        iconName: RaqimIcons.user,
      ),
    );
  }

  Widget _frame({
    required String title,
    StudentCourseBundle? bundle,
    required List<Widget> slivers,
  }) {
    return RaqimCoverScaffold(
      coverHeight: 270,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: title,
      subtitle: 'إنجاز الطالب في الدورة',
      actions: [_profileAction()],
      cover: _AchievementCover(bundle: bundle),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        ...slivers,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<StudentCourseBundle>(
      future: _future,
      cacheKey:
          'admin-student-course-${widget.studentId}-${widget.courseId}',
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) => _frame(
        title: 'إنجاز الطالب',
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: child,
            ),
          ),
        ],
      ),
      builder: (context, bundle) => _frame(
        title: bundle.course.name,
        bundle: bundle,
        slivers: [
          SliverToBoxAdapter(
            child: CourseAchievementView(
              bundle: bundle,
              leaderboard: const [],
              showLeaderboard: false,
              scrollable: false,
              onPointsTap: () => context.push(
                '/admin/students/${widget.studentId}/courses/'
                '${widget.courseId}/points',
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          SliverToBoxAdapter(
            child: AsyncSection<List<StudentLeaderboardEntry>>(
              cacheKey:
                  'admin-student-course-lb-${widget.studentId}-'
                  '${widget.courseId}',
              skeleton: const Padding(
                padding: EdgeInsets.symmetric(vertical: 22),
                child: Center(child: AppLoadingView(compact: true)),
              ),
              errorBuilder: (context, retry) => SectionError(
                onRetry: retry,
                message: 'تعذر تحميل المتصدرين',
              ),
              load: () => AdminRepositoryScope.of(
                context,
              ).leaderboard(widget.courseId).then((result) => result.entries),
              builder: (context, entries) =>
                  StudentLeaderboardCard(entries: entries),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 8)),
        ],
      ),
    );
  }
}

/// Cover content for the shared `b2-course` layout, filled from the admin
/// achievement bundle: status badge, course name, date range and points chip,
/// with the pointing character bobbing slowly at the bottom-start.
class _AchievementCover extends StatelessWidget {
  const _AchievementCover({this.bundle});

  final StudentCourseBundle? bundle;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final b = bundle;
    final course = b?.course;
    final active = course?.isActive ?? true;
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
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (b != null) ...[
                    RaqimCoverBadge(
                      iconName: active ? RaqimIcons.play : RaqimIcons.flag,
                      label:
                          '${active ? 'نشطة' : 'منتهية'} · ${formatNumber(b.sessions.length)} جلسة',
                    ),
                    const SizedBox(height: 8),
                  ],
                  RaqimCoverTitle(
                    text: course?.name ?? 'إنجاز الطالب',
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
                              '${formatNumber(b!.breakdown.total)} نقطة',
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.point,
          size: RaqimCoverCharSize.xs,
          motion: RaqimCharacterMotion.bob,
          slow: true,
        ),
      ],
    );
  }
}
