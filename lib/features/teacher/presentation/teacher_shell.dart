import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/raqim_dock_scope.dart';
import '../../../core/widgets/responsive_scope.dart';
import '../../../core/widgets/responsive_shell.dart';
import 'teacher_navigation.dart';

/// Teacher shell: a RTL-aware [NavigationRail] on wide windows, and a
/// persistent `TeacherDock` overlay above root-tab pages on compact ones.
///
/// On compact windows the shell wraps root-tab routes in
/// `RaqimDockHost(hosted: true)` and paints one `TeacherDock` above the page
/// so its indicator survives tab changes; root screens drop their local dock
/// and reserve the lane. Detail pages get no dock (`hosted: false`). Every
/// screen still owns its prototype cover and floating app bar; on wide
/// windows detail pages get the same rail.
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
          // Root tabs host one persistent dock above the page so its green
          // indicator survives tab changes; detail pages get none.
          final index = teacherRootIndexForPath(path);
          return ResponsiveScope(
            data: data,
            child: RaqimDockHost(
              hosted: index != null,
              child: index != null
                  ? Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        child,
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: TeacherDock(selectedIndex: index),
                        ),
                      ],
                    )
                  : child,
            ),
          );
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
