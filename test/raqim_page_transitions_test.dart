import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_fab.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';
import 'package:raqim/core/widgets/raqim_page_transitions.dart';

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(
                  body: Center(child: Text('الصفحة الثانية')),
                ),
              ),
            );
          },
          child: const Text('افتح'),
        ),
      ),
    );
  }
}

Widget _fabHost(Widget fab, {bool reduced = false}) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Scaffold(
          body: Stack(
            children: <Widget>[
              Positioned(right: 14, bottom: 86, child: fab),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('RaqimPageTransitionsBuilder', () {
    test('the app theme registers it for every platform', () {
      final builders = AppTheme.light().pageTransitionsTheme.builders;
      for (final platform in TargetPlatform.values) {
        expect(
          builders[platform],
          isA<RaqimPageTransitionsBuilder>(),
          reason: 'missing builder for $platform',
        );
      }
    });

    testWidgets('push slides from the left, fades in, then settles; pop works', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const _Home()),
      );
      await tester.tap(find.text('افتح'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final second = find.text('الصفحة الثانية');
      expect(second, findsOneWidget);

      final opacities = tester.widgetList<Opacity>(
        find.ancestor(of: second, matching: find.byType(Opacity)),
      );
      expect(
        opacities.any((o) => o.opacity < 1.0),
        isTrue,
        reason: 'page should still be fading in mid-transition',
      );
      final transforms = tester.widgetList<Transform>(
        find.ancestor(of: second, matching: find.byType(Transform)),
      );
      expect(
        transforms.any(
          (t) =>
              t.transform.storage[12] < 0 ||
              t.transform.getMaxScaleOnAxis() < 1.0,
        ),
        isTrue,
        reason: 'page should still be translated/scaled mid-transition',
      );

      await tester.pumpAndSettle();
      expect(second, findsOneWidget);
      expect(tester.takeException(), isNull);

      Navigator.of(tester.element(second)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('الصفحة الثانية'), findsNothing);
      expect(find.text('افتح'), findsOneWidget);
    });

    testWidgets('reduced motion renders the route immediately', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const _Home(),
        ),
      );
      await tester.tap(find.text('افتح'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final second = find.text('الصفحة الثانية');
      expect(second, findsOneWidget);
      final opacities = tester.widgetList<Opacity>(
        find.ancestor(of: second, matching: find.byType(Opacity)),
      );
      expect(opacities.any((o) => o.opacity < 1.0), isFalse);
      await tester.pumpAndSettle();
      expect(second, findsOneWidget);
    });
  });

  group('RaqimTabEntrance', () {
    testWidgets('enters from translateY(14) scale(.988) with fade over 380ms', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: RaqimTabEntrance(child: Text('تبويب'))),
        ),
      );
      await tester.pump();

      expect(find.text('تبويب'), findsOneWidget);
      final fadeFinder = find.descendant(
        of: find.byType(RaqimTabEntrance),
        matching: find.byType(FadeTransition),
      );
      expect(fadeFinder, findsOneWidget);
      expect(tester.widget<FadeTransition>(fadeFinder).opacity.value, 0);

      await tester.pump(const Duration(milliseconds: 120));
      final mid = tester.widget<FadeTransition>(fadeFinder).opacity.value;
      expect(mid, greaterThan(0));
      expect(mid, lessThan(1));

      await tester.pumpAndSettle();
      expect(tester.widget<FadeTransition>(fadeFinder).opacity.value, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion shows the child immediately with no ticker', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: RaqimTabEntrance(child: Text('تبويب'))),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('تبويب'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RaqimTabEntrance),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('RaqimFab', () {
    testWidgets('is a flat 54x54 greenFab squircle with a white 24 icon', (
      tester,
    ) async {
      await tester.pumpWidget(_fabHost(RaqimFab(tooltip: 'إضافة', onPressed: () {})));
      await tester.pump();

      expect(tester.getSize(find.byType(RaqimFab)), const Size(54, 54));
      final decorated = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(RaqimFab),
          matching: find.byType(DecoratedBox),
        ),
      );
      final face = decorated
          .map((d) => d.decoration)
          .whereType<ShapeDecoration>()
          .singleWhere((d) => d.color == AppColors.greenFab);
      final shape = face.shape as RoundedSuperellipseBorder;
      expect(shape.borderRadius, BorderRadius.circular(27));

      final icon = tester.widget<RaqimIcon>(
        find.descendant(
          of: find.byType(RaqimFab),
          matching: find.byType(RaqimIcon),
        ),
      );
      expect(icon.name, RaqimIcons.plus);
      expect(icon.size, 24);
      expect(icon.color, Colors.white);

      // Flat: no Material elevation, no shadow, no backdrop filter.
      expect(
        find.descendant(
          of: find.byType(RaqimFab),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );
      for (final material in tester.widgetList<Material>(
        find.descendant(
          of: find.byType(RaqimFab),
          matching: find.byType(Material),
        ),
      )) {
        expect(material.elevation, 0);
      }
      for (final box in tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(RaqimFab),
          matching: find.byType(DecoratedBox),
        ),
      )) {
        final decoration = box.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow, isNull);
          expect(decoration.gradient, isNull);
        }
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('without actions a tap calls onPressed', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _fabHost(RaqimFab(tooltip: 'إضافة', onPressed: () => taps++)),
      );
      await tester.pump();
      await tester.tap(find.byType(RaqimFab));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with actions a tap opens the pill menu and runs an action', (
      tester,
    ) async {
      var saved = 0;
      var tx = 0;
      await tester.pumpWidget(
        _fabHost(
          RaqimFab(
            tooltip: 'إضافة',
            actions: <RaqimFabAction>[
              RaqimFabAction(
                label: 'تسميع حفظ',
                iconName: RaqimIcons.book,
                onPressed: () => saved++,
              ),
              RaqimFabAction(
                label: 'معاملة',
                iconName: RaqimIcons.star,
                onPressed: () => tx++,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(find.text('تسميع حفظ'), findsNothing);
      expect(find.text('معاملة'), findsNothing);

      await tester.tap(find.byType(RaqimFab));
      await tester.pumpAndSettle();
      expect(find.text('تسميع حفظ'), findsOneWidget);
      expect(find.text('معاملة'), findsOneWidget);

      await tester.tap(find.text('تسميع حفظ'));
      await tester.pumpAndSettle();
      expect(saved, 1);
      expect(tx, 0);
      expect(find.text('تسميع حفظ'), findsNothing);
      expect(find.text('معاملة'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion opens and closes instantly with no ticker', (
      tester,
    ) async {
      var saved = 0;
      await tester.pumpWidget(
        _fabHost(
          RaqimFab(
            tooltip: 'إضافة',
            actions: <RaqimFabAction>[
              RaqimFabAction(
                label: 'تسميع حفظ',
                iconName: RaqimIcons.book,
                onPressed: () => saved++,
              ),
            ],
          ),
          reduced: true,
        ),
      );
      await tester.pump();
      await tester.tap(find.byType(RaqimFab));
      await tester.pump();
      expect(find.text('تسميع حفظ'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);

      await tester.tap(find.text('تسميع حفظ'));
      await tester.pump();
      expect(saved, 1);
      expect(find.text('تسميع حفظ'), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });
}
