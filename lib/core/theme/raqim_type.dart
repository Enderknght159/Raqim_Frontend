import 'package:flutter/material.dart';

/// One step of Raqim's fixed type scale.
///
/// Sizes are **logical pixels** (device independent) and never change with
/// screen width, orientation or device pixel ratio. The only runtime change
/// allowed is the user's system text scale, clamped by [RaqimType.clampScaler].
@immutable
class RaqimTextToken {
  const RaqimTextToken(
    this.name,
    this.size,
    this.weight,
    this.height, {
    this.tabular = false,
  });

  final String name;
  final double size;
  final FontWeight weight;
  final double height;

  /// Whether digits use tabular (fixed-width) figures.
  final bool tabular;

  TextStyle style({Color? color}) => TextStyle(
    fontFamily: RaqimType.fontFamily,
    fontSize: size,
    fontWeight: weight,
    height: height,
    color: color,
    fontFeatures: tabular ? RaqimType.tabularFigures : null,
  );

  @override
  String toString() => '$name(${size}px / ${weight.value} / $height)';
}

/// Raqim typography — the single source of truth for every font size.
///
/// Written rule: `TYPOGRAPHY.md` at the project root. Tests:
/// `test/raqim_type_test.dart`.
///
/// Rules in one line:
/// - every text uses one of [all] (fixed logical px, never width-derived);
/// - the system text scale is clamped to [minScaleFactor]..[maxScaleFactor];
/// - compact controls absorb scale with `FittedBox(fit: scaleDown)` and
///   flowing text wraps inside growing containers (min-height, never height).
abstract final class RaqimType {
  static const String fontFamily = 'Baloo Bhaijaan 2';

  /// Lowest system text scale honoured (accessibility: smaller text).
  static const double minScaleFactor = 0.9;

  /// Highest system text scale honoured. 1.3 keeps every dense Arabic label
  /// readable without breaking fixed-height controls.
  static const double maxScaleFactor = 1.3;

  /// Design baseline used to *draw* the screens; text itself never scales
  /// with width. Only layout breakpoints (see `AppBreakpoints`) react.
  static const double baselineWidth = 360;

  // ── Scale ────────────────────────────────────────────────────────────────
  static const RaqimTextToken display = RaqimTextToken(
    'display',
    34,
    FontWeight.w800,
    1.2,
  );
  static const RaqimTextToken h1 = RaqimTextToken(
    'h1',
    26,
    FontWeight.w800,
    1.3,
  );
  static const RaqimTextToken h2 = RaqimTextToken(
    'h2',
    22,
    FontWeight.w800,
    1.35,
  );
  static const RaqimTextToken h3 = RaqimTextToken(
    'h3',
    19,
    FontWeight.w800,
    1.4,
  );
  static const RaqimTextToken title = RaqimTextToken(
    'title',
    17,
    FontWeight.w800,
    1.45,
  );
  static const RaqimTextToken bodyLg = RaqimTextToken(
    'bodyLg',
    16,
    FontWeight.w600,
    1.55,
  );
  static const RaqimTextToken body = RaqimTextToken(
    'body',
    15,
    FontWeight.w600,
    1.6,
  );
  static const RaqimTextToken bodySm = RaqimTextToken(
    'bodySm',
    13,
    FontWeight.w600,
    1.55,
  );
  static const RaqimTextToken label = RaqimTextToken(
    'label',
    12,
    FontWeight.w700,
    1.4,
  );
  static const RaqimTextToken caption = RaqimTextToken(
    'caption',
    11,
    FontWeight.w700,
    1.4,
  );
  static const RaqimTextToken micro = RaqimTextToken(
    'micro',
    10,
    FontWeight.w700,
    1.35,
  );
  static const RaqimTextToken button = RaqimTextToken(
    'button',
    15,
    FontWeight.w800,
    1.2,
  );
  static const RaqimTextToken buttonSm = RaqimTextToken(
    'buttonSm',
    13,
    FontWeight.w800,
    1.2,
  );
  static const RaqimTextToken stat = RaqimTextToken(
    'stat',
    24,
    FontWeight.w800,
    1.15,
    tabular: true,
  );

  /// Every approved token, ordered from largest to smallest.
  static const List<RaqimTextToken> all = [
    display,
    stat,
    h1,
    h2,
    h3,
    title,
    bodyLg,
    body,
    button,
    bodySm,
    buttonSm,
    label,
    caption,
    micro,
  ];

  /// Tabular figures for numbers in tables, stats and money.
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  /// Icons / UI graphics follow the same fixed-pixel discipline.
  static const double iconSm = 18;
  static const double iconMd = 20;
  static const double iconLg = 24;
  static const double iconXl = 28;

  /// Clamp any [TextScaler] (system accessibility scale) to the supported
  /// range so layouts never collapse or explode across devices.
  static TextScaler clampScaler(TextScaler scaler) => scaler.clamp(
    minScaleFactor: minScaleFactor,
    maxScaleFactor: maxScaleFactor,
  );

  /// Style shorthand: `RaqimType.styleOf(RaqimType.h3, color: ink)`.
  static TextStyle styleOf(RaqimTextToken token, {Color? color}) =>
      token.style(color: color);

  /// The single [TextTheme] every Material widget reads.
  ///
  /// Mapping:
  /// displayL/M/S → display · headlineL → h1 · headlineM → h2 · headlineS → h3
  /// titleL → h2 · titleM → title · titleS → body w700 · bodyL → bodyLg
  /// bodyM → body · bodyS → bodySm · labelL → button · labelM → buttonSm
  /// labelS → caption.
  static TextTheme textTheme({required Color ink, required Color ink2}) {
    TextStyle s(RaqimTextToken t, Color c) => t.style(color: c);
    return TextTheme(
      displayLarge: s(display, ink),
      displayMedium: s(display, ink),
      displaySmall: s(display, ink),
      headlineLarge: s(h1, ink),
      headlineMedium: s(h2, ink),
      headlineSmall: s(h3, ink),
      titleLarge: s(h2, ink),
      titleMedium: s(title, ink),
      titleSmall: s(body, ink).copyWith(fontWeight: FontWeight.w700),
      bodyLarge: s(bodyLg, ink),
      bodyMedium: s(body, ink),
      bodySmall: s(bodySm, ink2),
      labelLarge: s(button, ink),
      labelMedium: s(buttonSm, ink),
      labelSmall: s(caption, ink2),
    );
  }
}
