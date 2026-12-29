import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/attendance/presentation/screens/session_attendance_screen.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

/// Seeded in-memory mosque used by the attendance search tests.
class _Repos {
  _Repos(this.admin);
  final AdminLocalRepository admin;
}

Future<_Repos> _repos() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return _Repos(AdminLocalRepository(db));
}

Widget _wrap(_Repos repos) {
  return AdminRepositoryScope(
    repository: repos.admin,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const SessionAttendanceScreen(sessionId: 100),
    ),
  );
}

/// Opens session 100 of the seeded course and waits for the roster.
Future<void> _openAttendance(WidgetTester tester, _Repos repos) async {
  await tester.pumpWidget(_wrap(repos));
  await tester.pumpAndSettle();
}

/// Types in the list search field and lets the 300ms remote debounce fire.
Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(TextField).first, query);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('attendance: the separate add-student action is gone', (
    tester,
  ) async {
    final repos = await _repos();
    await _openAttendance(tester, repos);

    expect(find.byTooltip('إضافة طالب'), findsNothing);
    expect(find.text('إضافة طالب'), findsNothing);
    expect(find.byIcon(Icons.person_add_alt_1), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('attendance: search surfaces a student who never attended', (
    tester,
  ) async {
    final repos = await _repos();
    // A mosque student with no attendance in any session of course 1, so the
    // course roster (built from attendance) can never list them.
    const newcomer = 'سلمان المستجد';
    await repos.admin.addStudent(name: newcomer);

    await _openAttendance(tester, repos);
    expect(find.text('طلاب آخرون'), findsNothing);

    await _search(tester, 'المستجد');
    expect(find.text('طلاب آخرون'), findsOneWidget);
    expect(find.text(newcomer), findsOneWidget);

    // A plain roster match stays in the roster list, not in «طلاب آخرون».
    await _search(tester, 'حمزة فؤاد');
    expect(find.text('طلاب آخرون'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('attendance: tapping an outsider registers their attendance', (
    tester,
  ) async {
    final repos = await _repos();
    const newcomer = 'سلمان المستجد';
    final newcomerId = await repos.admin.addStudent(name: newcomer);

    await _openAttendance(tester, repos);
    await _search(tester, 'المستجد');
    expect(find.text('طلاب آخرون'), findsOneWidget);

    await tester.ensureVisible(find.text(newcomer));
    await tester.pumpAndSettle();
    await tester.tap(find.text(newcomer));
    await tester.pumpAndSettle();

    // Registered + undo window, exactly like a roster registration.
    expect(find.textContaining('سُجّل حضور'), findsWidgets);
    expect(find.text('تراجع'), findsOneWidget);
    final attendance = await repos.admin.sessionAttendance(100);
    expect(attendance.map((a) => a.studentId), contains(newcomerId));

    // No longer an outsider: they now belong to the roster section.
    expect(find.text('طلاب آخرون'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('attendance: empty query keeps the normal roster view', (
    tester,
  ) async {
    final repos = await _repos();
    const newcomer = 'سلمان المستجد';
    await repos.admin.addStudent(name: newcomer);

    await _openAttendance(tester, repos);
    expect(find.text('طلاب آخرون'), findsNothing);

    await _search(tester, 'المستجد');
    expect(find.text('طلاب آخرون'), findsOneWidget);

    await tester.tap(find.byTooltip('مسح'));
    await tester.pumpAndSettle();

    expect(find.text('طلاب آخرون'), findsNothing);
    expect(find.text(newcomer), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
