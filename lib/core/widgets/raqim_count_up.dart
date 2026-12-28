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
/// Starts at 0 and counts to [value] over [duration] after [delay] with
/// [Curves.easeOutCubic], formatted by [formatCount] with [prefix]/[suffix].
/// Under reduced motion, or when [duration] is zero, the final value is shown
/// immediately with no ticker.
class RaqimCountUp extends StatefulWidget {
  const RaqimCountUp({
    super.key,
    required this.value,
    this.prefix = '',
    this.suffix = '',
    this.decimals = 0,
    this.duration = const Duration(milliseconds: 900),
    this.delay = Duration.zero,
    this.style,
    this.textAlign,
    this.textDirection = TextDirection.ltr,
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

  @override
  State<RaqimCountUp> createState() => _RaqimCountUpState();
}

class _RaqimCountUpState extends State<RaqimCountUp>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Timer? _timer;
  bool _reduced = false;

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
      _begin();
    }
  }

  @override
  void didUpdateWidget(covariant RaqimCountUp oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        oldWidget.value != widget.value ||
        oldWidget.duration != widget.duration ||
        oldWidget.delay != widget.delay;
    if (!changed) return;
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
    );
    controller.duration = widget.duration;
    controller.value = 0;
    if (widget.delay <= Duration.zero) {
      controller.forward();
      return;
    }
    _timer = Timer(widget.delay, () {
      _timer = null;
      if (mounted && !_reduced) controller.forward();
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
    if (_instant || controller == null) {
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
