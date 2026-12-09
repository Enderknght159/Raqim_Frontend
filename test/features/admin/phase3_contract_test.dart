import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/domain/student_filters.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';

void main() {
  late _RecordingAdapter adapter;
  late AdminApiRepository repository;

  setUp(() {
    adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = adapter;
    repository = AdminApiRepository(dio, ApiSession());
  });

  group('G1 — counters + server filters', () {
    test('parses counters including sessionsHeld and keeps absence null',
        () async {
      final rows = await repository.studentsByIds([1, 2]);

      final full = rows.firstWhere((row) => row.id == 1);
      expect(full.counters?.memorizedPages, 84);
      expect(full.counters?.attendedSessions, 31);
      expect(full.counters?.testedJuz, 4);
      // `sessionsHeld` = past sessions attended, not “sessions held”.
      expect(full.counters?.sessionsHeld, 38);
      expect(full.teamIds, [3, 4]);
      expect(full.teamBadge, 'ح +1');

      final none = rows.firstWhere((row) => row.id == 2);
      expect(none.counters, isNull);
    });

    test('studentsPage(filter) sends every phase-3 query key', () async {
      const filter = StudentFilter(
        query: 'أحمد',
        teamIds: [3, 4],
        yearFrom: 2010,
        yearTo: 2014,
        active: true,
        hasBarcode: true,
        minPages: 10,
        minSessions: 2,
        minTestedJuz: 1,
        sort: StudentSort.pagesDesc,
      );

      await repository.studentsPage(
        filter: filter,
        includeCounters: true,
        page: 2,
        pageSize: 50,
      );

      final query = adapter.requests.last.queryParameters;
      expect(query['page'], 2);
      expect(query['page_size'], 50);
      expect(query['q'], 'أحمد');
      expect(query['teamIds'], '3,4');
      expect(query['yearFrom'], 2010);
      expect(query['yearTo'], 2014);
      expect(query['active'], 'true');
      expect(query['hasBarcode'], 1);
      expect(query['minPages'], 10);
      expect(query['minSessions'], 2);
      expect(query['minTestedJuz'], 1);
      expect(query['sort'], 'pages');
      expect(query['order'], 'desc');
      expect(query['counters'], 1);
      // No legacy `search`/`pageSize` spelling on the phase-3 path.
      expect(query.containsKey('search'), isFalse);
      expect(query.containsKey('pageSize'), isFalse);
    });

    test('full read sends server facets, keeps local filtering additivity',
        () async {
      const filter = StudentFilter(
        teamIds: [3],
        minPages: 20,
        sort: StudentSort.pagesDesc,
      );

      final rows = await repository.students(
        filter: filter,
        includeCounters: true,
      );

      final query = adapter.requests.last.queryParameters;
      expect(query['teamIds'], '3');
      expect(query['counters'], 1);
      // Text stays local in the full-read path (barcode/id/phone matching).
      expect(query.containsKey('q'), isFalse);
      expect(rows.map((row) => row.id), [1]);
    });

    test('toQuery maps the counter sorts and skips team/status', () {
      expect(
        const StudentFilter(sort: StudentSort.attendanceDesc).serverSortKey,
        'sessions',
      );
      expect(
        const StudentFilter(sort: StudentSort.testedJuzDesc).serverSortKey,
        'juz',
      );
      expect(
        const StudentFilter(sort: StudentSort.yearDesc).serverSortKey,
        'year',
      );
      expect(const StudentFilter(sort: StudentSort.yearDesc).serverOrder, 'desc');
      expect(const StudentFilter(sort: StudentSort.team).serverSortKey, isNull);
      expect(const StudentFilter(sort: StudentSort.status).serverSortKey, isNull);
    });
  });

  group('G2 — course students', () {
    test('sends include=stats plus filters and parses the stats envelope',
        () async {
      final page = await repository.courseStudents(
        9,
        sort: 'attendance',
        order: 'desc',
        filters: const CourseStudentFilter(
          teamIds: [3],
          minPoints: 10,
          minAttendance: 50,
        ),
      );

      final query = adapter.requests.last.queryParameters;
      expect(query['include'], 'stats');
      expect(query['sort'], 'attendance');
      expect(query['order'], 'desc');
      expect(query['teamIds'], '3');
      expect(query['minPoints'], 10);
      expect(query['minAttendance'], 50);
      expect(query['page_size'], 200);

      expect(page.total, 2);
      final first = page.items.first;
      expect(first.student.id, 1);
      expect(first.student.teamList, ['حلقة أ']);
      expect(first.rank, 1);
      expect(first.points, 42);
      expect(first.attendedSessions, 9);
      expect(first.sessionsCount, 10);
      expect(first.attendancePercent, 90.0);
      expect(first.memorizedPages, 12);
      expect(first.testedJuz, 2);
      expect(first.hasStats, isTrue);
    });

    test('falls back to the leaderboard mapping when stats are unavailable',
        () async {
      adapter.statusByPath['/courses/9/students'] = 403;

      final page = await repository.courseStudents(9);

      expect(page.items, hasLength(2));
      expect(page.items.first.student.name, 'أحمد');
      expect(page.items.first.rank, 1);
      expect(page.items.first.points, 42);
      // Stats stay null instead of fake zeros on the fallback.
      expect(page.items.first.attendancePercent, isNull);
      expect(page.items.first.memorizedPages, isNull);
      expect(page.items.first.testedJuz, isNull);
      expect(page.items.first.hasStats, isFalse);
      expect(adapter.paths, contains('/courses/9/leaderboard'));
    });
  });

  group('G3 — bundle roster stats + summary points', () {
    test('parses roster pages/recitations/tests and derived fallback', () async {
      final bundle = await repository.sessionBundle(7);

      final withStats = bundle.roster.firstWhere((m) => m.studentId == 1);
      expect(withStats.pages, 3);
      expect(withStats.recitations, 1);
      expect(withStats.tests, 1);
      expect(withStats.hasStats, isTrue);

      // Row 2 omits the keys: derived from the session records by kind.
      final derived = bundle.roster.firstWhere((m) => m.studentId == 2);
      expect(derived.pages, 1);
      expect(derived.recitations, 1);
      expect(derived.tests, 1);
    });

    test('parses summary early/mid/late points and window times', () async {
      final bundle = await repository.sessionBundle(7);
      expect(bundle.summary?.earlyPoints, 3);
      expect(bundle.summary?.midPoints, 2);
      expect(bundle.summary?.latePoints, 1);
      expect(bundle.summary?.earlyUntil, '16:00');
      expect(bundle.summary?.lateFrom, '16:30');
    });

    test('record-only supervisor gets an empty roster with permissions',
        () async {
      adapter.bundleRecordOnly = true;

      final bundle = await repository.sessionBundle(7);

      expect(bundle.session.id, 7);
      expect(bundle.roster, isEmpty);
      expect(bundle.attendance, isEmpty);
      expect(bundle.permissions?.attendance, isFalse);
      expect(bundle.permissions?.records, isTrue);
      expect(bundle.permissions?.any, isTrue);
      expect(bundle.records, isNotEmpty);
    });

    test('legacy fallback leaves permissions null and derives roster stats',
        () async {
      adapter.statusByPath['/sessions/7/bundle'] = 403;

      final bundle = await repository.sessionBundle(7);
      expect(bundle.permissions, isNull);
      expect(bundle.summary, isNull);
      expect(bundle.roster.single.hasStats, isTrue);
    });
  });

  group('G4 — bulk student actions', () {
    test('bulkSetStudentsActive PATCHes /students/bulk and parses skips',
        () async {
      final result = await repository.bulkSetStudentsActive([1, 2, 3], false);

      final request = adapter.requests.last;
      expect(request.method, 'PATCH');
      expect(request.path, '/students/bulk');
      expect(request.data, {
        'studentIds': [1, 2, 3],
        'active': false,
      });
      expect(result.updated, 2);
      expect(result.hasSkipped, isTrue);
      expect(result.skipped.single.id, 3);
      expect(result.skipped.single.typeConflict, isTrue);
      expect(result.skipped.single.forbidden, isFalse);
    });

    test('bulkAddStudentsToTeam POSTs add with a single teamIds list', () async {
      final result = await repository.bulkAddStudentsToTeam(3, [1, 2]);

      final request = adapter.requests.last;
      expect(request.method, 'POST');
      expect(request.path, '/students/bulk/teams');
      expect(request.data, {
        'studentIds': [1, 2],
        'teamIds': [3],
        'action': 'add',
      });
      expect(result.updated, 2);
    });

    test('bulkRemoveStudentsFromTeam posts action=remove', () async {
      await repository.bulkRemoveStudentsFromTeam(3, [1]);
      expect(adapter.requests.last.data, {
        'studentIds': [1],
        'teamIds': [3],
        'action': 'remove',
      });
    });
  });

  group('G5 — phones identity + types', () {
    test('parses name/year/teams from the bare array and sends types',
        () async {
      final rows = await repository.phonesForStudents(
        [1],
        types: ['parent', 'student'],
      );

      expect(adapter.requests.last.queryParameters['types'], 'parent,student');
      final row = rows.single;
      expect(row.number, '0955123456');
      expect(row.name, 'أحمد');
      expect(row.yearOfBirth, 2012);
      expect(row.teams.single.id, 3);
      expect(row.teams.single.name, 'حلقة أ');
      expect(row.hasStudentIdentity, isTrue);
    });

    test('keeps the 403 fallback to an empty list', () async {
      adapter.phonesForbidden = true;
      expect(await repository.phonesForStudents([1]), isEmpty);
    });
  });

  group('G6 — team batch', () {
    test('studentsByTeamIds sends teamIds and de-dupes the union', () async {
      final rows = await repository.studentsByTeamIds([3, 4, 3]);

      expect(adapter.requests.last.queryParameters['teamIds'], '3,4');
      expect(rows.map((row) => row.id), [1, 3]);
    });

    test('teamStudentIds asks for idsOnly and reads studentIds', () async {
      final ids = await repository.teamStudentIds(3);

      expect(adapter.requests.last.queryParameters['idsOnly'], 1);
      expect(adapter.requests.last.queryParameters['page_size'], 500);
      expect(ids, [1, 3]);
    });
  });

  group('G9 — team types', () {
    test('parses kind, teamsCount and the boolean permission map', () async {
      final types = await repository.teamTypes();
      final type = types.single;

      expect(type.name, 'حلقة تحفيظ');
      expect(type.teamTypeKind, 'halaqa');
      expect(type.teamTypeIsSystem, isTrue);
      expect(type.teamTypeTeamsCount, 6);
      expect(type.teamTypePermissions.quranTasmi, isTrue);
      expect(type.teamTypePermissions.matn, isFalse);
      expect(type.teamTypePermissions.attendance, isTrue);
      expect(type.teamTypePermissions.points, isFalse);
    });

    test('permission parser tolerates a legacy string list', () {
      final permissions = TeamTypePermissions.fromJson([
        'attendance.view',
        'points.create',
      ]);
      expect(permissions.attendance, isTrue);
      expect(permissions.points, isTrue);
      expect(permissions.matn, isFalse);
    });
  });

  group('models', () {
    test('session member stats default to null, never zero', () {
      const member = AdminSessionMember(studentId: 1, name: 'طالب');
      expect(member.pages, isNull);
      expect(member.recitations, isNull);
      expect(member.tests, isNull);
      expect(member.hasStats, isFalse);
    });

    test('bulk skip reasons are readable', () {
      const result = AdminBulkStudentResult(
        updated: 1,
        skipped: [
          AdminBulkSkip(id: 2, reason: 'forbidden'),
          AdminBulkSkip(id: 3, reason: 'typeConflict'),
        ],
      );
      expect(result.forbidden.single.id, 2);
      expect(result.typeConflicts.single.id, 3);
      expect(result.isComplete, isFalse);
    });
  });
}

