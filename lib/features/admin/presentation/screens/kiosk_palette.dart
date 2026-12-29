import 'package:flutter/material.dart';

/// Named kiosk-only design tokens (`s8-kiosk` full-bleed ink-teal screen).
///
/// The prototype draws several decorative layers with translucent white/sun
/// (`rgba(255,255,255,a)` / `rgba(255,201,77,a)`) on top of `AppColors.teal`
/// (`#004C69`) or the stage scrim. Transparency on colours is forbidden
/// outside the cover backdrop (`docs/COVER_SYSTEM.md` §4), so every value below
/// is the **pre-blended solid** result of that alpha compositing (source
/// blend noted on each token). Nothing here should be used outside the kiosk;
/// generic fills use `AppColors` / `RaqimSurface`.
abstract final class KioskPalette {
  // ── Accent ──────────────────────────────────────────────────────────────
  /// Prototype scan flash accent `#7FE3BE` (s8-kiosk scan success state).
  static const Color scanFlash = Color(0xFF7FE3BE);

  // ── Backdrop circles over `AppColors.teal` (#004C69) ────────────────────
  /// white 7% over teal — large top-right kiosk circle.
  static const Color backdropLightCircle = Color(0xFF125974);

  /// sun (#FFC94D) 22% over teal — left kiosk circle.
  static const Color backdropSunCircle = Color(0xFF386863);

  // ── Scan stage ──────────────────────────────────────────────────────────
  /// black 22% (`0x38000000`) over teal — stage panel fill.
  static const Color stageFill = Color(0xFF003B52);

  /// white 14% over [stageFill] — stage hairline border.
  static const Color stageBorder = Color(0xFF24566A);

  /// [scanFlash] 45% over [stageFill] — stage border while flashing.
  static const Color stageBorderFlash = Color(0xFF398783);

  /// white 7% over [stageFill] — 28px grid lines.
  static const Color stageGrid = Color(0xFF12495E);

  // ── Scan frame over [stageFill] ─────────────────────────────────────────
  /// white 5% over [stageFill] — scan frame fill.
  static const Color scanFrameFill = Color(0xFF0D455B);

  /// white 33% over [scanFrameFill] — scan frame 2px border.
  static const Color scanFrameBorder = Color(0xFF5D8291);

  /// white 85% over [scanFrameFill] — QR glyph (icon, >= 3:1).
  static const Color scanGlyph = Color(0xFFDBE3E6);

  /// white 76% over [stageFill] — scan hint caption (7.6:1, AA).
  static const Color scanHint = Color(0xFFC2D0D6);

  // ── Pills / tiles over teal ─────────────────────────────────────────────
  /// white 16% over teal — registered-count pill fill (caption on it 6.1:1).
  static const Color pillFill = Color(0xFF296981);

  /// white 25% over [pillFill] — registered-count pill border.
  static const Color pillBorder = Color(0xFF5E8EA1);

  /// white 10% over teal — recent-scan tile / placeholder fill.
  static const Color tileFill = Color(0xFF1A5E78);

  /// white 78% over teal — kiosk date line (6.5:1 on teal, AA).
  static const Color textOnTealSoft = Color(0xFFC7D8DE);

  /// white 72% over [tileFill] — recent-scan detail line (4.6:1 on tile).
  static const Color textOnTileSoft = Color(0xFFBFD2D9);

  /// white 70% over teal — kiosk PIN footer note (5.4:1 on teal, AA).
  static const Color textOnTealMuted = Color(0xFFB3C9D2);

  // ── Ghost kiosk button over teal ────────────────────────────────────────
  /// white 12% over teal — unfilled button fill (white content 6.9:1).
  static const Color ghostFill = Color(0xFF1F617B);

  /// white 28% over [ghostFill] — unfilled button 2px border.
  static const Color ghostBorder = Color(0xFF5E8DA0);
}
