import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/progress_bar.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_count_up.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_dock_scope.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/mode_switcher.dart';
import '../../domain/models/student_models.dart';
import '../student_navigation.dart';
import '../student_shell.dart';
import '../widgets/section_memo.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

typedef _ExamRow = ({Exam exam, ExamSubmission? submission});
typedef _ExamRows = List<_ExamRow>;
typedef _MatnData = ({List<Matn> matns, Map<int, MatnRecitation> latest});

/// Tabular figures for scores and the average so digits stay aligned.
const List<FontFeature> _tabularFigures = [FontFeature.tabularFigures()];

/// B3 — التحصيل: general average + subjects + matn + recent exams.
///
/// The page shell and the section titles paint immediately. The average/
/// subjects block, the matn block and the recent-exams block each load in their
/// own [AsyncSection]; the exam rows are shared through a [SectionMemo], so the
/// endpoint is still called once per revision.
class AchievementScreen extends StatefulWidget {
  const AchievementScreen({super.key});

  @override
  State<AchievementScreen> createState() => _AchievementScreenState();
}

class _AchievementScreenState extends State<AchievementScreen> {
  /// Bumped by pull-to-refresh so every section refetches.
  int _revision = 0;

  SectionMemo<_ExamRows>? _exams;
  SectionMemo<_MatnData>? _matns;
  Future<StudentProfileModel>? _profile;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_exams != null) return;
    final repo = StudentRepositoryScope.of(context);
    _profile = repo.profile();
    _exams = SectionMemo(repo.examsWithSubmissions);
    _matns = SectionMemo(() async {
      final matns = await repo.matns();
      final latest = await repo.latestMatnRecitations();
      return (matns: matns, latest: latest);
    });
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final compact = ResponsiveScope.of(context).isCompact;
    final hostedDock = compact && RaqimDockHost.isHosted(context);
    return RaqimCoverScaffold(
      coverHeight: 308,
      backdrop: RaqimBackdropVariant.green,
      title: 'التحصيل',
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
      cover: _AchievementCover(exams: _exams!(_revision)),
      onRefresh: _refresh,
      bottomBar: hostedDock
          ? null
          : (compact ? const StudentDock(selectedIndex: 2) : null),
      reserveDock: hostedDock,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AsyncSection<_ExamRows>(
                cacheKey: 'student-achievement-summary',
                cacheTtl: const Duration(seconds: 15),
                revision: _revision,
                load: () => _exams!(_revision),
                skeleton: const _SummarySkeleton(),
                builder: (context, rows) =>
                    RaqimReveal(index: 0, child: _SummarySection(rows: rows)),
              ),
              const SizedBox(height: 16),
              const RaqimReveal(
                index: 1,
                child: SectionHeader(icon: Icons.auto_awesome, title: 'المتون'),
              ),
              const SizedBox(height: 8),
              AsyncSection<_MatnData>(
                cacheKey: 'student-achievement-matns',
                cacheTtl: const Duration(seconds: 15),
                revision: _revision,
                delay: const Duration(milliseconds: 60),
                load: () => _matns!(_revision),
                skeleton: const SectionSkeleton(height: 72, lines: 2),
                builder: (context, data) => RaqimReveal(
                  index: 2,
                  child: _MatnCard(matns: data.matns, latest: data.latest),
                ),
              ),
              const SizedBox(height: 16),
              const RaqimReveal(
                index: 2,
                child: SectionHeader(
                  icon: Icons.assignment_outlined,
                  title: 'آخر الاختبارات',
                ),
              ),
              const SizedBox(height: 8),
              AsyncSection<_ExamRows>(
                cacheKey: 'student-achievement-exams',
                cacheTtl: const Duration(seconds: 15),
                revision: _revision,
                delay: const Duration(milliseconds: 100),
                load: () => _exams!(_revision),
                skeleton: const SectionSkeleton(height: 64, lines: 2),
                builder: (context, rows) =>
                    RaqimReveal(index: 3, child: _ExamsCard(rows: rows)),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }
}

/// Cover content for `b5-achievement`: highlighted title, one meta line
/// (tested subjects) and the `medal` character.
class _AchievementCover extends StatelessWidget {
  const _AchievementCover({required this.exams});

  final Future<_ExamRows> exams;

