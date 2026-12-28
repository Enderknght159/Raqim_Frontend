import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/progress_bar.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/mode_switcher.dart';
import '../../domain/models/student_models.dart';
import '../../domain/quran_units.dart';
import '../../domain/student_stats.dart';
import '../student_navigation.dart';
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
  Future<StudentProfileModel>? _profile;
  Future<_QuranCoverData>? _cover;
  int _coverRevision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_memorizations != null) return;
    final repo = StudentRepositoryScope.of(context);
    _memorizations = SectionMemo(repo.allMemorizations);
    _certificates = SectionMemo(repo.certificates);
    _profile = repo.profile();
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

  /// Cover chips: memorized pages + tested juz, reusing the same memos.
  Future<_QuranCoverData> _loadCover() async {
    final memorizations = await _memorizations!(_revision);
    final certs = await _certificates!(_revision).then<List<Certificate>>(
      (certs) => certs,
      onError: (Object _, StackTrace _) => const <Certificate>[],
    );
    return (
      pages: {for (final m in memorizations) m.page}.length,
      testedJuz: _testedJuz(certs).length,
    );
  }

  Future<_QuranCoverData> _coverData() {
    final cached = _cover;
    if (cached != null && _coverRevision == _revision) return cached;
    _coverRevision = _revision;
    return _cover = _loadCover();
  }

  @override
  Widget build(BuildContext context) {
    final repo = StudentRepositoryScope.of(context);
    final compact = ResponsiveScope.of(context).isCompact;
    return RaqimCoverScaffold(
      coverHeight: 260,
      backdrop: RaqimBackdropVariant.green,
      title: 'القرآن',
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
              onTap: () => context.push('/my-progress/profile'),
            );
          },
        ),
      ],
      cover: _QuranCover(data: _coverData()),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 0,
            child: AsyncSection<QuranStats>(
              cacheKey: 'student-quran-stats',
              cacheTtl: const Duration(seconds: 15),
              revision: _revision,
              load: repo.quranStats,
              skeleton: const _StatsSkeleton(),
              builder: (context, stats) => _StatsSection(stats: stats),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: RaqimReveal(
              index: 1,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    icon: Icons.map_outlined,
                    title: 'خريطة الحفظ',
                  ),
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
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: RaqimReveal(
              index: 2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                    builder: (context, certs) => _CertificatesCard(
                      certs: certs,
                      testedJuz: _testedJuz(certs),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: RaqimReveal(
              index: 3,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    icon: Icons.history,
                    title: 'سجل التسميع',
                  ),
                  const SizedBox(height: 10),
                  AsyncSection<List<Memorization>>(
                    cacheKey: 'student-quran-tasmi',
                    cacheTtl: const Duration(seconds: 15),
                    revision: _revision,
                    delay: const Duration(milliseconds: 140),
                    load: () => _memorizations!(_revision),
                    skeleton: const SectionSkeleton(height: 60, lines: 1),
                    builder: (context, mems) =>
                        _TasmiCard(memorizations: mems),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
      onRefresh: _refresh,
      bottomBar: compact ? const StudentDock(selectedIndex: 1) : null,
    );
  }
}

// ── Cover (prototype b4-quran) ────────────────────────────────────────────

typedef _QuranCoverData = ({int pages, int testedJuz});
typedef _CoverChipData = ({String label, String icon});

const String _coverTitle = 'القرآن الكريم';
const String _coverHighlight = 'الكريم';
const String _coverKicker = 'رحلتك مع كتاب الله';
const String _coverSubtitle = 'كل صفحة تُسمّعها تقرّبك من الختم — تابع خريطتك.';

enum _CoverTier { full, medium, compact }

/// Cover stack: greeting + chips inside [RaqimCoverBody], with the reading
/// character anchored at the bottom-start (`.cv-char`).
class _QuranCover extends StatelessWidget {
  const _QuranCover({required this.data});

  final Future<_QuranCoverData> data;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        // Same padding as RaqimCoverBody (18, topInset + 74, 18, 30) but
        // stretched to the whole cover so LayoutBuilder gets a bounded box.
        // The inner view never scrolls; it only clips if the system text
        // scale outgrows every tier.
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: FutureBuilder<_QuranCoverData>(
                  future: data,
                  builder: (context, snapshot) {
                    final chips = _coverChips(snapshot.data);
                    final tier = _coverTier(context, constraints, chips);
                    return _QuranCoverContent(tier: tier, chips: chips);
                  },
                ),
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.readStand,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم تقرأ',
        ),
      ],
    );
  }
}

