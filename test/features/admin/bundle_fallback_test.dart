import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';

void main() {
  late _FallbackAdapter adapter;
  late AdminApiRepository repository;

  void setUpRepository(_FallbackAdapter next) {
    adapter = next;
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = adapter;
    repository = AdminApiRepository(dio, ApiSession());
  }

  group('sessionBundle body validation', () {
    test('a 200 with an empty body falls back to the legacy reads', () async {
      setUpRepository(_FallbackAdapter(emptyBundle: true));

      final bundle = await repository.sessionBundle(7);

      expect(bundle.session.id, 7);
      expect(bundle.session.index, 3);
      expect(bundle.summary, isNull);
      expect(bundle.roster, hasLength(1));
      expect(bundle.attendance, hasLength(1));
      expect(bundle.records, hasLength(1));

      final bundleRequests = adapter.requests
          .where((uri) => uri.path == '/sessions/7/bundle')
          .toList();
      expect(bundleRequests, hasLength(1));
      // The bundle call never carries `include=summary`.
      expect(bundleRequests.single.queryParameters['include'], 'course');
      expect(adapter.paths, contains('/sessions/7'));
      expect(adapter.paths, contains('/sessions/7/roster'));
      expect(adapter.paths, contains('/sessions/7/attendance'));
      expect(adapter.paths, contains('/sessions/7/records'));
    });

    test('a 200 bundle with a mismatched session id is discarded', () async {
      setUpRepository(_FallbackAdapter(bundleSessionId: 99));

      final bundle = await repository.sessionBundle(7);

      expect(bundle.session.id, 7);
      expect(adapter.paths, contains('/sessions/7'));
    });

    test('happy path stays one /bundle request and no legacy reads', () async {
      setUpRepository(_FallbackAdapter());

      final bundle = await repository.sessionBundle(7);

      expect(bundle.session.id, 7);
      expect(bundle.summary?.present, 32);
      expect(bundle.roster, hasLength(2));
      expect(
        adapter.requests.where((uri) => uri.path == '/sessions/7/bundle'),
        hasLength(1),
      );
      expect(
        adapter.paths.where(
          (path) =>
              path == '/sessions/7' ||
              path.endsWith('/roster') ||
              path.endsWith('/attendance') ||
              path.endsWith('/records'),
        ),
        isEmpty,
      );
    });
  });

  group('courseSessions include=summary fallback', () {
    test('422 retries the plain list and rebuilds summaries', () async {
      setUpRepository(_FallbackAdapter(rejectSummary: true, status: 422));

      final rows = await repository.courseSessions(1);

      expect(rows, hasLength(2));
      expect(rows.first.present, 5);
      expect(rows.last.present, 6);
      expect(rows.first.total, 7);

      final listRequests = adapter.requests
          .where((uri) => uri.path == '/courses/1/sessions')
          .toList();
      expect(listRequests, hasLength(2));
      expect(listRequests.first.queryParameters['include'], 'summary');
      expect(listRequests.last.queryParameters.containsKey('include'), isFalse);
      // The plain list has no inline data, so the legacy summaries fill it in.
      expect(
        adapter.paths.where((path) => path.endsWith('/summary')),
        hasLength(2),
      );
    });

    test(
      '404 retries the plain list instead of rendering an empty course',
      () async {
        setUpRepository(_FallbackAdapter(rejectSummary: true, status: 404));

        final summary = await repository.courseSummary(1, withSeries: true);

        expect(summary, isNotNull);
        expect(summary!.sessionsCount, 2);
        // Legacy /summary only has present/total, so the series derives the
        // percentage (5/7, 6/7) instead of plotting raw counts.
        expect(summary.series, hasLength(2));
        expect(summary.series[0], closeTo(5 / 7 * 100, 0.001));
        expect(summary.series[1], closeTo(6 / 7 * 100, 0.001));
        expect(summary.lastSessionPresent, 6);
        expect(summary.studentsCount, 7);
        expect(
          adapter.requests
              .where((uri) => uri.path == '/courses/1/sessions')
              .last
              .queryParameters
              .containsKey('include'),
          isFalse,
        );
      },
    );
  });
}

class _FallbackAdapter implements HttpClientAdapter {
  _FallbackAdapter({
    this.emptyBundle = false,
    this.bundleSessionId = 7,
    this.rejectSummary = false,
    this.status = 422,
  });

  final bool emptyBundle;
  final int bundleSessionId;
  final bool rejectSummary;
  final int status;

  final List<Uri> requests = [];

  List<String> get paths => [for (final uri in requests) uri.path];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final uri = options.uri;
    requests.add(uri);
    final path = uri.path;

