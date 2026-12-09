import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/teacher/data/teacher_roster_service.dart';
import 'package:raqim/features/teacher/domain/teacher_models.dart';
import 'package:raqim/features/teacher/presentation/screens/teacher_students_screen.dart';
import 'package:raqim/features/teacher/presentation/screens/teacher_today_screen.dart';
import 'package:raqim/features/teacher/presentation/screens/teacher_account_screen.dart';
import 'package:raqim/features/teacher/presentation/teacher_shell.dart';

class _Repos {
  _Repos(this.admin);
  final AdminLocalRepository admin;
}

Future<_Repos> _repos() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return _Repos(AdminLocalRepository(db));
}

Widget _wrap(_Repos repos, Widget child) {
  return AdminRepositoryScope(
    repository: repos.admin,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('Teacher shell shows the 3 flat tabs', (tester) async {
    final repos = await _repos();
    await tester.pumpWidget(
      _wrap(repos, const TeacherShell(child: TeacherTodayScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.text('اليوم'), findsWidgets);
    expect(find.text('طلابي'), findsWidgets);
    expect(find.text('حسابي'), findsWidgets);
  });

  testWidgets('Teacher account offers self profile editing', (tester) async {
    final repos = await _repos();
    await tester.pumpWidget(_wrap(repos, const TeacherAccountScreen()));
    await tester.pumpAndSettle();

    expect(find.text('بيانات الحساب'), findsOneWidget);
    expect(find.byKey(const ValueKey('account-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('account-username')), findsOneWidget);
  });

  testWidgets('Teacher today starts with course/session selection', (
    tester,
  ) async {
    final repos = await _repos();
    await tester.pumpWidget(_wrap(repos, const TeacherTodayScreen()));
    await tester.pumpAndSettle();

    expect(find.text('ابدأ باختيار الدورة والجلسة'), findsOneWidget);
    expect(find.text('اختر الدورة والجلسة'), findsWidgets);
  });

  testWidgets('Teacher session picker is newest-first and remembered', (
    tester,
  ) async {
    ScreenCache.instance.clear();
    addTearDown(ScreenCache.instance.clear);
    final repos = await _repos();
    await tester.pumpWidget(_wrap(repos, const TeacherTodayScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الدورة أولًا، ثم الجلسة'));
    await tester.pumpAndSettle();
    expect(find.text('اختر الدورة'), findsOneWidget);
    await tester.tap(find.text('دورة الحفظ الصيفية'));
    await tester.pumpAndSettle();

    // Sessions are ordered from newest (14) to oldest.
    final newest = tester.getTopLeft(find.text('الجلسة 14')).dy;
    final older = tester.getTopLeft(find.text('الجلسة 13')).dy;
    expect(newest, lessThan(older));

    await tester.tap(find.text('الجلسة 14'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الجلسة 14'), findsWidgets);

    // Leaving the tab disposes the screen; coming back must restore the last
    // selected session instead of forgetting it.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(_wrap(repos, const TeacherTodayScreen()));
    await tester.pumpAndSettle();

    expect(find.text('ابدأ باختيار الدورة والجلسة'), findsNothing);
    expect(find.textContaining('الجلسة 14'), findsWidgets);
  });

  testWidgets('Teacher students screen renders search + roster', (
    tester,
  ) async {
    final repos = await _repos();
    await tester.pumpWidget(_wrap(repos, const TeacherStudentsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('ابحث بالاسم أو المعرّف أو الباركود'), findsOneWidget);
    expect(find.text('لا حلقات مرتبطة بك'), findsNothing);
  });

  testWidgets('teacher roster: system back cancels selection, not the page', (
    tester,
  ) async {
    final repos = await _repos();
    await tester.pumpWidget(_wrap(repos, const TeacherStudentsScreen()));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const Key('teacher-select-toggle'));
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('0 محدد'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(TeacherStudentsScreen), findsOneWidget);
    expect(find.text('0 محدد'), findsNothing);
    expect(find.byKey(const Key('teacher-select-toggle')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('TeacherRosterEntry unions team-type switches', () {
    final entry = TeacherRosterEntry(
      student: const AdminStudentRow(
        id: 1,
        name: 'أحمد',
        teamNames: 'حلقة القرآن',
      ),
      teams: const [
        AdminTeamRow(
          id: 10,
          name: 'حلقة القرآن',
          typeName: 'القرآن الكريم',
          teacherName: 'أ. محمود',
          studentsCount: 1,
          typePermissions: TeamTypePermissions(
            quranTasmi: true,
            attendance: true,
            points: true,
          ),
        ),
        AdminTeamRow(
          id: 11,
          name: 'حلقة العلوم',
          typeName: 'العلوم الشرعية',
          teacherName: 'أ. محمود',
          studentsCount: 1,
          typePermissions: TeamTypePermissions(matn: true, attendance: true),
        ),
      ],
    );

    expect(entry.quranTasmiAllowed, isTrue);
    expect(entry.matnAllowed, isTrue);
    expect(entry.pointsAllowed, isTrue);
    expect(entry.attendanceAllowed, isTrue);
    expect(entry.recordKinds, contains(TeacherRecordKind.quranTasmi));
    expect(entry.recordKinds, contains(TeacherRecordKind.matn));
    expect(entry.recordKinds, contains(TeacherRecordKind.points));
    expect(entry.recordKinds, isNot(contains(TeacherRecordKind.attendance)));
  });

  test('teacher day: one /students?teamIds= read, grouped locally', () async {
    final adapter = _TeacherRecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = adapter;
    final repository = AdminApiRepository(dio, ApiSession());

    final roster = await TeacherRosterService(repository).load();

    final studentReads = [
      for (final request in adapter.requests)
        if (request.path == '/students') request,
    ];
    expect(studentReads, hasLength(1));
    expect(studentReads.single.queryParameters['teamIds'], '3,5');
    expect(studentReads.single.queryParameters['page_size'], 200);
    // No per-team roster fan-out.
    expect(
      adapter.requests.where(
        (request) => RegExp(r'^/teams/\d+/students$').hasMatch(request.path),
      ),
      isEmpty,
    );

    expect(roster.map((entry) => entry.student.name), ['أحمد', 'بدر']);
    final ahmed = roster.first;
    expect(ahmed.student.id, 1);
    // Team 9 belongs to another teacher: local grouping keeps scoping.
    expect(ahmed.teamIds, {3, 5});
    expect(ahmed.teams.map((team) => team.name), ['حلقة أ', 'حلقة ب']);
    expect(ahmed.quranTasmiAllowed, isTrue);
    expect(roster.last.student.id, 2);
    expect(roster.last.teamIds, {3});
  });
}

class _TeacherRecordingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final dynamic body = switch (options.uri.path) {
      '/teams' => {
        'count': 2,
        'next': null,
        'results': [
          {'id': 3, 'name': 'حلقة أ', 'teamTypeId': 7, 'studentsCount': 2},
          {'id': 5, 'name': 'حلقة ب', 'teamTypeId': 7, 'studentsCount': 1},
        ],
      },
      '/team-types' => {
        'count': 1,
        'next': null,
        'results': [
          {
            'id': 7,
            'name': 'قرآن',
            'kind': 'quranTasmi',
            'isSystem': true,
            'teamsCount': 2,
            'permissions': {'quranTasmi': true, 'attendance': true},
          },
        ],
      },
      '/students' => {
        'count': 2,
        'next': null,
        'results': [
          {
            'id': 2,
            'name': 'بدر',
            'teams': [
              {'id': 3, 'name': 'حلقة أ'},
            ],
          },
          {
            'id': 1,
            'name': 'أحمد',
            'teams': [
              {'id': 3, 'name': 'حلقة أ'},
              {'id': 5, 'name': 'حلقة ب'},
              {'id': 9, 'name': 'حلقة معلم آخر'},
            ],
          },
        ],
      },
      _ => <String, dynamic>{},
    };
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
}
