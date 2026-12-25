import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/domain/admin_capabilities.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/domain/student_filters.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';

void main() {
  late _RecordingAdapter adapter;
  late AdminApiRepository repository;

  setUp(() {
    adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = adapter;
    repository = AdminApiRepository(dio, ApiSession());
  });

  group('models', () {
    test('AdminStudentRow parses teams[] and optional counters', () async {
      final rows = await repository.studentsByIds([1, 2]);

      final withTeams = rows.firstWhere((row) => row.id == 1);
      expect(withTeams.teamList, ['حلقة أ', 'حلقة ب']);
      expect(withTeams.teamNames, 'حلقة أ · حلقة ب');
      expect(withTeams.teamBadge, 'ح +1');
      expect(withTeams.hasBarcode, isTrue);
      expect(withTeams.counters?.memorizedPages, 84);
      expect(withTeams.counters?.attendedSessions, 31);
      expect(withTeams.counters?.testedJuz, 4);
      expect(withTeams.counters?.hasAny, isTrue);

      final withoutCounters = rows.firstWhere((row) => row.id == 2);
      // Missing counters stay null — never 0.
      expect(withoutCounters.counters, isNull);
      expect(withoutCounters.hasBarcode, isFalse);
      expect(withoutCounters.teamBadge, '');
    });
  });

  group('StudentFilter', () {
    final young = AdminStudentRow(
      id: 1,
      name: 'أحمد',
      teamNames: 'حلقة أ',
      teamList: const ['حلقة أ'],
      barcode: 'm-1',
      yearOfBirth: 2012,
      active: true,
      counters: const StudentCounters(
        memorizedPages: 10,
        attendedSessions: 3,
        testedJuz: 1,
      ),
    );
    final old = AdminStudentRow(
      id: 2,
      name: 'بدر',
      teamNames: '',
      teamList: const [],
      yearOfBirth: 2008,
      active: false,
      counters: const StudentCounters(
        memorizedPages: 40,
        attendedSessions: 9,
        testedJuz: 2,
      ),
    );
    final noYear = AdminStudentRow(
      id: 3,
      name: 'تامر',
      teamNames: 'حلقة ب',
      teamList: const ['حلقة ب'],
      barcode: 'm-3',
      active: true,
    );

    test('matches year range, active and noTeam', () {
      const filter = StudentFilter(
        yearFrom: 2010,
        yearTo: 2015,
        active: true,
      );
      expect(filter.matches(young), isTrue);
      expect(filter.matches(old), isFalse); // year + active
      expect(filter.matches(noYear), isFalse); // null year is excluded

      const noTeam = StudentFilter(noTeam: true);
      expect(noTeam.matches(old), isTrue);
      expect(noTeam.matches(young), isFalse);

      const query = StudentFilter(query: 'بدر');
      expect(query.matches(old), isTrue);
      expect(query.matches(young), isFalse);
    });

    test('isDefault / activeCount reflect server vs full-read facets', () {
      expect(const StudentFilter().isDefault, isTrue);
      expect(
        const StudentFilter(
          query: 'أحمد',
          teamId: 3,
          active: false,
        ).isDefault,
        isTrue,
      );
      expect(const StudentFilter(minPages: 10).isDefault, isFalse);

      const filter = StudentFilter(
        teamId: 3,
        yearFrom: 2000,
        yearTo: 2010,
        active: true,
        minPages: 10,
      );
      expect(filter.activeCount, 4);
      expect(const StudentFilter(query: 'x').activeCount, 0);
    });

    test('compare keeps nulls last and sorts counters desc', () {
      final byYear = [...[young, old, noYear]]
        ..sort(const StudentFilter(sort: StudentSort.yearAsc).compare);
      expect(byYear.map((row) => row.id), [2, 1, 3]);

      final byYearDesc = [...[young, old, noYear]]
        ..sort(const StudentFilter(sort: StudentSort.yearDesc).compare);
      expect(byYearDesc.map((row) => row.id), [1, 2, 3]);

      final byPages = [...[young, old, noYear]]
        ..sort(const StudentFilter(sort: StudentSort.pagesDesc).compare);
      expect(byPages.map((row) => row.id).take(2), [2, 1]);
      expect(byPages.last.id, 3); // no counters -> last

      final byAttendance = [...[young, old, noYear]]
        ..sort(const StudentFilter(sort: StudentSort.attendanceDesc).compare);
      expect(byAttendance.map((row) => row.id).take(2), [2, 1]);

      final byJuz = [...[young, old, noYear]]
        ..sort(const StudentFilter(sort: StudentSort.testedJuzDesc).compare);
      expect(byJuz.map((row) => row.id).take(2), [2, 1]);

      final byTeam = [...[young, old, noYear]]
        ..sort(const StudentFilter(sort: StudentSort.team).compare);
      expect(byTeam.first.id, 1);
      expect(byTeam.last.id, 2); // empty team sorts last

      final byStatus = [...[young, old, noYear]]
        ..sort(const StudentFilter(sort: StudentSort.status).compare);
      expect(byStatus.last.id, 2); // inactive last
    });

    test('copyWith can clear facets', () {
      const filter = StudentFilter(teamId: 3, yearFrom: 2000, active: true);
      final cleared = filter.copyWith(
        clearTeam: true,
        clearYear: true,
        clearActive: true,
      );
      expect(cleared.teamId, isNull);
      expect(cleared.yearFrom, isNull);
      expect(cleared.active, isNull);
    });
  });

  group('students batch', () {
    test('studentsByIds chunks 201 ids into 200 + 1 and unwraps results', () async {
      final ids = List.generate(201, (index) => index + 1);
      final rows = await repository.studentsByIds(ids);

      final studentRequests = adapter.requests
          .where((uri) => uri.path == '/students')
          .toList();
      expect(studentRequests, hasLength(2));
      expect(studentRequests[0].queryParameters['page_size'], '200');
      expect(studentRequests[0].queryParameters['ids']!.split(','), hasLength(200));
      expect(studentRequests[1].queryParameters['page_size'], '1');
      expect(studentRequests[1].queryParameters['ids'], '201');
      expect(rows, hasLength(4)); // two fixture rows per chunk
    });

    test('studentsByIds drops non-positive ids and de-dupes', () async {
      await repository.studentsByIds([0, -1, 5, 5]);
      final request = adapter.requests.last;
      expect(request.queryParameters['ids'], '5');
      expect(request.queryParameters['page_size'], '1');
    });

    test('studentsPage sends page_size (not pageSize) and active', () async {
      await repository.studentsPage(active: false, page: 2, pageSize: 30);
      final request = adapter.requests.last;
      expect(request.queryParameters['page'], '2');
      expect(request.queryParameters['page_size'], '30');
      expect(request.queryParameters['active'], 'false');
      expect(request.queryParameters.containsKey('pageSize'), isFalse);
    });
  });

  group('phones batch', () {
    test('phonesForStudents parses the BARE array and maps type/isPrimary',
        () async {
      final rows = await repository.phonesForStudents([1, 2]);

      expect(rows, hasLength(2));
      expect(rows.every((row) => row.number.isNotEmpty), isTrue);
      expect(rows[0].type, 'parent');
      expect(rows[0].isPrimary, isTrue);
      expect(rows[1].type, 'student');
      expect(rows[1].isPrimary, isFalse);

      // The response has no envelope: the request must not be treated as one.
      expect(adapter.requests.last.path, '/phones');
      expect(
        adapter.requests.last.queryParameters['studentIds'],
        '1,2',
      );
    });

    test('phonesForStudents chunks and tolerates 403 with []', () async {
      final ids = List.generate(201, (index) => index + 1);
      await repository.phonesForStudents(ids);
      expect(
        adapter.requests.where((uri) => uri.path == '/phones'),
        hasLength(2),
      );

      adapter.phonesForbidden = true;
      expect(await repository.phonesForStudents([1]), isEmpty);
    });
  });

  group('session bundle', () {
    test('happy path parses all five sections in one request', () async {
      final bundle = await repository.sessionBundle(7);

      expect(bundle.session.id, 7);
      expect(bundle.session.index, 3);
      expect(bundle.summary?.sessionId, 7);
      expect(bundle.summary?.present, 32);
      expect(bundle.summary?.absent, 8);
      expect(bundle.summary?.rosterSize, 40);
      expect(bundle.summary?.absenteeIds, [4, 9]);
      expect(bundle.summary?.early, 10);
      expect(bundle.summary?.onTime, 18);
      expect(bundle.summary?.late, 4);
      expect(bundle.summary?.attendancePercent, 80.0);
      expect(bundle.summary?.records?.memorizations, 20);
      expect(bundle.summary?.records?.tests, 1);

      expect(bundle.roster, hasLength(2));
      expect(bundle.roster.first.category, AttendanceCategory.early);
      expect(bundle.roster.first.points, 2);
      expect(bundle.roster.last.category, AttendanceCategory.absent);

      expect(bundle.attendance, hasLength(1));
      expect(bundle.records, hasLength(2));
      expect(
        bundle.records.singleWhere((record) => record.kind == 'memorization').pages,
        3,
      );
      // Missing `when` still yields a sortable date.
      expect(
        bundle.records.singleWhere((record) => record.kind == 'test').when,
        isNotNull,
      );

      final bundleRequests = adapter.requests
          .where((uri) => uri.path == '/sessions/7/bundle')
          .toList();
      expect(bundleRequests, hasLength(1));
      expect(bundleRequests.single.queryParameters['include'], 'course');
      expect(
        adapter.paths.where(
          (path) =>
              path.endsWith('/roster') ||
              path.endsWith('/attendance') ||
              path.endsWith('/records'),
        ),
        isEmpty,
      );
    });

    test('falls back to legacy reads on 403 without include=summary', () async {
      adapter.statusByPath['/sessions/7/bundle'] = 403;

      final bundle = await repository.sessionBundle(7);

      expect(bundle.summary, isNull);
      expect(bundle.session.id, 7);
      expect(bundle.roster, hasLength(1));
      expect(bundle.attendance, hasLength(1));
      expect(bundle.records, hasLength(1));
      expect(adapter.paths, contains('/sessions/7'));
      expect(adapter.paths, contains('/sessions/7/roster'));
      expect(adapter.paths, contains('/sessions/7/attendance'));
      expect(adapter.paths, contains('/sessions/7/records'));
      expect(
        adapter.requests
            .where((uri) => uri.path == '/sessions/7/bundle')
            .single
            .queryParameters['include'],
        'course',
      );
    });
  });

  group('home aggregate', () {
    test('maps courseCards (including null dates) and lastSession', () async {
      final home = await repository.home();

      expect(home, isNotNull);
      expect(home!.stats.students, 40);
      expect(home.courses, hasLength(1));
      final card = home.courses.single;
      expect(card.id, 3);
      expect(card.name, 'دورة أ');
      expect(card.hasDates, isFalse); // null dates -> 1970 fallback
      expect(card.sessionsCount, 10);
      expect(card.studentsCount, 40);
      expect(card.lastSessionPresent, 32);
      expect(card.lastSessionTotal, 40);
      expect(card.attendancePercent, 86); // 85.5 rounded
      expect(card.series, [28.0, 30.0, 32.0]);
      expect(home.last?.id, 7);

      expect(
        adapter.requests
            .where((uri) => uri.path == '/admin/overview')
            .single
            .queryParameters['include'],
        'courses',
      );
    });

    test('returns null when courseCards is absent', () async {
      adapter.cardsPresent = false;
      expect(await repository.home(), isNull);
    });
  });

  group('course sessions', () {
    test('consumes inline present/total without /summary calls', () async {
      final rows = await repository.courseSessions(1);

      expect(rows, hasLength(2));
      expect(rows.first.present, 5);
      expect(rows.first.total, 7);
      expect(rows.first.attendancePercent, 71.43);
      expect(adapter.paths.where((path) => path.endsWith('/summary')), isEmpty);
      expect(
        adapter.requests
            .where((uri) => uri.path == '/courses/1/sessions')
            .single
            .queryParameters['include'],
        'summary',
      );
    });

    test('falls back to per-session /summary when present is missing', () async {
      adapter.inlineSessions = false;
      final rows = await repository.courseSessions(1);

      expect(rows, hasLength(2));
      expect(rows.first.present, 5);
      expect(adapter.paths.where((path) => path.endsWith('/summary')), hasLength(2));
    });

    test('courseSummary with series reuses inline summaries', () async {
      final summary = await repository.courseSummary(1, withSeries: true);

      expect(summary, isNotNull);
      // Series carries attendance percentages, not raw present counts.
      expect(summary!.series, [71.43, 85.71]);
      expect(summary.lastSessionPresent, 6);
      expect(adapter.paths.where((path) => path.endsWith('/summary')), isEmpty);
    });
  });

  group('teams', () {
    test('keeps TeamResource tolerance when type/teacher are null', () async {
      final teams = await repository.teams();
      expect(teams, hasLength(1));
      expect(teams.single.studentsCount, 5);
      expect(teams.single.teacherName, '');
      expect(teams.single.typeName, 'حلقة');
    });
  });

  group('AdminCapabilities', () {
    tearDown(() {
      AdminCapabilities.current = const AdminCapabilities();
    });

    test('defaults are on after phase 3 and the override is resettable', () {
      expect(AdminCapabilities.current.studentCounters, isTrue);
      expect(AdminCapabilities.current.courseStudentStats, isTrue);
      expect(AdminCapabilities.current.sessionRosterPages, isTrue);

      AdminCapabilities.current = const AdminCapabilities(
        studentCounters: false,
      );
      expect(AdminCapabilities.current.studentCounters, isFalse);

      // Explicit restore path documented for tests.
      AdminCapabilities.current = const AdminCapabilities();
      expect(AdminCapabilities.current.studentCounters, isTrue);
    });
  });
}

