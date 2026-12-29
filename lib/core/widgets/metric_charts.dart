import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_type.dart';

/// Circular percentage gauge used on summary cards.
///
/// The percentage number is centred inside the ring; the «%» sign is smaller
/// and uses the muted text colour so the value keeps the visual weight.
///
/// The ring sweeps 0 → [percent] over [RaqimMotion.ring] (950 ms) on
/// [RaqimMotion.out] after [RaqimMotion.ringDelay] (120 ms), driven by one
/// controller whose ticker stops at completion. Under [RaqimMotion.reduced]
/// the full value is painted immediately with no controller or ticker.
class PercentDonut extends StatefulWidget {
  const PercentDonut({
    super.key,
    required this.percent,
    this.size = 82,
    this.strokeWidth = 7,
    this.color,
    this.label,
  });

  /// 0–100.
  final double percent;
  final double size;
  final double strokeWidth;
  final Color? color;

  /// Optional caption under the value (kept tiny). Usually null.
  final String? label;

  @override
  State<PercentDonut> createState() => _PercentDonutState();
}

class _PercentDonutState extends State<PercentDonut>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _reduced = false;
  double _from = 0;
  double _to = 0;
  double _delayFraction = 0;

  double get _target {
    final p = widget.percent;
    return (p.isFinite ? p.clamp(0.0, 100.0).toDouble() : 0.0) / 100;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _halt();
    } else if (_controller == null || wasReduced) {
      _restart(from: 0, to: _target, delay: RaqimMotion.ringDelay);
    }
  }

  @override
  void didUpdateWidget(covariant PercentDonut oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.percent == widget.percent) return;
    if (_reduced) {
      _halt();
      return;
    }
    final controller = _controller;
    final current = controller == null ? _target : _sweep(controller.value);
    _restart(from: current, to: _target, delay: Duration.zero);
  }

  void _restart({
    required double from,
    required double to,
    required Duration delay,
  }) {
    _from = from.clamp(0.0, 1.0).toDouble();
    _to = to.clamp(0.0, 1.0).toDouble();
    final total = delay + RaqimMotion.ring;
    final safeTotal = total <= Duration.zero
        ? const Duration(milliseconds: 1)
        : total;
    _delayFraction = total <= Duration.zero
        ? 0
        : (delay.inMicroseconds / total.inMicroseconds).clamp(0.0, 1.0);
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: safeTotal,
    );
    controller.duration = safeTotal;
    controller.value = 0;
    controller.forward();
  }

  double _sweep(double raw) {
    final span = 1 - _delayFraction;
    final local = span <= 0
        ? 1.0
        : ((raw - _delayFraction) / span).clamp(0.0, 1.0).toDouble();
    final eased = RaqimMotion.out.transform(local);
    return (_from + (_to - _from) * eased).clamp(0.0, 1.0).toDouble();
  }

  void _halt() {
    _controller?.stop();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.color ?? AppColors.greenDeep;
    final value = _target * 100;
    final center = Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: EdgeInsets.all(widget.size * 0.16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: value.round().toString(),
                      style: RaqimType.styleOf(
                        RaqimType.h2,
                        color: AppColors.textPrimary,
                      ).copyWith(height: 1),
                    ),
                    TextSpan(
                      text: '%',
                      style: RaqimType.styleOf(
                        RaqimType.caption,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
              ),
              if (widget.label != null)
                Text(
                  widget.label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.micro,
                    color: AppColors.textMuted,
                  ).copyWith(height: 1.1),
                ),
            ],
          ),
        ),
      ),
    );
    final controller = _controller;
    final size = Size.square(widget.size);
    Widget paintFor(double sweep) => CustomPaint(
      size: size,
      painter: _DonutPainter(
        value: sweep,
        color: accent,
        trackColor: AppColors.line2,
        strokeWidth: widget.strokeWidth,
      ),
      child: center,
    );

    final Widget paint;
    if (_reduced || controller == null) {
      paint = paintFor(_target);
    } else {
      paint = AnimatedBuilder(
        animation: controller,
        child: center,
        builder: (context, child) => CustomPaint(
          size: size,
          painter: _DonutPainter(
            value: _sweep(controller.value),
            color: accent,
            trackColor: AppColors.line2,
            strokeWidth: widget.strokeWidth,
          ),
          child: child,
        ),
      );
    }
    return SizedBox(width: widget.size, height: widget.size, child: paint);
  }
}

/// Attendance-specific alias kept for call-site readability.
class AttendanceDonut extends PercentDonut {
  const AttendanceDonut({
    super.key,
    required super.percent,
    super.size,
    super.strokeWidth,
    super.color,
    super.label,
  });
}

