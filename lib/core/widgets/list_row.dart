import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_shadows.dart';

/// List row on a paper squircle surface ([RaqimRadii.r5] = 33.6) with a
/// hairline border and the light identity shadow ([RaqimShadows.card]);
/// [selected] rows switch to the green tint and brand outline. The shadow is
/// painted by an outer [DecoratedBox] and the ink ripple by a transparent
/// inner [Material] clipped to the same squircle, so neither is cut off.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final textTheme = Theme.of(context).textTheme;
    final shape = RaqimRadii.squircle(
      RaqimRadii.r5,
      side: BorderSide(
        color: selected ? tokens.brandBorder : tokens.borderStructural,
      ),
    );
    final content = Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: selected ? tokens.brandTint : tokens.surfaceCard,
        shape: shape,
        shadows: RaqimShadows.card,
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: content,
          ),
        ),
      ),
    );
  }
}
