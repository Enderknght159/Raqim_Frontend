import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import 'metric_charts.dart';

/// Minimal sparkline (cumulative points trend) with a soft filled area.
/// The series is downsampled and drawn as a smooth curve so a busy log does
/// not turn into a jagged zig-zag.
///
/// The line draws left → right over [RaqimMotion.draw] (900 ms) on
/// [RaqimMotion.out] after [RaqimMotion.drawDelay] (160 ms) via
/// `PathMetrics.extractPath`; the fill and area appear with it. Safe for 0, 1
/// and flat series. Under [RaqimMotion.reduced] the full sparkline is painted
/// immediately with no controller; otherwise the ticker stops at completion.
class Sparkline extends StatefulWidget {
  const Sparkline({
    super.key,
    required this.values,
    this.color,
    this.height = 56,
  });

  final List<double> values;
  final Color? color;
  final double height;

  @override
  State<Sparkline> createState() => _SparklineState();
}

class _SparklineState extends State<Sparkline>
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
  void didUpdateWidget(covariant Sparkline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.values, widget.values)) {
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
    final controller = _controller;
    return SizedBox(
      height: widget.height,
      child: CustomPaint(
        painter: _SparklinePainter(
          values: downsampleSeries(widget.values, 8),
          color: accent,
          progress: _reduced ? null : controller,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.values, required this.color, this.progress})
    : super(repaint: progress);

  final List<double> values;
  final Color color;

  /// Draw-in controller (`null` → fully drawn, e.g. reduced motion).
  final Animation<double>? progress;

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
    if (values.isEmpty) return;
    final t = _drawProgress();
    if (t <= 0) return;
    final chart = Rect.fromLTWH(2, 4, size.width - 4, size.height - 8);
    if (values.length == 1) {
      canvas.drawCircle(
        chart.center,
        2.5 * t,
        Paint()..color = color.withValues(alpha: t.clamp(0.0, 1.0)),
      );
      return;
    }
    double minV = values.reduce((a, b) => a < b ? a : b);
    double maxV = values.reduce((a, b) => a > b ? a : b);
    final span = maxV - minV;
    if (span == 0) {
      canvas.drawLine(
        Offset(chart.left, chart.center.dy),
        Offset(chart.left + chart.width * t, chart.center.dy),
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    Offset pointAt(int i) {
      final x = chart.left + chart.width * (i / (values.length - 1));
      final y = chart.bottom - ((values[i] - minV) / span) * chart.height;
      return Offset(x, y.clamp(chart.top, chart.bottom));
    }

    final points = [for (var i = 0; i < values.length; i++) pointAt(i)];
    final linePath = smoothPathThrough(points, bounds: chart);
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final fillPaint = Paint()..color = color.withValues(alpha: 0.12 * t);

    if (t >= 1) {
      final fillPath = Path.from(linePath)
        ..lineTo(points.last.dx, chart.bottom)
        ..lineTo(points.first.dx, chart.bottom)
        ..close();
      canvas.drawPath(fillPath, fillPaint);
      canvas.drawPath(linePath, linePaint);
      return;
    }

    for (final metric in linePath.computeMetrics()) {
      final length = metric.length;
      if (length <= 0) continue;
      final cut = length * t;
      final partial = metric.extractPath(0, cut);
      final end = metric.getTangentForOffset(cut)?.position ?? points.first;
      final fillPath = Path.from(partial)
        ..lineTo(end.dx, chart.bottom)
        ..lineTo(points.first.dx, chart.bottom)
        ..close();
      canvas.drawPath(fillPath, fillPaint);
      canvas.drawPath(partial, linePaint);
    }
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.values != values ||
      old.color != color ||
      old.progress != progress;
}
