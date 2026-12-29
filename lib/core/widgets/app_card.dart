import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_shadows.dart';

/// Rounded paper surface used for cards across the app (light mode).
///
/// Style rule: soft Raqim squircle corners ([RaqimRadii.r5] = 33.6, legacy
/// `22` callers still work), a hairline border and the light identity shadow
/// ([RaqimShadows.card]) — no gradients and no glow. The shadow lives on an
/// outer [DecoratedBox] so it is never clipped; tappable cards paint the ink
/// ripple on a transparent inner [Material] clipped to the same squircle.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.borderWidth = 1,
    this.radius,
    this.shadow = RaqimShadows.card,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;

  /// Card background color. Defaults to `tokens.surfaceCard`.
  final Color? color;

  /// Tinted outline color; defaults to `tokens.borderStructural`.
  final Color? borderColor;

  final double borderWidth;
  final double? radius;

  /// Soft drop shadow drawn outside the card outline. Defaults to
  /// [RaqimShadows.card]; pass `const []` for a flat surface or
  /// [RaqimShadows.stat] for floating stat cards.
  final List<BoxShadow> shadow;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final shape = RaqimRadii.squircle(
      radius ?? RaqimRadii.r5,
      side: BorderSide(
        color: borderColor ?? tokens.borderStructural,
        width: borderWidth,
      ),
    );
    final fill = color ?? tokens.surfaceCard;

    if (onTap == null && onLongPress == null) {
      return DecoratedBox(
        decoration: ShapeDecoration(
          color: fill,
          shape: shape,
          shadows: shadow,
        ),
        child: Padding(padding: padding, child: child),
      );
    }
    return DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: shape, shadows: shadow),
      child: Material(
        type: MaterialType.transparency,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          customBorder: shape,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
