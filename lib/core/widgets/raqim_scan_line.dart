import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';

/// Animated scan line for barcode / QR frames (prototype barcode scanner).
///
/// Fills the available box (wrap in `Positioned.fill` / `SizedBox` with a
/// bounded height) and sweeps a flat horizontal line from the top edge to the
/// bottom edge and back, one full up/down cycle per [duration]
/// ([RaqimMotion.scan], 2200 ms → 1100 ms each way).
///
/// The sweep is **decorative ambient motion**, so it runs only when
/// [RaqimMotion.ambient] is true: off under [RaqimMotion.reduced] and off in
/// widget tests unless `RaqimMotion.debugAmbientInTests = true`. Otherwise the
/// line is drawn still at the vertical centre and no ticker exists. The
/// controller is created lazily and disposed with the widget.
class RaqimScanLine extends StatefulWidget {
  const RaqimScanLine({
    super.key,
    this.color = AppColors.brand,
    this.lineHeight = 2.5,
    this.duration = RaqimMotion.scan,
    this.active = true,
  });

  /// Line colour (default brand green).
  final Color color;

  /// Line thickness in logical px.
  final double lineHeight;

  /// Full cycle (top → bottom → top) duration.
  final Duration duration;

  /// Set false to freeze the line at the centre without a ticker.
  final bool active;

  @override
  State<RaqimScanLine> createState() => _RaqimScanLineState();
}

class _RaqimScanLineState extends State<RaqimScanLine>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant RaqimScanLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active ||
        oldWidget.duration != widget.duration) {
      _sync();
    }
  }

  void _sync() {
    final run = widget.active && RaqimMotion.ambient(context);
    if (run) {
      final controller = _controller ??= AnimationController(
        vsync: this,
        duration: widget.duration,
      );
      controller.duration = widget.duration;
      if (!controller.isAnimating) controller.repeat(reverse: true);
    } else {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Widget _line() {
    return SizedBox(
      height: widget.lineHeight,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(widget.lineHeight),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      // Static frame: centred line, no ticker.
      return ExcludeSemantics(
        child: Align(alignment: Alignment.center, child: _line()),
      );
    }
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(controller.value);
          return Align(
            alignment: Alignment(0, t * 2 - 1),
            child: child,
          );
        },
        child: _line(),
      ),
    );
  }
}
