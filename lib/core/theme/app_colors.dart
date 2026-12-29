import 'package:flutter/material.dart';

/// Raqim identity round 6 «و» — colour palette tokens, **light mode only**
/// (dark deferred).
///
/// Canonical written rule: `CONTRAST.md` at the project root; the code source
/// of truth for "what text/icon colour sits on which filled surface" is
/// `raqim_contrast.dart` ([RaqimSurface]).
///
/// The rule in one line:
/// - solid green / blue / red fills -> white content, never ink;
/// - tints (`greenTint`, `tealTint`, `amberTint`, `dangerTint`, `soft`)
///   -> dark hue content, never white;
/// - amber (`reward`) and sun -> ink content, never white;
/// - `brand` (#00A572) and `greenFab` (#009A6C) only reach 3:1 with white, so
///   they carry icons / large bold text only — small text on green uses
///   [greenDeep] (#007E59, 5.09:1).
///
/// All surfaces are flat: no shadows, no glow, no gradients.
class AppColors {
  AppColors._();

  // ── Identity «و» — solid fills (white content only) ─────────────────────
  /// Brand green #00A572 — white on it is 3.17:1: icons / large bold text only.
  static const Color brand = Color(0xFF00A572);

  /// Deep green #007E59 — 5.09:1 with white: the green surface for small text.
  static const Color greenDeep = Color(0xFF007E59);

  /// FAB green #009A6C — 3.60:1 with white: icon-only floating button.
  static const Color greenFab = Color(0xFF009A6C);

  /// Primary CTA blue-teal #075E7E — 7.21:1 with white (AAA).
  static const Color cta = Color(0xFF075E7E);

  /// Deep teal #004C69 — 9.38:1 with white (AAA).
  static const Color teal = Color(0xFF004C69);

  /// Light teal #0B7194 — 5.52:1 with white.
  static const Color tealLight = Color(0xFF0B7194);

  /// Danger #B4462A — 5.45:1 with white.
  static const Color danger = Color(0xFFB4462A);

  /// Amber #F59E0B — light fill: ink content only (6.65:1); white is banned.
  static const Color amber = Color(0xFFF59E0B);

  /// Sun #FFC94D — light fill: ink content only (9.33:1).
  static const Color sun = Color(0xFFFFC94D);

  // ── Identity «و» — tints (dark hue content only, never white) ───────────
  /// Green tint #E6F6F0 — `greenDeep` on it is 4.55:1.
  static const Color greenTint = Color(0xFFE6F6F0);

  /// Teal tint #DCEEF5 — `teal` on it is 7.86:1.
  static const Color tealTint = Color(0xFFDCEEF5);

  /// Amber tint #FFF1D5 — `amberDeep` (#845000) on it is 6.01:1.
  static const Color amberTint = Color(0xFFFFF1D5);

  /// Danger tint #FBEDE8 — `danger` on it is 4.77:1.
  static const Color dangerTint = Color(0xFFFBEDE8);

  /// Soft neutral #F1F6F3 — `ink2` on it is 6.66:1.
  static const Color soft = Color(0xFFF1F6F3);

  // ── Brand / Quran / success (green) ─────────────────────────────────────
  static const Color brandPressed = greenDeep;
  static const Color brandText = greenDeep;
  static const Color brandBorder = Color(0xFF8FD9BF);
  static const Color brandTint = greenTint;

  // ── Info / headings (deep teal) ─────────────────────────────────────────
  static const Color info = teal;
  static const Color infoLight = tealLight;
  static const Color infoTint = tealTint;

  // ── Reward (amber) ──────────────────────────────────────────────────────
  static const Color reward = amber;
  static const Color rewardText = Color(0xFF845000);

  // ── Danger / late ───────────────────────────────────────────────────────
  static const Color dangerText = danger;

  // ── Accent (teal) — matn / tajweed / admin ──────────────────────────────
  static const Color accentMatn = tealLight;
  static const Color accentMatnText = teal;

  // ── Surfaces ────────────────────────────────────────────────────────────
  /// Page background (cream) #F8F6F0 — ink 13.21:1, ink2 6.73:1.
  static const Color surfacePage = Color(0xFFF8F6F0);
  static const Color background = surfacePage;

  /// Cards / sheets / fields (paper) #FFFFFF — ink 14.28:1, ink2 7.27:1.
  static const Color surfaceCard = Color(0xFFFFFFFF);

  /// Subtle surface #F1F6F3 (= [soft]).
  static const Color surfaceSubtle = soft;

  // ── Text ────────────────────────────────────────────────────────────────
  /// Ink #0E2E3A — primary text (13.21 on background, 14.28 on paper).
  static const Color textPrimary = Color(0xFF0E2E3A);

  /// Ink2 #3D5B66 — secondary text (6.73 on background, 7.27 on paper).
  static const Color textSecondary = Color(0xFF3D5B66);

  /// Readable muted #5E747C — 4.56 on background, 4.92 on paper (AA).
  static const Color textMuted = Color(0xFF5E747C);

  /// Old muted #6F858D — decorative / large text only (3.59 on background,
  /// 3.88 on paper: fails 4.5 for normal text).
  static const Color mutedDecorative = Color(0xFF6F858D);

  // ── Borders ─────────────────────────────────────────────────────────────
  /// Structural hairline #E9F0EC (cards, dividers).
  static const Color borderStructural = Color(0xFFE9F0EC);

  /// Card / control outline #DCEAE5.
  static const Color line2 = Color(0xFFDCEAE5);

  /// Stronger outline for outlined buttons / checkboxes #CBE0D8.
  static const Color line3 = Color(0xFFCBE0D8);

  /// Character-art palette (flat, no gradients) — identity «و» hues.
  static const List<Color> characterArt = [
    sun, // sun
    amber, // amber
    danger, // danger
    tealLight, // teal light
    brand, // brand green
    teal, // deep teal
  ];

  // ── Semantic tokens (round 8) ───────────────────────────────────────────
  static const Color scrimSheet = Color(0x8A000000);
  static const Color scrimDialog = Color(0x80000000);
  static const Color scrimSoft = Color(0x38000000);
  static const Color dangerOutlineBorder = Color(0xFFE2A999);
  static const Color dangerSurface = Color(0xFFFFFBF9);
  static const Color starGold = Color(0xFFF0CF92);
  static const Color greenLight = Color(0xFFE1F5ED);
  static const Color neutralFill = Color(0xFFEEF1F0);
  static const Color softBlue = Color(0xFFBFE1EF);
  static const Color accentViolet = Color(0xFF7C3AED);
  static const Color controlOff = Color(0xFFC9DAD5);
  static const Color growTrack = Color(0xFFE3F0EB);
  static const Color brandFlash = Color(0xFF7FE3BE);
  static const Color sessionSurface = Color(0xFFF3FAF7);
  static const Color sessionOutline = Color(0xFFB7E3D2);

  // ── Backward-compatible aliases (older widgets) ─────────────────────────
  static const Color emerald = brand;
  static const Color emeraldDark = brandPressed;
  static const Color emeraldLight = brandBorder;
  static const Color gold = reward;
  static const Color goldDark = rewardText;
  static const Color sky = infoLight;
  static const Color skyDark = info;
  static const Color coral = danger;
  static const Color coralDark = dangerText;
  static const Color violet = accentMatn;
  static const Color violetDark = accentMatnText;
  static const Color ink = textPrimary;
  static const Color mist = textMuted;
  static const Color fog = surfaceSubtle;

  /// Identity `paper` = white cards/sheets (keeps the old white value).
  static const Color paper = surfaceCard;
}