List<_CoverChipData> _coverChips(_QuranCoverData? data) {
  if (data == null) return const <_CoverChipData>[];
  return <_CoverChipData>[
    (
      label: 'أجزاء مختبرة: ${data.testedJuz} من 30',
      icon: RaqimIcons.checkCircle,
    ),
    (label: '${data.pages} صفحة محفوظة', icon: RaqimIcons.page),
  ];
}

Size _measureText(
  BuildContext context,
  String text,
  TextStyle style, {
  double maxWidth = double.infinity,
  int maxLines = 1,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: maxLines,
  )..layout(maxWidth: maxWidth);
  final size = Size(painter.width, painter.height);
  painter.dispose();
  return size;
}

/// Picks how much of the prototype cover fits in the height left below the
/// top inset: full (kicker + title + subtitle + chips), medium (no subtitle)
/// or compact (one title line + one chip).
_CoverTier _coverTier(
  BuildContext context,
  BoxConstraints constraints,
  List<_CoverChipData> chips,
) {
  final width = constraints.maxWidth;
  final height = constraints.maxHeight;
  final scaler = MediaQuery.textScalerOf(context);
  final narrow =
      MediaQuery.sizeOf(context).width < 360 || scaler.scale(10) > 11.5;
  if (narrow) return _CoverTier.compact;

  final kicker = _measureText(
    context,
    _coverKicker,
    RaqimType.styleOf(RaqimType.label, color: Colors.white),
  );
  final title = _measureText(
    context,
    _coverTitle,
    RaqimType.styleOf(
      RaqimType.h1,
      color: Colors.white,
    ).copyWith(fontWeight: FontWeight.w800),
  );
  // The hello title has no maxLines; switch to the FittedBox title instead of
  // letting it wrap under the chips.
  if (title.width > width) return _CoverTier.compact;

  final subtitle = _measureText(
    context,
    _coverSubtitle,
    RaqimType.styleOf(
      RaqimType.bodySm,
      color: Colors.white,
    ).copyWith(fontWeight: FontWeight.w500),
    maxWidth: 220,
    maxLines: 2,
  );
  final chipStyle = RaqimType.styleOf(
    RaqimType.caption,
    color: Colors.white,
  ).copyWith(fontWeight: FontWeight.w800);
  var rows = 1;
  var used = 0.0;
  for (final c in chips) {
    // Padding 20 + icon 13 + gap 5, as in RaqimCoverChip.
    final chipWidth = _measureText(context, c.label, chipStyle).width + 38;
    if (used > 0 && used + 6 + chipWidth > width) {
      rows++;
      used = chipWidth;
    } else {
      used += (used > 0 ? 6 : 0) + chipWidth;
    }
  }
  final chipsHeight = chips.isEmpty ? 0.0 : 10 + rows * 30 + (rows - 1) * 6;
  final fullHeight = kicker.height + 2 + title.height + 3 + subtitle.height;
  final mediumHeight = kicker.height + 2 + title.height;
  const slack = 10.0;

  if (height >= fullHeight + chipsHeight + slack) return _CoverTier.full;
  if (height >= mediumHeight + chipsHeight + slack) return _CoverTier.medium;
  return _CoverTier.compact;
}

class _QuranCoverContent extends StatelessWidget {
  const _QuranCoverContent({required this.tier, required this.chips});

  final _CoverTier tier;
  final List<_CoverChipData> chips;

  @override
  Widget build(BuildContext context) {
    Widget chip(_CoverChipData c) =>
        RaqimCoverChip(label: c.label, iconName: c.icon);

    if (tier == _CoverTier.compact) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: const RaqimCoverHello(
              title: _coverTitle,
              highlight: _coverHighlight,
            ),
          ),
          if (chips.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: chip(chips.first),
            ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RaqimCoverHello(
          title: _coverTitle,
          highlight: _coverHighlight,
          kicker: _coverKicker,
          kickerIcon: RaqimIcons.book,
          subtitle: tier == _CoverTier.full ? _coverSubtitle : null,
        ),
        if (chips.isNotEmpty)
          RaqimCoverChips(children: [for (final c in chips) chip(c)]),
      ],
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
