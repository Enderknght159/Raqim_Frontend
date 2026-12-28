// Verifies that every GoRoute in the real app router pushes a 500ms
// CustomTransitionPage (prototype `.pa-page.is-entering` duration) instead of
// a 300ms MaterialPage from `builder:`.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:raqim/core/router/app_router.dart';

const Duration _prototypePageDuration = Duration(milliseconds: 500);

void main() {
  testWidgets('every GoRoute pushes a 500ms CustomTransitionPage', (
    tester,
  ) async {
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

    await tester.pumpWidget(const SizedBox.shrink());
    final context = tester.element(find.byType(SizedBox));
    final config = router.configuration;

    for (final route in routes) {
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
        _prototypePageDuration,
        reason: '${route.path} push duration',
      );
      expect(
        custom.reverseTransitionDuration,
        _prototypePageDuration,
        reason: '${route.path} pop duration',
      );
      expect(custom.child, isNotNull, reason: route.path);
      expect(custom.transitionsBuilder, isNotNull, reason: route.path);

      // The transitions builder delegates to RaqimPageTransitionsBuilder,
      // which wraps the child in an Opacity/Transform at animation start.
      final transitioned = custom.transitionsBuilder(
        context,
        kAlwaysDismissedAnimation,
        kAlwaysDismissedAnimation,
        custom.child,
      );
      expect(transitioned, isNotNull, reason: route.path);
    }

    expect(
      routes.where((r) => r.name != null).length,
      greaterThan(30),
      reason: 'expected the full app route table to be walked',
    );
  });
}
