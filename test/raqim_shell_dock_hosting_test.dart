import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_dock_scope.dart';
import 'package:raqim/core/widgets/responsive_shell.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_content_screen.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/student/data/student_local_repository.dart';
import 'package:raqim/features/student/presentation/screens/my_courses_screen.dart';
import 'package:raqim/features/student/presentation/student_navigation.dart';
import 'package:raqim/features/student/presentation/student_shell.dart';
import 'package:raqim/features/teacher/presentation/teacher_navigation.dart';
import 'package:raqim/features/teacher/presentation/teacher_shell.dart';

class _Repos {
  _Repos(this.admin, this.student);
  final AdminLocalRepository admin;
  final StudentLocalRepository student;
}

Future<_Repos> _repos() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return _Repos(AdminLocalRepository(db), StudentLocalRepository(db));
}

Widget _placeholder(String label) => Scaffold(body: Center(child: Text(label)));

GoRouter _adminRouter(String initialLocation) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        builder: (context, state, child) => AdminShell(child: child),
        routes: [
          GoRoute(
            path: '/admin/courses',
            builder: (context, state) => _placeholder('courses root'),
          ),
          GoRoute(
            path: '/admin/courses/:id',
            builder: (context, state) => _placeholder('course detail'),
          ),
          GoRoute(
            path: '/admin/students',
            builder: (context, state) => _placeholder('students root'),
          ),
          GoRoute(
            path: '/admin/content',
            builder: (context, state) => const AdminContentScreen(),
          ),
          GoRoute(
            path: '/admin/system',
            builder: (context, state) => _placeholder('system root'),
          ),
          GoRoute(
            path: '/admin/account',
            builder: (context, state) => _placeholder('account root'),
          ),
        ],
      ),
    ],
  );
}

