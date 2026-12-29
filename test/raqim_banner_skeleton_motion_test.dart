import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_motion.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/widgets/info_banner.dart';
import 'package:raqim/core/widgets/skeleton.dart';

Widget _wrap(Widget child, {bool reduced = false}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder: (context) {
        final base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            disableAnimations: reduced,
            accessibleNavigation: false,
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: Center(child: child)),
          ),
        );
      },
    ),
  );
}

List<Matrix4> _bannerTransforms(WidgetTester tester) {
  return tester
      .widgetList<Transform>(
        find.descendant(
          of: find.byType(InfoBanner),
          matching: find.byType(Transform),
        ),
      )
      .map((t) => t.transform)
      .toList();
}

double _bannerOpacity(WidgetTester tester) {
  return tester
      .widget<Opacity>(
        find
            .descendant(
              of: find.byType(InfoBanner),
              matching: find.byType(Opacity),
            )
            .first,
      )
      .opacity;
}

double _iconScale(WidgetTester tester) {
  return tester
      .widget<ScaleTransition>(
        find.descendant(
          of: find.byType(InfoBanner),
          matching: find.byType(ScaleTransition),
        ),
      )
      .scale
      .value;
}

double _skeletonOpacity(WidgetTester tester) {
  return tester
      .widget<Opacity>(
        find
            .descendant(
              of: find.byType(Skeleton),
              matching: find.byType(Opacity),
            )
            .first,
      )
      .opacity;
}

ShapeDecoration _skeletonDecoration(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: find.byType(Skeleton),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );
  return box.decoration as ShapeDecoration;
}

