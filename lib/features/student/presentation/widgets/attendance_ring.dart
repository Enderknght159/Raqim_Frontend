import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_type.dart';

/// Attendance ring on a flat tinted track: the full track is the course
/// length and the attended portion is drawn over it in three flat hues
/// (early/on-time/late), so the **track left uncovered expresses absence**.
/// Centre shows the attendance % (tabular) + a "حضور" caption.
class AttendanceRing extends StatelessWidget {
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

  static const double _stroke = 7;

  @override
  Widget build(BuildContext context) {
    final attended = early + onTime + late;
    final percentage = totalSessions == 0
        ? 0
        : ((attended / totalSessions) * 100).round();

    return SizedBox(
      width: radius * 2 + 12,
      height: radius * 2 + 12,
      child: CustomPaint(
        painter: _RingPainter(
          values: [early, onTime, late],
          colors: const [
            AppColors.greenDeep,
            AppColors.tealLight,
            AppColors.danger,
          ],
          trackColor: AppColors.tealTint,
          totalSessions: totalSessions,
          strokeWidth: _stroke,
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
  });

  final List<int> values;
  final List<Color> colors;
  final Color trackColor;
  final int totalSessions;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Full track = the whole course; whatever stays uncovered = absence.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);
    if (totalSessions <= 0) return;

    const startAngle = -math.pi / 2; // 12 o'clock
    var current = startAngle;

    for (var i = 0; i < values.length; i++) {
      if (values[i] == 0) continue;
      final sweep = (values[i] / totalSessions) * 2 * math.pi;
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
      old.strokeWidth != strokeWidth;
}
