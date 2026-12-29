import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';
import 'icon_tile.dart';

/// Card showing the first [limit] rows + a "عرض المزيد" button which
/// navigates to a full screen (or opens a sheet) via [onShowAll].
/// Inherits [AppCard]'s identity surface (r5 squircle + card shadow).
class PreviewListCard extends StatelessWidget {
  const PreviewListCard({
    super.key,
    required this.children,
    this.limit = 3,
    this.onShowAll,
    this.showMoreLabel = 'عرض المزيد',
    this.title,
    this.icon,
  });

  final List<Widget> children;
  final int limit;
  final VoidCallback? onShowAll;
  final String showMoreLabel;
  final String? title;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final textTheme = Theme.of(context).textTheme;
    final preview = children.take(limit).toList();
    return AppCard(
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: [
                  if (icon != null) ...[
                    IconTile(
                      icon: icon,
                      color: AppColors.greenDeep,
                      size: 32,
                      iconSize: 17,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      title!,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          for (final child in preview) child,
          if (children.length > limit)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: TextButton(
                onPressed: onShowAll,
                child: Text(
                  '$showMoreLabel (${children.length})',
                  style: textTheme.labelLarge?.copyWith(
                    color: tokens.brandText,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
