import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_motion.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_chip.dart';

/// Pumps [child] centred inside the Raqim theme, RTL, optionally with the
/// system reduced-motion switch on.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool reduce = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: (context, widget) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(disableAnimations: reduce, accessibleNavigation: reduce),
        child: Directionality(textDirection: TextDirection.rtl, child: widget!),
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pump();
}

Finder _inside(Key key, Type type) =>
    find.descendant(of: find.byKey(key), matching: find.byType(type));

void main() {
  group('AppButton motion (haraka)', () {
    testWidgets('press is scale .955 + 1px in 70ms, release springs 320ms', (
      tester,
    ) async {
      const key = Key('btn');
      await _pump(tester, AppButton(key: key, label: 'حفظ', onPressed: () {}));

      final finder = _inside(key, AnimatedContainer);
      var box = tester.widget<AnimatedContainer>(finder);
      expect(box.duration, const Duration(milliseconds: 320));
      expect(box.curve, RaqimMotion.spring);
      expect(box.transform!.storage[0], 1);
      expect(box.transform!.storage[13], 0);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(key)),
      );
      await tester.pump(const Duration(milliseconds: 80));

      box = tester.widget<AnimatedContainer>(finder);
      expect(box.duration, const Duration(milliseconds: 70));
      expect(box.curve, RaqimMotion.snap);
      expect(box.transform!.storage[0], closeTo(0.955, 1e-9));
      expect(box.transform!.storage[5], closeTo(0.955, 1e-9));
      expect(box.transform!.storage[13], closeTo(1, 1e-9));

      await gesture.up();
      await tester.pump();

      box = tester.widget<AnimatedContainer>(finder);
      expect(box.duration, const Duration(milliseconds: 320));
      expect(box.curve, RaqimMotion.spring);
      expect(box.transform!.storage[0], 1);
      expect(box.transform!.storage[5], 1);
      expect(box.transform!.storage[13], 0);

      await tester.pumpAndSettle();
    });

    for (final variant in const [
      AppButtonVariant.destructive,
      AppButtonVariant.dangerOutline,
    ]) {
      testWidgets('$variant is flat: 1px, no scale, 90ms, no spring', (
        tester,
      ) async {
        const key = Key('danger');
        await _pump(
          tester,
          AppButton(key: key, label: 'حذف', variant: variant, onPressed: () {}),
        );

        final finder = _inside(key, AnimatedContainer);
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(key)),
        );
        await tester.pump(const Duration(milliseconds: 100));

        var box = tester.widget<AnimatedContainer>(finder);
        expect(box.duration, const Duration(milliseconds: 90));
        expect(box.curve, RaqimMotion.snap);
        expect(box.curve, isNot(RaqimMotion.spring));
        expect(box.transform!.storage[0], 1);
        expect(box.transform!.storage[5], 1);
        expect(box.transform!.storage[13], closeTo(1, 1e-9));

        await gesture.up();
        await tester.pump();

        box = tester.widget<AnimatedContainer>(finder);
        expect(box.duration, const Duration(milliseconds: 90));
        expect(box.curve, RaqimMotion.snap);
        expect(box.curve, isNot(RaqimMotion.spring));
        expect(box.transform!.storage[13], 0);

        await tester.pumpAndSettle();
      });
    }

    testWidgets('loading spinner rotates 0.8s linear and blocks taps', (
      tester,
    ) async {
      const key = Key('loading');
      var taps = 0;
      await _pump(
        tester,
        AppButton(
          key: key,
          label: 'حفظ',
          loading: true,
          onPressed: () => taps++,
        ),
      );

      expect(_inside(key, CircularProgressIndicator), findsOneWidget);
      final rotationFinder = _inside(key, RotationTransition);
      expect(rotationFinder, findsOneWidget);
      final rotation = tester.widget<RotationTransition>(rotationFinder);
      final controller = rotation.turns as AnimationController;
      expect(controller.duration, const Duration(milliseconds: 800));
      expect(controller.duration, isNot(const Duration(milliseconds: 1333)));
      expect(rotation.turns.value, 0);

      await tester.pump(const Duration(milliseconds: 200));
      expect(rotation.turns.value, closeTo(0.25, 0.01));
      await tester.pump(const Duration(milliseconds: 200));
      expect(rotation.turns.value, closeTo(0.5, 0.01));

      await tester.tap(find.byKey(key));
      await tester.pump();
      expect(taps, 0);

      // Unmount so the repeating ticker is disposed.
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('reduced motion: no scale/translate and zero duration', (
      tester,
    ) async {
      const key = Key('reduced');
      await _pump(
        tester,
        AppButton(key: key, label: 'حفظ', onPressed: () {}),
        reduce: true,
      );

      final finder = _inside(key, AnimatedContainer);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(key)),
      );
      await tester.pump(const Duration(milliseconds: 80));

      final box = tester.widget<AnimatedContainer>(finder);
      expect(box.duration, Duration.zero);
      expect(box.transform!.storage[0], 1);
      expect(box.transform!.storage[5], 1);
      expect(box.transform!.storage[13], 0);

      await gesture.up();
      await tester.pump();
    });

    testWidgets('reduced motion: loading spinner is static (no ticker)', (
      tester,
    ) async {
      const key = Key('reduced-loading');
      await _pump(
        tester,
        AppButton(key: key, label: 'حفظ', loading: true, onPressed: () {}),
        reduce: true,
      );

      expect(_inside(key, CircularProgressIndicator), findsOneWidget);
      expect(_inside(key, RotationTransition), findsNothing);
    });
  });

  group('AppChip motion (haraka)', () {
    testWidgets('enters scale .82→1 over 300ms spring', (tester) async {
      const key = Key('chip');
      await _pump(tester, AppChip(key: key, label: 'الكل', onTap: () {}));

      // The outer ScaleTransition is the chip's own 0.82→1 entrance; the
      // inner one belongs to AnimatedScale's press bounce.
      final finder = _inside(key, ScaleTransition).first;
      final transition = tester.widget<ScaleTransition>(finder);
      expect(transition.scale.value, closeTo(0.82, 0.001));

      // Halfway (150ms) the spring curve has already overshot past 1.0,
      // which also proves the 300ms duration (still mid-flight, not settled).
      await tester.pump(const Duration(milliseconds: 150));
      expect(transition.scale.value, greaterThan(1.0));
      expect(transition.scale.value, lessThan(1.1));

      // Completes exactly at 300ms.
      await tester.pump(const Duration(milliseconds: 150));
      expect(transition.scale.value, closeTo(1.0, 0.001));

      await tester.pumpAndSettle();
      expect(transition.scale.value, closeTo(1.0, 0.001));
    });

    testWidgets('press bounces at scale .93 over 340ms spring', (tester) async {
      const key = Key('chip-press');
      var taps = 0;
      await _pump(
        tester,
        AppChip(key: key, label: 'حلقة', onTap: () => taps++),
      );
      await tester.pumpAndSettle();

      final finder = _inside(key, AnimatedScale);
      expect(finder, findsOneWidget);
      var scale = tester.widget<AnimatedScale>(finder);
      expect(scale.duration, const Duration(milliseconds: 340));
      expect(scale.curve, RaqimMotion.spring);
      expect(scale.scale, 1.0);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(key)),
      );
      await tester.pump(const Duration(milliseconds: 120));

      scale = tester.widget<AnimatedScale>(finder);
      expect(scale.scale, 0.93);
      expect(scale.duration, const Duration(milliseconds: 340));
      expect(scale.curve, RaqimMotion.spring);

      await gesture.up();
      await tester.pump();
      expect(taps, 1);

      scale = tester.widget<AnimatedScale>(finder);
      expect(scale.scale, 1.0);
      expect(scale.duration, const Duration(milliseconds: 340));
      expect(scale.curve, RaqimMotion.spring);

      await tester.pumpAndSettle();
    });

    testWidgets('reduced motion: immediate, no transforms, tap still works', (
      tester,
    ) async {
      const key = Key('chip-reduced');
      var taps = 0;
      await _pump(
        tester,
        AppChip(key: key, label: 'حلقة', onTap: () => taps++),
        reduce: true,
      );

      expect(_inside(key, ScaleTransition), findsNothing);
      expect(_inside(key, AnimatedScale), findsNothing);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(key)),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await gesture.up();
      await tester.pump();
      expect(taps, 1);

      await tester.pumpAndSettle();
    });
  });
}
