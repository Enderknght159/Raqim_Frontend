import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_motion.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/icon_toggle_group.dart';
import 'package:raqim/core/widgets/metric_charts.dart';
import 'package:raqim/core/widgets/progress_bar.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_count_up.dart';
import 'package:raqim/core/widgets/raqim_feedback.dart';
import 'package:raqim/core/widgets/raqim_scan_line.dart';
import 'package:raqim/core/widgets/raqim_tabs.dart';
import 'package:raqim/core/widgets/rating_bar.dart';
import 'package:raqim/core/widgets/responsive_scope.dart';
import 'package:raqim/core/widgets/sparkline.dart';
import 'package:raqim/features/student/presentation/widgets/attendance_ring.dart';

Widget _wrap(
  Widget child, {
  bool reduced = false,
  double textScale = 1.0,
}) {
  return MaterialApp(
    home: Builder(
      builder: (context) {
        final base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            disableAnimations: reduced,
            accessibleNavigation: false,
            textScaler: TextScaler.linear(textScale),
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

Finder _inside<T>(Finder? within) => find.descendant(
  of: within ?? find.byType(T),
  matching: find.byType(T),
);

void main() {
  group('RaqimCountUp countOnce', () {
    testWidgets('counts once then snaps on later value changes', (tester) async {
      await tester.pumpWidget(
        _wrap(const RaqimCountUp(value: 100, countOnce: true)),
      );
      expect(find.text('0'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('100'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(
        _wrap(const RaqimCountUp(value: 1250, countOnce: true)),
      );
      // Snaps straight to the new formatted value; never shows 0 again.
      expect(find.text('1,250'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('1,250'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('snaps when the value changes mid-count (no recount)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const RaqimCountUp(value: 100, countOnce: true)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('100'), findsNothing);

      await tester.pumpWidget(
        _wrap(const RaqimCountUp(value: 250, countOnce: true)),
      );
      expect(find.text('250'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('250'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion shows the final value immediately', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const RaqimCountUp(value: 1234, countOnce: true), reduced: true),
      );
      expect(find.text('1,234'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('RaqimFadePop', () {
    double opacityOf(WidgetTester tester) {
      return tester
          .widget<Opacity>(
            find.descendant(
              of: find.byType(RaqimFadePop),
              matching: find.byType(Opacity),
            ),
          )
          .opacity;
    }

    List<Transform> transformsOf(WidgetTester tester) {
      return tester
          .widgetList<Transform>(
            find.descendant(
              of: find.byType(RaqimFadePop),
              matching: find.byType(Transform),
            ),
          )
          .toList();
    }

    testWidgets('pops from scale .9 / +8px / opacity 0 and replays on key', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const RaqimFadePop(
            key: ValueKey('pop-a'),
            child: SizedBox(width: 80, height: 24),
          ),
        ),
      );
      expect(opacityOf(tester), 0);
      var transforms = transformsOf(tester);
      expect(transforms, hasLength(2));
      expect(transforms[0].transform.storage[13], closeTo(8, 0.01));
      expect(transforms[1].transform.storage[0], closeTo(0.9, 0.01));

      await tester.pump(const Duration(milliseconds: 225));
      final mid = opacityOf(tester);
      expect(mid, greaterThan(0.2));
      expect(mid, lessThan(0.85));

      await tester.pumpAndSettle();
      expect(opacityOf(tester), closeTo(1, 0.0001));
      transforms = transformsOf(tester);
      expect(transforms[0].transform.storage[13], closeTo(0, 0.01));
      expect(transforms[1].transform.storage[0], closeTo(1, 0.01));
      expect(tester.binding.transientCallbackCount, 0);

      // A new key replays the entrance from the start.
      await tester.pumpWidget(
        _wrap(
          const RaqimFadePop(
            key: ValueKey('pop-b'),
            child: SizedBox(width: 80, height: 24),
          ),
        ),
      );
      expect(opacityOf(tester), 0);
      await tester.pumpAndSettle();
      expect(opacityOf(tester), closeTo(1, 0.0001));
    });

    testWidgets('reduced motion shows the final frame instantly', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const RaqimFadePop(child: Text('فوري')),
          reduced: true,
        ),
      );
      expect(find.text('فوري'), findsOneWidget);
      expect(transformsOf(tester), isEmpty);
      expect(
        find.descendant(
          of: find.byType(RaqimFadePop),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('RaqimShake', () {
    double? dxOf(WidgetTester tester) {
      final finder = find.descendant(
        of: find.byType(RaqimShake),
        matching: find.byType(Transform),
      );
      if (finder.evaluate().isEmpty) return null;
      return tester.widget<Transform>(finder.first).transform.storage[12];
    }

    testWidgets('shakes left/right on trigger change and settles at 0', (
      tester,
    ) async {
      Widget build(int tick) =>
          _wrap(RaqimShake(trigger: tick, child: const Text('حقل')));

      await tester.pumpWidget(build(0));
      expect(dxOf(tester), isNull);

      await tester.pumpWidget(build(1));
      await tester.pump();
      expect(dxOf(tester), closeTo(0, 0.001));

      await tester.pump(const Duration(milliseconds: 42));
      expect(dxOf(tester), lessThan(-0.5));

      await tester.pump(const Duration(milliseconds: 84)); // 126ms → 30 %
      expect(dxOf(tester), greaterThan(0.5));

      await tester.pumpAndSettle();
      expect(dxOf(tester), closeTo(0, 0.001));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion skips the shake with no ticker', (
      tester,
    ) async {
      Widget build(int tick) =>
          _wrap(RaqimShake(trigger: tick, child: const Text('خطأ')), reduced: true);

      await tester.pumpWidget(build(0));
      await tester.pumpWidget(build(1));
      await tester.pump();
      expect(dxOf(tester), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('RaqimSlidingTabs', () {
    const tabs = <RaqimTabSpec>[
      RaqimTabSpec(key: ValueKey('tab-a'), label: 'نظرة عامة'),
      RaqimTabSpec(key: ValueKey('tab-b'), label: 'الطلاب', iconName: 'users'),
      RaqimTabSpec(key: ValueKey('tab-c'), label: 'الاختبارات'),
    ];

    testWidgets('moves the indicator with spring and reports taps', (
      tester,
    ) async {
      var selected = 0;
      Widget build(int index, {bool reduced = false}) => _wrap(
        SizedBox(
          width: 360,
          child: RaqimSlidingTabs(
            selectedIndex: index,
            onChanged: (i) => selected = i,
            tabs: tabs,
          ),
        ),
        reduced: reduced,
      );

      await tester.pumpWidget(build(0));
      final indicator = find.descendant(
        of: find.byType(RaqimSlidingTabs),
        matching: find.byType(AnimatedContainer),
      );
      final positioned = find.descendant(
        of: find.byType(RaqimSlidingTabs),
        matching: find.byType(AnimatedPositioned),
      );
      final startRect = tester.getRect(indicator);

      // RTL: first tab sits at the right edge (offset 0 from the right).
      expect(tester.widget<AnimatedPositioned>(positioned).right, 0);
      expect(tester.widget<AnimatedPositioned>(positioned).left, isNull);
      expect(
        tester.widget<AnimatedPositioned>(positioned).duration,
        RaqimSlidingTabs.indicatorMove,
      );
      expect(
        tester.widget<AnimatedPositioned>(positioned).curve,
        RaqimMotion.spring,
      );
      expect(
        tester.widget<AnimatedContainer>(indicator).duration,
        RaqimSlidingTabs.indicatorWidth,
      );

      await tester.tap(find.byKey(const ValueKey('tab-b')));
      expect(selected, 1);

      await tester.pumpWidget(build(1));
      await tester.pump();
      // Still at the old position on the first frame of the slide.
      expect(tester.getRect(indicator).right, closeTo(startRect.right, 0.5));
      await tester.pump(const Duration(milliseconds: 120));
      final midRect = tester.getRect(indicator);
      expect(midRect.right, lessThan(startRect.right - 1));

      await tester.pumpAndSettle();
      final endRect = tester.getRect(indicator);
      // Inner width 352, 3 tabs, 2px gaps → tab width 116, offset 118.
      expect(endRect.width, closeTo(116, 0.5));
      expect(endRect.right, closeTo(startRect.right - 118, 0.5));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion jumps to the target instantly', (
      tester,
    ) async {
      Widget build(int index) => _wrap(
        SizedBox(
          width: 360,
          child: RaqimSlidingTabs(
            selectedIndex: index,
            onChanged: (_) {},
            tabs: tabs,
          ),
        ),
        reduced: true,
      );

      await tester.pumpWidget(build(0));
      final indicator = find.descendant(
        of: find.byType(RaqimSlidingTabs),
        matching: find.byType(AnimatedContainer),
      );
      final positioned = find.descendant(
        of: find.byType(RaqimSlidingTabs),
        matching: find.byType(AnimatedPositioned),
      );
      final startRight = tester.getRect(indicator).right;

      await tester.pumpWidget(build(2));
      await tester.pump();
      expect(
        tester.widget<AnimatedPositioned>(positioned).duration,
        Duration.zero,
      );
      expect(
        tester.widget<AnimatedContainer>(indicator).duration,
        Duration.zero,
      );
      expect(
        tester.getRect(indicator).right,
        closeTo(startRight - (118 + 118), 0.5),
      );
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('320px at textScale 1.3 with five tabs does not overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 320,
            child: RaqimSlidingTabs(
              selectedIndex: 0,
              onChanged: (_) {},
              tabs: const [
                RaqimTabSpec(
                  key: ValueKey('c-overview'),
                  label: 'نظرة عامة',
                ),
                RaqimTabSpec(
                  key: ValueKey('c-students'),
                  label: 'الطلاب',
                  iconName: 'users',
                ),
                RaqimTabSpec(
                  key: ValueKey('c-exams'),
                  label: 'الاختبارات',
                ),
                RaqimTabSpec(
                  key: ValueKey('c-certs'),
                  label: 'الشهادات',
                ),
                RaqimTabSpec(
                  key: ValueKey('c-more'),
                  label: 'المزيد',
                ),
              ],
            ),
          ),
          textScale: 1.3,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('expanded: false shrink-wraps measured tab widths', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 360,
            child: RaqimSlidingTabs(
              selectedIndex: 1,
              expanded: false,
              onChanged: (_) {},
              tabs: const [
                RaqimTabSpec(key: ValueKey('s-one'), label: 'الكل'),
                RaqimTabSpec(key: ValueKey('s-two'), label: 'دورات'),
                RaqimTabSpec(key: ValueKey('s-three'), label: 'حلقات'),
                RaqimTabSpec(key: ValueKey('s-four'), label: 'مخصص'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('s-four')), findsOneWidget);
      final stripWidth = tester
          .getSize(
            find
                .descendant(
                  of: find.byType(RaqimSlidingTabs),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          )
          .width;
      final tabWidth = tester.getSize(
        find.byKey(const ValueKey('s-four')),
      ).width;
      // Shrink-wrapped to the four measured tabs, not the full 360 px.
      expect(stripWidth, greaterThan(tabWidth * 4));
      expect(tabWidth, greaterThan(40));
      expect(tester.takeException(), isNull);
    });
  });

  group('RaqimScanLine', () {
    Rect lineRect(WidgetTester tester) => tester.getRect(
      find.descendant(
        of: find.byType(RaqimScanLine),
        matching: find.byType(DecoratedBox),
      ),
    );

    testWidgets('static in tests by default; sweeps when ambient is opted in', (
      tester,
    ) async {
      RaqimMotion.debugAmbientInTests = false;
      addTearDown(() => RaqimMotion.debugAmbientInTests = false);

      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 200,
            height: 120,
            child: RaqimScanLine(color: AppColors.brand, lineHeight: 3),
          ),
        ),
      );
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      final host = tester.getRect(find.byType(RaqimScanLine));
      final still = lineRect(tester);
      expect(still.height, 3);
      expect(still.center.dy, closeTo(host.center.dy, 0.01));

      RaqimMotion.debugAmbientInTests = true;
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            key: ValueKey('scan-live'),
            width: 200,
            height: 120,
            child: RaqimScanLine(),
          ),
        ),
      );
      await tester.pump();
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      final first = lineRect(tester);
      await tester.pump(const Duration(milliseconds: 550));
      final later = lineRect(tester);
      expect(later.top, isNot(closeTo(first.top, 0.5)));
      expect(later.top, greaterThanOrEqualTo(host.top - 0.01));

      // Reduced motion always wins over the ambient opt-in.
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 200,
            height: 120,
            child: RaqimScanLine(),
          ),
          reduced: true,
        ),
      );
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(const SizedBox());
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('Animated bars and charts', () {
    testWidgets('ProgressBar grows after delay, updates smoothly, reduced instant', (
      tester,
    ) async {
      final key = GlobalKey();
      Widget build(double value, {bool reduced = false}) => _wrap(
        SizedBox(
          width: 200,
          child: ProgressBar(key: key, value: value),
        ),
        reduced: reduced,
      );

      double factor() => tester
          .widget<FractionallySizedBox>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(FractionallySizedBox),
            ),
          )
          .widthFactor!;

      await tester.pumpWidget(build(0.6));
      expect(factor(), 0);
      await tester.pump(const Duration(milliseconds: 150));
      expect(factor(), greaterThan(0));
      expect(factor(), lessThan(0.6));
      await tester.pumpAndSettle();
      expect(factor(), closeTo(0.6, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(build(1.0));
      await tester.pump(const Duration(milliseconds: 100));
      expect(factor(), greaterThan(0.55));
      expect(factor(), lessThan(1.0));
      await tester.pumpAndSettle();
      expect(factor(), closeTo(1.0, 0.001));

      await tester.pumpWidget(build(0.4, reduced: true));
      expect(factor(), closeTo(0.4, 0.001));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SplitProgressBar reaches both fractions', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 200,
            child: SplitProgressBar(key: key, filledA: 0.5, filledB: 0.25),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester
            .widgetList<FractionallySizedBox>(
              find.descendant(
                of: find.byKey(key),
                matching: find.byType(FractionallySizedBox),
              ),
            )
            .map((b) => b.widthFactor)
            .toList(),
        [0.0, 0.0],
      );
      await tester.pumpAndSettle();
      final values = tester
          .widgetList<FractionallySizedBox>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(FractionallySizedBox),
            ),
          )
          .map((b) => b.widthFactor!)
          .toList();
      expect(values[0], closeTo(0.5, 0.001));
      expect(values[1], closeTo(0.25, 0.001));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('PercentDonut sweeps 0→value; reduced paints final', (
      tester,
    ) async {
      final key = GlobalKey();
      Widget build(double percent, {bool reduced = false}) => _wrap(
        SizedBox(
          width: 100,
          child: PercentDonut(key: key, percent: percent),
        ),
        reduced: reduced,
      );

      dynamic painter() => tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter;

      await tester.pumpWidget(build(80));
      expect(painter().value, closeTo(0, 0.001));
      await tester.pump(const Duration(milliseconds: 120));
      expect(painter().value, closeTo(0, 0.001));
      await tester.pump(const Duration(milliseconds: 400));
      expect(painter().value, greaterThan(0.05));
      expect(painter().value, lessThan(0.8));
      await tester.pumpAndSettle();
      expect(painter().value, closeTo(0.8, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(build(0));
      await tester.pumpAndSettle();
      expect(painter().value, closeTo(0, 0.001));
      await tester.pumpWidget(build(100));
      await tester.pumpAndSettle();
      expect(painter().value, closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(build(42, reduced: true));
      expect(painter().value, closeTo(0.42, 0.001));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('DistributionBars grow by scaleY; reduced has no transforms', (
      tester,
    ) async {
      final key = GlobalKey();
      Widget build({bool reduced = false}) => _wrap(
        SizedBox(
          width: 200,
          child: DistributionBars(
            key: key,
            values: const [2, 4, 1, 0],
            stagger: RaqimMotion.stagger,
          ),
        ),
        reduced: reduced,
      );

      double scaleY() => tester
          .widget<Transform>(
            find
                .descendant(
                  of: find.byKey(key),
                  matching: find.byType(Transform),
                )
                .first,
          )
          .transform
          .storage[5];

      await tester.pumpWidget(build());
      expect(scaleY(), closeTo(0, 0.001));
      await tester.pump(const Duration(milliseconds: 100));
      expect(scaleY(), closeTo(0, 0.01));
      await tester.pump(const Duration(milliseconds: 300));
      expect(scaleY(), greaterThan(0));
      await tester.pumpAndSettle();
      expect(scaleY(), closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(build(reduced: true));
      expect(
        find.descendant(
          of: find.byKey(key),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Sparkline draws in, handles 0/1/flat series, reduced final', (
      tester,
    ) async {
      final key = GlobalKey();
      Widget build(List<double> values, {bool reduced = false}) => _wrap(
        SizedBox(
          width: 200,
          child: Sparkline(key: key, values: values),
        ),
        reduced: reduced,
      );

      dynamic painter() => tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter;

      await tester.pumpWidget(build(const [1, 2, 3, 4]));
      expect(painter().progress, isNotNull);
      expect(painter().progress.value, closeTo(0, 0.001));
      await tester.pumpAndSettle();
      expect(painter().progress.value, closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(build(const [5]));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(build(const []));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(build(const [3, 3, 3]));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(build(const [1, 2, 3], reduced: true));
      expect(painter().progress, isNull);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('AttendanceTrendChart paints and settles to final draw', (
      tester,
    ) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 240,
            child: AttendanceTrendChart(
              key: key,
              values: const [80, null, 60, 75],
            ),
          ),
        ),
      );
      dynamic painter() => tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter;
      expect(painter().progress, isNotNull);
      expect(painter().progress.value, closeTo(0, 0.001));
      await tester.pumpAndSettle();
      expect(painter().progress.value, closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 240,
            child: AttendanceTrendChart(
              key: key,
              values: const [75],
            ),
          ),
          reduced: true,
        ),
      );
      expect(painter().progress, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AttendanceRing sweeps to final; reduced paints final', (
      tester,
    ) async {
      final key = GlobalKey();
      Widget build({bool reduced = false}) => _wrap(
        AttendanceRing(
          key: key,
          early: 6,
          onTime: 4,
          late: 0,
          totalSessions: 12,
        ),
        reduced: reduced,
      );
      dynamic painter() => tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter;

      await tester.pumpWidget(build());
      expect(find.text('83%'), findsOneWidget);
      expect(painter().progress, isNotNull);
      expect(painter().progress.value, closeTo(0, 0.001));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 400));
      expect(painter().progress.value, greaterThan(0.3));
      expect(painter().progress.value, lessThan(1));
      await tester.pumpAndSettle();
      expect(painter().progress.value, closeTo(1, 0.001));
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(build(reduced: true));
      expect(painter().progress, isNull);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('RaqimCharacter phrases and ambient gate', () {
    test('prototype default phrases are exposed in order', () {
      expect(kRaqimCharPhrases, const <String>[
        'بالتوفيق!',
        'أحسنت!',
        'استمر، أنت رائع',
        'رقيم معك دائمًا',
      ]);
    });

    testWidgets('static default stays bare; bob does not tick in tests', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const RaqimCharacter(pose: RaqimPose.medal, size: 96)),
      );
      await tester.pump();
      expect(
        _inside<GestureDetector>(find.byType(RaqimCharacter)),
        findsNothing,
      );
      expect(_inside<Transform>(find.byType(RaqimCharacter)), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);

      RaqimMotion.debugAmbientInTests = false;
      addTearDown(() => RaqimMotion.debugAmbientInTests = false);
      await tester.pumpWidget(
        _wrap(
          const RaqimCharacter(
            pose: RaqimPose.wave,
            motion: RaqimCharacterMotion.bob,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('say: kRaqimCharPhrases hops and shows a timed bubble', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const RaqimCharacter(
            pose: RaqimPose.wave,
            say: kRaqimCharPhrases,
          ),
        ),
      );
      await tester.pump();
      expect(find.text(kRaqimCharPhrases.first), findsNothing);

      await tester.tap(find.byType(RaqimCharacter));
      await tester.pump();
      expect(find.text(kRaqimCharPhrases.first), findsOneWidget);
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pump(const Duration(milliseconds: 180));
      expect(_inside<Transform>(find.byType(RaqimCharacter)), findsWidgets);

      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.text(kRaqimCharPhrases.first), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('AdaptiveSheet motion', () {
    Future<BuildContext> pumpHost(
      WidgetTester tester,
      Size size, {
      bool reduced = false,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              disableAnimations: reduced,
            ),
            child: ResponsiveScope(
              data: ResponsiveData.fromSize(size),
              child: Builder(
                builder: (context) {
                  captured = context;
                  return const Scaffold(body: SizedBox.expand());
                },
              ),
            ),
          ),
        ),
      );
      return captured;
    }

    testWidgets('compact sheet slides up, settles and slides down', (
      tester,
    ) async {
      final context = await pumpHost(tester, const Size(390, 844));
      final future = showAppSheet<void>(
        context: context,
        builder: (_) => const Padding(
          padding: EdgeInsets.all(24),
          child: Text('sheet-body'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      final midY = tester.getTopLeft(find.text('sheet-body')).dy;

      await tester.pumpAndSettle();
      final settledY = tester.getTopLeft(find.text('sheet-body')).dy;
      expect(midY, greaterThan(settledY + 1));
      expect(tester.binding.transientCallbackCount, 0);

      // Tapping the barrier dismisses the sheet with the slide-down reverse.
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('sheet-body'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('sheet-body'), findsNothing);
      await future;
      expect(tester.takeException(), isNull);
    });

    testWidgets('wide dialog scales in and pops; reduced is instant', (
      tester,
    ) async {
      final context = await pumpHost(tester, const Size(1024, 768));
      final future = showAppSheet<void>(
        context: context,
        builder: (_) => const Padding(
          padding: EdgeInsets.all(24),
          child: Text('dialog-body'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      final midWidth = tester.getRect(find.text('dialog-body')).width;
      await tester.pumpAndSettle();
      final settledWidth = tester.getRect(find.text('dialog-body')).width;
      expect(midWidth, lessThan(settledWidth));
      expect(tester.binding.transientCallbackCount, 0);

      Navigator.of(context, rootNavigator: true).pop();
      await tester.pumpAndSettle();
      expect(find.text('dialog-body'), findsNothing);
      await future;
      expect(tester.takeException(), isNull);

      // Reduced motion: opens and closes with zero-duration transitions.
      final reducedContext = await pumpHost(
        tester,
        const Size(390, 844),
        reduced: true,
      );
      final reducedFuture = showAppSheet<void>(
        context: reducedContext,
        builder: (_) => const Padding(
          padding: EdgeInsets.all(24),
          child: Text('fast-sheet'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('fast-sheet'), findsOneWidget);
      Navigator.of(reducedContext).pop();
      await tester.pumpAndSettle();
      expect(find.text('fast-sheet'), findsNothing);
      await reducedFuture;
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('Micro-interaction widgets under reduced motion', () {
    testWidgets('IconToggleGroup and RatingBar settle with no ticker', (
      tester,
    ) async {
      var kind = 0;
      var rating = 1;
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconToggleGroup<int>(
                  options: const [
                    IconToggleOption(
                      value: 0,
                      icon: Icons.check,
                      label: 'حفظ',
                    ),
                    IconToggleOption(
                      value: 1,
                      icon: Icons.menu_book,
                      label: 'متون',
                    ),
                  ],
                  value: kind,
                  onChanged: (v) => setState(() => kind = v),
                ),
                const SizedBox(height: 12),
                RatingBar(
                  levels: kMemorizationRatingLevels,
                  value: rating,
                  onChanged: (v) => setState(() => rating = v),
                ),
              ],
            ),
          ),
          reduced: true,
        ),
      );
      await tester.tap(find.byIcon(Icons.menu_book));
      await tester.pump();
      expect(kind, 1);
      expect(find.text('متون'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.emoji_events_outlined));
      await tester.pump();
      expect(rating, 3);
      expect(find.text('ممتاز'), findsOneWidget);
      // Let Material ink splashes finish; no widget controller/ticker remains.
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });
}