void main() {
  group('InfoBanner motion', () {
    testWidgets('enters from translateY(-10px) scale .97 over 500ms soft', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const InfoBanner(message: 'تنبيه مهم')));

      // First frame: -10px, scale .97, opacity 0.
      var transforms = _bannerTransforms(tester);
      expect(transforms.length, greaterThanOrEqualTo(2));
      expect(transforms[0].storage[13], closeTo(-10, 0.001));
      expect(transforms[1].storage[0], closeTo(0.97, 0.001));
      expect(_bannerOpacity(tester), closeTo(0, 0.001));
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      // Mid-flight: still moving toward rest.
      await tester.pump(const Duration(milliseconds: 250));
      transforms = _bannerTransforms(tester);
      expect(transforms[0].storage[13], greaterThan(-10));
      expect(transforms[1].storage[0], greaterThan(0.97));
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      // Ends at 500 ms on the rest state.
      await tester.pump(const Duration(milliseconds: 250));
      transforms = _bannerTransforms(tester);
      expect(transforms[0].storage[13], closeTo(0, 0.01));
      expect(transforms[1].storage[0], closeTo(1, 0.001));
      expect(_bannerOpacity(tester), closeTo(1, 0.001));

      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('icon pulses once to 1.08 and never replays on rebuild', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const InfoBanner(message: 'تنبيه مهم')));
      expect(_iconScale(tester), closeTo(1, 0.001));

      var peak = _iconScale(tester);
      for (var i = 0; i < 31; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final s = _iconScale(tester);
        if (s > peak) peak = s;
      }
      expect(peak, closeTo(1.08, 0.005));

      await tester.pumpAndSettle();
      expect(_iconScale(tester), closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      // Rebuilding the same State must not replay entrance or icon pulse.
      await tester.pumpWidget(_wrap(const InfoBanner(message: 'تنبيه محدّث')));
      expect(_iconScale(tester), closeTo(1, 0.001));
      final transforms = _bannerTransforms(tester);
      expect(transforms[0].storage[13], closeTo(0, 0.001));
      expect(transforms[1].storage[0], closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      var rebuiltPeak = 1.0;
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final s = _iconScale(tester);
        if (s > rebuiltPeak) rebuiltPeak = s;
      }
      expect(rebuiltPeak, closeTo(1, 0.001));
    });

    testWidgets('reduced motion renders the static rest state', (tester) async {
      await tester.pumpWidget(
        _wrap(const InfoBanner(message: 'تنبيه مهم'), reduced: true),
      );
      expect(find.text('تنبيه مهم'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(InfoBanner),
          matching: find.byType(ScaleTransition),
        ),
        findsNothing,
      );
      for (final m in _bannerTransforms(tester)) {
        expect(m.storage[0], closeTo(1, 0.001));
        expect(m.storage[13], closeTo(0, 0.001));
      }
      for (final o in tester.widgetList<Opacity>(
        find.descendant(
          of: find.byType(InfoBanner),
          matching: find.byType(Opacity),
        ),
      )) {
        expect(o.opacity, closeTo(1, 0.001));
      }
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('dismiss still removes the banner', (tester) async {
      await tester.pumpWidget(_wrap(const InfoBanner(message: 'تنبيه مهم')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pump();
      expect(find.text('تنبيه مهم'), findsNothing);
    });
  });

  group('Skeleton motion', () {
    testWidgets('opacity pulses 1↔.45 over 1.4s ease-in-out, single colour', (
      tester,
    ) async {
      addTearDown(() => RaqimMotion.debugAmbientInTests = false);
      RaqimMotion.debugAmbientInTests = true;

      await tester.pumpWidget(
        _wrap(const Skeleton(width: 120, height: 16)),
      );
      expect(_skeletonOpacity(tester), closeTo(1, 0.001));
      var deco = _skeletonDecoration(tester);
      expect(deco.color, AppColors.line2);
      expect(deco.shadows, isNull);
      expect(
        (deco.shape as RoundedSuperellipseBorder).borderRadius,
        BorderRadius.circular(RaqimRadii.r1),
      );
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pump(const Duration(milliseconds: 700));
      expect(_skeletonOpacity(tester), closeTo(0.45, 0.005));
      deco = _skeletonDecoration(tester);
      expect(deco.color, AppColors.line2, reason: 'no colour lerp/morph');

      await tester.pump(const Duration(milliseconds: 350));
      final mid = _skeletonOpacity(tester);
      expect(mid, greaterThan(0.45));
      expect(mid, lessThan(1));
      expect(_skeletonDecoration(tester).color, AppColors.line2);

      await tester.pump(const Duration(milliseconds: 350));
      expect(_skeletonOpacity(tester), closeTo(1, 0.001));
      expect(_skeletonDecoration(tester).color, AppColors.line2);
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      // The loop keeps running while ambient is allowed.
      await tester.pump(const Duration(milliseconds: 700));
      expect(_skeletonOpacity(tester), closeTo(0.45, 0.005));
    });

    testWidgets('no ticker when ambient is false (default under test)', (
      tester,
    ) async {
      expect(RaqimMotion.debugAmbientInTests, isFalse);
      await tester.pumpWidget(
        _wrap(const Skeleton(width: 120, height: 16)),
      );
      expect(_skeletonOpacity(tester), closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pump(const Duration(milliseconds: 700));
      expect(_skeletonOpacity(tester), closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion shows static rest state even with ambient', (
      tester,
    ) async {
      addTearDown(() => RaqimMotion.debugAmbientInTests = false);
      RaqimMotion.debugAmbientInTests = true;

      await tester.pumpWidget(
        _wrap(const Skeleton(width: 120, height: 16), reduced: true),
      );
      expect(_skeletonOpacity(tester), closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pump(const Duration(milliseconds: 700));
      expect(_skeletonOpacity(tester), closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      // Switching reduced motion on mid-loop also stops the ticker.
      await tester.pumpWidget(
        _wrap(const Skeleton(width: 120, height: 16)),
      );
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpWidget(
        _wrap(const Skeleton(width: 120, height: 16), reduced: true),
      );
      expect(_skeletonOpacity(tester), closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);
    });
  });
}