class _RecordingAdapter implements HttpClientAdapter {
  final List<Uri> requests = [];
  final Map<String, int> statusByPath = {};
  bool inlineSessions = true;
  bool cardsPresent = true;
  bool phonesForbidden = false;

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
    var status = statusByPath[path] ?? 200;
    if (path == '/phones' && phonesForbidden) status = 403;
    final dynamic body = status >= 400
        ? {'message': 'error'}
        : _body(path);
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

  dynamic _body(String path) {
    if (path == '/students') return _studentsEnvelope;
    if (path == '/phones') return _phones;
    if (path == '/admin/overview') {
      return {
        ..._overview,
        if (cardsPresent) 'courseCards': _courseCards,
      };
    }
    if (path == '/courses/1') {
      return {
        'id': 1,
        'name': 'دورة',
        'startDate': '2026-01-01',
        'endDate': '2026-12-31',
        'active': true,
      };
    }
    if (path == '/courses/1/sessions') {
      return [
        for (final session in _courseSessions)
          {
            ...session,
            if (inlineSessions) ...{
              'present': session['id'] == 1 ? 5 : 6,
              'total': 7,
              'attendancePercent': session['id'] == 1 ? 71.43 : 85.71,
            },
          },
      ];
    }
    if (path == '/reports/course/1/total') {
      return {'students': 7, 'attendanceRate': 80};
    }
    if (path == '/sessions/1/summary' || path == '/sessions/2/summary') {
      return {'present': path.startsWith('/sessions/1') ? 5 : 6, 'total': 7};
    }
    if (path == '/teams') {
      return {
        'results': [
          {
            'id': 1,
            'name': 'حلقة',
            'studentsCount': 5,
            'teacherId': null,
            'teamTypeId': null,
            'type': null,
            'teacher': null,
          },
        ],
        'count': 1,
        'next': null,
      };
    }
    if (path == '/team-types') {
      return {'results': <dynamic>[], 'count': 0, 'next': null};
    }
    if (path == '/sessions/7/bundle') return _bundle;
    if (path == '/sessions/7') {
      return {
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
    }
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
          'id': 1,
          'kind': 'memorization',
          'studentId': 1,
          'studentName': 'طالب أ',
          'title': 'حفظ',
          'subtitle': '',
          'when': '2026-01-02T16:10:00+03:00',
        },
      ];
    }
    return <String, dynamic>{};
  }

  static const Map<String, dynamic> _studentsEnvelope = {
    'count': 2,
    'next': null,
    'results': [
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
    ],
  };

  static const List<dynamic> _phones = [
    {
      'studentId': 1,
      'number': '0955123456',
      'phone': '0955123456',
      'type': 'parent',
      'isPrimary': true,
    },
    {
      'studentId': 2,
      'number': '0955654321',
      'phone': '0955654321',
      'type': 'student',
      'isPrimary': false,
    },
  ];

  static const Map<String, dynamic> _overview = {
    'students': 40,
    'teams': 6,
    'teachers': 5,
    'courses': 4,
    'pendingChangeRequests': 2,
    'memorizedPages': 380,
    'lastSession': {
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
    },
  };

  static const List<dynamic> _courseCards = [
    {
      'id': 3,
      'name': 'دورة أ',
      'startDate': null,
      'endDate': null,
      'active': true,
      'sessionsCount': 10,
      'studentsCount': 40,
      'attendanceRate': 85.5,
      'lastSessionPresent': 32,
      'lastSessionTotal': 40,
      'series': [28, 30, 32],
    },
  ];

  static const List<Map<String, dynamic>> _courseSessions = [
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

  static const Map<String, dynamic> _bundle = {
    'session': {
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
    },
    'summary': {
      'sessionId': 7,
      'present': 32,
      'absent': 8,
      'total': 40,
      'rosterSize': 40,
      'absenteeIds': [4, 9],
      'attendance': {'early': 10, 'onTime': 18, 'late': 4, 'absent': 8},
      'attendancePercent': 80.0,
      'records': {
        'memorization': 20,
        'matn': 3,
        'transactions': 1,
        'memorizations': 20,
        'recitations': 5,
        'tajweed': 0,
        'tests': 1,
      },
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
        'name': 'طالب أ',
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
}
