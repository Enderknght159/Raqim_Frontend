import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../icons/raqim_icons.dart';

/// Renders one of the 101 Raqim identity icons (`RaqimIcons.*`).
///
/// The icon inherits its colour from [IconTheme] (like [Icon]) unless [color]
/// is given. On coloured solid surfaces always pass the surface's content
/// colour (`RaqimSurface.x.on`) so contrast is never guessed — see
/// `docs/CONTRAST.md`.
///
/// Performance: `flutter_svg` caches decoded vector pictures per asset, so
/// reusing the same [RaqimIcon] across a list does not re-parse the SVG.
class RaqimIcon extends StatelessWidget {
  const RaqimIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.color,
    this.semanticLabel,
    this.matchTextDirection = false,
  });

  /// One of the constants in [RaqimIcons].
  final String name;
  final double size;
  final Color? color;

  /// Screen-reader label. When null the icon is treated as decorative.
  final String? semanticLabel;

  /// Flip the glyph in RTL layouts (for directional arrows).
  final bool matchTextDirection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resolved =
        color ?? IconTheme.of(context).color ?? theme.colorScheme.onSurface;
    return SvgPicture.asset(
      '${RaqimIcons.assetDir}$name.svg',
      width: size,
      height: size,
      fit: BoxFit.contain,
      colorFilter: ColorFilter.mode(resolved, BlendMode.srcIn),
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      matchTextDirection: matchTextDirection,
      placeholderBuilder: (_) => SizedBox(width: size, height: size),
    );
  }
}
