import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/student_stats.dart';
import '../student_shell.dart';
import '../widgets/course_card.dart';

/// B1 — دوراتي (landing tab). Smart-watch course cards.
///
/// The shell already carries the student identity (avatar + name) in the
/// AppBar, so the page opens straight on the identity-styled section header
/// and a lazily built responsive grid of [CourseCard]s.
class MyCoursesScreen extends StatefulWidget {
  const MyCoursesScreen({super.key});

  @override
  State<MyCoursesScreen> createState() => _MyCoursesScreenState();
}

class _MyCoursesScreenState extends State<MyCoursesScreen> {
  static const double _spacing = 12;
  static const double _pagePadding = 16;
  static const double _minItemWidth = 280;
  static const int _maxColumns = 3;

  late Future<List<CourseOverview>> _future;
  Future<List<CourseOverview>?>? _cached;

  @override
  void initState() {
    super.initState();
    final repo = StudentRepositoryScope.of(context);
    _future = repo.courseOverviews();
    _cached = repo.cachedCourseOverviews();
  }

  Future<void> _refresh() async {
    final future = StudentRepositoryScope.of(context).courseOverviews();
    if (!mounted) return;
    setState(() {
      _future = future;
    });
    await future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AsyncView<List<CourseOverview>>(
        future: _future,
        cacheKey: 'student-courses',
        cached: _cached,
        onRetry: _refresh,
        builder: (context, overviews) {
          if (overviews.isEmpty) {
            return const EmptyState(
              title: 'لم تنضم لدورة بعد',
              icon: Icons.school_outlined,
              message: 'ابدأ رحلتك العلمية في المسجد',
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Same column rule as ResponsiveGrid (min 280, max 3, gap 12)
                // applied row by row so cards are built lazily.
                final pageWidth = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : MediaQuery.sizeOf(context).width;
                final gridWidth = pageWidth - _pagePadding * 2;
                final columns = ((gridWidth + _spacing) /
                            (_minItemWidth + _spacing))
                        .floor()
                        .clamp(1, _maxColumns)
                        .toInt();
                final rows = (overviews.length / columns).ceil();
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(_pagePadding),
                  itemCount: rows + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return const Padding(
                        padding: EdgeInsets.only(bottom: _spacing),
                        child: SectionHeader(
                          icon: Icons.auto_stories,
                          color: AppColors.greenDeep,
                          title: 'متابعة الدورات',
                        ),
                      );
                    }
                    final rowIndex = index - 1;
                    final start = rowIndex * columns;
                    final end = start + columns < overviews.length
                        ? start + columns
                        : overviews.length;
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: rowIndex == rows - 1 ? 0 : _spacing,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = start; i < end; i++) ...[
                            if (i > start) const SizedBox(width: _spacing),
                            Expanded(child: CourseCard(overview: overviews[i])),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}
