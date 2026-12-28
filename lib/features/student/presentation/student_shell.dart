import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/responsive_scope.dart';
import '../../../core/widgets/responsive_shell.dart';
import '../data/student_repository.dart';
import 'student_navigation.dart';

/// Provides the [StudentRepository] to all student screens.
class StudentRepositoryScope extends InheritedWidget {
  const StudentRepositoryScope({
    super.key,
    required this.repository,
    required super.child,
  });

  final StudentRepository repository;

  static StudentRepository of(BuildContext context) {
    final scope = context
        .getInheritedWidgetOfExactType<StudentRepositoryScope>();
    assert(scope != null, 'StudentRepositoryScope is missing in the tree');
    return scope!.repository;
  }

  @override
  bool updateShouldNotify(StudentRepositoryScope old) =>
      old.repository != repository;
}

/// Student shell: a RTL-aware [NavigationRail] on wide windows, and nothing
/// but the responsive scope on compact ones.
///
/// Every student root screen owns its prototype cover, floating app bar and
/// floating dock (`RaqimCoverScaffold` + `StudentDock`), so the shell adds no
/// app bar, heading, banner or bottom bar of its own. Detail pages own their
/// `RaqimCoverScaffold` too; on wide windows they get the same rail.
class StudentShell extends StatelessWidget {
  const StudentShell({super.key, required this.child});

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
        final path = GoRouterState.of(context).uri.path;

        if (data.isCompact) {
          return ResponsiveScope(data: data, child: child);
        }

        return ResponsiveScope(
          data: data,
          child: ResponsiveShell(
            destinations: studentDestinations,
            selectedIndex: studentIndexForPath(path),
            onDestinationSelected: (i) => context.go(studentTabs[i].path),
            body: child,
          ),
        );
      },
    );
  }
}
