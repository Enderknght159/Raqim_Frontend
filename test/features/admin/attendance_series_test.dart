import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/widgets/metric_charts.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/student/data/local/student_database.dart' as db;

void main() {
  group('API series builder (inline include=summary)', () {
    late _SeriesAdapter adapter;
    late AdminApiRepository repository;

    setUp(() {
      adapter = _SeriesAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      repository = AdminApiRepository(dio, ApiSession());
    });

    test('keeps held sessions with data, skips future/no-data, keeps real 0',
        () async {
      adapter.responses.addAll({
        '/courses/1': _course(1),
        '/courses/1/sessions': [
          _session(1, order: 1, held: true, present: 8, expected: 10, percent: 80),
          _session(2, order: 2, held: false, present: 0, expected: 0, percent: null),
          _session(3, order: 3, held: true, present: 0, expected: 0, percent: null),
          _session(4, order: 4, held: true, present: 0, expected: 10, percent: 0),
          _session(5, order: 5, held: false, present: 0, expected: 10, percent: null),
          _session(6, order: 6, held: true, present: 9, expected: 10, percent: 90),
        ],
        '/reports/course/1/total': {'students': 10, 'attendanceRate': 85},
      });

      final summary = await repository.courseSummary(1, withSeries: true);

      expect(summary, isNotNull);
      // Session 2/5 are future, 3 has no roster: all gaps, never 0.
      // Session 4 is a held session with expected > 0 and nobody present: 0.
      expect(summary!.series, [80.0, 0.0, 90.0]);
      expect(summary.sessionsCount, 6);
    });

    test('more than 8 sessions: every held session with data is a point',
        () async {
      adapter.responses.addAll({
        '/courses/2': _course(2),
        '/courses/2/sessions': [
          for (var i = 1; i <= 12; i++)
            if (i == 3)
              _session(i, order: i, held: false)
            else if (i == 5)
              _session(i, order: i, held: true, present: 0, expected: 0)
            else
              _session(
                i,
                order: i,
                held: true,
                present: i * 8 - 3,
                expected: 100,
                percent: (i * 8 + 1).toDouble(),
              ),
        ],
        '/reports/course/2/total': {'students': 100, 'attendanceRate': 50},
      });

      final summary = await repository.courseSummary(2, withSeries: true);

      expect(summary, isNotNull);
      final expected = [
        for (var i = 1; i <= 12; i++)
          if (i != 3 && i != 5) (i * 8 + 1).toDouble(),
      ];
      expect(expected, hasLength(10));
      expect(summary!.series, expected);
      // No duplicated or misaligned buckets: every point is distinct and in
      // session order.
      expect(summary.series.toSet(), hasLength(10));
      expect(summary.series, isNot(contains(0.0)));
      // The chart still folds 10 points down to 8 averages.
      expect(downsampleSeries(summary.series, 8), hasLength(8));
    });

    test('older inline rows without attendancePercent derive from counts',
        () async {
      adapter.responses.addAll({
        '/courses/5': _course(5),
        '/courses/5/sessions': [
          {
            'id': 1,
            'courseId': 5,
            'date': '2026-01-02',
            'orderInCourse': 1,
            'present': 3,
            'total': 5,
          },
          {
            'id': 2,
            'courseId': 5,
            'date': '2026-01-09',
            'orderInCourse': 2,
            'present': 4,
            'total': 5,
          },
        ],
        '/reports/course/5/total': {'students': 5, 'attendanceRate': 70},
      });

      final summary = await repository.courseSummary(5, withSeries: true);

      expect(summary!.series, [60.0, 80.0]);
    });
  });

  group('API series builder (legacy /summary fallback)', () {
    late _SeriesAdapter adapter;
    late AdminApiRepository repository;

    setUp(() {
      adapter = _SeriesAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      repository = AdminApiRepository(dio, ApiSession());
    });

    test('failed summary and total 0 are skipped; real zero is kept', () async {
      adapter.rejectIncludePaths.add('/courses/3/sessions');
      adapter.responses.addAll({
        '/courses/3': _course(3),
        '/courses/3/sessions': [
          _plainSession(1, order: 1),
          _plainSession(2, order: 2),
          _plainSession(3, order: 3),
          _plainSession(4, order: 4),
        ],
        '/sessions/1/summary': {'present': 8, 'total': 10, 'attendancePercent': 80.0},
        '/sessions/2/summary': {'message': 'boom'},
        '/sessions/3/summary': {'present': 0, 'total': 0, 'attendancePercent': 0},
        '/sessions/4/summary': {'present': 0, 'total': 10, 'attendancePercent': 0},
        '/reports/course/3/total': {'students': 10, 'attendanceRate': 40},
      });
      adapter.statusOverrides['/sessions/2/summary'] = 500;

      final summary = await repository.courseSummary(3, withSeries: true);

      expect(summary, isNotNull);
      // 1 -> 80; 2 failed (unknown, skipped); 3 has no roster (skipped);
      // 4 is a real 0% held session and stays in the series.
      expect(summary!.series, [80.0, 0.0]);
      expect(summary.lastSessionPresent, 0);
      expect(summary.lastSessionTotal, 10);
      expect(
        adapter.requests
            .where((uri) => uri.path == '/courses/3/sessions')
            .last
            .queryParameters
            .containsKey('include'),
        isFalse,
      );
      expect(
        adapter.requests.where((uri) => uri.path.endsWith('/summary')),
        hasLength(4),
      );
    });

    test('summary with counts only derives the percentage', () async {
      adapter.rejectIncludePaths.add('/courses/4/sessions');
      adapter.responses.addAll({
        '/courses/4': _course(4),
        '/courses/4/sessions': [_plainSession(1, order: 1)],
        '/sessions/1/summary': {'present': 5, 'total': 7},
        '/reports/course/4/total': {'students': 7, 'attendanceRate': 71},
      });

      final summary = await repository.courseSummary(4, withSeries: true);

      expect(summary!.series, hasLength(1));
      expect(summary.series.single, closeTo(5 / 7 * 100, 0.001));
    });
  });

  group('overview courseCards series', () {
    late _SeriesAdapter adapter;
    late AdminApiRepository repository;

    setUp(() {
      adapter = _SeriesAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      repository = AdminApiRepository(dio, ApiSession());
    });

    test('parses number|null as-is and never coerces null to 0', () async {
      adapter.responses.addAll({
        '/admin/overview': {
          'students': 40,
          'teams': 4,
          'teachers': 3,
          'courses': 1,
          'pendingChangeRequests': 0,
          'memorizedPages': 120,
          'lastSession': null,
          'courseCards': [
            {
              'id': 7,
              'name': 'دورة',
              'startDate': '2026-01-01',
              'endDate': '2026-12-31',
              'active': true,
              'sessionsCount': 12,
              'studentsCount': 40,
              'attendanceRate': 66.67,
              'lastSessionPresent': 30,
              'lastSessionTotal': 40,
              'series': [80, null, 0, 60.5, null],
            },
          ],
        },
      });

      final home = await repository.home();

      expect(home, isNotNull);
      final card = home!.courses.single;
      expect(card.series, [80.0, null, 0.0, 60.5, null]);
      expect(card.attendancePercent, 67);
      expect(card.lastSessionPresent, 30);
      expect(card.lastSessionTotal, 40);
    });
  });

  group('local repository parity', () {
    late db.StudentDatabase database;
    late AdminLocalRepository repository;

    setUp(() async {
      database = db.StudentDatabase.forTesting(NativeDatabase.memory());
      repository = AdminLocalRepository(database);
      final now = DateTime.now();
      DateTime daysAgo(int days) =>
          DateTime(now.year, now.month, now.day, 16).subtract(Duration(days: days));

      await database
          .into(database.courses)
          .insert(
            db.CoursesCompanion.insert(
              id: const Value(1),
              name: 'دورة',
              startDate: daysAgo(30),
              endDate: now.add(const Duration(days: 30)),
            ),
          );
      // Sessions are ordered by orderInCourse, matching the real data.
      final sessions = <db.SessionsCompanion>[
        // Held, 3 of 4 present -> 75%.
        db.SessionsCompanion.insert(
          id: const Value(1),
          courseId: 1,
          date: daysAgo(10),
          orderInCourse: const Value(1),
        ),
        // Held, rows exist but nobody arrived -> real 0%.
        db.SessionsCompanion.insert(
          id: const Value(2),
          courseId: 1,
          date: daysAgo(5),
          orderInCourse: const Value(2),
        ),
        // Held, but no attendance rows at all -> no data (gap).
        db.SessionsCompanion.insert(
          id: const Value(3),
          courseId: 1,
          date: daysAgo(3),
          orderInCourse: const Value(3),
        ),
        // Future session with rows -> excluded (not held yet).
        db.SessionsCompanion.insert(
          id: const Value(4),
          courseId: 1,
          date: now.add(const Duration(days: 7)),
          orderInCourse: const Value(4),
        ),
        // Held, 4 of 4 present -> 100%.
        db.SessionsCompanion.insert(
          id: const Value(5),
          courseId: 1,
          date: daysAgo(1),
          orderInCourse: const Value(5),
        ),
      ];
      for (final session in sessions) {
        await database.into(database.sessions).insert(session);
      }

      var nextId = 1;
      Future<void> attendance(int sessionId, int studentId, bool arrived) =>
          database
              .into(database.attendances)
              .insert(
                db.AttendancesCompanion.insert(
                  id: Value(nextId++),
                  studentId: studentId,
                  sessionId: sessionId,
                  arrivalTime: Value(arrived ? daysAgo(1) : null),
                ),
              );

      // Session 1: students 1..4, three arrived.
      await attendance(1, 1, true);
      await attendance(1, 2, true);
      await attendance(1, 3, true);
      await attendance(1, 4, false);
      // Session 2: students 1..2, none arrived (real zero).
      await attendance(2, 1, false);
      await attendance(2, 2, false);
      // Session 4 (future): would be 2/3 if the date filter were missing.
      await attendance(4, 1, true);
      await attendance(4, 2, true);
      await attendance(4, 3, false);
      // Session 5: students 1..4, all arrived.
      for (var student = 1; student <= 4; student++) {
        await attendance(5, student, true);
      }
    });

    tearDown(() async {
      await database.close();
    });

    test('courses() series matches API rules and never fakes zeros', () async {
      final courses = await repository.courses();

      expect(courses, hasLength(1));
      final course = courses.single;
      // Session 3 has no data and session 4 is in the future: both are gaps,
      // not points. Session 2 is a held session with rows and 0 present: 0.
      expect(course.series, hasLength(3));
      expect(course.series[0], closeTo(75, 0.001));
      expect(course.series[1], 0.0);
      expect(course.series[2], closeTo(100, 0.001));
      // 7 present out of 10 expected across the held sessions with data.
      expect(course.attendancePercent, 70);
      expect(course.series, isNot(contains(null)));
    });

    test('courseSummary(withSeries) exposes the same series', () async {
      final summary = await repository.courseSummary(1, withSeries: true);

      expect(summary, isNotNull);
      expect(summary!.series, hasLength(3));
      expect(summary.series[0], closeTo(75, 0.001));
      expect(summary.series[1], 0.0);
      expect(summary.series[2], closeTo(100, 0.001));
    });
  });
}

