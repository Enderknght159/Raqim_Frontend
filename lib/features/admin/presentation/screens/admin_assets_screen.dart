import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/responsive_page.dart';
import '../../../../shared/permissions.dart';
import '../widgets/admin_empty_hint.dart';
import '../widgets/content_assets_section.dart';

/// E9 — Content assets screen, filtered by `?type=matn|subject`.
///
/// Old `/admin/assets` links without a `type` keep working and show matns.
/// Legacy `?type=distributable` links fall back to matns as well.
class AdminAssetsScreen extends StatelessWidget {
  const AdminAssetsScreen({super.key});

  ContentAssetKind _kindOf(BuildContext context) {
    String? type;
    try {
      type = GoRouterState.of(context).uri.queryParameters['type'];
    } catch (_) {
      // Mounted outside a GoRouter (standalone widget tests).
      type = null;
    }
    return contentAssetKindFromType(type) ?? ContentAssetKind.matn;
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kindOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('المحتوى')),
      body: canViewModule(context, kind.module)
          ? ResponsivePage(
              maxWidth: 1100,
              child: ContentAssetsSection(kind: kind),
            )
          : AdminEmptyHint(
              icon: Icons.lock_outline,
              message: 'لا صلاحية لعرض ${kind.label}',
            ),
    );
  }
}
