import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../shared/permissions.dart';
import '../../../student/domain/student_stats.dart';
import '../../../student/presentation/widgets/points_breakdown_view.dart';
import '../admin_shell.dart';

/// Full-page points breakdown for one student (E7x → points card).
///
/// Mirrors the student's own `b3-points` frame (coverH 240, deep backdrop,
/// floating back bar) since no separate admin prototype screen exists for it.
class AdminStudentPointsScreen extends StatefulWidget {
  const AdminStudentPointsScreen({
    super.key,
    required this.studentId,
    required this.courseId,
  });

  final int studentId;
  final int courseId;

  @override
  State<AdminStudentPointsScreen> createState() =>
      _AdminStudentPointsScreenState();
}

class _AdminStudentPointsScreenState extends State<AdminStudentPointsScreen> {
  Future<StudentCourseBundle>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<StudentCourseBundle> _load() => AdminRepositoryScope.of(
    context,
  ).studentCourseBundle(widget.courseId, widget.studentId);

  void _retry() {
    setState(() => _future = _load());
  }

  /// Prototype `staffActions()`: notifications bell with dot + staff avatar.
  List<Widget> _barActions(BuildContext context) {
    final name = currentProfile(context)?.name.trim() ?? '';
    return [
      RaqimBarButton(
        iconName: RaqimIcons.bell,
        dot: true,
        tooltip: 'الإشعارات الإدارية',
        onTap: () => context.push('/admin/notifications'),
      ),
      RaqimBarAvatar(
        label: name.isEmpty ? 'م' : name.characters.first,
        tooltip: 'حسابي',
        onTap: () => context.go('/admin/account'),
      ),
    ];
  }

  Widget _framed({String? courseName, required List<Widget> slivers}) {
    return RaqimCoverScaffold(
      coverHeight: 240,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: 'محصلة النقاط',
      subtitle: courseName,
      actions: _barActions(context),
      cover: _PointsCover(courseName: courseName),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        ...slivers,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<StudentCourseBundle>(
      future: _future!,
      cacheKey: 'admin-student-points-${widget.studentId}-${widget.courseId}',
      onRetry: _retry,
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) => _framed(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: child,
            ),
          ),
        ],
      ),
      builder: (context, bundle) => _framed(
        courseName: bundle.course.name,
        slivers: [PointsBreakdownSliver(bundle: bundle)],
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