  static const double _charWidth = 142;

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
              child: FutureBuilder<_ExamRows>(
                future: exams,
                builder: (context, snapshot) {
                  final rows = snapshot.data;
                  final count = rows == null
                      ? null
                      : _subjectResults(rows).length;
                  return RaqimCoverHello(
                    title: 'التحصيل العلمي',
                    highlight: 'العلمي',
                    subtitle: count == null ? null : '$count مواد مختبرة',
                    endReserve: _charWidth,
                  );
                },
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.medal,
          width: _charWidth,
          bottom: 30,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

/// General average + subjects, both derived from the same exam rows.
class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.rows});

  final _ExamRows rows;

  @override
  Widget build(BuildContext context) {
    final subjects = _subjectResults(rows);
    final average = _average(subjects);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Hero — general average on a flat solid teal card.
        AppCard(
          color: AppColors.teal,
          borderColor: AppColors.teal,
          radius: RaqimRadii.r5,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.workspace_premium,
                    size: 18,
                    color: RaqimSurface.teal.on,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'المعدل العام',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: RaqimSurface.teal.on,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      if (average == null)
                        Text(
                          '—',
                          style: RaqimType.styleOf(
                            RaqimType.display,
                            color: RaqimSurface.teal.on,
                          ).copyWith(fontFeatures: _tabularFigures),
                        )
                      else
                        RaqimCountUp(
                          value: average,
                          countOnce: true,
                          style: RaqimType.styleOf(
                            RaqimType.display,
                            color: RaqimSurface.teal.on,
                          ).copyWith(fontFeatures: _tabularFigures),
                        ),
                      if (average != null) ...[
                        const SizedBox(width: 2),
                        Text(
                          '%',
                          style: RaqimType.styleOf(
                            RaqimType.title,
                            color: RaqimSurface.teal.on,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'من المواد المختبرة في هذا الدورة',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: RaqimSurface.teal.on,
                ),
              ),
              const SizedBox(height: 12),
              // Decorative track only — every label above stays solid white.
              ProgressBar(
                value: (average ?? 0) / 100,
                color: RaqimSurface.teal.on,
                trackColor: AppColors.tealLight,
                height: 6,
                index: 0,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(icon: Icons.menu_book, title: 'المواد العلمية'),
        const SizedBox(height: 8),
        if (subjects.isEmpty)
          AppCard(
            radius: RaqimRadii.r5,
            child: Text(
              'لم تشارك في اختبارات بعد',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
          )
        else
          for (var i = 0; i < subjects.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            RaqimReveal(
              index: i + 1,
              child: _SubjectCard(
                subject: subjects[i],
                index: i + 1,
                onTap: () => _showSubject(context, subjects[i].name, rows),
              ),
            ),
          ],
      ],
    );
  }
}

/// One flat subject card: tinted icon tile, title, score and a thin bar.
class _SubjectCard extends StatelessWidget {
  const _SubjectCard({
    required this.subject,
    required this.index,
    required this.onTap,
  });

  final ({String name, int? result}) subject;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final result = subject.result;
    final failed = result != null && result < 50;
    final tileColor = result == null
        ? AppColors.teal
        : failed
        ? AppColors.danger
        : AppColors.greenDeep;
    final hue = result == null
        ? AppColors.textMuted
        : failed
        ? AppColors.danger
        : AppColors.textPrimary;
    final barColor = result == null
        ? AppColors.tealLight
        : failed
        ? AppColors.danger
        : AppColors.greenDeep;
    final trackColor = result == null
        ? AppColors.soft
        : failed
        ? AppColors.dangerTint
        : AppColors.greenTint;

    return AppCard(
      radius: RaqimRadii.r5,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          IconTile(
            icon: Icons.menu_book_outlined,
            color: tileColor,
            size: 44,
            iconSize: 22,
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
                        subject.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.title,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            result == null ? '—' : '$result',
                            style: RaqimType.styleOf(
                              RaqimType.stat,
                              color: hue,
                            ).copyWith(fontFeatures: _tabularFigures),
                          ),
                          if (result != null) ...[
                            const SizedBox(width: 1),
                            Text(
                              '%',
                              style: RaqimType.styleOf(
                                RaqimType.bodySm,
                                color: hue,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ProgressBar(
                  value: (result ?? 0) / 100,
                  color: barColor,
                  trackColor: trackColor,
                  height: 6,
                  index: index,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_left, size: 20, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

class _SummarySkeleton extends StatelessWidget {
  const _SummarySkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionSkeleton(height: 44, lines: 1),
        SizedBox(height: 16),
        // Keeps the section title on screen while the rows load.
        SectionHeader(icon: Icons.menu_book, title: 'المواد العلمية'),
        SizedBox(height: 8),
        SectionSkeleton(height: 96, lines: 3),
      ],
    );
  }
}

class _MatnCard extends StatelessWidget {
  const _MatnCard({required this.matns, required this.latest});

  final List<Matn> matns;
  final Map<int, MatnRecitation> latest;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (matns.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'لا متون مسجلة',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            )
          else
            for (var i = 0; i < matns.length; i++)
              _MatnRow(
                matn: matns[i],
                latest: latest[matns[i].id],
                index: i + 1,
              ),
        ],
      ),
    );
  }
}

class _ExamsCard extends StatelessWidget {
  const _ExamsCard({required this.rows});

  final _ExamRows rows;

