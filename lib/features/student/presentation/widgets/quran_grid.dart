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
///
/// Haraka `qcells`:
/// - battery bar width follows the completed-units ratio and eases over
///   [batteryDuration] (440 ms);
/// - tapping pulses the cell to [pulseScale] (1.15×) and back over
///   [pulseDuration] (460 ms, `popBox` spring) before calling [onTap].
/// Under [RaqimMotion.reduced] the bar jumps to its value and the pulse is
/// skipped (no controller or ticker).
class PageGridCell extends StatefulWidget {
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

  /// Peak scale of the tap pulse (`الخلية تنبض 1.15×`).
  static const double pulseScale = 1.15;

  /// Tap pulse duration (`hd-pop` / `popBox` 460 ms).
  static const Duration pulseDuration = Duration(milliseconds: 460);

  /// Battery bar width transition (`عرض ثابت 440ms`).
  static const Duration batteryDuration = Duration(milliseconds: 440);

  @override
  State<PageGridCell> createState() => _PageGridCellState();
}

class _PageGridCellState extends State<PageGridCell>
    with SingleTickerProviderStateMixin {
  static final Animatable<double> _pulseTween = TweenSequence<double>([
    TweenSequenceItem<double>(
      tween: Tween<double>(
        begin: 1,
        end: PageGridCell.pulseScale,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 45,
    ),
    TweenSequenceItem<double>(
      tween: Tween<double>(
        begin: PageGridCell.pulseScale,
        end: 1,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 55,
    ),
  ]);

  AnimationController? _pulse;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _pulse?.stop();
    } else if (_pulse == null || wasReduced) {
      _pulse ??= AnimationController(
        vsync: this,
        duration: PageGridCell.pulseDuration,
      );
    }
  }

  @override
  void dispose() {
    _pulse?.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (!_reduced) {
      _pulse?.forward(from: 0);
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final rated = widget.rating != null;
    final p = widget.progress.clamp(0.0, 1.0);
    final partial = !rated && p > 0;

    final Color fill;
    final Color content;
    final Color accent;
    if (widget.rating != null && widget.rating! >= 3) {
      fill = AppColors.greenDeep;
      content = RaqimSurface.greenDeep.on;
      accent = RaqimSurface.greenDeep.on;
    } else if (widget.rating == 2) {
      fill = AppColors.greenTint;
      content = AppColors.greenDeep;
      accent = AppColors.greenDeep;
    } else if (widget.rating == 1 || partial) {
      fill = AppColors.amberTint;
      content = AppColors.rewardText;
      accent = AppColors.rewardText;
    } else {
      fill = AppColors.soft;
      content = AppColors.textSecondary;
      accent = AppColors.borderStructural;
    }
    final border = rated || partial ? fill : AppColors.borderStructural;

    final bar = Container(height: 4, color: accent);
    final batteryKey = ValueKey('quran-cell-battery-${widget.page}');
    final battery = _reduced
        ? Transform.scale(
            key: batteryKey,
            scaleX: p,
            alignment: AlignmentDirectional.centerStart,
            child: bar,
          )
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(end: p),
            duration: PageGridCell.batteryDuration,
            curve: RaqimMotion.out,
            builder: (context, value, child) => Transform.scale(
              key: batteryKey,
              scaleX: value,
              alignment: AlignmentDirectional.centerStart,
              child: child,
            ),
            child: bar,
          );

    Widget cell = Container(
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
          Positioned(left: 0, right: 0, bottom: 0, height: 4, child: battery),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${widget.page}',
                    maxLines: 1,
                    textDirection: TextDirection.ltr,
                    style: RaqimType.styleOf(
                      RaqimType.label,
                      color: content,
                    ).copyWith(fontFeatures: RaqimType.tabularFigures),
                  ),
                  if (rated && widget.rating! >= 3)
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
    );

    final pulse = _pulse;
    if (!_reduced && pulse != null) {
      cell = AnimatedBuilder(
        animation: pulse,
        child: cell,
        builder: (context, child) => Transform.scale(
          key: ValueKey('quran-cell-pulse-${widget.page}'),
          scale: _pulseTween.transform(pulse.value),
          child: child,
        ),
      );
    }

    return GestureDetector(
      onTap: widget.onTap == null ? null : _handleTap,
      child: cell,
    );
  }
}

/// Haraka `qcells` entrance: each map cell fades in while scaling
/// `.7 → 1` and rising `8px → 0` over [QuranGrid.cellEnter] (380 ms) on
/// [RaqimMotion.spring], staggered by [QuranGrid.cellStagger] (22 ms) per
/// index (capped at index 12). Under [RaqimMotion.reduced] the cell renders
/// at its final frame immediately with no controller or ticker.
class _CellEntrance extends StatefulWidget {
  const _CellEntrance({
    required this.page,
    required this.index,
    required this.child,
  });

  final int page;
  final int index;
  final Widget child;

  @override
  State<_CellEntrance> createState() => _CellEntranceState();
}

class _CellEntranceState extends State<_CellEntrance>
    with SingleTickerProviderStateMixin {
  static const double _fromScale = 0.7;
  static const double _rise = 8;

  AnimationController? _controller;
  bool _reduced = false;

  Duration get _delay => QuranGrid.cellStagger * widget.index.clamp(0, 12);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _controller?.stop();
    } else if (_controller == null || wasReduced) {
      _play();
    }
  }

  void _play() {
    final total = _delay + QuranGrid.cellEnter;
    final controller = _controller ??= AnimationController(vsync: this);
    controller.duration = total;
    controller.value = 0;
    controller.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_reduced || controller == null) return widget.child;
    final totalUs = (_delay + QuranGrid.cellEnter).inMicroseconds;
    final delayUs = _delay.inMicroseconds;
    final enterUs = QuranGrid.cellEnter.inMicroseconds;
    return AnimatedBuilder(
      animation: controller,
      child: widget.child,
      builder: (context, child) {
        final local = enterUs <= 0
            ? 1.0
            : ((controller.value * totalUs - delayUs) / enterUs)
                  .clamp(0.0, 1.0)
                  .toDouble();
        final t = RaqimMotion.spring.transform(local);
        return Opacity(
          opacity: local,
          child: Transform.translate(
            offset: Offset(0, _rise * (1 - t)),
            child: Transform.scale(
              key: ValueKey('quran-cell-enter-${widget.page}'),
              scale: _fromScale + (1 - _fromScale) * t,
              child: child,
            ),
          ),
        );
      },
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

  /// Haraka `qcells` entrance stagger per cell (22 ms, capped at index 12).
  static const Duration cellStagger = Duration(milliseconds: 22);

  /// Haraka `qcells` entrance duration (`scale(.7→1) · 380ms spring`).
  static const Duration cellEnter = Duration(milliseconds: 380);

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
              return _CellEntrance(
                page: page,
                index: index,
                child: PageGridCell(
                  page: page,
                  rating: status?.rating,
                  progress: status?.progress ?? 0,
                  onTap: onPageTap == null ? null : () => onPageTap!(page),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