    if (path == '/courses/1/sessions' &&
        uri.queryParameters.containsKey('include') &&
        rejectSummary) {
      return _json({'message': 'unsupported include'}, status);
    }
    if (path == '/sessions/7/bundle') {
      if (emptyBundle) return _json(<String, dynamic>{}, 200);
      return _json({
        ..._bundle,
        'session': {..._session, 'id': bundleSessionId},
      }, 200);
    }
    return _json(_body(path), 200);
  }

  ResponseBody _json(Object body, int code) {
    return ResponseBody.fromString(
      jsonEncode(body),
      code,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  dynamic _body(String path) {
    if (path == '/courses/1') return _course;
    if (path == '/courses/1/sessions') {
      return [for (final session in _sessionsWithIds) session];
    }
    if (path == '/reports/course/1/total') {
      return {'students': 7, 'attendanceRate': 80};
    }
    if (path == '/sessions/1/summary' || path == '/sessions/2/summary') {
      return {'present': path.startsWith('/sessions/1') ? 5 : 6, 'total': 7};
    }
    if (path == '/sessions/7') return _session;
    if (path == '/sessions/7/roster') return _roster;
    if (path == '/sessions/7/attendance') {
      return {
        'results': [
          {
            'id': 900,
            'studentId': 1,
            'sessionId': 7,
            'arrivalTime': '2026-01-02T16:05:00+03:00',
            'category': 'early',
            'name': 'طالب أ',
          },
        ],
      };
    }
    if (path == '/sessions/7/records') return _records;
    return <String, dynamic>{};
  }

  static const Map<String, dynamic> _course = {
    'id': 1,
    'name': 'دورة',
    'startDate': '2026-01-01',
    'endDate': '2026-12-31',
    'active': true,
  };

  static const List<Map<String, dynamic>> _sessionsWithIds = [
    {
      'id': 1,
      'courseId': 1,
      'date': '2026-01-02',
      'orderInCourse': 1,
      'earlyUntil': '16:00:00',
      'lateFrom': '16:20:00',
    },
    {
      'id': 2,
      'courseId': 1,
      'date': '2026-01-09',
      'orderInCourse': 2,
      'earlyUntil': '16:00:00',
      'lateFrom': '16:20:00',
    },
  ];

  static const Map<String, dynamic> _session = {
    'id': 7,
    'courseId': 1,
    'courseName': 'دورة',
    'date': '2026-01-02',
    'orderInCourse': 3,
    'earlyPoints': 2,
    'midPoints': 1,
    'latePoints': 0,
    'earlyUntil': '16:00:00',
    'lateFrom': '16:20:00',
  };

  static const List<Map<String, dynamic>> _roster = [
    {
      'studentId': 1,
      'name': 'طالب أ',
      'barcode': 'm-1',
      'arrivalTime': '2026-01-02T16:05:00+03:00',
      'category': 'early',
      'points': 2,
    },
  ];

  static const List<Map<String, dynamic>> _records = [
    {
      'id': 1,
      'kind': 'memorization',
      'studentId': 1,
      'studentName': 'طالب أ',
      'title': 'حفظ',
      'subtitle': '',
      'when': '2026-01-02T16:10:00+03:00',
      'pages': 3,
    },
  ];

  static const Map<String, dynamic> _bundle = {
    'session': _session,
    'summary': {
      'sessionId': 7,
      'present': 32,
      'absent': 8,
      'total': 40,
      'rosterSize': 40,
      'absenteeIds': [4, 9],
      'attendance': {'early': 10, 'onTime': 18, 'late': 4, 'absent': 8},
      'attendancePercent': 80.0,
      'records': {'memorizations': 20, 'tests': 1},
    },
    'roster': [
      {
        'studentId': 1,
        'name': 'طالب أ',
        'barcode': 'm-1',
        'arrivalTime': '2026-01-02T16:05:00+03:00',
        'category': 'early',
        'points': 2,
      },
      {
        'studentId': 2,
        'name': 'طالب ب',
        'barcode': 'm-2',
        'arrivalTime': null,
        'category': 'absent',
        'points': 0,
      },
    ],
    'attendance': [
      {
        'id': 900,
        'studentId': 1,
        'sessionId': 7,
        'arrivalTime': '2026-01-02T16:05:00+03:00',
        'category': 'early',
      },
    ],
    'records': [
      {
        'id': 1,
        'kind': 'memorization',
        'studentId': 1,
        'studentName': 'طالب أ',
        'title': 'حفظ',
        'subtitle': '',
        'when': '2026-01-02T16:10:00+03:00',
        'pages': 3,
      },
      {
        'id': 2,
        'kind': 'test',
        'studentId': 2,
        'studentName': 'طالب ب',
        'title': 'اختبار',
        'subtitle': '',
        'when': null,
      },
    ],
  };

  @override
  void close({bool force = false}) {}
}
