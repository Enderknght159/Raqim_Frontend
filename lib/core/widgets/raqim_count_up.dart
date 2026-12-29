import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/raqim_motion.dart';
import '../theme/raqim_type.dart';

/// Formats [value] like `Number.prototype.toLocaleString('en-US', ...)`:
/// Western digits, comma thousands grouping and exactly [decimals] fraction
/// digits (`minimumFractionDigits` and `maximumFractionDigits`).
String formatCount(num value, {int decimals = 0}) {
  final places = decimals < 0 ? 0 : decimals;
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(places);
  final dot = fixed.indexOf('.');
  final whole = dot == -1 ? fixed : fixed.substring(0, dot);
  final fraction = dot == -1 ? '' : fixed.substring(dot);
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
    grouped.write(whole[i]);
  }
  final roundedToZero = double.parse(fixed) == 0;
  final sign = negative && !roundedToZero ? '-' : '';
  return '$sign$grouped$fraction';
}

/// Count-up number for `[data-count]` blocks.
///
/// Starts at 0 and counts to [value] over [duration] (default
/// [RaqimMotion.countUp], 900 ms) after [delay] with [Curves.easeOutCubic],
/// formatted by [formatCount] with [prefix]/[suffix]. Under reduced motion, or
/// when [duration] is zero, the final value is shown immediately with no
/// ticker.
///
/// By default every [value] change re-counts from 0. With [countOnce] the
/// first value counts 0 → value once; any later value change snaps straight to
/// the new formatted value (no re-count, no extra ticker). Use [countOnce] for
/// numbers that refresh live (points, counters) while [value] updates.
class RaqimCountUp extends StatefulWidget {
  const RaqimCountUp({
    super.key,
    required this.value,
    this.prefix = '',
    this.suffix = '',
    this.decimals = 0,
    this.duration = RaqimMotion.countUp,
    this.delay = Duration.zero,
    this.style,
    this.textAlign,
    this.textDirection = TextDirection.ltr,
    this.countOnce = false,
  });

  final num value;
  final String prefix;
  final String suffix;
  final int decimals;
  final Duration duration;
  final Duration delay;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextDirection? textDirection;

  /// When true, counts 0 → first value once and then snaps immediately to any
  /// later [value] without counting from 0 again.
  final bool countOnce;

  @override
  State<RaqimCountUp> createState() => _RaqimCountUpState();
}

class _RaqimCountUpState extends State<RaqimCountUp>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Timer? _timer;
  bool _reduced = false;

  /// `countOnce` bookkeeping: the one first count has started / finished (or
  /// was snapped to its final value).
  bool _onceStarted = false;
  bool _onceDone = false;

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
      _controller ??= AnimationController(
        vsync: this,
        duration: widget.duration,
      )..addStatusListener(_onStatus);
      if (widget.countOnce && _onceDone) return;
      _begin();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _onceDone = true;
  }

  @override
  void didUpdateWidget(covariant RaqimCountUp oldWidget) {
    super.didUpdateWidget(oldWidget);
    final valueChanged = oldWidget.value != widget.value;
    final timingChanged =
        oldWidget.duration != widget.duration ||
        oldWidget.delay != widget.delay;

    if (widget.countOnce && _onceDone) {
      // Already counted once: never re-count from 0 on later changes.
      _halt();
      return;
    }
    if (widget.countOnce && valueChanged && _onceStarted) {
      // A new value arrived while the single count was running: snap to it
      // instead of restarting from 0.
      _onceDone = true;
      _halt();
      return;
    }
    if (!valueChanged && !timingChanged) return;
    if (_instant) {
      _halt();
      return;
    }
    _begin();
  }

  void _begin() {
    _timer?.cancel();
    _timer = null;
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: widget.duration,
    )..addStatusListener(_onStatus);
    controller.duration = widget.duration;
    controller.value = 0;

    void start() {
      if (widget.countOnce) _onceStarted = true;
      controller.forward();
    }

    if (widget.delay <= Duration.zero) {
      start();
      return;
    }
    _timer = Timer(widget.delay, () {
      _timer = null;
      if (mounted && !_reduced) start();
    });
  }

  void _halt() {
    _timer?.cancel();
    _timer = null;
    _controller?.stop();
  }

  @override
  void dispose() {
    _halt();
    _controller?.removeStatusListener(_onStatus);
    _controller?.dispose();
    super.dispose();
  }

  TextStyle _resolvedStyle() {
    final base = widget.style ?? RaqimType.styleOf(RaqimType.stat);
    if (base.fontFeatures?.contains(const FontFeature.tabularFigures()) ??
        false) {
      return base;
    }
    return base.copyWith(
      fontFeatures: <FontFeature>[
        ...?base.fontFeatures,
        ...RaqimType.tabularFigures,
      ],
    );
  }

  String _format(num value) =>
      '${widget.prefix}${formatCount(value, decimals: widget.decimals)}'
      '${widget.suffix}';

  Widget _text(String text, TextStyle style) => Text(
    text,
    style: style,
    textAlign: widget.textAlign,
    textDirection: widget.textDirection,
  );

  @override
  Widget build(BuildContext context) {
    final style = _resolvedStyle();
    final controller = _controller;
    if (_instant ||
        controller == null ||
        (widget.countOnce && _onceDone)) {
      return _text(_format(widget.value), style);
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(controller.value);
        return _text(_format(widget.value * t), style);
      },
    );
  }
}
