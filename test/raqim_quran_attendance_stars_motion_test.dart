import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/presentation/widgets/attendance_status_chip.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';
import 'package:raqim/features/student/presentation/widgets/quran_grid.dart';
import 'package:raqim/features/student/presentation/widgets/rating_stars.dart';

/// Haraka `qcells` + `stars` motion audit:
/// - Quran map cells enter staggered 22 ms with `scale(.7→1)` over 380 ms
///   spring, pulse 1.15× on tap, and ease the battery bar over 440 ms.
/// - RatingStars pulse each filled star to 1.3× with a 90 ms stagger.
/// Both respect `RaqimMotion.reduced` and animate transform/opacity only.
Widget _host(Widget child, {bool reduced = false}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(disableAnimations: reduced, accessibleNavigation: false),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    ),
  );
}

Widget _grid({
  Map<int, ({int? rating, double progress})> status = const {},
  ValueChanged<int>? onPageTap,
  bool reduced = false,
}) {
  return _host(
    SizedBox(
      width: 560,
      child: QuranGrid(juz: 1, pageStatus: status, onPageTap: onPageTap),
    ),
    reduced: reduced,
  );
}

double _matrixScale(WidgetTester tester, String key) {
  final transform = tester.widget<Transform>(find.byKey(ValueKey(key)));
  return transform.transform.storage[0];
}

