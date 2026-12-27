import 'package:flutter/material.dart';

import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/progress_bar.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/models/student_models.dart';
import '../../domain/quran_units.dart';
import '../../domain/student_stats.dart';
import '../student_shell.dart';
import '../widgets/certificates_sheet.dart';
import '../widgets/quran_map.dart';
import '../widgets/rating_stars.dart';
import '../widgets/section_memo.dart';
import '../widgets/tasmi_log_sheet.dart';

/// Juz are considered "tested" when a certificate covers their range.
Set<int> _testedJuz(List<Certificate> certs) {
  final tested = <int>{};
  for (final c in certs) {
    for (var j = c.startJuz; j <= c.endJuz; j++) {
      tested.add(j);
    }
  }
  return tested;
}

typedef _QuranMapData = ({
  List<Memorization> memorizations,
  Set<int> testedJuz,
});

/// B2 — القرآن: stats + map of the whole mushaf (juz-paged) + certificates +
/// tasmi' log.
///
/// The page shell, every section header and the fast cards paint immediately;
/// the stats, the mushaf map, the certificates and the tasmi' log each load in
/// their own [AsyncSection], so a slow map query never hides the rest.
class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  /// Bumped by pull-to-refresh so every section refetches.
  int _revision = 0;

  SectionMemo<List<Memorization>>? _memorizations;
  SectionMemo<List<Certificate>>? _certificates;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_memorizations != null) return;
    final repo = StudentRepositoryScope.of(context);
    _memorizations = SectionMemo(repo.allMemorizations);
    _certificates = SectionMemo(repo.certificates);
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _revision++);
  }

  /// Map + certificates share the certificate request through the memo.
  Future<_QuranMapData> _loadMap() async {
    // A certificates failure must not hide the map: it only drops the
    // «مختبر» overlay, while the certificates card reports its own error.
    // Sequential: the page loads one endpoint at a time.
    final memorizations = await _memorizations!(_revision);
    final certs = await _certificates!(_revision).then<List<Certificate>>(
      (certs) => certs,
      onError: (Object _, StackTrace _) => const <Certificate>[],
    );
    return (memorizations: memorizations, testedJuz: _testedJuz(certs));
  }

  @override
  Widget build(BuildContext context) {
    final repo = StudentRepositoryScope.of(context);
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            AsyncSection<QuranStats>(
              cacheKey: 'student-quran-stats',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              load: repo.quranStats,
              skeleton: const _StatsSkeleton(),
              builder: (context, stats) => _StatsSection(stats: stats),
            ),
            const SizedBox(height: 14),
            const SectionHeader(icon: Icons.map_outlined, title: 'خريطة الحفظ'),
            const SizedBox(height: 8),
            AsyncSection<_QuranMapData>(
              cacheKey: 'student-quran-map',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              delay: const Duration(milliseconds: 60),
              load: _loadMap,
              skeleton: const SectionSkeleton(height: 240, lines: 1),
              builder: (context, data) {
                if (data.memorizations.isEmpty) {
                  return const EmptyState(
                    title: 'ابدأ رحلتك!',
                    icon: Icons.rocket_launch,
                    message: 'لم تسجّل أي صفحات بعد',
                  );
                }
                return QuranMap(
                  memorizations: data.memorizations,
                  testedJuz: data.testedJuz,
                );
              },
            ),
            const SizedBox(height: 16),
            const SectionHeader(
              icon: Icons.emoji_events_outlined,
              title: 'شهادات القرآن',
            ),
            const SizedBox(height: 10),
            AsyncSection<List<Certificate>>(
              cacheKey: 'student-quran-certificates',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              delay: const Duration(milliseconds: 100),
              load: () => _certificates!(_revision),
              skeleton: const SectionSkeleton(height: 84, lines: 2),
              builder: (context, certs) =>
                  _CertificatesCard(certs: certs, testedJuz: _testedJuz(certs)),
            ),
            const SizedBox(height: 16),
            const SectionHeader(icon: Icons.history, title: 'سجل التسميع'),
            const SizedBox(height: 10),
            AsyncSection<List<Memorization>>(
              cacheKey: 'student-quran-tasmi',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              delay: const Duration(milliseconds: 140),
              load: () => _memorizations!(_revision),
              skeleton: const SectionSkeleton(height: 60, lines: 1),
              builder: (context, mems) => _TasmiCard(memorizations: mems),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// ── Shared paper surfaces ─────────────────────────────────────────────────

Widget _paperCard({required Widget child, double padding = 16}) {
  return DecoratedBox(
    decoration: ShapeDecoration(
      color: AppColors.surfaceCard,
      shape: RaqimRadii.squircle(
        20,
        side: const BorderSide(color: AppColors.borderStructural),
      ),
    ),
    child: Padding(padding: EdgeInsets.all(padding), child: child),
  );
}

Widget _iconTile(IconData icon, Color foreground, Color background) {
  return Container(
    width: 36,
    height: 36,
    alignment: Alignment.center,
    decoration: ShapeDecoration(
      color: background,
      shape: RaqimRadii.squircle(12),
    ),
    child: Icon(icon, size: 18, color: foreground),
  );
}

// ── Stats (motivational) ──────────────────────────────────────────────────

class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.stats});

  final QuranStats stats;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Two adjacent cards: khitmah (date is the hero) + monthly rate.
        Row(
          children: [
            Expanded(child: _khatmCard()),
            const SizedBox(width: 10),
            Expanded(child: _rateCard()),
          ],
        ),
        const SizedBox(height: 10),
        // Full-Quran progress bar (the only card about overall completion).
        _paperCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _iconTile(
                    Icons.hourglass_top,
                    AppColors.teal,
                    AppColors.tealTint,
                  ),
                  const SizedBox(width: 8),
                  // Expanded (not Flexible + Spacer): the label takes all the
                  // leftover width instead of half of it, so it is never
                  // ellipsised early on a 390px phone.
                  Expanded(
                    child: Text(
                      'نسبة إتمام الحفظ للقرآن كاملًا',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${stats.percent}%',
                    textDirection: TextDirection.ltr,
                    style: RaqimType.styleOf(
                      RaqimType.title,
                      color: AppColors.greenDeep,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ProgressBar(
                value: stats.percent / 100,
                color: AppColors.greenDeep,
                height: 10,
              ),
              const SizedBox(height: 8),
              Text(
                '${stats.pagesMemorized} من 604 صفحة',
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _khatmCard() {
    return _paperCard(
      padding: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconTile(Icons.flag_outlined, AppColors.teal, AppColors.tealTint),
          const SizedBox(height: 8),
          Text(
            'الختم المتوقع',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              stats.expectedCompletion == null
                  ? '—'
                  : _fmtDate(stats.expectedCompletion!),
              maxLines: 1,
              textDirection: TextDirection.ltr,
              style: RaqimType.styleOf(
                RaqimType.stat,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rateCard() {
    return _paperCard(
      padding: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconTile(Icons.trending_up, AppColors.greenDeep, AppColors.greenTint),
          const SizedBox(height: 8),
          Text(
            'معدل الحفظ',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${stats.monthlyRate}',
                  maxLines: 1,
                  textDirection: TextDirection.ltr,
                  style: RaqimType.styleOf(
                    RaqimType.stat,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    'صفحة/شهر',
                    maxLines: 1,
                    style: RaqimType.styleOf(
                      RaqimType.buttonSm,
                      color: AppColors.textSecondary,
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

class _StatsSkeleton extends StatelessWidget {
  const _StatsSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        Row(
          children: [
            Expanded(child: SectionSkeleton(height: 34, lines: 1)),
            SizedBox(width: 10),
            Expanded(child: SectionSkeleton(height: 34, lines: 1)),
          ],
        ),
        SizedBox(height: 10),
        SectionSkeleton(height: 34, lines: 1),
      ],
    );
  }
}

// ── Certificates ──────────────────────────────────────────────────────────

class _CertificatesCard extends StatelessWidget {
  const _CertificatesCard({required this.certs, required this.testedJuz});

  final List<Certificate> certs;
  final Set<int> testedJuz;

  @override
  Widget build(BuildContext context) {
    final entries = <CertificateEntry>[
      for (final c in certs)
        (
          startJuz: c.startJuz,
          endJuz: c.endJuz,
          mark: c.mark,
          byHeart: c.byHeart,
          date: c.date,
        ),
    ];
    return _paperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (certs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'لا شهادات بعد — ركز على الاختبار القادم',
                style: RaqimType.styleOf(
                  RaqimType.body,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            // Preview: the 3 latest — «عرض الكل» opens the full list.
            for (final c in certs.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    _iconTile(
                      Icons.school_outlined,
                      AppColors.rewardText,
                      AppColors.amberTint,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'الجزء ${c.startJuz} – ${c.endJuz}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.bodySm,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'الدرجة: ${c.mark}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.caption,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(
                      label: c.byHeart ? 'عن ظهر قلب' : 'عن حاضر',
                      color: c.byHeart
                          ? AppColors.greenDeep
                          : AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
          if (certs.isNotEmpty)
            Center(
              child: TextButton(
                onPressed: () => showCertificatesSheet(context, entries),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.greenDeep,
                ),
                child: Text(
                  'عرض الكل (${certs.length})',
                  style: RaqimType.styleOf(
                    RaqimType.buttonSm,
                    color: AppColors.greenDeep,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            'الأجزاء المختبرة: ${testedJuz.length} من 30',
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Tasmi' log ─────────────────────────────────────────────────────────────

class _TasmiCard extends StatelessWidget {
  const _TasmiCard({required this.memorizations});

  final List<Memorization> memorizations;

  @override
  Widget build(BuildContext context) {
    final mems = memorizations;
    final rows = mems
        .map(
          (m) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                // Icon + number: «صفحة» is not repeated on every row.
                Tooltip(
                  message: 'رقم الصفحة',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _iconTile(
                        Icons.auto_stories_outlined,
                        AppColors.greenDeep,
                        AppColors.greenTint,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${m.page}',
                        maxLines: 1,
                        textDirection: TextDirection.ltr,
                        style: RaqimType.styleOf(
                          RaqimType.label,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    quranDisplaySurah(m.page, m.partIndex, m.surah),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                RatingStars(rating: m.rating),
              ],
            ),
          ),
        )
        .toList();
    return _paperCard(
      child: Column(
        children: [
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'لم تسجّل أي صفحات بعد',
                style: RaqimType.styleOf(
                  RaqimType.body,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            for (final r in rows.take(3)) r,
          if (rows.length > 3)
            TextButton(
              onPressed: () => showTasmiLogSheet(context, mems),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.greenDeep,
              ),
              child: Text(
                'عرض المزيد (${rows.length})',
                style: RaqimType.styleOf(
                  RaqimType.buttonSm,
                  color: AppColors.greenDeep,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';
