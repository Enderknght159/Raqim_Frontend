import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/permissions.dart';
import '../widgets/admin_empty_hint.dart';
import '../widgets/content_assets_section.dart';

/// E6 — «المحتوى» tab: a segmented list per content family.
///
/// Matns and subjects each keep their own list, cache and edit/delete actions;
/// the old «مكتبة المحتوى» / «أدوات المحتوى» rows are gone.
class AdminContentScreen extends StatefulWidget {
  const AdminContentScreen({super.key});

  @override
  State<AdminContentScreen> createState() => _AdminContentScreenState();
}

class _AdminContentScreenState extends State<AdminContentScreen> {
  ContentAssetKind _selected = ContentAssetKind.matn;

  @override
  Widget build(BuildContext context) {
    final kinds = [
      for (final kind in ContentAssetKind.values)
        if (canViewModule(context, kind.module)) kind,
    ];
    if (kinds.isEmpty) {
      return const Scaffold(
        body: AdminEmptyHint(
          icon: Icons.lock_outline,
          message: 'لا صلاحية لعرض المتون والمواد',
        ),
      );
    }
    final selected = kinds.contains(_selected) ? _selected : kinds.first;
    return Scaffold(
      body: Column(
        children: [
          if (kinds.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: _ContentSegments(
                kinds: kinds,
                selected: selected,
                onChanged: (kind) => setState(() => _selected = kind),
              ),
            ),
          Expanded(child: ContentAssetsSection(kind: selected)),
        ],
      ),
    );
  }
}

/// 44px segmented chips for the visible content families.
class _ContentSegments extends StatelessWidget {
  const _ContentSegments({
    required this.kinds,
    required this.selected,
    required this.onChanged,
  });

  final List<ContentAssetKind> kinds;
  final ContentAssetKind selected;
  final ValueChanged<ContentAssetKind> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < kinds.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _SegmentButton(
              kind: kinds[i],
              selected: kinds[i] == selected,
              onTap: () => onChanged(kinds[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.kind,
    required this.selected,
    required this.onTap,
  });

  final ContentAssetKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final foreground = selected ? tokens.brandText : tokens.textSecondary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(tokens.radiusSmall),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? tokens.brandTint : tokens.surfaceCard,
            borderRadius: BorderRadius.circular(tokens.radiusSmall),
            border: Border.all(
              color: selected ? tokens.brandBorder : tokens.borderStructural,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(kind.icon, size: 16, color: foreground),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  kind.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
