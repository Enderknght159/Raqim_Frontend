import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';

/// Key of the confetti [CustomPaint] while a burst is on screen.
const Key raqimConfettiKey = Key('raqim-confetti');

/// Brand palette of the burst (prototype `COLORS` in `tajriba-motion.js`).
const List<Color> _palette = <Color>[
  AppColors.brand, // #00A572
  AppColors.amber, // #F59E0B
  AppColors.sun, // #FFC94D
  AppColors.tealLight, // #0B7194
  AppColors.greenDeep, // #007E59
  AppColors.tealTint, // #DCEEF5
];

/// Whole celebration burst (`haraka.html`: «26 قصاصة مسطّحة … خلال 750ms»).
const Duration _flight = Duration(milliseconds: 750);

/// Per-segment ease `cubic-bezier(.15,.62,.3,1)`.
const Curve _ease = Cubic(0.15, 0.62, 0.3, 1);

/// Keyframe offset of the apex.
const double _midKey = 0.38;

/// Calm one-shot celebration burst in the brand colours — the Flutter port of
/// `TJM.confetti` (`tajriba-motion.js`).
///
/// [show] inserts one non-interactive layer into the root [Overlay], paints
/// [count] particles around `(x, y)` (fractions of the screen) with a single
/// [CustomPaint], removes the layer when the 750 ms flight ends and completes
/// when it is gone. Under [RaqimMotion.reduced] it does nothing.
class RaqimConfetti {
  RaqimConfetti._();

  static Future<void> show(
    BuildContext context, {
    double x = 0.5,
    double y = 0.42,
    int count = 26,
  }) {
    if (RaqimMotion.reduced(context)) return Future<void>.value();
    final overlay = Overlay.of(context, rootOverlay: true);
    final size = MediaQuery.sizeOf(context);
    final origin = Offset(x * size.width, y * size.height);
    final particles = List<_Particle>.generate(
      count,
      _Particle.spawn,
      growable: false,
    );
    final done = Completer<void>();
    OverlayEntry? entry;
    var removed = false;
    void remove() {
      if (removed) return;
      removed = true;
      entry?.remove();
      if (!done.isCompleted) done.complete();
    }

    entry = OverlayEntry(
      builder: (_) =>
          _ConfettiLayer(particles: particles, origin: origin, onDone: remove),
    );
    overlay.insert(entry);
    return done.future;
  }
}

class _ConfettiLayer extends StatefulWidget {
  const _ConfettiLayer({
    required this.particles,
    required this.origin,
    required this.onDone,
  });

  final List<_Particle> particles;
  final Offset origin;
  final VoidCallback onDone;

  @override
  State<_ConfettiLayer> createState() => _ConfettiLayerState();
}

class _ConfettiLayerState extends State<_ConfettiLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _flight)
      ..addStatusListener(_onStatus)
      ..forward();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onDone();
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_onStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            key: raqimConfettiKey,
            painter: _ConfettiPainter(
              progress: _controller,
              particles: widget.particles,
              origin: widget.origin,
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({
    required this.progress,
    required this.particles,
    required this.origin,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final List<_Particle> particles;
  final Offset origin;

  @override
  void paint(Canvas canvas, Size size) {
    final elapsed = progress.value * _flight.inMilliseconds;
    final paint = Paint();
    for (final particle in particles) {
      final t = elapsed / particle.duration;
      if (t >= 1) continue;
      final double px;
      final double py;
      final double rotation;
      final double scale;
      final double opacity;
      if (t <= _midKey) {
        final k = _ease.transform(t / _midKey);
        px = particle.dx * k;
        py = particle.dy * k;
        rotation = particle.rotation * 0.35 * k;
        scale = 0.4 + 0.6 * k;
        opacity = 1;
      } else {
        final k = _ease.transform((t - _midKey) / (1 - _midKey));
        px = particle.dx + particle.dx * 0.15 * k;
        py = particle.dy + particle.fall * k;
        rotation = particle.rotation * (0.35 + 0.65 * k);
        scale = 1 - 0.14 * k;
        opacity = 1 - k;
      }

      canvas.save();
      canvas.translate(
        origin.dx + particle.left + px + particle.width / 2,
        origin.dy + particle.top + py + particle.height / 2,
      );
      canvas.rotate(rotation * math.pi / 180);
      canvas.scale(scale);
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: particle.width,
        height: particle.height,
      );
      paint.color = particle.color.withValues(alpha: opacity);
      if (particle.circle) {
        canvas.drawOval(rect, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2.5)),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.particles != particles ||
      oldDelegate.origin != origin;
}

/// One confetti particle and its flight, seeded once at [RaqimConfetti.show].
class _Particle {
  const _Particle({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.color,
    required this.circle,
    required this.dx,
    required this.dy,
    required this.fall,
    required this.rotation,
    required this.duration,
  });

  /// Offset of the particle's layout box from the burst origin.
  final double left;
  final double top;
  final double width;
  final double height;
  final Color color;

  /// `border-radius: 50%` (circle/ellipse) instead of a 2.5 px rounded rect.
  final bool circle;

  /// Apex displacement relative to [left] / [top].
  final double dx;
  final double dy;

  /// Extra fall between the apex (38 %) and the end.
  final double fall;

  /// Total spin in degrees.
  final double rotation;

  /// Flight length in milliseconds (≈465–750 ms, inside the 750 ms burst).
  final double duration;

  factory _Particle.spawn(int index) {
    final rnd = math.Random();
    final size = 6 + rnd.nextDouble() * 6;
    final angle = (-160 + rnd.nextDouble() * 140) * math.pi / 180;
    final speed = 90 + rnd.nextDouble() * 150;
    final flightMs = _flight.inMilliseconds.toDouble();
    return _Particle(
      left: (rnd.nextDouble() - 0.5) * 34,
      top: (rnd.nextDouble() - 0.5) * 12,
      width: size,
      height: size * (rnd.nextDouble() > 0.5 ? 1 : 0.62),
      color: _palette[index % _palette.length],
      circle: rnd.nextDouble() > 0.55,
      dx: math.cos(angle) * speed,
      dy: math.sin(angle) * speed - 70,
      fall: 130 + rnd.nextDouble() * 130,
      rotation:
          (rnd.nextDouble() > 0.5 ? 1 : -1) * (180 + rnd.nextDouble() * 360),
      duration: flightMs * (0.62 + rnd.nextDouble() * 0.38),
    );
  }
}
