import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/widgets/adaptive_sheet.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/icon_toggle_group.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/search_picker_field.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/admin_models.dart';
import '../admin_navigation.dart';
import '../admin_shell.dart';
import '../widgets/student_picker_field.dart';

/// Prototype type label shared by the cover, the bar subtitle and the editor.
String _examTypeLabel(String type) => switch (type) {
  'oral' => 'شفهي',
  'writtenProbe' => 'سبر كتابي',
  'final' => 'اختبار نهائي',
  _ => type,
};

/// E2x — Full exam page (prototype `d8-exam`): deep-green 270 cover with the
/// exam badge, subject, grading rule and submissions/pass-rate chips, a
/// floating back bar with the staff actions, and the rounded sheet holding
/// the stats grid, mark distribution, submissions list, points-rule banner and
/// exam editor (add · edit · delete).
class AdminExamScreen extends StatefulWidget {
  const AdminExamScreen({
    super.key,
    required this.courseId,
    required this.examId,
  });

  final int courseId;
  final int examId;

  @override
  State<AdminExamScreen> createState() => _AdminExamScreenState();
}

class _AdminExamScreenState extends State<AdminExamScreen> {
  /// Bumped after any write so every section refetches its own data.
  int _revision = 0;
  late Future<AdminExamDetail?> _detailFuture;

  /// One submissions request shared by the cover chips and the sheet section.
  Future<List<AdminSubmissionRow>>? _submissionsFuture;
  bool _showAllSubmissions = false;

  @override
  void initState() {
    super.initState();
    _detailFuture = _loadDetail();
  }

  /// Only the page shell (cover/bar identity) waits on this. Submissions and
  /// subjects load in their own [AsyncSection] blocks below.
  Future<AdminExamDetail?> _loadDetail() =>
      AdminRepositoryScope.of(context).examDetail(widget.examId);

  Future<List<AdminSubmissionRow>> _loadSubmissions() =>
      _submissionsFuture ??=
          AdminRepositoryScope.of(context).examSubmissions(widget.examId);

  void _reload() {
    if (!mounted) return;
    setState(() {
      _detailFuture = _loadDetail();
      _submissionsFuture = null;
      _revision++;
    });
  }

