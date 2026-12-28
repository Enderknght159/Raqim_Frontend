import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/info_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../shared/mode_switcher.dart';
import '../../domain/models/student_models.dart';
import '../../domain/student_stats.dart';
import '../student_navigation.dart';
import '../student_shell.dart';
import '../widgets/course_card.dart';

/// B1 — دوراتي (landing tab, prototype `b1-courses`).
///
/// The prototype frame: green cover with the greeting, active/ended chips and
/// the reading character (`read-rug`, bob), followed by the rounded sheet with
/// the «دوراتي» section header, a lazily built responsive grid of
/// [CourseCard]s and the «أرقامك محسوبة من سجلاتك» note.
class MyCoursesScreen extends StatefulWidget {
  const MyCoursesScreen({super.key});

  @override
  State<MyCoursesScreen> createState() => _MyCoursesScreenState();
}

class _MyCoursesScreenState extends State<MyCoursesScreen> {
  static const double _spacing = 12;
  static const int _maxColumns = 3;
  static const double _minItemWidth = 280;

  late Future<List<CourseOverview>> _future;
  Future<List<CourseOverview>?>? _cached;
  Future<StudentProfileModel>? _profile;

  @override
  void initState() {
    super.initState();
    final repo = StudentRepositoryScope.of(context);
    _future = repo.courseOverviews();
    _cached = repo.cachedCourseOverviews();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _profile ??= StudentRepositoryScope.of(context).profile();
  }

  Future<void> _refresh() async {
    final future = StudentRepositoryScope.of(context).courseOverviews();
    if (!mounted) return;
    setState(() {
      _future = future;
    });
    await future;
  }

  Widget _frame({required List<Widget> slivers}) {
    final compact = ResponsiveScope.of(context).isCompact;
    return RaqimCoverScaffold(
      coverHeight: 252,
      backdrop: RaqimBackdropVariant.green,
      title: 'دوراتي',
      actions: [
        const ModeSwitcher(),
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات',
          onTap: () => context.push('/my-progress/notifications'),
        ),
        FutureBuilder<StudentProfileModel>(
          future: _profile,
          builder: (context, snapshot) {
            final name = snapshot.data?.name.trim() ?? '';
            return RaqimBarAvatar(
              label: name.isEmpty ? 'ع' : name.characters.first,
              tooltip: 'الملف الشخصي',
              onTap: () => context.go('/my-progress/profile'),
            );
          },
        ),
      ],
      cover: _CoursesCover(overviews: _future, profile: _profile),
      onRefresh: _refresh,
      bottomBar: compact ? const StudentDock(selectedIndex: 0) : null,
      slivers: slivers,
    );
  }

  List<Widget> _dataSlivers(
    BuildContext context,
    List<CourseOverview> overviews,
  ) {
    if (overviews.isEmpty) {
      return const [
        SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            title: 'لم تنضم لدورة بعد',
            icon: Icons.school_outlined,
            message: 'ابدأ رحلتك العلمية في المسجد',
          ),
        ),
      ];
    }
    return [
      const SliverToBoxAdapter(child: ConnectivityBanner()),
      const SliverToBoxAdapter(
        child: RaqimReveal(
          index: 0,
          child: Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: _CoursesSheetHeader(),
          ),
        ),
      ),
      SliverLayoutBuilder(
        builder: (context, constraints) {
          // Same column rule as the old lazy grid: min 280, max 3, gap 12.
          final gridWidth = constraints.crossAxisExtent;
          final columns = ((gridWidth + _spacing) / (_minItemWidth + _spacing))
              .floor()
              .clamp(1, _maxColumns)
              .toInt();
          final rows = (overviews.length / columns).ceil();
          return SliverList.builder(
            itemCount: rows,
            itemBuilder: (context, rowIndex) {
              final start = rowIndex * columns;
              final end = math.min(start + columns, overviews.length);
              return Padding(
                padding: EdgeInsets.only(
                  bottom: rowIndex == rows - 1 ? 0 : _spacing,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = start; i < end; i++) ...[
                      if (i > start) const SizedBox(width: _spacing),
                      Expanded(
                        child: RaqimReveal(
                          index: i + 1,
                          child: CourseCard(overview: overviews[i]),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: 16),
          child: InfoBanner(
            iconName: RaqimIcons.info,
            dismissible: false,
            margin: EdgeInsets.zero,
            message:
                'أرقامك محسوبة من سجلاتك — تظهر الدورات التي لك فيها سجلات '
                'فقط؛ والمحصلة لا تُجمع بين الدورات.',
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<CourseOverview>>(
      future: _future,
      cacheKey: 'student-courses',
      cached: _cached,
      onRetry: _refresh,
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) => _frame(
        slivers: [
          const SliverToBoxAdapter(child: ConnectivityBanner()),
          SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.all(24), child: child),
          ),
        ],
      ),
      builder: (context, overviews) =>
          _frame(slivers: _dataSlivers(context, overviews)),
    );
  }
}

/// Small «مرتبة بآخر تحديث» pill next to the sheet section title.
/// Sheet header: grid tile + ?دوراتي? + the soft-sorted note (shrinks on
/// narrow screens instead of overflowing).
class _CoursesSheetHeader extends StatelessWidget {
  const _CoursesSheetHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const IconTile(
          iconName: RaqimIcons.grid,
          color: AppColors.greenDeep,
          size: 36,
          iconSize: 18,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'دوراتي',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: RaqimType.styleOf(
              RaqimType.title,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Flexible(child: _SortNote()),
      ],
    );
  }
}

class _SortNote extends StatelessWidget {
  const _SortNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: ShapeDecoration(
        color: AppColors.tealTint,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const RaqimIcon(RaqimIcons.sort, size: 13, color: AppColors.teal),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'مرتبة بآخر تحديث',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: AppColors.teal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cover content for `b1-courses`: date kicker, greeting, active/ended chips
/// and the `read-rug` character.
class _CoursesCover extends StatelessWidget {
  const _CoursesCover({required this.overviews, required this.profile});

  final Future<List<CourseOverview>> overviews;
  final Future<StudentProfileModel>? profile;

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
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: FutureBuilder<List<CourseOverview>>(
                future: overviews,
                builder: (context, overviewSnapshot) {
                  final list = overviewSnapshot.data;
                  final active = list?.where((o) => o.course.isActive).length;
                  final ended = list == null ? null : list.length - active!;
                  return FutureBuilder<StudentProfileModel>(
                    future: profile,
                    builder: (context, profileSnapshot) {
                      final name = profileSnapshot.data?.name.trim() ?? '';
                      final firstName = name.isEmpty
                          ? ''
                          : name.split(RegExp(r'\s+')).first;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RaqimCoverHello(
                            kicker: formatDate(DateTime.now()),
                            kickerIcon: RaqimIcons.calendar,
                            title: firstName.isEmpty
                                ? 'أهلًا بك'
                                : 'أهلًا $firstName',
                            highlight: firstName.isEmpty ? null : firstName,
                            subtitle: active == null
                                ? 'جاهز لمواصلة رحلتك؟'
                                : 'جاهز لمواصلة رحلتك؟ أمامك ${formatNumber(active)} '
                                      'دورات نشطة.',
                          ),
                          if (active != null) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                RaqimCoverChip(
                                  iconName: RaqimIcons.grid,
                                  label: '${formatNumber(active)} دورات نشطة',
                                ),
                                RaqimCoverChip(
                                  iconName: RaqimIcons.flag,
                                  label: '${formatNumber(ended!)} منتهية',
                                ),
                              ],
                            ),
                          ],
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.readRug,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم تقرأ',
        ),
      ],
    );
  }
}
