import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';

/// Backdrop colourway, mirroring the prototype's `.pa-bg[data-bg]` styles.
enum RaqimBackdropVariant { green, teal, amber, deep, ink }

/// Cover backdrop (`.pa-bg`): one flat layer pinned at `top: -70` behind the
/// cover, five decorative shapes (b1..b5) and scroll parallax.
///
/// Meant to fill the screen (`Positioned.fill`): it measures the incoming
/// constraints and paints edge to edge. Decorative only — pointers are ignored
/// and it is excluded from semantics. Under reduced motion [scrollOffset] is
/// treated as zero.
class RaqimBackdrop extends StatelessWidget {
  const RaqimBackdrop({
    super.key,
    this.variant = RaqimBackdropVariant.green,
    this.coverHeight = 298,
    this.scrollOffset = 0,
  });

  final RaqimBackdropVariant variant;

  /// Height of the cover the backdrop sits behind. Defaults to 298
  /// (`round(252 × 1.185)`); screens pass their own scaled cover height.
  final double coverHeight;
  final double scrollOffset;

  @override
  Widget build(BuildContext context) {
    final sy = RaqimMotion.reduced(context) ? 0.0 : scrollOffset;
    final palette = _paletteFor(variant);

    return RepaintBoundary(
      child: ClipRect(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      top: -70,
                      left: 0,
                      right: 0,
                      height: coverHeight + 200,
                      child: Transform.translate(
                        offset: Offset(0, sy * 0.40),
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: palette.base),
                          child: ClipRect(
                            child: Stack(
                              children: [
                                // b1 — 250×250, right -92, top 12.
                                _blob(
                                  right: -92,
                                  top: 12,
                                  size: 250,
                                  kx: -0.14,
                                  ky: 0.10,
                                  sy: sy,
                                  decoration: BoxDecoration(
                                    color: palette.b1,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                // b2 — 128×128, left -46, top 154.
                                _blob(
                                  left: -46,
                                  top: 154,
                                  size: 128,
                                  kx: 0.12,
                                  ky: 0.22,
                                  sy: sy,
                                  decoration: BoxDecoration(
                                    color: palette.b2,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                // b3 — 86×86, left 38%, top 34.
                                _blob(
                                  left: width * 0.38,
                                  top: 34,
                                  size: 86,
                                  kx: -0.06,
                                  ky: 0.08,
                                  sy: sy,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.10),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                // b4 — 54×54 squircle 20, right 26%, top 30.
                                _blob(
                                  right: width * 0.26,
                                  top: 30,
                                  size: 54,
                                  kx: 0.10,
                                  ky: -0.06,
                                  sy: sy,
                                  decoration: ShapeDecoration(
                                    color: Colors.white.withValues(alpha: 0.15),
                                    shape: RaqimRadii.squircle(20),
                                  ),
                                ),
                                // b5 — 290×290 ring, left -120, top -120,
                                // 26px border and no fill.
                                _blob(
                                  left: -120,
                                  top: -120,
                                  size: 290,
                                  kx: 0.08,
                                  ky: -0.04,
                                  sy: sy,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: palette.b5Border,
                                      width: 26,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

Widget _blob({
  double? left,
  double? right,
  required double top,
  required double size,
  required double kx,
  required double ky,
  required double sy,
  required Decoration decoration,
}) {
  return Positioned(
    left: left,
    right: right,
    top: top,
    width: size,
    height: size,
    child: Transform.translate(
      offset: Offset(sy * kx, sy * ky),
      child: DecoratedBox(decoration: decoration),
    ),
  );
}

class _BackdropPalette {
  const _BackdropPalette({
    required this.base,
    required this.b1,
    required this.b2,
    required this.b5Border,
  });

  final Color base;
  final Color b1;
  final Color b2;
  final Color b5Border;
}

/// `#12B07C` — b1 on the green-family backdrops.
const Color _b1Green = Color(0xFF12B07C);

/// `#008F67` — the `deep` backdrop base.
const Color _deepBase = Color(0xFF008F67);

/// `#0A5C7C` — b1 on the `ink` backdrop.
const Color _b1Ink = Color(0xFF0A5C7C);

_BackdropPalette _paletteFor(RaqimBackdropVariant variant) {
  switch (variant) {
    case RaqimBackdropVariant.green:
      return _BackdropPalette(
        base: AppColors.brand,
        b1: _b1Green,
        b2: AppColors.sun.withValues(alpha: 0.36),
        b5Border: Colors.white.withValues(alpha: 0.08),
      );
    case RaqimBackdropVariant.teal:
      return _BackdropPalette(
        base: AppColors.brand,
        b1: _b1Green,
        b2: AppColors.sun.withValues(alpha: 0.30),
        b5Border: Colors.white.withValues(alpha: 0.08),
      );
    case RaqimBackdropVariant.amber:
      return _BackdropPalette(
        base: AppColors.brand,
        b1: _b1Green,
        b2: AppColors.sun.withValues(alpha: 0.50),
        b5Border: Colors.white.withValues(alpha: 0.08),
      );
    case RaqimBackdropVariant.deep:
      return _BackdropPalette(
        base: _deepBase,
        b1: AppColors.brand,
        b2: AppColors.sun.withValues(alpha: 0.36),
        b5Border: Colors.white.withValues(alpha: 0.08),
      );
    case RaqimBackdropVariant.ink:
      return _BackdropPalette(
        base: AppColors.teal,
        b1: _b1Ink,
        b2: AppColors.brand.withValues(alpha: 0.38),
        b5Border: Colors.white.withValues(alpha: 0.07),
      );
  }
}
