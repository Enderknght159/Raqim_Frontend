import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../widgets/raqim_page_transitions.dart';
import 'app_colors.dart';
import 'raqim_type.dart';

/// Design tokens exposed as a [ThemeExtension]: the identity «و» semantic
/// palette, radii and the flat style (no shadows, no gradients). Light mode
/// only (dark deferred). The palette mapping and the binding contrast rule
/// live in `CONTRAST.md` / `app_colors.dart` / `raqim_contrast.dart`.
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.brand,
    required this.brandPressed,
    required this.brandBorder,
    required this.brandTint,
    required this.brandText,
    required this.info,
    required this.infoLight,
    required this.infoTint,
    required this.reward,
    required this.rewardText,
    required this.danger,
    required this.dangerText,
    required this.accentMatn,
    required this.accentMatnText,
    required this.surfacePage,
    required this.surfaceCard,
    required this.surfaceSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.borderStructural,
    required this.borderInteractive,
    required this.radiusSmall,
    required this.radiusMedium,
    required this.radiusLarge,
  });

  // Brand / Quran / success
  final Color brand;
  final Color brandPressed;
  final Color brandBorder;
  final Color brandTint;
  final Color brandText;

  // Info / headings
  final Color info;
  final Color infoLight;
  final Color infoTint;

  // Reward
  final Color reward;
  final Color rewardText;

  // Danger
  final Color danger;
  final Color dangerText;

  // Accent (matn/tajweed/admin)
  final Color accentMatn;
  final Color accentMatnText;

  // Surfaces
  final Color surfacePage;
  final Color surfaceCard;
  final Color surfaceSubtle;

  // Text
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  // Borders
  final Color borderStructural;
  final Color borderInteractive;

  final double radiusSmall;
  final double radiusMedium;
  final double radiusLarge;

  static const AppTokens light = AppTokens(
    brand: AppColors.brand,
    brandPressed: AppColors.brandPressed,
    brandBorder: AppColors.brandBorder,
    brandTint: AppColors.brandTint,
    brandText: AppColors.brandText,
    info: AppColors.info,
    infoLight: AppColors.infoLight,
    infoTint: AppColors.infoTint,
    reward: AppColors.reward,
    rewardText: AppColors.rewardText,
    danger: AppColors.danger,
    dangerText: AppColors.dangerText,
    accentMatn: AppColors.accentMatn,
    accentMatnText: AppColors.accentMatnText,
    surfacePage: AppColors.surfacePage,
    surfaceCard: AppColors.surfaceCard,
    surfaceSubtle: AppColors.surfaceSubtle,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textMuted: AppColors.textMuted,
    borderStructural: AppColors.borderStructural,
    borderInteractive: AppColors.brandBorder,
    radiusSmall: 12,
    radiusMedium: 16,
    radiusLarge: 22,
  );

  @override
  AppTokens copyWith({
    Color? brand,
    Color? brandPressed,
    Color? brandBorder,
    Color? brandTint,
    Color? brandText,
    Color? info,
    Color? infoLight,
    Color? infoTint,
    Color? reward,
    Color? rewardText,
    Color? danger,
    Color? dangerText,
    Color? accentMatn,
    Color? accentMatnText,
    Color? surfacePage,
    Color? surfaceCard,
    Color? surfaceSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? borderStructural,
    Color? borderInteractive,
    double? radiusSmall,
    double? radiusMedium,
    double? radiusLarge,
  }) {
    return AppTokens(
      brand: brand ?? this.brand,
      brandPressed: brandPressed ?? this.brandPressed,
      brandBorder: brandBorder ?? this.brandBorder,
      brandTint: brandTint ?? this.brandTint,
      brandText: brandText ?? this.brandText,
      info: info ?? this.info,
      infoLight: infoLight ?? this.infoLight,
      infoTint: infoTint ?? this.infoTint,
      reward: reward ?? this.reward,
      rewardText: rewardText ?? this.rewardText,
      danger: danger ?? this.danger,
      dangerText: dangerText ?? this.dangerText,
      accentMatn: accentMatn ?? this.accentMatn,
      accentMatnText: accentMatnText ?? this.accentMatnText,
      surfacePage: surfacePage ?? this.surfacePage,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      borderStructural: borderStructural ?? this.borderStructural,
      borderInteractive: borderInteractive ?? this.borderInteractive,
      radiusSmall: radiusSmall ?? this.radiusSmall,
      radiusMedium: radiusMedium ?? this.radiusMedium,
      radiusLarge: radiusLarge ?? this.radiusLarge,
    );
  }

  @override
  AppTokens lerp(AppTokens? other, double t) {
    if (other == null) return this;
    return AppTokens(
      brand: Color.lerp(brand, other.brand, t)!,
      brandPressed: Color.lerp(brandPressed, other.brandPressed, t)!,
      brandBorder: Color.lerp(brandBorder, other.brandBorder, t)!,
      brandTint: Color.lerp(brandTint, other.brandTint, t)!,
      brandText: Color.lerp(brandText, other.brandText, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoLight: Color.lerp(infoLight, other.infoLight, t)!,
      infoTint: Color.lerp(infoTint, other.infoTint, t)!,
      reward: Color.lerp(reward, other.reward, t)!,
      rewardText: Color.lerp(rewardText, other.rewardText, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      accentMatn: Color.lerp(accentMatn, other.accentMatn, t)!,
      accentMatnText: Color.lerp(accentMatnText, other.accentMatnText, t)!,
      surfacePage: Color.lerp(surfacePage, other.surfacePage, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      borderStructural: Color.lerp(
        borderStructural,
        other.borderStructural,
        t,
      )!,
      borderInteractive: Color.lerp(
        borderInteractive,
        other.borderInteractive,
        t,
      )!,
      radiusSmall: lerpDouble(radiusSmall, other.radiusSmall, t)!,
      radiusMedium: lerpDouble(radiusMedium, other.radiusMedium, t)!,
      radiusLarge: lerpDouble(radiusLarge, other.radiusLarge, t)!,
    );
  }
}

/// Centralised theme factory — identity round 6 «و» (flat: elevation 0,
/// transparent tints, no shadows or gradients). **Light is the only active
/// theme** (dark deferred); [dark] is kept as an alias so older call-sites and
/// tests keep compiling.
///
/// The theme is built once and cached: `RaqimApp.build` reads it on every
/// rebuild. Colours and the contrast rule follow `CONTRAST.md`
/// (`raqim_contrast.dart` is the code source of truth for content on filled
/// surfaces); type follows `raqim_type.dart`.
class AppTheme {
  AppTheme._();

  static final ThemeData _light = _buildLight();

  static ThemeData light() => _light;

  static ThemeData dark() => _light;

  static ThemeData _buildLight() {
    const tokens = AppTokens.light;
    const ink = AppColors.textPrimary;
    const ink2 = AppColors.textSecondary;
    const white = Colors.white;
    const transparent = Colors.transparent;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.brand,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.greenDeep,
          onPrimary: white,
          primaryContainer: AppColors.greenTint,
          onPrimaryContainer: AppColors.greenDeep,
          secondary: AppColors.tealLight,
          onSecondary: white,
          secondaryContainer: AppColors.tealTint,
          onSecondaryContainer: AppColors.teal,
          tertiary: AppColors.amber,
          onTertiary: ink,
          tertiaryContainer: AppColors.amberTint,
          onTertiaryContainer: AppColors.rewardText,
          error: AppColors.danger,
          onError: white,
          errorContainer: AppColors.dangerTint,
          onErrorContainer: AppColors.danger,
          surface: AppColors.background,
          onSurface: ink,
          onSurfaceVariant: ink2,
          outline: AppColors.line2,
          outlineVariant: AppColors.line3,
          surfaceContainerLowest: AppColors.surfaceCard,
          surfaceContainerLow: AppColors.surfaceCard,
          surfaceContainer: AppColors.soft,
          surfaceContainerHigh: AppColors.soft,
          surfaceContainerHighest: AppColors.soft,
          surfaceTint: transparent,
          shadow: transparent,
          scrim: const Color(0x990E2E3A),
        );

    final textTheme = RaqimType.textTheme(ink: ink, ink2: ink2);

    final primaryButtonStyle = ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith<Color?>(
        (states) =>
            states.contains(WidgetState.disabled) ? AppColors.soft : AppColors.greenDeep,
      ),
      foregroundColor: WidgetStateProperty.resolveWith<Color?>(
        (states) => states.contains(WidgetState.disabled) ? ink2 : white,
      ),
      overlayColor: const WidgetStatePropertyAll(Color(0x1FFFFFFF)),
      elevation: const WidgetStatePropertyAll(0),
      shadowColor: const WidgetStatePropertyAll(transparent),
      surfaceTintColor: const WidgetStatePropertyAll(transparent),
      minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      textStyle: WidgetStatePropertyAll(
        RaqimType.styleOf(RaqimType.button, color: white),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      fontFamily: RaqimType.fontFamily,
      scaffoldBackgroundColor: AppColors.surfacePage,
      splashFactory: InkRipple.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: RaqimPageTransitionsBuilder(),
          TargetPlatform.iOS: RaqimPageTransitionsBuilder(),
          TargetPlatform.fuchsia: RaqimPageTransitionsBuilder(),
          TargetPlatform.linux: RaqimPageTransitionsBuilder(),
          TargetPlatform.macOS: RaqimPageTransitionsBuilder(),
          TargetPlatform.windows: RaqimPageTransitionsBuilder(),
        },
      ),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      extensions: const [tokens],
      appBarTheme: AppBarThemeData(
        backgroundColor: AppColors.surfacePage,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: transparent,
        surfaceTintColor: transparent,
        centerTitle: false,
        titleTextStyle: RaqimType.styleOf(RaqimType.title, color: ink),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceCard,
        elevation: 0,
        shadowColor: transparent,
        surfaceTintColor: transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLarge),
          side: const BorderSide(
            color: AppColors.borderStructural,
            width: 1.2,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borderStructural,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.surfaceCard,
        hintStyle: RaqimType.styleOf(RaqimType.bodySm, color: AppColors.textMuted),
        labelStyle: RaqimType.styleOf(RaqimType.body, color: ink2),
        prefixIconColor: ink2,
        suffixIconColor: ink2,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: _outlineBorder(tokens.radiusMedium, AppColors.line2, 1.2),
        enabledBorder: _outlineBorder(tokens.radiusMedium, AppColors.line2, 1.2),
        focusedBorder: _outlineBorder(
          tokens.radiusMedium,
          AppColors.greenDeep,
          2,
        ),
        errorBorder: _outlineBorder(tokens.radiusMedium, AppColors.danger, 1.5),
        focusedErrorBorder: _outlineBorder(
          tokens.radiusMedium,
          AppColors.danger,
          1.5,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.soft,
        selectedColor: AppColors.brandTint,
        secondarySelectedColor: AppColors.brandTint,
        checkmarkColor: AppColors.greenDeep,
        elevation: 0,
        pressElevation: 0,
        shadowColor: transparent,
        surfaceTintColor: transparent,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        side: const BorderSide(color: AppColors.line2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusSmall),
        ),
        labelStyle: RaqimType.styleOf(RaqimType.buttonSm, color: ink2),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentTextStyle: RaqimType.styleOf(RaqimType.bodySm, color: white),
        actionTextColor: white,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceCard,
        elevation: 0,
        shadowColor: transparent,
        surfaceTintColor: transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        titleTextStyle: RaqimType.styleOf(RaqimType.h3, color: ink),
        contentTextStyle: RaqimType.styleOf(RaqimType.body, color: ink2),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surfaceCard,
        modalBackgroundColor: AppColors.surfaceCard,
        elevation: 0,
        modalElevation: 0,
        shadowColor: transparent,
        surfaceTintColor: transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        clipBehavior: Clip.antiAlias,
        showDragHandle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        backgroundColor: AppColors.surfaceCard,
        indicatorColor: AppColors.brandTint,
        shadowColor: transparent,
        surfaceTintColor: transparent,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          final selected = states.contains(WidgetState.selected);
          return RaqimType.label
              .style(color: selected ? AppColors.greenDeep : ink2)
              .copyWith(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
              );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.greenDeep : ink2,
            size: RaqimType.iconLg,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        elevation: 0,
        backgroundColor: AppColors.surfaceCard,
        indicatorColor: AppColors.brandTint,
        selectedIconTheme: const IconThemeData(
          color: AppColors.greenDeep,
          size: RaqimType.iconLg,
        ),
        unselectedIconTheme: const IconThemeData(
          color: ink2,
          size: RaqimType.iconLg,
        ),
        selectedLabelTextStyle: RaqimType.label
            .style(color: AppColors.greenDeep)
            .copyWith(fontWeight: FontWeight.w800),
        unselectedLabelTextStyle: RaqimType.label.style(color: ink2),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.surfaceCard,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppColors.greenDeep,
        unselectedItemColor: ink2,
        selectedIconTheme: const IconThemeData(
          color: AppColors.greenDeep,
          size: RaqimType.iconLg,
        ),
        unselectedIconTheme: const IconThemeData(
          color: ink2,
          size: RaqimType.iconLg,
        ),
        selectedLabelStyle: RaqimType.label
            .style(color: AppColors.greenDeep)
            .copyWith(fontWeight: FontWeight.w800),
        unselectedLabelStyle: RaqimType.label.style(color: ink2),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButtonStyle),
      filledButtonTheme: FilledButtonThemeData(style: primaryButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.mutedDecorative
                : AppColors.greenDeep,
          ),
          backgroundColor: const WidgetStatePropertyAll(transparent),
          side: WidgetStateProperty.resolveWith<BorderSide?>(
            (states) => states.contains(WidgetState.disabled)
                ? const BorderSide(color: AppColors.line2, width: 1.4)
                : const BorderSide(color: AppColors.line3, width: 1.4),
          ),
          elevation: const WidgetStatePropertyAll(0),
          shadowColor: const WidgetStatePropertyAll(transparent),
          surfaceTintColor: const WidgetStatePropertyAll(transparent),
          minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          textStyle: WidgetStatePropertyAll(RaqimType.styleOf(RaqimType.button)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.mutedDecorative
                : AppColors.greenDeep,
          ),
          textStyle: WidgetStatePropertyAll(RaqimType.styleOf(RaqimType.button)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.mutedDecorative
                : ink2,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.greenFab,
        foregroundColor: white,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        disabledElevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        sizeConstraints: const BoxConstraints.tightFor(width: 58, height: 58),
        extendedTextStyle: RaqimType.styleOf(RaqimType.button, color: white),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.disabled)
              ? AppColors.mutedDecorative
              : white,
        ),
        trackColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.selected) &&
                  !states.contains(WidgetState.disabled)
              ? AppColors.greenDeep
              : AppColors.soft,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.selected)
              ? transparent
              : AppColors.line2,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.greenDeep
              : transparent,
        ),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? BorderSide.none
              : const BorderSide(color: AppColors.line3, width: 1.6),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.greenDeep
              : ink2,
        ),
        overlayColor: const WidgetStatePropertyAll(AppColors.surfaceCard),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.greenDeep,
        linearTrackColor: AppColors.soft,
        circularTrackColor: AppColors.soft,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: ink,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: RaqimType.styleOf(RaqimType.caption, color: white),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        preferBelow: true,
        waitDuration: const Duration(milliseconds: 400),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.greenDeep,
        selectionColor: AppColors.brandTint,
        selectionHandleColor: AppColors.greenDeep,
      ),
      listTileTheme: ListTileThemeData(
        textColor: ink,
        iconColor: ink2,
        titleTextStyle: RaqimType.styleOf(RaqimType.body, color: ink),
        subtitleTextStyle: RaqimType.styleOf(RaqimType.bodySm, color: ink2),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surfaceCard,
        elevation: 0,
        shadowColor: transparent,
        surfaceTintColor: transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.line2),
        ),
        textStyle: RaqimType.styleOf(RaqimType.body, color: ink),
      ),
    );
  }

  static OutlineInputBorder _outlineBorder(
    double radius,
    Color color,
    double width,
  ) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: BorderSide(color: color, width: width),
  );
}