  @override
  Widget build(BuildContext context) {
    final recent = rows.take(3).toList();
    return AppCard(
      radius: RaqimRadii.r5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < recent.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.line3),
            _ExamRowTile(row: recent[i]),
          ],
          if (rows.length > 3)
            TextButton(
              onPressed: () => _showAllExams(context, rows),
              child: Text(
                'عرض المزيد (${rows.length})',
                style: RaqimType.styleOf(
                  RaqimType.label,
                  color: AppColors.greenDeep,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

List<({String name, int? result})> _subjectResults(_ExamRows rows) {
  final bySubject = <String, _ExamRows>{};
  for (final row in rows) {
    bySubject.putIfAbsent(row.exam.subjectName, () => []).add(row);
  }
  final results = <({String name, int? result})>[];
  bySubject.forEach((name, subjectRows) {
    // Subject result = highest FINAL exam mark.
    int? best;
    for (final row in subjectRows) {
      if (row.exam.type == ExamType.finalExam && row.submission != null) {
        final mark = row.submission!.mark.toInt();
        if (best == null || mark > best) best = mark;
      }
    }
    results.add((name: name, result: best));
  });
  return results;
}

int? _average(List<({String name, int? result})> subjects) {
  var sum = 0;
  var count = 0;
  for (final s in subjects) {
    if (s.result != null) {
      sum += s.result!;
      count++;
    }
  }
  return count == 0 ? null : (sum / count).round();
}

void _showSubject(BuildContext context, String name, _ExamRows rows) {
  final subjectRows = rows.where((r) => r.exam.subjectName == name).toList();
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
            '$name — كل التقديمات',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          for (final row in subjectRows)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              horizontalTitleGap: 10,
              minLeadingWidth: 0,
              leading: IconTile(
                icon: Icons.edit_note,
                color: row.exam.type == ExamType.finalExam
                    ? AppColors.reward
                    : AppColors.teal,
                size: 40,
                iconSize: 20,
              ),
              title: Text(
                row.exam.type.arabic,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(RaqimType.title, color: AppColors.ink),
              ),
              subtitle: Text(
                formatDate(row.exam.date),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textSecondary,
                ),
              ),
              trailing: Text(
                row.submission == null ? '—' : '${row.submission!.mark}',
                style: RaqimType.styleOf(
                  RaqimType.stat,
                  color: row.submission == null
                      ? AppColors.textMuted
                      : (row.submission!.mark >= 50
                            ? AppColors.textPrimary
                            : AppColors.danger),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

void _showAllExams(BuildContext context, _ExamRows rows) {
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
          Text('كل الاختبارات', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final row in rows) _ExamRowTile(row: row),
        ],
      ),
    ),
  );
}

class _MatnRow extends StatelessWidget {
  const _MatnRow({
    required this.matn,
    required this.latest,
    required this.index,
  });

  final Matn matn;
  final MatnRecitation? latest;
  final int index;

  @override
  Widget build(BuildContext context) {
    final reached = latest?.lastVerse ?? 0;
    final percent = matn.totalVerses == 0 ? 0.0 : reached / matn.totalVerses;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const IconTile(
            icon: Icons.auto_stories_outlined,
            color: AppColors.teal,
            size: 40,
            iconSize: 20,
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
                        matn.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.title,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$reached / ${matn.totalVerses}',
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ProgressBar(
                  value: percent,
                  color: AppColors.tealLight,
                  trackColor: AppColors.tealTint,
                  height: 6,
                  index: index,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExamRowTile extends StatelessWidget {
  const _ExamRowTile({required this.row});

  final _ExamRow row;

  @override
  Widget build(BuildContext context) {
    final isFinal = row.exam.type == ExamType.finalExam;
    final mark = row.submission?.mark;
    final passed = mark != null && mark >= 50;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          IconTile(
            icon: isFinal ? Icons.workspace_premium_outlined : Icons.edit_note,
            color: isFinal ? AppColors.reward : AppColors.teal,
            size: 40,
            iconSize: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.exam.subjectName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${row.exam.type.arabic} · ${formatDate(row.exam.date)}',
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  mark == null ? '—' : '$mark',
                  style: RaqimType.styleOf(
                    RaqimType.stat,
                    color: mark == null
                        ? AppColors.textMuted
                        : passed
                        ? AppColors.textPrimary
                        : AppColors.danger,
                  ).copyWith(fontFeatures: _tabularFigures),
                ),
              ),
              const SizedBox(height: 4),
              StatusBadge(
                label: mark == null
                    ? 'لم يُسلَّم'
                    : passed
                    ? 'ناجح'
                    : 'دون النجاح',
                color: mark == null
                    ? AppColors.textMuted
                    : passed
                    ? AppColors.greenDeep
                    : AppColors.danger,
                tone: mark == null
                    ? StatusBadgeTone.neutral
                    : passed
                    ? StatusBadgeTone.green
                    : StatusBadgeTone.danger,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
