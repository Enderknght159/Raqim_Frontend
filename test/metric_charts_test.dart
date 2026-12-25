import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/metric_charts.dart';
import 'package:raqim/features/admin/presentation/widgets/course_metrics_panel.dart';

void main() {
  group('downsampleSeries', () {
    test('returns the input unchanged when it fits in maxPoints', () {
      final values = <double?>[10, null, 30, 0, 50, 60, 70, 80];
      expect(downsampleSeries(values, 8), same(values));
      expect(downsampleSeries(values, 8), [10, null, 30, 0, 50, 60, 70, 80]);
      expect(downsampleSeries(values, 1), same(values));
    });

    test('9 points fold into 8 contiguous non-overlapping buckets', () {
      final values = [for (var i = 1; i <= 9; i++) i.toDouble()];
      final result = downsampleSeries(values, 8);
      // Buckets: [0,1) .. [6,7), then [7,9) -> the last two are averaged.
      expect(result, [1, 2, 3, 4, 5, 6, 7, 8.5]);
      // No bucket overlaps or drops an index: total weight is preserved.
      expect(result.length, 8);
    });

    test('20 points fold into 8 contiguous non-overlapping buckets', () {
      final values = [for (var i = 1; i <= 20; i++) i.toDouble()];
      final result = downsampleSeries(values, 8);
      // Buckets: 0-2, 2-5, 5-7, 7-10, 10-12, 12-15, 15-17, 17-20.
      expect(result, [1.5, 4, 6.5, 9, 11.5, 14, 16.5, 19]);
    });

    test('an all-null bucket stays null, a mixed bucket averages non-null', () {
      // 9 points: the last bucket [7, 9) is entirely null.
      expect(
        downsampleSeries(<double?>[10, 20, 30, 40, 50, 60, 70, null, null], 8),
        [10, 20, 30, 40, 50, 60, 70, null],
      );
      // 9 points: the last bucket [7, 9) mixes 80 and null -> 80 (not 40).
      expect(
        downsampleSeries(<double?>[10, 20, 30, 40, 50, 60, 70, 80, null], 8),
        [10, 20, 30, 40, 50, 60, 70, 80],
      );
    });

    test('20 points with nulls keep gaps and average only real values', () {
      final values = <double?>[
        for (var i = 1; i <= 20; i++)
          (i == 1 || i == 2 || i == 4 || i == 19) ? null : i.toDouble(),
      ];
      // Buckets: [0,2) all null; [2,5) = 3,null,5 -> 4; [17,20) = 18,null,20 -> 19.
      expect(
        downsampleSeries(values, 8),
        [null, 4, 6.5, 9, 11.5, 14, 16.5, 19],
      );
    });

    test('all-null long series stays all null', () {
      final result = downsampleSeries(List<double?>.filled(20, null), 8);
      expect(result, hasLength(8));
      expect(result.every((value) => value == null), isTrue);
    });

    test('plain List<double> callers keep a non-nullable result type', () {
      final List<double> spark = downsampleSeries(<double>[1, 2, 3], 8);
      expect(spark, [1, 2, 3]);
    });
  });

  group('trendPlotPoints', () {
    const chart = Rect.fromLTWH(2, 4, 196, 76);

    test('null is a gap and never enters the scale (no dive to zero)', () {
      final points = trendPlotPoints(<double?>[80, null, 60], chart);
      expect(points, hasLength(3));
      expect(points[1], isNull);
      // Scale is 60..80 only: 80 sits on the top edge, 60 on the bottom edge.
      // If null counted as 0, 60 would sit at 75% height instead of the bottom.
      expect(points[0]!.dy, closeTo(chart.top, 0.001));
      expect(points[2]!.dy, closeTo(chart.bottom, 0.001));
    });

    test('a real zero draws at the bottom edge', () {
      final points = trendPlotPoints(<double?>[0, 50], chart);
      expect(points[0]!.dy, closeTo(chart.bottom, 0.001));
      expect(points[1]!.dy, closeTo(chart.top, 0.001));
    });

    test('a single point is centred in the chart', () {
      final points = trendPlotPoints(<double?>[75], chart);
      expect(points.single, Offset(chart.center.dx, chart.center.dy));
    });

    test('all-null and empty series produce only gaps', () {
      expect(trendPlotPoints(<double?>[null, null], chart), [null, null]);
      expect(trendPlotPoints(const <double?>[], chart), isEmpty);
    });
  });

  group('AttendanceTrendChart', () {
    Future<void> pumpChart(WidgetTester tester, List<double?> values) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SizedBox(
              width: 240,
              child: AttendanceTrendChart(values: values),
            ),
          ),
        ),
      );
    }

    dynamic chartPainter(WidgetTester tester) {
      final paints = tester.widgetList<CustomPaint>(
        find.descendant(
          of: find.byType(AttendanceTrendChart),
          matching: find.byType(CustomPaint),
        ),
      );
      return paints.first.painter;
    }

    testWidgets('null entries stay gaps in the painter data', (tester) async {
      await pumpChart(tester, <double?>[80, null, 60]);

      expect(chartPainter(tester).values, [80.0, null, 60.0]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a real zero is kept as a drawn point', (tester) async {
      await pumpChart(tester, <double?>[0, 50]);

      expect(chartPainter(tester).values, [0.0, 50.0]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a single point renders without a fake zero', (tester) async {
      await pumpChart(tester, <double?>[75]);

      expect(chartPainter(tester).values, [75.0]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a lone real value surrounded by gaps still renders', (
      tester,
    ) async {
      await pumpChart(tester, <double?>[null, 75, null]);

      expect(chartPainter(tester).values, [null, 75.0, null]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('all-null draws the empty placeholder, not zeros', (
      tester,
    ) async {
      await pumpChart(tester, <double?>[null, null, null]);

      expect(chartPainter(tester).values, [null, null, null]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty series draws the empty placeholder', (tester) async {
      await pumpChart(tester, const <double?>[]);

      expect(chartPainter(tester).values, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('20 points downsample to 8 buckets and keep null gaps', (
      tester,
    ) async {
      final values = <double?>[
        for (var i = 1; i <= 20; i++)
          (i == 1 || i == 2 || i == 19) ? null : i.toDouble(),
      ];
      await pumpChart(tester, values);

      final painted = chartPainter(tester).values as List<double?>;
      expect(painted, hasLength(8));
      expect(painted, downsampleSeries(values, 8));
      expect(painted.first, isNull);
      expect(painted.last, 19);
      expect(tester.takeException(), isNull);
    });
  });

  group('CourseMetricsPanel', () {
    Future<void> pumpPanel(WidgetTester tester, List<double?> series) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: CourseMetricsPanel(
                attendancePercent: 82,
                series: series,
                studentsCount: 20,
                sessionsCount: 6,
                lastPresent: 16,
                lastTotal: 20,
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('empty series draws no fake zero and shows empty tooltip', (
      tester,
    ) async {
      await pumpPanel(tester, const <double?>[]);

      final chart = tester.widget<AttendanceTrendChart>(
        find.byType(AttendanceTrendChart),
      );
      expect(chart.values, isEmpty);
      expect(find.byTooltip('لا توجد بيانات حضور بعد'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a single point renders with its percentage as tooltip', (
      tester,
    ) async {
      await pumpPanel(tester, <double?>[75]);

      final chart = tester.widget<AttendanceTrendChart>(
        find.byType(AttendanceTrendChart),
      );
      expect(chart.values, [75.0]);
      expect(find.byTooltip('آخر نسبة حضور: 75%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('null gaps pass through and the tooltip uses the last real '
        'value', (tester) async {
      await pumpPanel(tester, <double?>[80, null, 0, null]);

      final chart = tester.widget<AttendanceTrendChart>(
        find.byType(AttendanceTrendChart),
      );
      expect(chart.values, [80.0, null, 0.0, null]);
      // The last *real* value is 0, not null.
      expect(find.byTooltip('آخر نسبة حضور: 0%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
