import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/raqim_type.dart';
import 'icon_tile.dart';

/// Section header: icon in an [IconTile] + title + optional subtitle and
/// trailing action/badge.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.icon,
    this.iconName,
    this.color,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final IconData? icon;
  final String? iconName;
  final Color? color;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Row(
      children: [
        if (icon != null || iconName != null) ...[
          IconTile(
            icon: icon,
            iconName: iconName,
            color: color,
            size: 36,
            iconSize: 18,
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.title,
                  color: tokens.textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