/// Prototype `hdBars` column growth (`.6s` on `--e-soft`, `haraka.html`).
const Duration _kBarGrow = Duration(milliseconds: 600);

/// Prototype column stagger between consecutive bars (`50ms`).
const Duration _kBarStagger = Duration(milliseconds: 50);

/// Vertical bar distribution (e.g. exam mark buckets). No text is drawn; the
/// caller supplies accessible labels/tooltips if needed.
///
/// Each bucket grows from the bottom edge via `scaleY` (paint-only, no layout
/// animation) over [_kBarGrow] (600 ms) on [RaqimMotion.soft] after
/// [RaqimMotion.growDelay] (100 ms), plus a [_kBarStagger] (50 ms) stagger per
/// bar. Under [RaqimMotion.reduced] the bars are shown at full height
/// immediately.
class DistributionBars extends StatefulWidget {
  const DistributionBars({
    super.key,
    required this.values,
    this.height = 64,
    this.color,
    this.barWidth = 14,
    this.gap = 8,
    this.stagger = _kBarStagger,
  });

  final List<double> values;
  final double height;
  final Color? color;
  final double barWidth;
  final double gap;

  /// Delay between consecutive bars (defaults to 50 ms, the prototype
  /// `hdBars` stagger; callers may pass e.g. [RaqimMotion.stagger] to opt out).
  final Duration stagger;

  @override
  State<DistributionBars> createState() => _DistributionBarsState();
}

class _DistributionBarsState extends State<DistributionBars>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _reduced = false;

  int get _totalUs {
    final n = widget.values.length;
    final steps = n > 1 ? n - 1 : 0;
    return RaqimMotion.growDelay.inMicroseconds +
        widget.stagger.inMicroseconds * steps +
        _kBarGrow.inMicroseconds;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _halt();
    } else if (_controller == null || wasReduced) {
      _start();
    }
  }

  @override
  void didUpdateWidget(covariant DistributionBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.values, widget.values) ||
        oldWidget.stagger != widget.stagger) {
      if (_reduced) {
        _halt();
      } else {
        _start();
      }
    }
  }

  void _start() {
    final totalUs = _totalUs;
    final safeUs = totalUs <= 0 ? 1 : totalUs;
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: Duration(microseconds: safeUs),
    );
    controller.duration = Duration(microseconds: safeUs);
    controller.value = 0;
    controller.forward();
  }

  void _halt() {
    _controller?.stop();
  }

  double _barScale(double raw, int i) {
    final totalUs = _totalUs;
    final growUs = _kBarGrow.inMicroseconds;
    if (totalUs <= 0 || growUs <= 0) return 1;
    final delayUs =
        RaqimMotion.growDelay.inMicroseconds +
        widget.stagger.inMicroseconds * i;
    final elapsed = raw * totalUs;
    final local = ((elapsed - delayUs) / growUs).clamp(0.0, 1.0).toDouble();
    return RaqimMotion.soft.transform(local);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.color ?? AppColors.greenDeep;
    final values = widget.values;
    if (values.isEmpty) return SizedBox(height: widget.height);
    final maxV = values.reduce(math.max);

    Widget bar(double value) => Container(
      width: widget.barWidth,
      height: maxV <= 0 ? 4 : math.max(4, (value / maxV) * (widget.height - 4)),
      decoration: BoxDecoration(
        color: value <= 0 ? AppColors.line2 : accent,
        borderRadius: BorderRadius.circular(5),
      ),
    );

    final controller = _controller;
    Widget row({AnimationController? progress}) => Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (var i = 0; i < values.length; i++)
          Flexible(
            child: progress == null
                ? bar(values[i])
                : Transform.scale(
                    alignment: Alignment.bottomCenter,
                    scaleY: _barScale(progress.value, i),
                    child: bar(values[i]),
                  ),
          ),
      ],
    );

    if (_reduced || controller == null) {
      return SizedBox(height: widget.height, child: row());
    }
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => row(progress: controller),
      ),
    );
  }
}

/// Reduces a long series to at most [maxPoints] values by averaging contiguous,
/// non-overlapping buckets (`[start, end)` slices that cover the input once).
///
/// `null` means "no data" and is never treated as 0. A bucket whose values are
/// all `null` stays `null`; a mixed bucket averages its non-null values only.
/// The generic parameter keeps plain `List<double>` callers (sparkline) typed
/// as `List<double>` and nullable callers as `List<double?>`.
List<T> downsampleSeries<T extends num?>(List<T> values, int maxPoints) {
  if (values.length <= maxPoints || maxPoints < 2) return values;
  final result = <T>[];
  final total = values.length;
  for (var i = 0; i < maxPoints; i++) {
    final start = i * total ~/ maxPoints;
    final end = (i + 1) * total ~/ maxPoints;
    var sum = 0.0;
    var count = 0;
    for (var j = start; j < end; j++) {
      final value = values[j];
      if (value == null) continue;
      sum += value;
      count++;
    }
    if (count == 0) {
      result.add(null as T);
    } else {
      final avg = sum / count;
      result.add((avg is T ? avg : avg.round()) as T);
    }
  }
  return result;
}

