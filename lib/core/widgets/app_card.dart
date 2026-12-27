import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/raqim_radii.dart';

/// Flat, rounded paper surface used for cards across the app (light mode).
///
/// Style rule: **no shadows/gradients/glow** — depth comes from a hairline
/// border and the soft squircle corners ([RaqimRadii.squircle], radius 22).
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

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final shape = RaqimRadii.squircle(
      radius ?? RaqimRadii.lg,
      side: BorderSide(
        color: borderColor ?? tokens.borderStructural,
        width: borderWidth,
      ),
    );
    final fill = color ?? tokens.surfaceCard;

    if (onTap == null && onLongPress == null) {
      return DecoratedBox(
        decoration: ShapeDecoration(color: fill, shape: shape),
        child: Padding(padding: padding, child: child),
      );
    }
    return Material(
      color: fill,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        customBorder: shape,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
