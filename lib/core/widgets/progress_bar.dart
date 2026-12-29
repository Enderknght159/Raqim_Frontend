import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_type.dart';

/// Stagger step for [ProgressBar.index] (`growDelay + index * 30 ms`).
const Duration _kBarStagger = Duration(milliseconds: 30);

/// Thin rounded progress bar (4–8px); optional split into two segments for
/// partial mastery (battery style).
///
/// The fill grows from the start edge (right in RTL) to [value] over
/// [duration] ([RaqimMotion.grow], 780 ms) on [RaqimMotion.soft] after a
/// [delay] that defaults to `RaqimMotion.growDelay + index * 30 ms` (stagger
/// stacked bars with [index]). Later [value] changes animate smoothly from the
/// current fill over [RaqimMotion.t3] instead of jumping. Under
/// [RaqimMotion.reduced] the final fill is shown immediately with no ticker.
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.color,
    this.height = 6,
    this.trackColor,
    this.label,
    this.duration = RaqimMotion.grow,
    this.delay,
    this.index = 0,
  });

  /// 0–1.
  final double value;
  final Color? color;
  final double height;
  final Color? trackColor;
  final String? label;

  /// Entry grow duration; defaults to [RaqimMotion.grow] (780 ms).
  final Duration duration;

  /// Explicit start delay; when null it is derived from [index]:
  /// `RaqimMotion.growDelay + index * 30 ms` (index clamped to 0..8).
  final Duration? delay;

  /// Stagger position for lists of bars when [delay] is null.
  final int index;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.greenDeep;
    final clamped = value.isFinite ? value.clamp(0.0, 1.0).toDouble() : 0.0;
    final track =
        trackColor ??
        (accent == AppColors.tealLight || accent == AppColors.teal
            ? AppColors.tealTint
            : AppColors.greenTint);
    final bar = _AnimatedTrack(
      value: clamped,
      height: height,
      trackColor: track,
      fillColor: accent,
      duration: duration,
      delay:
          delay ?? RaqimMotion.growDelay + _kBarStagger * index.clamp(0, 8),
    );
    return label == null
        ? bar
        : Row(
            children: [
              Expanded(child: bar),
              const SizedBox(width: 8),
              Text(
                label!,
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          );
  }
}

/// Battery-style two-segment bar (partial unit mastery). Each segment shows
/// its fraction via [filledA]/[filledB] in [0..1] and grows in with the same
/// [RaqimMotion.grow] animation as [ProgressBar] (segment B staggered 30 ms
/// after A).
class SplitProgressBar extends StatelessWidget {
  const SplitProgressBar({
    super.key,
    required this.filledA,
    required this.filledB,
    this.colorA,
    this.colorB,
    this.height = 8,
  });

  final double filledA;
  final double filledB;
  final Color? colorA;
  final Color? colorB;
  final double height;

  @override
  Widget build(BuildContext context) {
    final accentA = colorA ?? AppColors.greenDeep;
    final accentB = colorB ?? AppColors.tealLight;

    Widget segment(double filled, Color accent, Color track, int index) {
      return Expanded(
        child: _AnimatedTrack(
          value: filled.isFinite ? filled.clamp(0.0, 1.0).toDouble() : 0.0,
          height: height,
          trackColor: track,
          fillColor: accent,
          duration: RaqimMotion.grow,
          delay: RaqimMotion.growDelay + _kBarStagger * index,
        ),
      );
    }

    return Row(
      children: [
        segment(filledA, accentA, AppColors.greenTint, 0),
        const SizedBox(width: 4),
        segment(filledB, accentB, AppColors.tealTint, 1),
      ],
    );
  }
}

/// Animated track + fill: one controller drives the entry grow (with embedded
/// delay, no timers) and later value changes. Reduced motion renders the final
/// fraction directly with no controller or ticker.
class _AnimatedTrack extends StatefulWidget {
  const _AnimatedTrack({
    required this.value,
    required this.height,
    required this.trackColor,
    required this.fillColor,
    required this.duration,
    required this.delay,
  });

  final double value;
  final double height;
  final Color trackColor;
  final Color fillColor;
  final Duration duration;
  final Duration delay;

  @override
  State<_AnimatedTrack> createState() => _AnimatedTrackState();
}

class _AnimatedTrackState extends State<_AnimatedTrack>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _reduced = false;

  /// Displayed fill endpoints and the fraction of the controller timeline
  /// spent waiting before the visible change starts.
  double _from = 0;
  double _to = 0;
  double _delayFraction = 0;

  bool get _instant => _reduced || widget.duration <= Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _halt();
    } else if (!_instant && (_controller == null || wasReduced)) {
      _start(
        from: 0,
        to: widget.value,
        delay: widget.delay,
        duration: widget.duration,
      );
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      if (_instant) {
        _halt();
        return;
      }
      final controller = _controller;
      final current = controller == null
          ? widget.value
          : _display(controller.value);
      _start(
        from: current,
        to: widget.value,
        delay: Duration.zero,
        duration: RaqimMotion.t3,
      );
      return;
    }
    if (oldWidget.duration != widget.duration ||
        oldWidget.delay != widget.delay) {
      if (_instant) {
        _halt();
      } else if (_controller == null) {
        _start(
          from: 0,
          to: widget.value,
          delay: widget.delay,
          duration: widget.duration,
        );
      }
    }
  }

  void _start({
    required double from,
    required double to,
    required Duration delay,
    required Duration duration,
  }) {
    _from = from.clamp(0.0, 1.0).toDouble();
    _to = to.clamp(0.0, 1.0).toDouble();
    final total = delay + duration;
    final safeTotal = total <= Duration.zero
        ? const Duration(milliseconds: 1)
        : total;
    _delayFraction = total <= Duration.zero
        ? 0
        : (delay.inMicroseconds / total.inMicroseconds).clamp(0.0, 1.0);
    final controller = _controller ??= AnimationController(vsync: this);
    controller.duration = safeTotal;
    controller.value = 0;
    controller.forward();
  }

  double _display(double raw) {
    final span = 1 - _delayFraction;
    final local = span <= 0
        ? 1.0
        : ((raw - _delayFraction) / span).clamp(0.0, 1.0).toDouble();
    final eased = RaqimMotion.soft.transform(local);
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
    final radius = BorderRadius.circular(widget.height);
    final fill = Container(
      decoration: BoxDecoration(color: widget.fillColor, borderRadius: radius),
    );
    final controller = _controller;
    final target = widget.value.clamp(0.0, 1.0).toDouble();
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: widget.trackColor,
        borderRadius: radius,
      ),
      alignment: AlignmentDirectional.centerStart,
      child: _instant || controller == null
          ? FractionallySizedBox(widthFactor: target, child: fill)
          : AnimatedBuilder(
              animation: controller,
              child: fill,
              builder: (context, child) => FractionallySizedBox(
                widthFactor: _display(controller.value),
                child: child,
              ),
            ),
    );
  }
}
