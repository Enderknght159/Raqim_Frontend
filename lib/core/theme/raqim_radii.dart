import 'package:flutter/material.dart';

/// Identity «و» corner radii and the flat squircle shape.
///
/// Raqim uses soft superellipse corners (CSS `superellipse(1.4)` in the
/// prototype). Flutter 3.41 ships [RoundedSuperellipseBorder], which gives the
/// same continuous curvature without a `ClipPath` or a custom painter — one
/// cheap `ShapeDecoration` / `Material.shape` per widget.
///
/// Two scales live here:
/// - **Identity scale `r1..r8`** — the owner-approved radii after the ×1.4
///   multiplier, literal from `ui-lab/hawiya-data.js` (`RQ.RADII`). Use these
///   for new identity surfaces.
/// - **Legacy scale `xs..hero` + `pill`** — the earlier app-wide steps
///   (10..39). Kept unchanged so existing widgets and tests keep compiling;
///   they are *not* the same scale as `r1..r8` (only `hero` ≈ `r7`).
abstract final class RaqimRadii {
  // ── Identity «و» scale — `ui-lab/hawiya-data.js` `RQ.RADII` (base × 1.4) ──

  /// r1 = 16.8 — small chips, counters, inner icons.
  static const double r1 = 16.8;

  /// r2 = 22.4 — small buttons, mini fields.
  static const double r2 = 22.4;

  /// r3 = 25.2 — primary fields and buttons.
  static const double r3 = 25.2;

  /// r4 = 28.0 — icon tiles, stat cards.
  static const double r4 = 28.0;

  /// r5 = 33.6 — rows, cards, notes.
  static const double r5 = 33.6;

  /// r6 = 36.4 — course cards, tickets.
  static const double r6 = 36.4;

  /// r7 = 39.2 — bottom dock, popups/sheets.
  static const double r7 = 39.2;

  /// r8 = 56.0 — bottom sheet **top corners only** (see [squircleTop]).
  static const double r8 = 56.0;

  // ── Legacy scale (kept for existing widgets; not aligned with r1..r8) ──
  static const double xs = 10;
  static const double sm = 14;
  static const double md = 18;
  static const double lg = 22;
  static const double xl = 28;
  static const double xxl = 34;
  static const double hero = 39;
  static const double pill = 999;

  /// Soft squircle border/decoration shape for [radius] (all four corners).
  static RoundedSuperellipseBorder squircle(
    double radius, {
    BorderSide side = BorderSide.none,
  }) {
    return RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: side,
    );
  }

  /// Soft squircle with only the two **top** corners rounded (bottom sheet /
  /// bottom-anchored panel, e.g. `RaqimRadii.r8` = 56). Bottom corners are
  /// square. Pass [side] for an outline (defaults to none, like [squircle]).
  static RoundedSuperellipseBorder squircleTop(
    double radius, {
    BorderSide side = BorderSide.none,
  }) {
    return RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
      side: side,
    );
  }
}