  Future<void> _refresh() async {
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<AdminExamDetail?>(
      future: _detailFuture,
      cacheKey: 'admin-exam-${widget.examId}',
      onRetry: _reload,
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) => _frame(
        detail: null,
        cover: const _ExamCover(detail: null, submissions: null),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.all(24), child: child),
          ),
        ],
      ),
      builder: (context, detail) {
        if (detail == null) {
          return _frame(
            detail: null,
            cover: const _ExamCover(detail: null, submissions: null),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: Text(
                      'الامتحان غير موجود',
                      style: RaqimType.styleOf(
                        RaqimType.body,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        return _frame(
          detail: detail,
          cover: _ExamCover(detail: detail, submissions: _loadSubmissions()),
          slivers: [SliverToBoxAdapter(child: _sheet(context, detail))],
        );
      },
    );
  }

  /// Prototype frame (`d8-exam`, coverH 270, `deep`, no cover character):
  /// floating back bar with the staff actions (bell + avatar) and the rounded
  /// sheet. Loading, error and not-found states paint inside this same frame.
  Widget _frame({
    required AdminExamDetail? detail,
    required Widget cover,
    required List<Widget> slivers,
  }) {
    final profile = adminProfileOf(context);
    final staffLetter = profile != null && profile.isAdmin ? 'ع' : 'س';
    final subject = detail?.subjectName.trim() ?? '';
    final barTitle = detail == null
        ? 'الامتحان'
        : subject.isEmpty
        ? 'امتحان'
        : 'امتحان $subject';
    return RaqimCoverScaffold(
      coverHeight: 270,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: barTitle,
      subtitle: detail == null ? null : _barSubtitle(detail),
      actions: [
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات الإدارية',
          onTap: () => context.push('/admin/notifications'),
        ),
        RaqimBarAvatar(
          label: staffLetter,
          tooltip: 'حسابي',
          onTap: () => context.go('/admin/account'),
        ),
      ],
      cover: cover,
      onRefresh: _refresh,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        ...slivers,
      ],
    );
  }

  String _barSubtitle(AdminExamDetail detail) {
    final type = _examTypeLabel(detail.type);
    final date = formatDate(detail.date);
    return type.isEmpty ? date : '$type · $date';
  }

  Widget _sheet(BuildContext context, AdminExamDetail detail) {
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        AsyncSection<List<AdminSubmissionRow>>(
          cacheKey: 'admin-exam-submissions-${widget.examId}',
          cacheTtl: const Duration(seconds: 15),
          revision: _revision,
          skeleton: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionSkeleton(height: 88, lines: 2),
              SizedBox(height: 12),
              SectionSkeleton(height: 120, lines: 3),
            ],
          ),
          load: _loadSubmissions,
          builder: (context, submissions) =>
              _resultsSection(context, detail, submissions),
        ),
        const SizedBox(height: 16),
        AsyncSection<List<AdminContentItem>>(
          cacheKey: 'admin-exam-subjects',
          cacheTtl: const Duration(seconds: 15),
          revision: _revision,
          // Below the fold: let the stats section win the first frame.
          delay: const Duration(milliseconds: 120),
          skeleton: const SectionSkeleton(height: 96, lines: 4),
          load: () => AdminRepositoryScope.of(context).subjects(),
          builder: (context, subjects) => _ExamEditorCard(
            key: ValueKey(detail.id),
            detail: detail,
            subjects: subjects,
            onSaved: () {
              _reload();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم حفظ تعديلات الامتحان')),
              );
            },
            onDeleted: () => Navigator.of(context).pop(true),
          ),
        ),
      ],
    );
  }

  // ── Results (prototype sheet order) ─────────────────────────────────────

  Widget _resultsSection(
    BuildContext context,
    AdminExamDetail detail,
    List<AdminSubmissionRow> submissions,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _statsGrid(detail, submissions),
        const SizedBox(height: 12),
        _distributionCard(context, detail, submissions),
        const SizedBox(height: 12),
        _AddSubmissionButton(onPressed: () => _addSubmission(detail)),
        _submissionsHeader(submissions),
        _submissionsCard(context, detail, submissions),
        const SizedBox(height: 12),
        _PointsRuleBanner(detail: detail),
      ],
    );
  }

  /// `pa-grid2` of four `kv` cells (count, average, pass rate, max/min).
  Widget _statsGrid(
    AdminExamDetail detail,
    List<AdminSubmissionRow> submissions,
  ) {
    final count = submissions.length;
    // Empty submissions must never reach a division.
    final average = count == 0
        ? 0.0
        : submissions.fold<double>(0, (sum, s) => sum + s.mark) / count;
    final passed = submissions
        .where((s) => s.mark >= detail.minSuccessMark)
        .length;
    final passPct = count == 0 ? 0 : (passed / count * 100).round();
    final highest = count == 0
        ? 0.0
        : submissions.map((s) => s.mark).reduce(math.max);
    final lowest = count == 0
        ? 0.0
        : submissions.map((s) => s.mark).reduce(math.min);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KvRow(
          start: _Kv(label: 'عدد التقديمات', value: '$count'),
          end: _Kv(
            label: 'المتوسط',
            value: '${average.toStringAsFixed(1)} / ${detail.maxMark}',
          ),
        ),
        const SizedBox(height: 10),
        _KvRow(
          start: _Kv(label: 'نسبة النجاح', value: '$passPct% ($passed/$count)'),
          end: _Kv(
            label: 'أعلى / أدنى علامة',
            value: '${_fmtMark(highest)} / ${_fmtMark(lowest)}',
          ),
        ),
      ],
    );
  }

  /// `pa-card` with the 5-bucket mark distribution (`U.bars`: buckets 3–5
  /// teal, bucket 5 amber) and the per-bucket counts line.
  Widget _distributionCard(
    BuildContext context,
    AdminExamDetail detail,
    List<AdminSubmissionRow> submissions,
  ) {
    final maxMark = detail.maxMark > 0 ? detail.maxMark : 1;
    final buckets = List<int>.filled(5, 0);
    final lastBucket = buckets.length - 1;
    for (final s in submissions) {
      final ratio = s.mark / maxMark;
      final index = (ratio * buckets.length).floor().clamp(0, lastBucket);
      buckets[index]++;
    }
    final maxB = math.max(buckets.reduce(math.max), 1);
    final heights = <int>[
      for (final bucket in buckets) (bucket / maxB * 86).round() + 6,
    ];
    final counts = <String>[
      for (var i = 0; i < buckets.length; i++) '${buckets[i]} في السلة ${i + 1}',
    ].join(' · ');

    return AppCard(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      radius: 33.6,
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'توزيع العلامات',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '5 سلال متساوية',
                maxLines: 1,
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.textMuted,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _BucketBars(heights: heights),
          const SizedBox(height: 7),
          Text(
            counts,
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.textMuted,
            ).copyWith(fontWeight: FontWeight.w600, height: 1.55),
          ),
        ],
      ),
    );
  }

  /// `.sect`: «التقديمات» + the count/order chip-note.
  Widget _submissionsHeader(List<AdminSubmissionRow> submissions) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const RaqimIcon(
                      RaqimIcons.users,
                      size: 18,
                      color: AppColors.greenDeep,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        'التقديمات',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.bodyLg,
                          color: AppColors.textPrimary,
                        ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.62,
                ),
                child: Text(
                  '${submissions.length} طالبًا · مرتبة تنازليًا',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// `.list-card` holding the ranked rows or the contextual empty state.
  Widget _submissionsCard(
    BuildContext context,
    AdminExamDetail detail,
    List<AdminSubmissionRow> submissions,
  ) {
    final visible = _showAllSubmissions
        ? submissions
        : submissions.take(5).toList();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 3, 12, 3),
      radius: 33.6,
      borderWidth: 1.5,
      child: submissions.isEmpty
          ? _EmptySubmissions(onAdd: () => _addSubmission(detail))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < visible.length; i++)
                  _submissionRow(
                    context,
                    detail,
                    visible[i],
                    rank: i + 1,
                    divider: i < visible.length - 1,
                  ),
                if (submissions.length > 5)
                  Center(
                    child: TextButton(
                      onPressed: () => setState(
                        () => _showAllSubmissions = !_showAllSubmissions,
                      ),
                      child: Text(
                        _showAllSubmissions
                            ? 'عرض أقل'
                            : 'عرض المزيد (${submissions.length})',
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _submissionRow(
    BuildContext context,
    AdminExamDetail detail,
    AdminSubmissionRow s, {
    required int rank,
    required bool divider,
  }) {
    final passed = s.mark >= detail.minSuccessMark;
    final pts = passed
        ? (detail.points * s.mark / detail.maxMark).round()
        : 0;
    final sub = passed
        ? (pts > 0 ? 'ناجح · $pts نقطة' : 'ناجح')
        : 'راسب — 0 نقطة';
    final top = rank <= 3 && passed;
    final row = InkWell(
      onTap: () => _editSubmission(detail, s),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: top ? AppColors.amber : AppColors.soft,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$rank',
                textDirection: TextDirection.ltr,
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: top ? AppColors.textPrimary : AppColors.textSecondary,
                ).copyWith(fontWeight: FontWeight.w800, height: 1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.studentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.body,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.label,
                      color: AppColors.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${_fmtMark(s.mark)}/${detail.maxMark}',
              textDirection: TextDirection.ltr,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textPrimary,
              ).copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: RaqimType.tabularFigures,
              ),
            ),
            const SizedBox(width: 6),
            _ExamStatus(passed: passed),
          ],
        ),
      ),
    );
    if (!divider) return row;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line2, width: 1)),
      ),
      child: row,
    );
  }

  Future<void> _addSubmission(AdminExamDetail detail) async {
    final repo = AdminRepositoryScope.of(context);
    AdminStudentRow? student;
    final mark = TextEditingController();
    var error = '';
    final saved = await showAppSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          final tokens = Theme.of(context).extension<AppTokens>()!;
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'إضافة تقديم',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 14),
                StudentPickerField(
                  label: 'اختر الطالب',
                  selected: student,
                  onChanged: (s) => setSheetState(() => student = s),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: mark,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) {
                    if (error.isNotEmpty) setSheetState(() => error = '');
                  },
                  decoration: InputDecoration(
                    labelText: 'العلامة',
                    hintText: 'من 0 إلى ${detail.maxMark}',
                    errorText: error.isEmpty ? null : error,
                  ),
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: 'حفظ التقديم',
                  onPressed: () async {
                    final s = student;
                    final m = double.tryParse(mark.text.trim());
                    if (s == null) {
                      setSheetState(() => error = 'اختر الطالب أولًا');
                      return;
                    }
                    if (m == null || m < 0 || m > detail.maxMark) {
                      setSheetState(
                        () => error = 'أدخل علامة بين 0 و ${detail.maxMark}',
                      );
                      return;
                    }
                    await repo.addExamSubmission(detail.id, s.id, m);
                    if (context.mounted) Navigator.of(context).pop(true);
                  },
                ),
                const SizedBox(height: 10),
                Text(
                  'إذا كان للطالب تقديم سابق فسيتم تحديثه.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _editSubmission(
    AdminExamDetail detail,
    AdminSubmissionRow s,
  ) async {
    final repo = AdminRepositoryScope.of(context);
    final mark = TextEditingController(text: _fmtMark(s.mark));
    var error = '';
    final result = await showAppSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          final tokens = Theme.of(context).extension<AppTokens>()!;
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.studentName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '${detail.subjectName} · الدرجة القصوى ${detail.maxMark}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: mark,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) {
                    if (error.isNotEmpty) setSheetState(() => error = '');
                  },
                  decoration: InputDecoration(
                    labelText: 'العلامة',
                    errorText: error.isEmpty ? null : error,
                  ),
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: 'حفظ',
                  onPressed: () async {
                    final m = double.tryParse(mark.text.trim());
                    if (m == null || m < 0 || m > detail.maxMark) {
                      setSheetState(
                        () => error = 'أدخل علامة بين 0 و ${detail.maxMark}',
                      );
                      return;
                    }
                    await repo.updateExamSubmission(s.id, m);
                    if (context.mounted) Navigator.of(context).pop('saved');
                  },
                ),
                const SizedBox(height: 8),
                AppButton(
                  label: 'حذف التقديم',
                  variant: AppButtonVariant.dangerOutline,
                  onPressed: () async {
                    await repo.deleteExamSubmission(s.id);
                    if (context.mounted) Navigator.of(context).pop('saved');
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
    if (result == 'saved' && mounted) _reload();
  }

  String _fmtMark(double mark) =>
      mark == mark.roundToDouble() ? '${mark.toInt()}' : '$mark';
}

