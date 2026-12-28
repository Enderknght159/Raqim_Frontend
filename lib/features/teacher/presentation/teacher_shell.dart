import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/responsive_scope.dart';
import '../../../core/widgets/responsive_shell.dart';
import 'teacher_navigation.dart';

/// Teacher shell: a RTL-aware [NavigationRail] on wide windows, and nothing
/// but the responsive scope on compact ones.
///
/// Every teacher root screen owns its prototype cover, floating app bar and
/// floating dock (`RaqimCoverScaffold` + `TeacherDock`), so the shell adds no
/// app bar, heading, banner or bottom bar of its own. Detail pages own their
/// `RaqimCoverScaffold` too; on wide windows they get the same rail.
class TeacherShell extends StatelessWidget {
  const TeacherShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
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
        var path = '/teacher/today';
        try {
          path = GoRouterState.of(context).uri.path;
        } catch (_) {
          // Standalone widget tests may mount the shell without a router.
        }

        if (data.isCompact) {
          return ResponsiveScope(data: data, child: child);
        }

        return ResponsiveScope(
          data: data,
          child: ResponsiveShell(
            destinations: teacherDestinations,
            selectedIndex: teacherIndexForPath(path),
            onDestinationSelected: (i) => context.go(teacherTabs[i].path),
            body: child,
          ),
        );
      },
    );
  }
}