void main() {
  group('QuranGrid cells (haraka qcells)', () {
    test('exposes the prototype constants', () {
      expect(QuranGrid.cellStagger, const Duration(milliseconds: 22));
      expect(QuranGrid.cellEnter, const Duration(milliseconds: 380));
      expect(PageGridCell.pulseScale, 1.15);
      expect(PageGridCell.pulseDuration, const Duration(milliseconds: 460));
      expect(PageGridCell.batteryDuration, const Duration(milliseconds: 440));
    });

    testWidgets('cells enter staggered 22ms, scale .7→1 over 380ms spring', (
      tester,
    ) async {
      final first = QuranGrid.startPageOf(1);
      final second = first + 1;
      await tester.pumpWidget(_grid());

      // Frame 0: every cell starts at scale .7 and opacity 0.
      expect(
        _matrixScale(tester, 'quran-cell-enter-$first'),
        moreOrLessEquals(0.7, epsilon: 0.001),
      );
      expect(
        _matrixScale(tester, 'quran-cell-enter-$second'),
        moreOrLessEquals(0.7, epsilon: 0.001),
      );
      final firstOpacity = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.byKey(ValueKey('quran-cell-enter-$first')),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(firstOpacity.opacity, 0);

      // After 22 ms only the first cell has started moving.
      await tester.pump(const Duration(milliseconds: 22));
      final firstAt22 = _matrixScale(tester, 'quran-cell-enter-$first');
      expect(firstAt22, greaterThan(0.7));
      expect(
        _matrixScale(tester, 'quran-cell-enter-$second'),
        moreOrLessEquals(0.7, epsilon: 0.001),
      );

      // First cell settles at 1 after its 380 ms enter (spring may overshoot).
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        _matrixScale(tester, 'quran-cell-enter-$first'),
        moreOrLessEquals(1.0, epsilon: 0.01),
      );
      await tester.pumpAndSettle();
      expect(
        _matrixScale(tester, 'quran-cell-enter-$first'),
        moreOrLessEquals(1.0, epsilon: 0.001),
      );
      expect(
        _matrixScale(tester, 'quran-cell-enter-$second'),
        moreOrLessEquals(1.0, epsilon: 0.001),
      );
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('tap pulses the cell to 1.15× and back before onTap', (
      tester,
    ) async {
      final first = QuranGrid.startPageOf(1);
      var tapped = 0;
      await tester.pumpWidget(_grid(onPageTap: (_) => tapped++));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PageGridCell).first);
      expect(tapped, 1);
      await tester.pump();
      expect(
        _matrixScale(tester, 'quran-cell-pulse-$first'),
        moreOrLessEquals(1.0, epsilon: 0.001),
      );

      // Peak at 45% of 460 ms = 207 ms.
      await tester.pump(const Duration(milliseconds: 207));
      expect(
        _matrixScale(tester, 'quran-cell-pulse-$first'),
        moreOrLessEquals(1.15, epsilon: 0.002),
      );

      await tester.pump(const Duration(milliseconds: 260));
      expect(
        _matrixScale(tester, 'quran-cell-pulse-$first'),
        moreOrLessEquals(1.0, epsilon: 0.002),
      );
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('battery bar width follows progress over 440ms', (
      tester,
    ) async {
      final first = QuranGrid.startPageOf(1);
      Map<int, ({int? rating, double progress})> status(double p) => {
        first: (rating: null, progress: p),
      };
      await tester.pumpWidget(_grid(status: status(0.2)));
      await tester.pumpAndSettle();
      expect(
        _matrixScale(tester, 'quran-cell-battery-$first'),
        moreOrLessEquals(0.2, epsilon: 0.001),
      );

      await tester.pumpWidget(_grid(status: status(0.8)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      final mid = _matrixScale(tester, 'quran-cell-battery-$first');
      expect(mid, greaterThan(0.2));
      expect(mid, lessThan(0.8));

      await tester.pump(const Duration(milliseconds: 240));
      expect(
        _matrixScale(tester, 'quran-cell-battery-$first'),
        moreOrLessEquals(0.8, epsilon: 0.001),
      );
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion renders cells at final frame with no ticker', (
      tester,
    ) async {
      final first = QuranGrid.startPageOf(1);
      var tapped = 0;
      await tester.pumpWidget(
        _grid(
          status: {first: (rating: null, progress: 0.6)},
          onPageTap: (_) => tapped++,
          reduced: true,
        ),
      );
      expect(find.byKey(ValueKey('quran-cell-enter-$first')), findsNothing);
      expect(find.byKey(ValueKey('quran-cell-pulse-$first')), findsNothing);
      expect(
        _matrixScale(tester, 'quran-cell-battery-$first'),
        moreOrLessEquals(0.6, epsilon: 0.001),
      );
      expect(tester.binding.transientCallbackCount, 0);

      await tester.tap(find.byType(PageGridCell).first);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tapped, 1);
      expect(find.byKey(ValueKey('quran-cell-pulse-$first')), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('RatingStars (haraka stars)', () {
    test('exposes the prototype constants', () {
      expect(RatingStars.popScale, 1.3);
      expect(RatingStars.stagger, const Duration(milliseconds: 90));
      expect(RatingStars.pop, const Duration(milliseconds: 360));
    });

    testWidgets('filled stars pulse 1.3× sequentially with 90ms stagger', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const RatingStars(rating: 3)));
      expect(find.text('3'), findsOneWidget);

      // Frame 0: all stars at rest.
      for (var i = 0; i < 3; i++) {
        expect(
          _matrixScale(tester, 'rating-star-$i'),
          moreOrLessEquals(1.0, epsilon: 0.001),
        );
      }

      // After 90 ms the first star has started, the second has not.
      await tester.pump(const Duration(milliseconds: 90));
      expect(_matrixScale(tester, 'rating-star-0'), greaterThan(1.0));
      expect(
        _matrixScale(tester, 'rating-star-1'),
        moreOrLessEquals(1.0, epsilon: 0.001),
      );

      // 360 ms in: star 0 is at its 1.3× peak, later stars still rising.
      await tester.pump(const Duration(milliseconds: 270));
      expect(
        _matrixScale(tester, 'rating-star-0'),
        moreOrLessEquals(1.3, epsilon: 0.002),
      );
      final star1 = _matrixScale(tester, 'rating-star-1');
      final star2 = _matrixScale(tester, 'rating-star-2');
      expect(star1, greaterThan(1.0));
      expect(star1, lessThan(1.3));
      expect(star2, greaterThan(1.0));
      expect(star2, lessThan(star1));

      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        expect(
          _matrixScale(tester, 'rating-star-$i'),
          moreOrLessEquals(1.0, epsilon: 0.001),
        );
      }
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('only filled stars pulse; rating change replays the pulse', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const RatingStars(rating: 1)));
      expect(find.byKey(const ValueKey('rating-star-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('rating-star-1')), findsNothing);
      expect(find.byKey(const ValueKey('rating-star-2')), findsNothing);
      await tester.pumpAndSettle();

      await tester.pumpWidget(_host(const RatingStars(rating: 2)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 360));
      expect(
        _matrixScale(tester, 'rating-star-0'),
        moreOrLessEquals(1.3, epsilon: 0.002),
      );
      expect(find.byKey(const ValueKey('rating-star-2')), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion renders static stars with no ticker', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const RatingStars(rating: 3), reduced: true),
      );
      expect(find.text('3'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RatingStars),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('AttendanceStatusChip (haraka att)', () {
    double rotateAngle(WidgetTester tester) {
      final t = tester.widget<Transform>(
        find.byKey(const ValueKey('attendance-pill-icon')),
      );
      final m = t.transform;
      return math.atan2(m.storage[1], m.storage[0]);
    }

    double iconScale(WidgetTester tester) {
      final inner = find.descendant(
        of: find.byKey(const ValueKey('attendance-pill-icon')),
        matching: find.byType(Transform),
      );
      return tester.widget<Transform>(inner).transform.storage[0];
    }

    double countScale(WidgetTester tester) {
      return tester
          .widget<Transform>(
            find.byKey(const ValueKey('attendance-pill-count')),
          )
          .transform
          .storage[0];
    }

    test('exposes the prototype constants', () {
      expect(AttendanceStatusChip.iconPulseScale, 1.12);
      expect(
        AttendanceStatusChip.iconPulseTilt,
        moreOrLessEquals(-5 * math.pi / 180, epsilon: 1e-9),
      );
      expect(AttendanceStatusChip.countPulseScale, 1.2);
      expect(
        AttendanceStatusChip.pulseDuration,
        const Duration(milliseconds: 460),
      );
    });

    testWidgets('count change pulses icon 1.12×/−5° and counter 1.2×', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const AttendanceStatusChip(
            category: AttendanceCategory.early,
            count: 3,
          ),
        ),
      );
      expect(find.text('3'), findsOneWidget);
      expect(iconScale(tester), moreOrLessEquals(1.0, epsilon: 0.001));
      expect(countScale(tester), moreOrLessEquals(1.0, epsilon: 0.001));

      await tester.pumpWidget(
        _host(
          const AttendanceStatusChip(
            category: AttendanceCategory.late,
            count: 4,
          ),
        ),
      );
      await tester.pump();
      // Peak at 50% of 460 ms = 230 ms.
      await tester.pump(const Duration(milliseconds: 230));
      expect(iconScale(tester), moreOrLessEquals(1.12, epsilon: 0.002));
      expect(
        rotateAngle(tester),
        moreOrLessEquals(-5 * math.pi / 180, epsilon: 0.002),
      );
      expect(countScale(tester), moreOrLessEquals(1.2, epsilon: 0.002));

      await tester.pumpAndSettle();
      expect(iconScale(tester), moreOrLessEquals(1.0, epsilon: 0.001));
      expect(rotateAngle(tester), moreOrLessEquals(0.0, epsilon: 0.001));
      expect(countScale(tester), moreOrLessEquals(1.0, epsilon: 0.001));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('category change alone replays the pulse', (tester) async {
      await tester.pumpWidget(
        _host(const AttendanceStatusChip(category: AttendanceCategory.early)),
      );
      await tester.pumpWidget(
        _host(const AttendanceStatusChip(category: AttendanceCategory.late)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 230));
      expect(iconScale(tester), moreOrLessEquals(1.12, epsilon: 0.002));
      await tester.pumpAndSettle();
      expect(iconScale(tester), moreOrLessEquals(1.0, epsilon: 0.001));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion renders static pill with no ticker', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const AttendanceStatusChip(
            category: AttendanceCategory.early,
            count: 1,
          ),
          reduced: true,
        ),
      );
      await tester.pumpWidget(
        _host(
          const AttendanceStatusChip(
            category: AttendanceCategory.late,
            count: 2,
          ),
          reduced: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 230));
      expect(
        find.descendant(
          of: find.byType(AttendanceStatusChip),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
    });
  });
}