/// Catmull-Rom style cubic path: smooth, rounded segments instead of a
/// polyline. Control points are clamped to [bounds] so the curve never
/// overshoots the chart.
Path smoothPathThrough(
  List<Offset> points, {
  double tension = 0.85,
  Rect? bounds,
}) {
  final path = Path();
  if (points.isEmpty) return path;
  path.moveTo(points.first.dx, points.first.dy);
  if (points.length == 1) return path;
  for (var i = 0; i < points.length - 1; i++) {
    final p0 = i == 0 ? points[0] : points[i - 1];
    final p1 = points[i];
    final p2 = points[i + 1];
    final p3 = i + 2 < points.length ? points[i + 2] : p2;
    var c1 = Offset(
      p1.dx + (p2.dx - p0.dx) / 6 * tension,
      p1.dy + (p2.dy - p0.dy) / 6 * tension,
    );
    var c2 = Offset(
      p2.dx - (p3.dx - p1.dx) / 6 * tension,
      p2.dy - (p3.dy - p1.dy) / 6 * tension,
    );
    if (bounds != null) {
      c1 = Offset(
        c1.dx.clamp(bounds.left, bounds.right),
        c1.dy.clamp(bounds.top, bounds.bottom),
      );
      c2 = Offset(
        c2.dx.clamp(bounds.left, bounds.right),
        c2.dy.clamp(bounds.top, bounds.bottom),
      );
    }
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path;
}

/// Maps series values to offsets inside [chart], oldest → newest left → right.
///
/// `null` entries map to `null` (a gap): they produce no point and never take
/// part in the min/max scale, so a missing session cannot dip the line to 0.
/// All-null or empty series return an all-null list.
List<Offset?> trendPlotPoints(List<double?> values, Rect chart) {
  double? minV;
  double? maxV;
  for (final value in values) {
    if (value == null) continue;
    if (minV == null || value < minV) minV = value;
    if (maxV == null || value > maxV) maxV = value;
  }
  if (minV == null || maxV == null) {
    return List<Offset?>.filled(values.length, null);
  }
  var low = minV;
  var high = maxV;
  if (high == low) {
    // A flat series should read as a centred line, not divide by zero.
    low -= 1;
    high += 1;
  }
  final span = high - low;
  return [
    for (var i = 0; i < values.length; i++)
      if (values[i] == null)
        null
      else
        _trendOffset(
          values[i]!,
          i,
          values.length,
          low,
          span,
          chart,
        ),
  ];
}

Offset _trendOffset(
  double value,
  int index,
  int count,
  double low,
  double span,
  Rect chart,
) {
  final y = chart.bottom - ((value - low) / span) * chart.height;
  if (count == 1) {
    return Offset(chart.center.dx, y.clamp(chart.top, chart.bottom));
  }
  final x = chart.left + chart.width * (index / (count - 1));
  return Offset(x, y.clamp(chart.top, chart.bottom));
}

/// Attendance-over-time line chart with a soft fill and a dot on every point.
/// A single point is still drawn (centred) instead of leaving an empty box.
///
/// `null` entries are gaps: no point is drawn there and the line breaks
/// instead of diving to 0. Only a real `0` draws at zero.
///
/// The line draws left → right over [RaqimMotion.draw] (900 ms) on
/// [RaqimMotion.out] after [RaqimMotion.drawDelay] (160 ms) by extracting a
/// partial path with `PathMetrics.extractPath`; dots and fill appear with it.
/// Under [RaqimMotion.reduced] the full chart is painted immediately with no
/// ticker, and the ticker stops once the draw completes.
class AttendanceTrendChart extends StatefulWidget {
  const AttendanceTrendChart({
    super.key,
    required this.values,
    this.height = 84,
    this.color,
    this.maxPoints = 8,
  });

  final List<double?> values;
  final double height;
  final Color? color;
  final int maxPoints;

  @override
  State<AttendanceTrendChart> createState() => _AttendanceTrendChartState();
}

class _AttendanceTrendChartState extends State<AttendanceTrendChart>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _halt();
    } else if (_controller == null || wasReduced) {
      _start();
    }
  }

  @override
  void didUpdateWidget(covariant AttendanceTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.values, widget.values) ||
        oldWidget.maxPoints != widget.maxPoints) {
      if (_reduced) {
        _halt();
      } else {
        _start();
      }
    }
  }

  void _start() {
    final total = RaqimMotion.drawDelay + RaqimMotion.draw;
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: total,
    );
    controller.duration = total;
    controller.value = 0;
    controller.forward();
  }

  void _halt() {
    _controller?.stop();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.color ?? AppColors.greenDeep;
    final points = downsampleSeries(widget.values, widget.maxPoints);
    final controller = _controller;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: CustomPaint(
        painter: _TrendPainter(
          values: points,
          color: accent,
          gridColor: AppColors.line2,
          emptyColor: AppColors.line3,
          progress: _reduced ? null : controller,
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.value,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double value;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(strokeWidth / 2, strokeWidth / 2) &
        Size(size.width - strokeWidth, size.height - strokeWidth);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);

    if (value <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value.clamp(0, 1), false, arc);
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.value != value ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth;
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.values,
    required this.color,
    required this.gridColor,
    required this.emptyColor,
    this.progress,
  }) : super(repaint: progress);

  final List<double?> values;
  final Color color;
  final Color gridColor;
  final Color emptyColor;

  /// Draw-in controller (`null` → fully drawn, e.g. reduced motion).
  final Animation<double>? progress;

  /// Eased 0..1 line-draw progress.
  double _drawProgress() {
    final p = progress;
    if (p == null) return 1;
    final totalUs =
        (RaqimMotion.drawDelay + RaqimMotion.draw).inMicroseconds;
    final delayUs = RaqimMotion.drawDelay.inMicroseconds;
    final drawUs = RaqimMotion.draw.inMicroseconds;
    if (totalUs <= 0 || drawUs <= 0) return 1;
    final local = ((p.value * totalUs - delayUs) / drawUs)
        .clamp(0.0, 1.0)
        .toDouble();
    return RaqimMotion.out.transform(local);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = _drawProgress();
    final chart = Rect.fromLTWH(2, 4, size.width - 4, size.height - 8);

    // Two faint horizontal guides keep the chart readable without noise.
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = chart.top + chart.height * (i / 2);
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), grid);
    }

    // Contiguous runs of non-null points: each run is its own line segment,
    // so a gap breaks the line instead of bridging or diving to zero.
    final runs = <List<Offset>>[];
    List<Offset>? run;
    for (final point in trendPlotPoints(values, chart)) {
      if (point == null) {
        run = null;
        continue;
      }
      if (run == null) {
        run = <Offset>[];
        runs.add(run);
      }
      run.add(point);
    }

    if (runs.isEmpty) {
      final placeholder = Paint()
        ..color = emptyColor
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(chart.left, chart.center.dy),
        Offset(chart.right, chart.center.dy),
        placeholder,
      );
      return;
    }

    if (t <= 0) return;

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final fillPaint = Paint()..color = color.withValues(alpha: 0.12 * t);

    for (final points in runs) {
      if (points.length < 2) continue;
      final line = smoothPathThrough(points, bounds: chart);
      if (t >= 1) {
        final fill = Path.from(line)
          ..lineTo(points.last.dx, chart.bottom)
          ..lineTo(points.first.dx, chart.bottom)
          ..close();
        canvas.drawPath(fill, fillPaint);
        canvas.drawPath(line, linePaint);
        continue;
      }
      // Partial draw: walk the smooth path with PathMetrics.
      for (final metric in line.computeMetrics()) {
        final length = metric.length;
        if (length <= 0) continue;
        final cut = length * t;
        final partial = metric.extractPath(0, cut);
        final end =
            metric.getTangentForOffset(cut)?.position ?? points.first;
        final fill = Path.from(partial)
          ..lineTo(end.dx, chart.bottom)
          ..lineTo(points.first.dx, chart.bottom)
          ..close();
        canvas.drawPath(fill, fillPaint);
        canvas.drawPath(partial, linePaint);
      }
    }

    final dot = Paint()..color = color.withValues(alpha: t.clamp(0.0, 1.0));
    final halo = Paint()
      ..color = color.withValues(alpha: 0.18 * t.clamp(0.0, 1.0));
    // Downsampled series are short; keep dots subtle and only halo the last
    // real point so the curve stays the hero.
    for (var r = 0; r < runs.length; r++) {
      final points = runs[r];
      for (var j = 0; j < points.length; j++) {
        if (r == runs.length - 1 && j == points.length - 1) {
          canvas.drawCircle(points[j], 4.2 * t, halo);
        }
        canvas.drawCircle(points[j], 2.0 * t, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.values != values ||
      old.color != color ||
      old.gridColor != gridColor ||
      old.emptyColor != emptyColor ||
      old.progress != progress;
}
