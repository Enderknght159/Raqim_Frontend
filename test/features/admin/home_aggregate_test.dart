import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/metric_charts.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_courses_screen.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';

void main() {
  late _RecordingAdapter adapter;
  late AdminApiRepository repository;

  setUp(() {
    ScreenCache.instance.clear();
    adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = adapter;
    repository = AdminApiRepository(dio, ApiSession());
  });

  Widget wrap(AdminRepository repo) => AdminRepositoryScope(
    repository: repo,
    child: MaterialApp(theme: AppTheme.light(), home: const AdminCoursesScreen()),
  );

  testWidgets('one aggregate request supplies stats, last and course cards', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(repository));
    await tester.pumpAndSettle();

    final overview = adapter.requests
        .where((uri) => uri.path == '/admin/overview')
        .toList();
    expect(overview, hasLength(1));
    expect(overview.single.queryParameters['include'], 'courses');

    // No legacy fan-out: no course list/detail, no sessions, no summary.
    expect(adapter.requests.any((uri) => uri.path == '/courses'), isFalse);
    expect(adapter.requests.any((uri) => uri.path == '/sessions/last'), isFalse);
    expect(adapter.requests.any((uri) => uri.path.startsWith('/courses/')), isFalse);
    expect(adapter.requests.any((uri) => uri.path.startsWith('/reports/')), isFalse);
    expect(adapter.requests.any((uri) => uri.path.endsWith('/summary')), isFalse);

    // The prototype cover pushes the course card below the 600px fold; scroll
    // the sheet until the card is onstage.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();

    // Card, sparkline and last-session present/total render inline.
    expect(find.text('دورة أ'), findsWidgets);
    expect(find.byType(AttendanceTrendChart), findsWidgets);
    expect(find.text('32/40'), findsWidgets);

    // Null card dates fall back to 1970 and are hidden, never rendered.
    expect(find.textContaining('1970'), findsNothing);
  });

  testWidgets('missing courseCards keeps the legacy 3 + 2N path', (
    tester,
  ) async {
    adapter.cardsPresent = false;
    await tester.pumpWidget(wrap(repository));
    await tester.pumpAndSettle();

    expect(
      adapter.requests.any((uri) => uri.path == '/sessions/last'),
      isTrue,
    );
    expect(adapter.requests.any((uri) => uri.path == '/courses'), isTrue);
    expect(
      adapter.requests.any((uri) => uri.path == '/courses/3/sessions'),
      isTrue,
    );
    expect(
      adapter.requests.any((uri) => uri.path == '/reports/course/3/total'),
      isTrue,
    );

    expect(find.text('دورة أ'), findsWidgets);
  });

  testWidgets('320px layout has no overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(wrap(repository));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('دورة أ'), findsWidgets);
  });
}

class _RecordingAdapter implements HttpClientAdapter {
  final List<Uri> requests = [];
  bool cardsPresent = true;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final uri = options.uri;
    requests.add(uri);
    final body = _body(uri.path);
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  dynamic _body(String path) {
    if (path == '/admin/overview') {
      return {
        ..._overview,
        if (cardsPresent) 'courseCards': _courseCards,
      };
    }
    if (path == '/sessions/last') return _lastSession;
    if (path == '/courses') {
      return {
        'count': 1,
        'next': null,
        'results': [_course],
      };
    }
    if (path == '/courses/3/sessions') {
      return [
        {
          ..._courseSessions.first,
          'present': 30,
          'total': 40,
          'attendancePercent': 75,
        },
        {
          ..._courseSessions.last,
          'present': 32,
          'total': 40,
          'attendancePercent': 80,
        },
      ];
    }
    if (path == '/reports/course/3/total') {
      return {'students': 40, 'attendanceRate': 85};
    }
    return <String, dynamic>{};
  }

  static const Map<String, dynamic> _overview = {
    'students': 40,
    'teams': 6,
    'teachers': 5,
    'courses': 1,
    'pendingChangeRequests': 2,
    'memorizedPages': 380,
    'lastSession': _lastSession,
  };

  static const Map<String, dynamic> _lastSession = {
    'id': 7,
    'courseId': 3,
    'courseName': 'دورة أ',
    'date': '2026-01-02',
    'orderInCourse': 3,
    'earlyPoints': 2,
    'midPoints': 1,
    'latePoints': 0,
    'earlyUntil': '16:00:00',
    'lateFrom': '16:20:00',
  };

  static const Map<String, dynamic> _course = {
    'id': 3,
    'name': 'دورة أ',
    'startDate': '2026-01-01',
    'endDate': '2026-12-31',
    'active': true,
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
      'courseId': 3,
      'date': '2026-01-02',
      'orderInCourse': 1,
      'earlyUntil': '16:00:00',
      'lateFrom': '16:20:00',
    },
    {
      'id': 2,
      'courseId': 3,
      'date': '2026-01-09',
      'orderInCourse': 2,
      'earlyUntil': '16:00:00',
      'lateFrom': '16:20:00',
    },
  ];
}