class _RecordingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  final Map<String, int> statusByPath = {};
  bool phonesForbidden = false;
  bool bundleRecordOnly = false;

  List<String> get paths => [for (final request in requests) request.path];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final path = options.uri.path;
    var status = statusByPath[path] ?? 200;
    if (path == '/phones' && phonesForbidden) status = 403;
    final dynamic body = status >= 400
        ? {'message': 'error'}
        : _body(path, options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  dynamic _body(String path, RequestOptions options) {
    if (path == '/students') return _studentsFor(options.queryParameters);
    if (path == '/courses/9/students') return _courseStudents;
    if (path == '/courses/9/leaderboard') return _leaderboard;
    if (path == '/sessions/7/bundle') {
      return bundleRecordOnly ? _recordOnlyBundle : _bundle;
    }
    if (path == '/phones') return _phones;
    if (path == '/students/bulk') return _bulkResult;
    if (path == '/students/bulk/teams') return _bulkResult;
    if (path == '/teams/3/students') {
      final query = options.queryParameters;
      if (query['idsOnly'] != null) {
        return {'count': 2, 'studentIds': [1, 3]};
      }
      return [for (final row in _studentRows) row];
    }
    if (path == '/team-types') {
      return {
        'count': 1,
        'next': null,
        'results': [_teamType],
      };
    }
    if (path == '/sessions/7') return _session;
    if (path == '/sessions/7/roster') {
      return [
        {
          'studentId': 1,
          'name': 'طالب أ',
          'barcode': 'm-1',
          'arrivalTime': '2026-01-02T16:05:00+03:00',
          'category': 'early',
        },
      ];
    }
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
        'count': 1,
        'next': null,
      };
    }
    if (path == '/sessions/7/records') {
      return [
        {
          'id': 2,
          'kind': 'recitation',
          'studentId': 1,
          'studentName': 'طالب أ',
          'title': 'تسميع',
          'subtitle': '',
          'when': '2026-01-02T16:10:00+03:00',
        },
      ];
    }
    return <String, dynamic>{};
  }

  Map<String, dynamic> _studentsFor(Map<String, dynamic> query) {
    var rows = List<Map<String, dynamic>>.of(_studentRows);
    final ids = query['ids'];
    if (ids is String && ids.isNotEmpty) {
      final wanted = ids.split(',').map(int.tryParse).whereType<int>().toSet();
      rows = [
        for (final row in rows)
          if (wanted.contains(row['id'])) row,
      ];
    }
    final teamIds = query['teamIds'];
    if (teamIds is String && teamIds.isNotEmpty) {
      final wanted = teamIds.split(',').map(int.tryParse).whereType<int>().toSet();
      rows = [
        for (final row in rows)
          if ((row['teams'] as List)
              .whereType<Map>()
              .any((team) => wanted.contains(team['id'])))
            row,
      ];
    }
    return {
      'count': rows.length,
      'next': null,
      'previous': null,
      'results': rows,
    };
  }

  static const _studentRows = <Map<String, dynamic>>[
    {
      'id': 1,
      'name': 'أحمد',
      'yearOfBirth': 2012,
      'barcode': 'm-1',
      'active': true,
      'teams': [
        {'id': 3, 'name': 'حلقة أ'},
        {'id': 4, 'name': 'حلقة ب'},
      ],
      'counters': {
        'memorizedPages': 84,
        'attendedSessions': 31,
        'testedJuz': 4,
        'sessionsHeld': 38,
      },
    },
    {
      'id': 2,
      'name': 'بدر',
      'yearOfBirth': null,
      'barcode': '',
      'active': false,
      'teams': <dynamic>[],
    },
    {
      'id': 3,
      'name': 'تامر',
      'yearOfBirth': 2010,
      'barcode': 'm-3',
      'active': true,
      'teams': [
        {'id': 3, 'name': 'حلقة أ'},
      ],
      'counters': {
        'memorizedPages': 12,
        'attendedSessions': 5,
        'testedJuz': 2,
        'sessionsHeld': 6,
      },
    },
  ];

  static const _courseStudents = {
    'count': 2,
    'next': null,
    'previous': null,
    'results': [
      {
        'student': {
          'id': 1,
          'name': 'أحمد',
          'yearOfBirth': 2012,
          'barcode': 'm-1',
          'teams': [
            {'id': 3, 'name': 'حلقة أ'},
          ],
        },
        'rank': 1,
        'points': 42,
        'attendedSessions': 9,
        'sessionsCount': 10,
        'attendancePercent': 90.0,
        'memorizedPages': 12,
        'testedJuz': 2,
      },
      {
        'student': {
          'id': 3,
          'name': 'تامر',
          'yearOfBirth': 2010,
          'teams': <dynamic>[],
        },
        'rank': 2,
        'points': 10,
        'attendedSessions': 5,
        'sessionsCount': 10,
        'attendancePercent': 50.0,
        'memorizedPages': 8,
        'testedJuz': 1,
      },
    ],
  };

  static const _leaderboard = [
    {
      'student': {'id': 1, 'name': 'أحمد', 'yearOfBirth': 2012},
      'rank': 1,
      'points': 42,
    },
    {
      'student': {'id': 3, 'name': 'تامر', 'yearOfBirth': 2010},
      'rank': 2,
      'points': 10,
    },
  ];

  static const _session = {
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

  static const _bundle = {
    'session': _session,
    'summary': {
      'sessionId': 7,
      'present': 1,
      'absent': 1,
      'total': 2,
      'rosterSize': 2,
      'absenteeIds': [2],
      'attendance': {'early': 1, 'onTime': 0, 'late': 0, 'absent': 1},
      'attendancePercent': 50.0,
      'earlyPoints': 3,
      'midPoints': 2,
      'latePoints': 1,
      'earlyUntil': '16:00',
      'lateFrom': '16:30',
      'records': {'memorizations': 2, 'recitations': 1, 'tests': 1},
    },
    'roster': [
      {
        'studentId': 1,
        'name': 'طالب أ',
        'barcode': 'm-1',
        'arrivalTime': '2026-01-02T16:05:00+03:00',
        'category': 'early',
        'points': 2,
        'pages': 3,
        'recitations': 1,
        'tests': 1,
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
        'name': 'طالب أ',
      },
    ],
    'records': [
      {
        'id': 1,
        'kind': 'memorization',
        'studentId': 2,
        'studentName': 'طالب ب',
        'title': 'حفظ',
        'subtitle': '',
        'when': '2026-01-02T16:10:00+03:00',
      },
      {
        'id': 2,
        'kind': 'recitation',
        'studentId': 2,
        'studentName': 'طالب ب',
        'title': 'تسميع',
        'subtitle': '',
        'when': '2026-01-02T16:11:00+03:00',
      },
      {
        'id': 3,
        'kind': 'test',
        'studentId': 2,
        'studentName': 'طالب ب',
        'title': 'اختبار',
        'subtitle': '',
        'when': '2026-01-02T16:12:00+03:00',
      },
    ],
    'permissions': {'attendance': true, 'records': true},
  };

  static const _recordOnlyBundle = {
    'session': _session,
    'summary': {
      'sessionId': 7,
      'present': 0,
      'absent': 0,
      'total': 0,
      'rosterSize': 0,
      'attendance': null,
      'attendancePercent': null,
      'absenteeIds': <dynamic>[],
      'records': {'memorizations': 2, 'recitations': 1, 'tests': 1},
    },
    'roster': <dynamic>[],
    'attendance': <dynamic>[],
    'records': [
      {
        'id': 1,
        'kind': 'memorization',
        'studentId': 2,
        'studentName': 'طالب ب',
        'title': 'حفظ',
        'subtitle': '',
        'when': '2026-01-02T16:10:00+03:00',
      },
    ],
    'permissions': {'attendance': false, 'records': true},
  };

  static const _phones = [
    {
      'studentId': 1,
      'name': 'أحمد',
      'yearOfBirth': 2012,
      'teams': [
        {'id': 3, 'name': 'حلقة أ'},
      ],
      'number': '0955123456',
      'phone': '0955123456',
      'type': 'parent',
      'isPrimary': true,
    },
  ];

  static const _bulkResult = {
    'updated': 2,
    'skipped': [
      {'id': 3, 'reason': 'typeConflict'},
    ],
  };

  static const _teamType = {
    'id': 2,
    'name': 'حلقة تحفيظ',
    'kind': 'halaqa',
    'isSystem': true,
    'teamsCount': 6,
    'permissions': {
      'quranTasmi': true,
      'matn': false,
      'attendance': true,
      'points': false,
    },
    'note': null,
  };
}
