import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../domain/student_stats.dart';
import '../student_shell.dart';
import '../widgets/points_breakdown_view.dart';

/// B3 — Full-page «محصلة النقاط» for the student (prototype `b3-points`):
/// deep-green cover over the points breakdown sheet.
class StudentPointsScreen extends StatefulWidget {
  const StudentPointsScreen({super.key, required this.courseId});

  final int courseId;

  @override
  State<StudentPointsScreen> createState() => _StudentPointsScreenState();
}

class _StudentPointsScreenState extends State<StudentPointsScreen> {
  Future<StudentCourseBundle>? _future;
  Future<StudentCourseBundle?>? _cached;
  String? _courseName;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_future != null) return;
    final future = StudentRepositoryScope.of(
      context,
    ).courseBundle(widget.courseId);
    _future = future;
    future.then(
      (bundle) {
        if (!mounted) return;
        setState(() => _courseName = bundle.course.name);
      },
      onError: (Object _) {
        // AsyncView renders the error state.
      },
    );
  }

  Widget _framed(Widget sheet, {bool sheetIsSliver = false}) {
    return RaqimCoverScaffold(
      coverHeight: 240,
      backdrop: RaqimBackdropVariant.deep,
      title: 'محصلة النقاط',
      subtitle: _courseName,
      showBack: true,
      actions: [
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات',
          onTap: () => context.push('/my-progress/notifications'),
        ),
      ],
      cover: _PointsCover(courseName: _courseName),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        if (sheetIsSliver) sheet else SliverToBoxAdapter(child: sheet),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<StudentCourseBundle>(
      future: _future!,
      cacheKey: 'student-points-${widget.courseId}',
      cached: _cached,
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) =>
          _framed(Padding(padding: const EdgeInsets.all(24), child: child)),
      builder: (context, bundle) => _framed(
        PointsBreakdownSliver(bundle: bundle),
        sheetIsSliver: true,
      ),
    );
  }
}

/// Cover content for `b3-points`: badge, title and one-line explanation.
class _PointsCover extends StatelessWidget {
  const _PointsCover({required this.courseName});

  final String? courseName;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final name = courseName;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RaqimCoverBadge(
              iconName: RaqimIcons.star,
              label: name == null ? 'النقاط' : 'النقاط · $name',
            ),
            const SizedBox(height: 8),
            const RaqimCoverTitle(
              text: 'من أين جاءت نقاطك؟',
              large: true,
              maxLines: 2,
            ),
            const SizedBox(height: 3),
            const RaqimCoverSub(
              text: 'المحصلة للترتيب، والمتاح للشراء للصرف في الأنشطة.',
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}
