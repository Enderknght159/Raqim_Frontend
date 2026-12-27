import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/models/student_models.dart';
import '../../domain/quran_units.dart';
import 'quran_grid.dart';
import 'rating_stars.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

/// Latest rating per (page,partIndex); per page rating = max rating,
/// progress = covered parts / total parts.
Map<int, ({int? rating, double progress})> computeQuranPageStatus(
  List<Memorization> memorizations,
) {
  final latest = <String, Memorization>{};
  for (final m in memorizations) {
    final key = '${m.page}:${m.partIndex}';
    final existing = latest[key];
    if (existing == null || m.date.isAfter(existing.date)) latest[key] = m;
  }
  final byPage = <int, List<Memorization>>{};
  for (final m in latest.values) {
    byPage.putIfAbsent(m.page, () => []).add(m);
  }
  return {
    for (final entry in byPage.entries)
      entry.key: (
        rating: entry.value
            .map((m) => m.rating)
            .reduce((a, b) => a > b ? a : b),
        progress:
            (entry.value.length /
                    (entry.value.first.parts <= 0
                        ? 1
                        : entry.value.first.parts))
                .clamp(0.0, 1.0),
      ),
  };
}

/// The student "خريطة الحفظ" map (B2): a juz quick-slider + a horizontally
/// paged 30-juz view (looping from juz 30 back to juz 1). Reused by the
/// student Quran tab and the admin student profile (E7).
class QuranMap extends StatefulWidget {
  const QuranMap({
    super.key,
    required this.memorizations,
    required this.testedJuz,
  });

  final List<Memorization> memorizations;
  final Set<int> testedJuz;

  @override
  State<QuranMap> createState() => _QuranMapState();
}

class _QuranMapState extends State<QuranMap> {
  // A multiple of 30 so `index % 30` always maps to the correct juz — this
  // gives a looping (infinite) page view from juz 30 back to juz 1.
  static const int _basePage = 900;
  static const int _loopCount = 50; // 1500 pages total (50 full cycles).

  late final PageController _controller;
  late int _currentJuz;
  late Map<int, ({int? rating, double progress})> _pageStatus;

  @override
  void initState() {
    super.initState();
    _pageStatus = computeQuranPageStatus(widget.memorizations);
    _currentJuz = _computeInitialJuz();
    _controller = PageController(initialPage: _pageFor(_currentJuz));
  }

  @override
  void didUpdateWidget(QuranMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memorizations != widget.memorizations) {
      _pageStatus = computeQuranPageStatus(widget.memorizations);
    }
  }

  int _computeInitialJuz() {
    if (widget.memorizations.isEmpty) return 30;
    final latestPage = widget.memorizations
        .map((m) => m.page)
        .reduce((a, b) => a > b ? a : b);
    return juzOfPage(latestPage);
  }

  int _pageFor(int juz) => _basePage + (juz - 1);

  void _jumpToJuz(int juz) {
    _controller.animateToPage(
      _pageFor(juz),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Tap on a page cell → its tasmi' details: each unit with the reciter,
  /// date and rating.
  void _showPageTasmi(BuildContext context, int page) {
    final pageMems = widget.memorizations.where((m) => m.page == page).toList();
    // Latest record per unit (page may hold 1–3 units).
    final latest = <int, Memorization>{};
    for (final m in pageMems) {
      final existing = latest[m.partIndex];
      if (existing == null || m.date.isAfter(existing.date)) {
        latest[m.partIndex] = m;
      }
    }
    final units = latest.values.toList()
      ..sort((a, b) => a.partIndex.compareTo(b.partIndex));
    final surahs = quranPageSurahs[page] ?? const <String>[];

    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const RaqimIcon(
                    RaqimIcons.book,
                    size: 22,
                    color: AppColors.greenDeep,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'صفحة $page',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontFeatures: RaqimType.tabularFigures,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  StatusBadge(
                    label: '${units.length} وحدة مسجّلة',
                    color: units.isEmpty
                        ? AppColors.textMuted
                        : AppColors.greenDeep,
                    tone: units.isEmpty
                        ? StatusBadgeTone.neutral
                        : StatusBadgeTone.green,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                surahs.isEmpty
                    ? (units.isEmpty
                          ? '—'
                          : quranSurahOf(page, units.first.partIndex))
                    : surahs.join(' · '),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              if (units.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'لا تسميعات مسجّلة لهذه الصفحة',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                )
              else
                for (final m in units)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: RaqimIcon(
                      RaqimIcons.book,
                      size: 20,
                      color: switch (m.rating) {
                        1 => AppColors.rewardText,
                        2 => AppColors.teal,
                        _ => AppColors.greenDeep,
                      },
                    ),
                    title: Text(
                      'الوحدة ${m.partIndex} — ${quranSurahOf(page, m.partIndex)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'المسمِّع: ${m.reciterName} · ${formatDate(m.date)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    trailing: RatingStars(rating: m.rating),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keep the map at a controlled width so cells never balloon on wide web
    // windows; the remaining space is unused, never stretched.
    const maxWidth = 560.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Quick slider: jump instantly between the 30 juz.
                JuzSlider(selected: _currentJuz, onChanged: _jumpToJuz),
                const SizedBox(height: 10),
                _JuzHeader(
                  juz: _currentJuz,
                  tested: widget.testedJuz.contains(_currentJuz),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth > maxWidth
                        ? maxWidth
                        : constraints.maxWidth;
                    final gridHeight = QuranGrid.heightFor(_currentJuz, width);
                    return AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        height: gridHeight,
                        child: PageView.builder(
                          controller: _controller,
                          itemCount: 30 * _loopCount,
                          onPageChanged: (index) {
                            setState(() => _currentJuz = index % 30 + 1);
                          },
                          itemBuilder: (context, index) {
                            final juz = index % 30 + 1;
                            return QuranGrid(
                              juz: juz,
                              pageStatus: _pageStatus,
                              onPageTap: (page) =>
                                  _showPageTasmi(context, page),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Header of the currently visible juz (number + test status).
class _JuzHeader extends StatelessWidget {
  const _JuzHeader({required this.juz, required this.tested});

  final int juz;
  final bool tested;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: AppColors.tealTint,
              shape: RaqimRadii.squircle(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'الجزء $juz',
                  maxLines: 1,
                  style:
                      RaqimType.styleOf(
                        RaqimType.title,
                        color: AppColors.teal,
                      ).copyWith(
                        fontFeatures: RaqimType.tabularFigures,
                      ),
                ),
              ),
            ),
          ),
        ),
        const Spacer(),
        StatusBadge(
          label: tested ? 'مختبر' : 'غير مختبَر بعد',
          color: tested ? AppColors.greenDeep : AppColors.textMuted,
          tone: tested ? StatusBadgeTone.green : StatusBadgeTone.neutral,
          iconName: tested ? RaqimIcons.checkCircle : null,
        ),
      ],
    );
  }
}
