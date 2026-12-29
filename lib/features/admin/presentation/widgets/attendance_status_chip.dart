import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../student/domain/models/student_models.dart';

/// Icon-first attendance status pill: the Arabic word is only revealed on
/// hover (desktop) or long press (touch), keeping session rows uncluttered.
///
/// Haraka `att`:
/// - when the category or count changes, the icon pulses to [iconPulseScale]
///   (1.12×) while tilting to [iconPulseTilt] (−5°) and back;
/// - the counter pulses to [countPulseScale] (1.2×) then returns;
/// - the pulse is [pulseDuration] (460 ms, `hd-pop` spring).
/// Under [RaqimMotion.reduced] the pill renders statically with no controller
/// or ticker, and only transform is animated.
class AttendanceStatusChip extends StatefulWidget {
  const AttendanceStatusChip({
    super.key,
    required this.category,
    this.count,
    this.dense = false,
  });

  final AttendanceCategory category;
  final int? count;
  final bool dense;

  /// Peak icon scale on a category/count change (`scale(1.12)`).
  static const double iconPulseScale = 1.12;

  /// Icon tilt at the pulse peak (`−5°`), in radians.
  static const double iconPulseTilt = -5 * math.pi / 180;

  /// Peak counter scale (`نبضة 1.2×`).
  static const double countPulseScale = 1.2;

  /// Pulse duration (`hd-pop` 460 ms spring).
  static const Duration pulseDuration = Duration(milliseconds: 460);

  static String labelOf(AttendanceCategory category) => switch (category) {
    AttendanceCategory.early => 'مبكر',
    AttendanceCategory.onTime => 'في الوقت',
    AttendanceCategory.late => 'متأخر',
    AttendanceCategory.absent => 'غائب',
  };

  static IconData iconOf(AttendanceCategory category) => switch (category) {
    AttendanceCategory.early => Icons.wb_sunny_outlined,
    AttendanceCategory.onTime => Icons.schedule,
    AttendanceCategory.late => Icons.timer_off_outlined,
    AttendanceCategory.absent => Icons.person_off_outlined,
  };

  @override
  State<AttendanceStatusChip> createState() => _AttendanceStatusChipState();
}

class _AttendanceStatusChipState extends State<AttendanceStatusChip>
    with SingleTickerProviderStateMixin {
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
        duration: AttendanceStatusChip.pulseDuration,
      );
    }
  }

  @override
  void didUpdateWidget(covariant AttendanceStatusChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category == widget.category &&
        oldWidget.count == widget.count) {
      return;
    }
    if (_reduced) return;
    _pulse?.forward(from: 0);
  }

  @override
  void dispose() {
    _pulse?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final category = widget.category;
    final dense = widget.dense;
    final (color, tint, border) = switch (category) {
      AttendanceCategory.early => (
        tokens.brandText,
        tokens.brandTint,
        tokens.brandBorder,
      ),
      AttendanceCategory.onTime => (
        tokens.infoLight,
        tokens.infoTint,
        AppColors.line2,
      ),
      AttendanceCategory.late => (
        tokens.dangerText,
        AppColors.dangerTint,
        tokens.danger,
      ),
      AttendanceCategory.absent => (
        tokens.textMuted,
        tokens.surfaceSubtle,
        AppColors.line2,
      ),
    };
    final label = AttendanceStatusChip.labelOf(category);
    final icon = AttendanceStatusChip.iconOf(category);
    final count = widget.count;
    final pulse = _reduced ? null : _pulse;
    Widget? iconWidget = Icon(icon, size: dense ? 14 : 15, color: color);
    Widget? countWidget = count == null
        ? null
        : Text(
            '$count',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          );
    if (pulse != null) {
      iconWidget = AnimatedBuilder(
        animation: pulse,
        child: iconWidget,
        builder: (context, child) {
          final v = math.sin(math.pi * pulse.value);
          return Transform.rotate(
            key: const ValueKey('attendance-pill-icon'),
            angle: AttendanceStatusChip.iconPulseTilt * v,
            child: Transform.scale(
              scale:
                  1 + (AttendanceStatusChip.iconPulseScale - 1) * v,
              child: child,
            ),
          );
        },
      );
      if (countWidget != null) {
        countWidget = AnimatedBuilder(
          animation: pulse,
          child: countWidget,
          builder: (context, child) {
            final v = math.sin(math.pi * pulse.value);
            return Transform.scale(
              key: const ValueKey('attendance-pill-count'),
              scale:
                  1 + (AttendanceStatusChip.countPulseScale - 1) * v,
              child: child,
            );
          },
        );
      }
    }
    return Tooltip(
      message: label,
      triggerMode: TooltipTriggerMode.longPress,
      waitDuration: const Duration(milliseconds: 250),
      child: Semantics(
        label: label,
        button: false,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 7 : 9,
            vertical: dense ? 3 : 5,
          ),
          decoration: ShapeDecoration(
            color: tint,
            shape: RaqimRadii.squircle(
              RaqimRadii.r1,
              side: BorderSide(color: border),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget,
              if (countWidget != null) ...[
                const SizedBox(width: 4),
                countWidget,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
