import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../domain/quran_units.dart';

/// Horizontal juz selector (B2 quran map).
class JuzSlider extends StatelessWidget {
  const JuzSlider({super.key, required this.selected, required this.onChanged});

  final int selected; // 1..30
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemCount: 30,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final juz = index + 1;
          final isSelected = juz == selected;
          return GestureDetector(
            onTap: () => onChanged(juz),
            child: AnimatedScale(
              scale: isSelected ? 1.0 : 0.9,
              duration: RaqimMotion.duration(context, RaqimMotion.fadePop),
              curve: RaqimMotion.spring,
              child: Container(
                width: 44,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: isSelected ? AppColors.teal : AppColors.soft,
                  shape: RaqimRadii.squircle(
                    RaqimRadii.r1,
                    side: BorderSide(
                      color: isSelected
                          ? AppColors.teal
                          : AppColors.borderStructural,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                ),
                child: Text(
                  '$juz',
                  textDirection: TextDirection.ltr,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: isSelected
                        ? RaqimSurface.teal.on
                        : AppColors.textSecondary,
                  ).copyWith(fontFeatures: RaqimType.tabularFigures),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One Quran page cell (square, R10 squircle): filled by state — memorized,
/// in progress, or not started — with a battery bar for partial unit mastery.
class PageGridCell extends StatelessWidget {
  const PageGridCell({
    super.key,
    required this.page,
    this.rating,
    this.progress = 0,
    this.onTap,
  });

  final int page;
  final int? rating; // 1..3 (latest unit rating)
  final double progress; // 0..1 units done on this page
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rated = rating != null;
    final p = progress.clamp(0.0, 1.0);
    final partial = !rated && p > 0;

    final Color fill;
    final Color content;
    final Color accent;
    if (rating != null && rating! >= 3) {
      fill = AppColors.greenDeep;
      content = RaqimSurface.greenDeep.on;
      accent = RaqimSurface.greenDeep.on;
    } else if (rating == 2) {
      fill = AppColors.greenTint;
      content = AppColors.greenDeep;
      accent = AppColors.greenDeep;
    } else if (rating == 1 || partial) {
      fill = AppColors.amberTint;
      content = AppColors.rewardText;
      accent = AppColors.rewardText;
    } else {
      fill = AppColors.soft;
      content = AppColors.textSecondary;
      accent = AppColors.borderStructural;
    }
    final border = rated || partial ? fill : AppColors.borderStructural;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: ShapeDecoration(
          color: fill,
          shape: RaqimRadii.squircle(
            RaqimRadii.r1,
            side: BorderSide(color: border, width: 1),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Battery-style fill from the bottom.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 4,
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: p,
                child: Container(height: 4, color: accent),
              ),
            ),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$page',
                      maxLines: 1,
                      textDirection: TextDirection.ltr,
                      style: RaqimType.styleOf(
                        RaqimType.label,
                        color: content,
                      ).copyWith(fontFeatures: RaqimType.tabularFigures),
                    ),
                    if (rated && rating! >= 3)
                      Icon(
                        Icons.star,
                        size: 10,
                        color: RaqimSurface.greenDeep.on,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Quran grid: always 7 columns; cells stay square and the grid height grows
/// only by the page count (3 rows for juz 1–29, 4 rows for juz 30).
class QuranGrid extends StatelessWidget {
  const QuranGrid({
    super.key,
    required this.juz,
    required this.pageStatus,
    this.columns = 7,
    this.onPageTap,
  });

  final int juz;
  final Map<int, ({int? rating, double progress})> pageStatus;
  final int columns;

  /// Called when a page cell is tapped (e.g. show its tasmi' details).
  final ValueChanged<int>? onPageTap;

  static const double spacing = 8;

  static int startPageOf(int juz) => juzStartPage(juz);

  static int pageCountOf(int juz) => juzPageCount(juz);

  static int rowsFor(int juz, {int columns = 7}) =>
      (pageCountOf(juz) / columns).ceil();

  /// Height that keeps every cell square for a given available width.
  static double heightFor(int juz, double width, {int columns = 7}) {
    final side = (width - spacing * (columns - 1)) / columns;
    final rows = rowsFor(juz, columns: columns);
    return side * rows + spacing * (rows - 1);
  }

  @override
  Widget build(BuildContext context) {
    final start = startPageOf(juz);
    final count = pageCountOf(juz);
    final pages = [for (var i = 0; i < count; i++) start + i];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final side = (width - spacing * (columns - 1)) / columns;
        if (side <= 0) return const SizedBox.shrink();
        final rows = (pages.length / columns).ceil();
        return SizedBox(
          height: side * rows + spacing * (rows - 1),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              mainAxisExtent: side,
            ),
            itemCount: pages.length,
            itemBuilder: (context, index) {
              final page = pages[index];
              final status = pageStatus[page];
              return PageGridCell(
                page: page,
                rating: status?.rating,
                progress: status?.progress ?? 0,
                onTap: onPageTap == null ? null : () => onPageTap!(page),
              );
            },
          ),
        );
      },
    );
  }
}
