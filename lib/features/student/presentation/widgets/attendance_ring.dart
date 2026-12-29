import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_type.dart';

/// Attendance ring on a flat tinted track: the full track is the course
/// length and the attended portion is drawn over it in three flat hues
/// (early/on-time/late), so the **track left uncovered expresses absence**.
/// Centre shows the attendance % (tabular) + a "حضور" caption.
///
/// The coloured segments sweep in over [RaqimMotion.ring] (950 ms) on
/// [RaqimMotion.out] after [RaqimMotion.ringDelay] (120 ms); under
/// [RaqimMotion.reduced] the ring is drawn complete immediately with no
/// controller or ticker.
class AttendanceRing extends StatefulWidget {
  const AttendanceRing({
    super.key,
    required this.early,
    required this.onTime,
    required this.late,
    required this.totalSessions,
    this.radius = 30,
  });

  final int early;
  final int onTime;
  final int late;
  final int totalSessions;
  final double radius;

  @override
  State<AttendanceRing> createState() => _AttendanceRingState();
}

class _AttendanceRingState extends State<AttendanceRing>
    with SingleTickerProviderStateMixin {
  static const double _stroke = 7;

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
  void didUpdateWidget(covariant AttendanceRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        oldWidget.early != widget.early ||
        oldWidget.onTime != widget.onTime ||
        oldWidget.late != widget.late ||
        oldWidget.totalSessions != widget.totalSessions;
    if (!changed) return;
    if (_reduced) {
      _halt();
    } else {
      _start();
    }
  }

  void _start() {
    final total = RaqimMotion.ringDelay + RaqimMotion.ring;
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
    final attended = widget.early + widget.onTime + widget.late;
    final percentage = widget.totalSessions == 0
        ? 0
        : ((attended / widget.totalSessions) * 100).round();
    final controller = _controller;

    return SizedBox(
      width: widget.radius * 2 + 12,
      height: widget.radius * 2 + 12,
      child: CustomPaint(
        painter: _RingPainter(
          values: [widget.early, widget.onTime, widget.late],
          colors: const [
            AppColors.greenDeep,
            AppColors.tealLight,
            AppColors.danger,
          ],
          trackColor: AppColors.tealTint,
          totalSessions: widget.totalSessions,
          strokeWidth: _stroke,
          progress: _reduced ? null : controller,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(_stroke + 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$percentage%',
                    maxLines: 1,
                    style: RaqimType.styleOf(
                      RaqimType.title,
                      color: AppColors.textPrimary,
                    ).copyWith(fontFeatures: RaqimType.tabularFigures),
                  ),
                  Text(
                    'حضور',
                    maxLines: 1,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.values,
    required this.colors,
    required this.trackColor,
    required this.totalSessions,
    required this.strokeWidth,
    this.progress,
  }) : super(repaint: progress);

  final List<int> values;
  final List<Color> colors;
  final Color trackColor;
  final int totalSessions;
  final double strokeWidth;

  /// Sweep controller (`null` → fully swept, e.g. reduced motion).
  final Animation<double>? progress;

  double _sweepT() {
    final p = progress;
    if (p == null) return 1;
    final totalUs = (RaqimMotion.ringDelay + RaqimMotion.ring).inMicroseconds;
    final delayUs = RaqimMotion.ringDelay.inMicroseconds;
    final ringUs = RaqimMotion.ring.inMicroseconds;
    if (totalUs <= 0 || ringUs <= 0) return 1;
    final local = ((p.value * totalUs - delayUs) / ringUs)
        .clamp(0.0, 1.0)
        .toDouble();
    return RaqimMotion.out.transform(local);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = _sweepT();
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Full track = the whole course; whatever stays uncovered = absence.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);
    if (totalSessions <= 0 || t <= 0) return;

    const startAngle = -math.pi / 2; // 12 o'clock
    var current = startAngle;

    for (var i = 0; i < values.length; i++) {
      if (values[i] == 0) continue;
      final sweep = (values[i] / totalSessions) * 2 * math.pi * t;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt
        ..color = colors[i];
      canvas.drawArc(rect, current, sweep, false, paint);
      current += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      !listEquals(old.values, values) ||
      !listEquals(old.colors, colors) ||
      old.trackColor != trackColor ||
      old.totalSessions != totalSessions ||
      old.strokeWidth != strokeWidth ||
      old.progress != progress;
}
