import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/responsive_scope.dart';
import '../../../core/widgets/responsive_shell.dart';
import '../data/admin_repository.dart';
import 'admin_navigation.dart';

/// Provides the [AdminRepository] to all admin screens.
class AdminRepositoryScope extends InheritedWidget {
  const AdminRepositoryScope({
    super.key,
    required this.repository,
    required super.child,
  });

  final AdminRepository repository;

  static AdminRepository of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AdminRepositoryScope>();
    assert(scope != null, 'AdminRepositoryScope is missing in the tree');
    return scope!.repository;
  }

  @override
  bool updateShouldNotify(AdminRepositoryScope old) =>
      old.repository != repository;
}

/// Admin/supervision shell: tabs filtered by the account's server capabilities
/// (a scoped supervisor sees only the sections they may access).
///
/// On compact windows it adds nothing but the responsive scope: every admin
/// root screen owns its prototype cover, floating app bar and `AdminDock`.
/// Detail pages own their `RaqimCoverScaffold` too. On landscape/tablet/web a
/// RTL-aware rail stays visible while a detail page is open.
class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tabs = adminTabsFor(adminProfileOf(context));
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width,
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height,
        );
        final data = ResponsiveData.fromSize(size);
        var path = '/admin/courses';
        try {
          path = GoRouterState.of(context).uri.path;
        } catch (_) {
          // Standalone widget tests may mount the shell without a router.
        }
        final index = adminIndexForPath(path, tabs);

        if (data.isCompact) {
          return ResponsiveScope(data: data, child: child);
        }

        return ResponsiveScope(
          data: data,
          child: ResponsiveShell(
            destinations: adminDestinations(tabs),
            selectedIndex: index < 0 ? null : index,
            onDestinationSelected: (i) => context.go(tabs[i].path),
            body: child,
          ),
        );
      },
    );
  }
}