Widget _adminApp(_Repos repos, GoRouter router) {
  return AdminRepositoryScope(
    repository: repos.admin,
    child: StudentRepositoryScope(
      repository: repos.student,
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
}

GoRouter _roleRouter({
  required String initialLocation,
  required Widget Function(Widget child) shell,
  required List<GoRoute> routes,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        builder: (context, state, child) => shell(child),
        routes: routes,
      ),
    ],
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(ScreenCache.instance.clear);

  group('navigation helpers', () {
    test('studentRootIndexForPath matches exact roots only', () {
      expect(studentRootIndexForPath('/my-progress'), 0);
      expect(studentRootIndexForPath('/my-progress/'), 0);
      expect(studentRootIndexForPath('/my-progress/quran'), 1);
      expect(studentRootIndexForPath('/my-progress/quran/'), 1);
      expect(studentRootIndexForPath('/my-progress/achievement'), 2);
      expect(studentRootIndexForPath('/my-progress/teams'), 3);
      expect(studentRootIndexForPath('/my-progress/profile'), 4);
      expect(studentRootIndexForPath('/my-progress/courses/1'), isNull);
      expect(studentRootIndexForPath('/my-progress/teams/9'), isNull);
      expect(studentRootIndexForPath('/my-progress/notifications'), isNull);
      // Existing rail helper semantics are untouched.
      expect(studentIndexForPath('/my-progress/courses/1'), 0);
      expect(studentIndexForPath('/my-progress/quran/extra'), 1);
    });

    test('teacherRootIndexForPath matches exact roots only', () {
      expect(teacherRootIndexForPath('/teacher/today'), 0);
      expect(teacherRootIndexForPath('/teacher/today/'), 0);
      expect(teacherRootIndexForPath('/teacher/students'), 1);
      expect(teacherRootIndexForPath('/teacher/students/'), 1);
      expect(teacherRootIndexForPath('/teacher/account'), 2);
      expect(teacherRootIndexForPath('/teacher/students/7'), isNull);
      expect(teacherRootIndexForPath('/teacher/today/session/3'), isNull);
      // Existing rail helper semantics are untouched.
      expect(teacherIndexForPath('/teacher/students/7'), 1);
      expect(teacherIndexForPath('/teacher/unknown'), 0);
    });

    test('admin exact roots resolve, detail paths do not', () {
      expect(adminIndexForPath('/admin/courses', adminTabs), 0);
      expect(adminIndexForPath('/admin/content', adminTabs), 2);
      expect(adminIndexForPath('/admin/courses/1', adminTabs), -1);
      expect(adminIndexForPath('/admin/students/7', adminTabs), -1);
    });
  });

  testWidgets('RaqimDockHost.isHosted defaults to false and follows hosted', (
    tester,
  ) async {
    bool? inside;
    bool? outside;
    await tester.pumpWidget(
      MaterialApp(
        home: RaqimDockHost(
          hosted: true,
          child: Builder(
            builder: (context) {
              inside = RaqimDockHost.isHosted(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(inside, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        home: RaqimDockHost(
          hosted: false,
          child: Builder(
            builder: (context) {
              outside = RaqimDockHost.isHosted(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(outside, isFalse);

    bool? absent;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            absent = RaqimDockHost.isHosted(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(absent, isFalse);
  });

  testWidgets('compact admin shell keeps one dock across root tabs', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repos = await _repos();
    final router = _adminRouter('/admin/content');
    addTearDown(router.dispose);

    await tester.pumpWidget(_adminApp(repos, router));
    await tester.pumpAndSettle();

    // Exactly one dock: hosted by the shell, the screen dropped its local one.
    expect(find.byType(AdminDock), findsOneWidget);
    expect(find.byType(RaqimDock), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.bottomBar, isNull);
    expect(scaffold.reserveDock, isTrue);
    expect(
      RaqimDockHost.isHosted(tester.element(find.byType(AdminContentScreen))),
      isTrue,
    );

    final dockState = tester.state(find.byType(RaqimDock));
    expect(tester.widget<RaqimDock>(find.byType(RaqimDock)).selectedIndex, 2);

    // Switch to the first root tab: the same RaqimDock State follows the
    // route so its indicator animates from index 2 to 0.
    await tester.tap(
      find.byKey(const ValueKey<String>('raqim-dock-item-/admin/courses')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(RaqimDock), findsOneWidget);
    expect(identical(tester.state(find.byType(RaqimDock)), dockState), isTrue);
    expect(tester.widget<RaqimDock>(find.byType(RaqimDock)).selectedIndex, 0);
    await tester.pumpAndSettle();

    // A detail page inside the shell gets no dock at all.
    router.go('/admin/courses/1');
    await tester.pumpAndSettle();
    expect(find.byType(RaqimDock), findsNothing);
    expect(find.byType(AdminDock), findsNothing);
  });

  testWidgets('compact student shell hosts one dock on root tabs only', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final router = _roleRouter(
      initialLocation: '/my-progress',
      shell: (child) => StudentShell(child: child),
      routes: [
        GoRoute(
          path: '/my-progress',
          builder: (context, state) => _placeholder('courses root'),
        ),
        GoRoute(
          path: '/my-progress/quran',
          builder: (context, state) => _placeholder('quran root'),
        ),
        GoRoute(
          path: '/my-progress/courses/:id',
          builder: (context, state) => _placeholder('course detail'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RaqimDock), findsOneWidget);
    final dockState = tester.state(find.byType(RaqimDock));
    expect(tester.widget<RaqimDock>(find.byType(RaqimDock)).selectedIndex, 0);

    await tester.tap(
      find.byKey(const ValueKey<String>('raqim-dock-item-/my-progress/quran')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(RaqimDock), findsOneWidget);
    expect(identical(tester.state(find.byType(RaqimDock)), dockState), isTrue);
    expect(tester.widget<RaqimDock>(find.byType(RaqimDock)).selectedIndex, 1);
    await tester.pumpAndSettle();

    router.go('/my-progress/courses/1');
    await tester.pumpAndSettle();
    expect(find.byType(RaqimDock), findsNothing);
  });

  testWidgets('compact teacher shell hosts one dock on root tabs only', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final router = _roleRouter(
      initialLocation: '/teacher/today',
      shell: (child) => TeacherShell(child: child),
      routes: [
        GoRoute(
          path: '/teacher/today',
          builder: (context, state) => _placeholder('today root'),
        ),
        GoRoute(
          path: '/teacher/students',
          builder: (context, state) => _placeholder('students root'),
        ),
        GoRoute(
          path: '/teacher/students/:id',
          builder: (context, state) => _placeholder('student detail'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RaqimDock), findsOneWidget);
    final dockState = tester.state(find.byType(RaqimDock));
    expect(tester.widget<RaqimDock>(find.byType(RaqimDock)).selectedIndex, 0);

    await tester.tap(
      find.byKey(const ValueKey<String>('raqim-dock-item-/teacher/students')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(RaqimDock), findsOneWidget);
    expect(identical(tester.state(find.byType(RaqimDock)), dockState), isTrue);
    expect(tester.widget<RaqimDock>(find.byType(RaqimDock)).selectedIndex, 1);
    await tester.pumpAndSettle();

    router.go('/teacher/students/7');
    await tester.pumpAndSettle();
    expect(find.byType(RaqimDock), findsNothing);
  });

  testWidgets(
    'RaqimCoverScaffold reserveDock keeps the 118 lane and lifts bar',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      const barKey = ValueKey<String>('local-selection-bar');

      List<double> bottoms() => tester
          .widgetList<SliverPadding>(find.byType(SliverPadding))
          .map((p) => (p.padding as EdgeInsets).bottom)
          .toList();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(bottom: 24),
            ),
            child: RaqimCoverScaffold(
              reserveDock: true,
              bottomBar: SizedBox(key: barKey, height: 48),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(bottoms(), contains(118.0 + 24));
      final barBottom = tester.getBottomLeft(find.byKey(barKey)).dy;
      expect(barBottom, closeTo(844 - (86 + 24), 0.5));

      // Without reserveDock (and no local dock/FAB) the sheet keeps the 44
      // bottom lane and a local bar sits flush at the bottom edge.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(bottom: 24),
            ),
            child: RaqimCoverScaffold(
              bottomBar: SizedBox(key: barKey, height: 48),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(bottoms(), contains(118.0 + 24));
      expect(tester.getBottomLeft(find.byKey(barKey)).dy, closeTo(844, 0.5));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(bottom: 24),
            ),
            child: RaqimCoverScaffold(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(bottoms(), contains(44.0 + 24));
    },
  );

  testWidgets('standalone student root screen still renders its own dock', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repos = await _repos();

    await tester.pumpWidget(
      StudentRepositoryScope(
        repository: repos.student,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const MyCoursesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StudentDock), findsOneWidget);
    expect(find.byType(RaqimDock), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.bottomBar, isNotNull);
    expect(scaffold.reserveDock, isFalse);
    expect(
      RaqimDockHost.isHosted(tester.element(find.byType(MyCoursesScreen))),
      isFalse,
    );
  });
}
