import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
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

  test('teams uses the studentsCount already present in the payload', () async {
    final teams = await repository.teams();

    expect(teams, hasLength(1));
    expect(teams.single.studentsCount, 7);
    expect(teams.single.teacherName, 'أحمد');
    // The old implementation fetched every roster just to count it.
    expect(adapter.paths.where((p) => p.endsWith('/students')), isEmpty);
  });

  test('team(id) reads the single team instead of the whole list', () async {
    final team = await repository.team(1);

    expect(team?.id, 1);
    expect(team?.studentsCount, 7);
    expect(adapter.paths, contains('/teams/1'));
    expect(adapter.paths, isNot(contains('/teams')));
  });

  test('courseSummary can skip the per-session series reads', () async {
    await repository.courseSummary(1, withSeries: false);
    expect(adapter.paths.where((p) => p.endsWith('/summary')), isEmpty);

    adapter.paths.clear();
    await repository.courseSummary(1, withSeries: true);
    expect(adapter.paths.where((p) => p.endsWith('/summary')), hasLength(2));
  });

  test(
    'courseSummary reuses the landing brief instead of re-reading it',
    () async {
      final brief = AdminCourseSummary(
        id: 1,
        name: 'دورة',
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 12, 31),
        isActive: true,
        sessionsCount: 2,
        studentsCount: 7,
        lastSessionPresent: 0,
        lastSessionTotal: 0,
        attendancePercent: 0,
        series: const [],
      );

      final summary = await repository.courseSummary(
        1,
        withSeries: false,
        base: brief,
      );

      expect(summary?.studentsCount, 7);
      expect(adapter.paths, isNot(contains('/courses/1')));
    },
  );
}

class _RecordingAdapter implements HttpClientAdapter {
  final List<String> paths = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    paths.add(path);
    return ResponseBody.fromString(
      jsonEncode(_body(path)),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  Map<String, dynamic> _body(String path) {
    if (path == '/teams') {
      return {
        'results': [_team],
        'count': 1,
        'next': null,
      };
    }
    if (path == '/teams/1') return _team;
    if (path == '/team-types') {
      return {'results': <dynamic>[], 'count': 0, 'next': null};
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
      return {
        'results': [
          {'id': 1, 'courseId': 1, 'date': '2026-01-02', 'orderInCourse': 1},
          {'id': 2, 'courseId': 1, 'date': '2026-01-09', 'orderInCourse': 2},
        ],
        'count': 2,
        'next': null,
      };
    }
    if (path == '/reports/course/1/total') {
      return {'students': 7, 'attendanceRate': 80};
    }
    if (path == '/sessions/1/summary' || path == '/sessions/2/summary') {
      return {'present': 5, 'total': 7};
    }
    return <String, dynamic>{};
  }

  static const _team = {
    'id': 1,
    'name': 'حلقة',
    'studentsCount': 7,
    'teacherId': 2,
    'teamTypeId': 1,
    'type': {'id': 1, 'name': 'قرآن', 'kind': 'quran', 'isSystem': true},
    'teacher': {'id': 2, 'name': 'أحمد'},
  };
}