/// Cover content for `d8-exam` (270 tall, `deep`, no character): exam
/// type/date badge, the subject title, the grading rule line and the
/// submissions + pass-rate chips filled from the real submissions.
///
/// Scrolls inside a non-scrollable view so 320px + textScale 1.3 clips instead
/// of overflowing the fixed cover box.
class _ExamCover extends StatelessWidget {
  const _ExamCover({required this.detail, required this.submissions});

  final AdminExamDetail? detail;
  final Future<List<AdminSubmissionRow>>? submissions;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final d = detail;
    final future = submissions;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RaqimCoverBadge(
              iconName: RaqimIcons.exam,
              label: d == null
                  ? 'امتحان'
                  : '${_examTypeLabel(d.type)} · ${formatDate(d.date)}',
            ),
            const SizedBox(height: 8),
            RaqimCoverTitle(
              text: d?.subjectName ?? 'الامتحان',
              large: true,
              maxLines: 2,
            ),
            if (d != null)
              RaqimCoverSub(
                text:
                    'الدرجة القصوى ${d.maxMark} · درجة النجاح ${d.minSuccessMark} · ${d.points} نقطة',
                maxLines: 2,
              ),
            if (d != null && future != null)
              FutureBuilder<List<AdminSubmissionRow>>(
                future: future,
                builder: (context, snapshot) {
                  final list = snapshot.data;
                  if (list == null) return const SizedBox.shrink();
                  final total = list.length;
                  final passed = list
                      .where((s) => s.mark >= d.minSuccessMark)
                      .length;
                  final passPct = total == 0
                      ? 0
                      : (passed / total * 100).round();
                  return RaqimCoverChips(
                    children: [
                      RaqimCoverChip(
                        iconName: RaqimIcons.users,
                        label: '$total تقديمًا',
                      ),
                      RaqimCoverChip(
                        iconName: RaqimIcons.checkCircle,
                        label: 'نجاح $passPct%',
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// One `kv` cell of the `pa-grid2`: paper card, 1.5 `line` border, squircle
/// 22.4, micro muted label and a 15 w800 ink value in LTR tabular figures.
class _Kv extends StatelessWidget {
  const _Kv({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shape: RaqimRadii.squircle(
          22.4,
          side: const BorderSide(color: AppColors.borderStructural, width: 1.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: RaqimType.styleOf(
              RaqimType.micro,
              color: AppColors.textMuted,
            ).copyWith(height: 1.4),
          ),
          const SizedBox(height: 1),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                maxLines: 1,
                textDirection: TextDirection.ltr,
                style: RaqimType.styleOf(
                  RaqimType.body,
                  color: AppColors.textPrimary,
                ).copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                  fontFeatures: RaqimType.tabularFigures,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two equal `kv` cells side by side (first child on the right in RTL).
class _KvRow extends StatelessWidget {
  const _KvRow({required this.start, required this.end});

  final Widget start;
  final Widget end;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: start),
          const SizedBox(width: 10),
          Expanded(child: end),
        ],
      ),
    );
  }
}

/// `U.bars`: five equal buckets with the prototype tones — buckets 3–5 use
/// `--teal-l`, bucket 5 uses `--amber` — plus the `r-axis` labels.
class _BucketBars extends StatelessWidget {
  const _BucketBars({required this.heights});

  /// Percent heights (`round(b / maxB * 86) + 6`), 0..92.
  final List<int> heights;

  static const List<String> _labels = <String>[
    '0–20%',
    '21–40%',
    '41–60%',
    '61–80%',
    '81–100%',
  ];
  static const List<int> _hi = <int>[2, 3, 4];
  static const List<int> _warm = <int>[4];
  static const Color _soft = Color(0xFFBFE1EF);

  @override
  Widget build(BuildContext context) {
    final reduced = RaqimMotion.reduced(context);
    final axisStyle = RaqimType.styleOf(
      RaqimType.micro,
      color: AppColors.textMuted,
    ).copyWith(fontWeight: FontWeight.w700);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 92,
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              textDirection: TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < heights.length; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  Expanded(
                    child: _BucketBar(
                      heightFraction: heights[i] / 100,
                      color: _warm.contains(i)
                          ? AppColors.amber
                          : _hi.contains(i)
                          ? AppColors.tealLight
                          : _soft,
                      animate: !reduced,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          textDirection: TextDirection.ltr,
          children: [
            for (var i = 0; i < _labels.length; i++)
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: i == 0
                      ? Alignment.centerLeft
                      : i == _labels.length - 1
                      ? Alignment.centerRight
                      : Alignment.center,
                  child: Text(_labels[i], maxLines: 1, style: axisStyle),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// One growing bucket bar (`r-bars i`): 8/8/4 radius, grows from the bottom
/// over 780ms on [RaqimMotion.soft]; static when motion is reduced.
class _BucketBar extends StatelessWidget {
  const _BucketBar({
    required this.heightFraction,
    required this.color,
    required this.animate,
  });

  final double heightFraction;
  final Color color;
  final bool animate;

  /// The flex container is 86 high (92 minus the 6 top padding); CSS heights
  /// are percentages of that content box.
  static const double _maxHeight = 86;

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: color,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(8),
        bottom: Radius.circular(4),
      ),
    );
    Widget sized(double factor) => Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        height: _maxHeight * heightFraction * factor,
        width: double.infinity,
        child: DecoratedBox(decoration: decoration),
      ),
    );
    if (!animate) return sized(1);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 780),
      curve: RaqimMotion.soft,
      builder: (context, t, _) => sized(t),
    );
  }
}

/// `.r-btn.r-btn--green.block`: 52 high, squircle 25.2, `--fab` fill, white
/// 19px plus icon and 15 w800 label; scales to 0.955 on press.
class _AddSubmissionButton extends StatefulWidget {
  const _AddSubmissionButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_AddSubmissionButton> createState() => _AddSubmissionButtonState();
}

class _AddSubmissionButtonState extends State<_AddSubmissionButton> {
  static const Duration _pressDuration = Duration(milliseconds: 90);

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final duration = RaqimMotion.reduced(context)
        ? Duration.zero
        : _pressDuration;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onPressed,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.955 : 1,
        duration: duration,
        curve: RaqimMotion.spring,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          decoration: ShapeDecoration(
            color: AppColors.greenFab,
            shape: RaqimRadii.squircle(25.2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const RaqimIcon(
                RaqimIcons.plus,
                size: 19,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'إضافة / تحديث تقديم',
                    maxLines: 1,
                    style: RaqimType.styleOf(
                      RaqimType.button,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `r-btn.r-btn--sm`: 42 high, squircle 22.4, `--cta` fill, 16px plus icon.
class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.iconName,
    required this.onPressed,
  });

  final String label;
  final String iconName;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: ShapeDecoration(
          color: AppColors.cta,
          shape: RaqimRadii.squircle(22.4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RaqimIcon(iconName, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: RaqimType.styleOf(
                    RaqimType.buttonSm,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `U.empty`: `read-rug` character (bob), title, description and CTA.
class _EmptySubmissions extends StatelessWidget {
  const _EmptySubmissions({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const RaqimCharacter(
            pose: RaqimPose.readRug,
            size: 128,
            motion: RaqimCharacterMotion.bob,
          ),
          const SizedBox(height: 4),
          Text(
            'لا تقديمات بعد',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.bodyLg,
              color: AppColors.textPrimary,
            ).copyWith(fontWeight: FontWeight.w800, height: 1.5),
          ),
          const SizedBox(height: 3),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Text(
              'أضف أول تقديم؛ يُسمح بتقديم واحد لكل طالب ويُحدَّث عند إعادة الإدخال (upsert).',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w500, height: 1.7),
            ),
          ),
          const SizedBox(height: 12),
          _SmallButton(
            label: 'إضافة تقديم',
            iconName: RaqimIcons.plus,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

/// `.r-status`: 28 high, squircle 16.8, 13px icon + 12 w800 label.
class _ExamStatus extends StatelessWidget {
  const _ExamStatus({required this.passed});

  final bool passed;

  @override
  Widget build(BuildContext context) {
    final fg = passed ? AppColors.greenDeep : AppColors.danger;
    return Container(
      height: 28,
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 1),
      decoration: ShapeDecoration(
        color: passed ? AppColors.greenTint : AppColors.dangerTint,
        shape: RaqimRadii.squircle(16.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RaqimIcon(
            passed ? RaqimIcons.checkCircle : RaqimIcons.close,
            size: 13,
            color: fg,
          ),
          const SizedBox(width: 5),
          Text(
            passed ? 'ناجح' : 'راسب',
            maxLines: 1,
            style: RaqimType.styleOf(
              RaqimType.label,
              color: fg,
            ).copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// `.r-banner` (teal tint, squircle 25.2, 30px paper icon tile) with the
/// prototype points rule filled from the exam row.
class _PointsRuleBanner extends StatelessWidget {
  const _PointsRuleBanner({required this.detail});

  final AdminExamDetail detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: ShapeDecoration(
        color: AppColors.tealTint,
        shape: RaqimRadii.squircle(25.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.paper,
              shape: RaqimRadii.squircle(16.8),
            ),
            child: const RaqimIcon(
              RaqimIcons.info,
              size: 16,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'قاعدة النقاط',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  'ناجح: round(${detail.points} × العلامة ÷ ${detail.maxMark}) · '
                  'راسب: 0. نتيجة المادة = أعلى اختبار نهائي %، والمعدل العام = '
                  'متوسط المواد.',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w500, height: 1.65),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Exam editor: identity + grading fields, save and (danger) delete.
class _ExamEditorCard extends StatefulWidget {
  const _ExamEditorCard({
    super.key,
    required this.detail,
    required this.subjects,
    required this.onSaved,
    required this.onDeleted,
  });

  final AdminExamDetail detail;
  final List<AdminContentItem> subjects;
  final VoidCallback onSaved;
  final VoidCallback onDeleted;

  @override
  State<_ExamEditorCard> createState() => _ExamEditorCardState();
}

class _ExamEditorCardState extends State<_ExamEditorCard> {
  late String _subject = widget.detail.subjectName;
  late final _maxMark = TextEditingController(text: '${widget.detail.maxMark}');
  late final _minSuccess = TextEditingController(
    text: '${widget.detail.minSuccessMark}',
  );
  late final _points = TextEditingController(text: '${widget.detail.points}');
  late String _type = widget.detail.type;
  String _error = '';

  @override
  void dispose() {
    _maxMark.dispose();
    _minSuccess.dispose();
    _points.dispose();
    super.dispose();
  }

  String _subjectLabel(String name) {
    for (final s in widget.subjects) {
      if (s.name == name) {
        final level = (s.levelName ?? '').trim();
        return level.isEmpty ? name : '$level · $name';
      }
    }
    return name;
  }

  bool get _hasLeveledSubjects =>
      widget.subjects.any((s) => (s.levelName ?? '').trim().isNotEmpty);

  Widget _subjectPicker(BuildContext context) {
    if (!_hasLeveledSubjects) {
      return SearchPickerField<String>(
        label: 'اختر المادة',
        items: {
          ...widget.subjects.map((s) => s.name),
          widget.detail.subjectName,
        }.toList(),
        titleBuilder: (name) => name,
        subtitleBuilder: null,
        value: _subject.isEmpty ? null : _subject,
        onChanged: (name) => setState(() => _subject = name),
      );
    }
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final selected = _subject.isEmpty ? null : _subject;
    return InkWell(
      key: const Key('exam-subject-picker'),
      borderRadius: BorderRadius.circular(tokens.radiusSmall),
      onTap: _openSubjectPicker,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: tokens.surfaceSubtle,
          borderRadius: BorderRadius.circular(tokens.radiusSmall),
          border: Border.all(color: tokens.borderStructural),
        ),
        child: Row(
          children: [
            Icon(Icons.manage_search, size: 20, color: tokens.brandText),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                selected == null ? 'اختر المادة' : _subjectLabel(selected),
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: selected == null
                      ? tokens.textMuted
                      : tokens.textPrimary,
                  fontWeight: selected == null
                      ? FontWeight.w400
                      : FontWeight.w700,
                ),
              ),
            ),
            Icon(Icons.arrow_drop_down, color: tokens.textMuted),
          ],
        ),
      ),
    );
  }

  Future<void> _openSubjectPicker() async {
    final items = [...widget.subjects];
    if (!items.any((s) => s.name == widget.detail.subjectName)) {
      items.add(AdminContentItem(id: 0, name: widget.detail.subjectName));
    }
    final picked = await showAppSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _GroupedSubjectPickerSheet(
        subjects: items,
        current: _subject.isEmpty ? null : _subject,
      ),
    );
    if (picked != null && mounted) setState(() => _subject = picked);
  }

  Future<void> _save() async {
    final subject = _subject.trim();
    final maxMark = int.tryParse(_maxMark.text.trim());
    final minSuccess = int.tryParse(_minSuccess.text.trim());
    final points = int.tryParse(_points.text.trim());
    if (subject.isEmpty) {
      setState(() => _error = 'اختر المادة أولًا');
      return;
    }
    if (maxMark == null || maxMark <= 0) {
      setState(() => _error = 'أدخل درجة قصوى صحيحة');
      return;
    }
    if (minSuccess == null || minSuccess < 0 || minSuccess > maxMark) {
      setState(() => _error = 'درجة النجاح يجب أن تكون بين 0 والدرجة القصوى');
      return;
    }
    setState(() => _error = '');
    await AdminRepositoryScope.of(context).updateExam(
      widget.detail.id,
      subjectName: subject,
      type: _type,
      maxMark: maxMark,
      minSuccessMark: minSuccess,
      points: points ?? widget.detail.points,
    );
    if (!mounted) return;
    widget.onSaved();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الامتحان'),
        content: const Text(
          'سيُحذف الامتحان مع كل تقديماته. هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await AdminRepositoryScope.of(context).deleteExam(widget.detail.id);
    if (!mounted) return;
    widget.onDeleted();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            icon: Icons.tune_outlined,
            title: 'بيانات الامتحان',
          ),
          const SizedBox(height: 10),
          // Subject: picked from the mosque subjects (never free text).
          _subjectPicker(context),
          const SizedBox(height: 10),
          Text(
            'النوع',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
          ),
          const SizedBox(height: 6),
          IconToggleGroup<String>(
            value: _type,
            onChanged: (v) => setState(() => _type = v),
            options: const [
              IconToggleOption(
                value: 'oral',
                icon: Icons.record_voice_over_outlined,
                label: 'شفهي',
              ),
              IconToggleOption(
                value: 'writtenProbe',
                icon: Icons.description_outlined,
                label: 'سبر كتابي',
              ),
              IconToggleOption(
                value: 'final',
                icon: Icons.emoji_events_outlined,
                label: 'اختبار نهائي',
                color: AppColors.amber,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _maxMark,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الدرجة القصوى'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _minSuccess,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'درجة النجاح'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _points,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'النقاط'),
          ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _error,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: tokens.dangerText,
              ),
            ),
          ],
          const SizedBox(height: 14),
          AppButton(label: 'حفظ التعديلات', onPressed: _save),
          const SizedBox(height: 8),
          AppButton(
            label: 'حذف الامتحان',
            variant: AppButtonVariant.dangerOutline,
            icon: Icons.delete_outline,
            onPressed: _delete,
          ),
        ],
      ),
    );
  }
}

/// Subject picker that groups subjects under their level titles and labels
/// each subject «المستوى · المادة» when it belongs to a level.
class _GroupedSubjectPickerSheet extends StatefulWidget {
  const _GroupedSubjectPickerSheet({
    required this.subjects,
    required this.current,
  });

  final List<AdminContentItem> subjects;
  final String? current;

  @override
  State<_GroupedSubjectPickerSheet> createState() =>
      _GroupedSubjectPickerSheetState();
}

class _GroupedSubjectPickerSheetState
    extends State<_GroupedSubjectPickerSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _label(AdminContentItem s) {
    final level = (s.levelName ?? '').trim();
    return level.isEmpty ? s.name : '$level · ${s.name}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final q = _search.text.trim().toLowerCase();
    final results = q.isEmpty
        ? widget.subjects
        : widget.subjects
              .where(
                (s) =>
                    s.name.toLowerCase().contains(q) ||
                    (s.levelName ?? '').toLowerCase().contains(q),
              )
              .toList();
    final groups = <({String title, List<AdminContentItem> items})>[];
    final byLevelId = <int, int>{};
    final ungrouped = <AdminContentItem>[];
    for (final s in results) {
      final level = (s.levelName ?? '').trim();
      if (s.levelId == null || level.isEmpty) {
        ungrouped.add(s);
        continue;
      }
      final index = byLevelId[s.levelId!];
      if (index == null) {
        byLevelId[s.levelId!] = groups.length;
        groups.add((title: level, items: [s]));
      } else {
        groups[index].items.add(s);
      }
    }
    if (ungrouped.isNotEmpty) {
      groups.add((title: 'بدون مستوى', items: ungrouped));
    }
    final rows = <Widget>[];
    for (final group in groups) {
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Text(
            group.title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: tokens.textMuted,
            ),
          ),
        ),
      );
      for (final subject in group.items) {
        final selected = subject.name == widget.current;
        rows.add(
          ListTile(
            key: ValueKey('exam-subject-option-${subject.name}'),
            selected: selected,
            title: Text(_label(subject)),
            trailing: selected
                ? const Icon(Icons.check_circle, color: AppColors.brand)
                : Icon(Icons.chevron_left, color: tokens.borderStructural),
            onTap: () => Navigator.of(context).pop(subject.name),
          ),
        );
      }
    }
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      builder: (context, controller) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: TextField(
              controller: _search,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'بحث في اختر المادة',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? const Center(child: Text('لا عناصر'))
                : ListView(controller: controller, children: rows),
          ),
        ],
      ),
    );
  }
}
