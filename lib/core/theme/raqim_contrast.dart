import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Raqim contrast rule — identity round 6 «و» (flat colors, no shadows).
///
/// Canonical written rule: `CONTRAST.md` at the project root.
/// This file is the single code source of truth for "what text/icon colour
/// sits on which filled surface". Widgets must read [RaqimSurface] instead of
/// hard-coding white/ink on coloured containers.
///
/// The rule in one line:
///   solid fills (green / blue / red) -> white content, never ink;
///   tints                           -> dark hue content, never white;
///   amber / sun (light fills)       -> ink content, never white.
/// If white is not readable enough for SMALL text (`allowsSmallText == false`,
/// i.e. green #00A572 and fab #009A6C), darken the SURFACE to `greenDeep`
/// (#007E59); never turn the text dark.

/// Foreground family required on a surface.
enum RaqimContent { light, dark }

/// Role of the surface, used by tests and design-system audits.
enum RaqimSurfaceKind { solid, tint, neutral }

/// Every approved foreground/background pair of the identity palette.
///
/// Ratios are WCAG 2.1 contrast ratios between [fill] and [on]:
/// normal text needs >= 4.5, large bold text (>= 19px, w700+) and
/// icons/UI graphics need >= 3.0.
enum RaqimSurface {
  // ----- solid fills: light (white) content -----
  // white on #00A572 = 3.17 -> icons + large bold text only.
  green(0xFF00A572, 0xFFFFFFFF, RaqimSurfaceKind.solid, allowsSmallText: false),
  // white on #009A6C = 3.60 -> icons + large bold text only.
  greenFab(0xFF009A6C, 0xFFFFFFFF, RaqimSurfaceKind.solid, allowsSmallText: false),
  // white on #007E59 = 5.09 -> all text.
  greenDeep(0xFF007E59, 0xFFFFFFFF, RaqimSurfaceKind.solid),
  // white on #075E7E = 7.21 -> all text (AAA).
  cta(0xFF075E7E, 0xFFFFFFFF, RaqimSurfaceKind.solid),
  // white on #004C69 = 9.38 -> all text (AAA).
  teal(0xFF004C69, 0xFFFFFFFF, RaqimSurfaceKind.solid),
  // white on #0B7194 = 5.52 -> all text.
  tealLight(0xFF0B7194, 0xFFFFFFFF, RaqimSurfaceKind.solid),
  // white on #B4462A = 5.45 -> all text.
  danger(0xFFB4462A, 0xFFFFFFFF, RaqimSurfaceKind.solid),

  // ----- solid but LIGHT fills: dark ink content (the only exception) -----
  // ink on #F59E0B = 6.65; white would be 2.15 (forbidden).
  amber(0xFFF59E0B, 0xFF0E2E3A, RaqimSurfaceKind.solid),
  // ink on #FFC94D = 9.33.
  sun(0xFFFFC94D, 0xFF0E2E3A, RaqimSurfaceKind.solid),

  // ----- tints: dark hue content, never white -----
  // greenDeep on #E6F6F0 = 4.55.
  // Note: the older #E1F5ED tint gives 4.48 (short of AA); use #E6F6F0
  // whenever a tint carries small green text.
  greenTint(0xFFE6F6F0, 0xFF007E59, RaqimSurfaceKind.tint),
  // teal on #DCEEF5 = 7.86; tealLight on #DCEEF5 = 4.62.
  tealTint(0xFFDCEEF5, 0xFF004C69, RaqimSurfaceKind.tint),
  tealTintLight(0xFFDCEEF5, 0xFF0B7194, RaqimSurfaceKind.tint),
  // amberDeep on #FFF1D5 = 6.01.
  amberTint(0xFFFFF1D5, 0xFF845000, RaqimSurfaceKind.tint),
  // danger on #FBEDE8 = 4.77.
  dangerTint(0xFFFBEDE8, 0xFFB4462A, RaqimSurfaceKind.tint),
  // ink2 on soft #F1F6F3 = 6.66; greenDeep on soft = 4.65.
  soft(0xFFF1F6F3, 0xFF3D5B66, RaqimSurfaceKind.neutral),
  softGreen(0xFFF1F6F3, 0xFF007E59, RaqimSurfaceKind.neutral),

  // ----- neutrals -----
  // ink on #F8F6F0 = 13.21; ink2 = 6.73.
  background(0xFFF8F6F0, 0xFF0E2E3A, RaqimSurfaceKind.neutral),
  backgroundSoft(0xFFF8F6F0, 0xFF3D5B66, RaqimSurfaceKind.neutral),
  // ink on #FFFFFF = 14.28; ink2 = 7.27.
  paper(0xFFFFFFFF, 0xFF0E2E3A, RaqimSurfaceKind.neutral),
  paperSoft(0xFFFFFFFF, 0xFF3D5B66, RaqimSurfaceKind.neutral),
  // toast / tooltip: white on #0E2E3A = 14.28.
  dark(0xFF0E2E3A, 0xFFFFFFFF, RaqimSurfaceKind.neutral);

  const RaqimSurface(
    this.fillHex,
    this.onHex,
    this.kind, {
    this.allowsSmallText = true,
  });

  /// Background ARGB hex.
  final int fillHex;

  /// Required foreground (text + icons via `Icon(color: surface.on)`).
  final int onHex;

  final RaqimSurfaceKind kind;

  /// Whether [on] reaches 4.5:1 for normal-size text on [fill].
  ///
  /// When false, this surface may only carry icons / non-text UI (>= 3:1)
  /// and large bold text (>= 19px, w700+). Any smaller label must move to
  /// `greenDeep` (same white content, darker surface).
  final bool allowsSmallText;

  Color get fill => Color(fillHex);
  Color get on => Color(onHex);

  /// Solid brand fills that must never take ink text.
  bool get isColouredSolid => kind == RaqimSurfaceKind.solid;

  /// Whether the required content is white/light.
  bool get hasLightContent => onHex == 0xFFFFFFFF;

  /// WCAG 2.1 contrast ratio between this surface and its required content.
  double get ratio => contrastRatio(fill, on);
}

/// WCAG 2.1 contrast ratio between two opaque colours (1.0 .. 21.0).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Ratio required for normal-size text (< 19px bold / < 24px regular).
const double kRaqimAaNormal = 4.5;

/// Ratio required for large text (>= 19px bold or >= 24px regular) and for
/// icons / borders / other non-text UI graphics.
const double kRaqimAaLarge = 3.0;

/// Required content colour for [surface].
Color onRaqim(RaqimSurface surface) => surface.on;

/// Debug-time guard for one-off coloured containers that are not in the enum.
///
/// Returns [foreground] unchanged so it can wrap a colour expression:
/// `color: rqGuardContrast(fill, foreground, largeText: false)`.
/// Throws [AssertionError] in debug builds when the pair breaks the rule.
Color rqGuardContrast(
  Color fill,
  Color foreground, {
  required bool largeText,
  String? label,
}) {
  assert(() {
    final ratio = contrastRatio(fill, foreground);
    final need = largeText ? kRaqimAaLarge : kRaqimAaNormal;
    if (ratio + 1e-9 < need) {
      throw AssertionError(
        'Raqim contrast violation${label == null ? '' : ' ($label)'}: '
        'ratio ${ratio.toStringAsFixed(2)} < $need for '
        '#${(fill.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')} / '
        '#${(foreground.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}. '
        'See CONTRAST.md.',
      );
    }
    return true;
  }());
  return foreground;
}