Map<String, dynamic> _course(int id) => {
  'id': id,
  'name': 'دورة',
  'startDate': '2026-01-01',
  'endDate': '2026-12-31',
  'active': true,
};

Map<String, dynamic> _plainSession(int id, {required int order}) => {
  'id': id,
  'courseId': 1,
  'date': '2026-01-0$order',
  'orderInCourse': order,
};

Map<String, dynamic> _session(
  int id, {
  required int order,
  required bool held,
  int? present,
  int? expected,
  double? percent,
}) => {
  ..._plainSession(id, order: order),
  'held': held,
  if (present != null || held) 'present': present ?? 0,
  'expected': expected ?? 0,
  'attendancePercent': percent,
};

class _SeriesAdapter implements HttpClientAdapter {
  final List<Uri> requests = [];
  final Map<String, Object?> responses = {};
  final Map<String, int> statusOverrides = {};
  final Set<String> rejectIncludePaths = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options.uri);
    final path = options.uri.path;
    if (rejectIncludePaths.contains(path) &&
        options.uri.queryParameters.containsKey('include')) {
      return _json({'message': 'unsupported include'}, 422);
    }
    final status = statusOverrides[path] ?? 200;
    final body = responses[path] ??
        (status >= 400 ? {'message': 'error'} : <String, dynamic>{});
    return _json(body, status);
  }

  ResponseBody _json(Object? body, int code) {
    return ResponseBody.fromString(
      jsonEncode(body),
      code,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
