import 'package:flutter/material.dart';

/// Identity «و» corner radii and the flat squircle shape.
///
/// Raqim uses soft superellipse corners (CSS `superellipse(1.4)` in the
/// prototype). Flutter 3.41 ships [RoundedSuperellipseBorder], which gives the
/// same continuous curvature without a `ClipPath` or a custom painter — one
/// cheap `ShapeDecoration` / `Material.shape` per widget.
abstract final class RaqimRadii {
  // Radius scale (logical px), aligned with the prototype --r1..--r8 steps.
  static const double xs = 10;
  static const double sm = 14;
  static const double md = 18;
  static const double lg = 22;
  static const double xl = 28;
  static const double xxl = 34;
  static const double hero = 39;
  static const double pill = 999;

  /// Soft squircle border/decoration shape for [radius].
  static ShapeBorder squircle(
    double radius, {
    BorderSide side = BorderSide.none,
  }) {
    return RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: side,
    );
  }
}
