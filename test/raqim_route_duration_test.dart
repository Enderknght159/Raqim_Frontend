// Verifies that every GoRoute in the real app router uses a
// CustomTransitionPage: dock-root tab routes get the 380ms tab transition
// (RaqimTabTransitionsBuilder: translateY 14 + scale .988 + fade), all other
// routes get the 500ms push transition (RaqimPageTransitionsBuilder:
// translateX -26 + scale .984 + fade) instead of a 300ms MaterialPage.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:raqim/core/router/app_router.dart';
import 'package:raqim/core/widgets/raqim_page_transitions.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
import 'package:raqim/features/student/presentation/student_navigation.dart';
import 'package:raqim/features/teacher/presentation/teacher_navigation.dart';

const Duration _prototypePushDuration = Duration(milliseconds: 500);
const Duration _prototypeTabDuration = Duration(milliseconds: 380);

/// Dock-root destinations (student 5, teacher 3, admin 5) as defined by the
/// navigation tables the docks use.
final Set<String> _tabPaths = <String>{
  for (final t in studentTabs) t.path,
  for (final t in teacherTabs) t.path,
  for (final t in adminTabs) t.path,
};

void main() {
  test('mode durations and builders match the prototype', () {
    expect(RaqimPageTransitionMode.push.duration, _prototypePushDuration);
    expect(RaqimPageTransitionMode.tab.duration, _prototypeTabDuration);
    expect(
      raqimPageTransitionsBuilderFor(RaqimPageTransitionMode.push),
      isA<RaqimPageTransitionsBuilder>(),
    );
    expect(
      raqimPageTransitionsBuilderFor(RaqimPageTransitionMode.push),
      isNot(isA<RaqimTabTransitionsBuilder>()),
    );
    expect(
      raqimPageTransitionsBuilderFor(RaqimPageTransitionMode.tab),
      isA<RaqimTabTransitionsBuilder>(),
    );
  });

  testWidgets('dock-root routes use the 380ms tab transition; others push', (
    tester,
  ) async {
    // Student 5 + teacher 3 + admin 5 dock roots.
    expect(_tabPaths, hasLength(13));
    expect(
      _tabPaths,
      containsAll(<String>[
        '/my-progress',
        '/my-progress/quran',
        '/my-progress/achievement',
        '/my-progress/teams',
        '/my-progress/profile',
        '/teacher/today',
        '/teacher/students',
        '/teacher/account',
        '/admin/courses',
        '/admin/students',
        '/admin/content',
        '/admin/system',
        '/admin/account',
      ]),
    );

    final router = createAppRouter();
    addTearDown(router.dispose);

    final routes = <GoRoute>[];
    void collect(List<RouteBase> list) {
      for (final route in list) {
        if (route is GoRoute) routes.add(route);
        if (route is ShellRoute) collect(route.routes);
      }
    }

    collect(router.configuration.routes);
    expect(routes, isNotEmpty);

    // Every dock-root path exists as a real GoRoute.
    final routePaths = routes.map((r) => r.path).toSet();
    for (final tabPath in _tabPaths) {
      expect(
        routePaths,
        contains(tabPath),
        reason: 'dock tab $tabPath has no GoRoute',
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
    final context = tester.element(find.byType(SizedBox));
    final config = router.configuration;

    var tabRoutes = 0;
    var pushRoutes = 0;

    for (final route in routes) {
      final isTab = _tabPaths.contains(route.path);
      expect(
        route.builder,
        isNull,
        reason: '${route.path} still uses builder: (300ms MaterialPage)',
      );
      expect(
        route.pageBuilder,
        isNotNull,
        reason: '${route.path} has no pageBuilder',
      );

      final params = <String, String>{};
      final concretePath = route.path.replaceAllMapped(
        RegExp(r':([A-Za-z0-9_]+)'),
        (match) {
          final name = match.group(1)!;
          final value = name == 'id' || name.endsWith('Id') ? '1' : 'param';
          params[name] = value;
          return value;
        },
      );
      final pageKey = ValueKey<String>(route.path);
      final state = GoRouterState(
        config,
        uri: Uri.parse(concretePath),
        matchedLocation: concretePath,
        name: route.name,
        path: route.path,
        fullPath: concretePath,
        pathParameters: params,
        pageKey: pageKey,
      );

      final page = route.pageBuilder!(context, state);
      expect(page, isA<CustomTransitionPage<dynamic>>(), reason: route.path);
      final custom = page as CustomTransitionPage<dynamic>;
      expect(custom.key, pageKey, reason: route.path);
      expect(
        custom.transitionDuration,
        isTab ? _prototypeTabDuration : _prototypePushDuration,
        reason: '${route.path} transition duration (${isTab ? 'tab' : 'push'})',
      );
      expect(
        custom.reverseTransitionDuration,
        isTab ? _prototypeTabDuration : _prototypePushDuration,
        reason: '${route.path} reverse duration (${isTab ? 'tab' : 'push'})',
      );
      expect(custom.child, isNotNull, reason: route.path);
      expect(custom.transitionsBuilder, isNotNull, reason: route.path);
      if (isTab) {
        tabRoutes++;
      } else {
        pushRoutes++;
      }

      // Mount the route's transitionsBuilder at animation start (dismissed)
      // around a trivial probe child and read the entry offset: push starts
      // at translateX(-26), tab at translateY(14).
      final transitioned = custom.transitionsBuilder(
        context,
        kAlwaysDismissedAnimation,
        kAlwaysDismissedAnimation,
        const SizedBox(key: ValueKey('transition-probe')),
      );
      expect(transitioned, isNotNull, reason: route.path);
      await tester.pumpWidget(
        Directionality(textDirection: TextDirection.rtl, child: transitioned),
      );
      final outer = tester
          .widgetList<Transform>(find.byType(Transform))
          .first
          .transform;
      if (isTab) {
        expect(outer.storage[12], closeTo(0, 0.001), reason: route.path);
        expect(outer.storage[13], closeTo(14, 0.001), reason: route.path);
      } else {
        expect(outer.storage[12], closeTo(-26, 0.001), reason: route.path);
        expect(outer.storage[13], closeTo(0, 0.001), reason: route.path);
      }
    }

    expect(tabRoutes, _tabPaths.length, reason: 'tab route count');
    expect(pushRoutes, greaterThan(30), reason: 'push route count');
    expect(
      routes.where((r) => r.name != null).length,
      greaterThan(30),
      reason: 'expected the full app route table to be walked',
    );
  });
}
