import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_content_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_course_detail_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_session_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_students_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_system_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_team_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_teachers_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/selection_action_bar.dart';
import 'package:raqim/features/admin/presentation/widgets/student_selection.dart';
import 'package:raqim/features/admin/presentation/widgets/student_tile.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/presentation/screens/whatsapp_settings_screen.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';

class _CountingRepo extends AdminLocalRepository {
  _CountingRepo(super.database);

  int bundleCalls = 0;

  @override
  Future<SessionBundle> sessionBundle(
    int sessionId, {
    String include = 'course',
  }) {
    bundleCalls++;
    return super.sessionBundle(sessionId, include: include);
  }
}

Future<_CountingRepo> _seed() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await seedDemoDataIfNeeded(db);
  return _CountingRepo(db);
}

Widget _wrap(AdminLocalRepository repo, Widget child) {
  return AdminRepositoryScope(
    repository: repo,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, widget) =>
          Directionality(textDirection: TextDirection.rtl, child: widget!),
      home: child,
    ),
  );
}

Widget _routed(AdminLocalRepository repo, GoRouter router) {
  return AdminRepositoryScope(
    repository: repo,
    child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
  );
}

void _screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(() {
    ScreenCache.instance.clear();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(ScreenCache.instance.clear);

  testWidgets('selection sends every picked student to the barcode sheet', (
    tester,
  ) async {
    _screen(tester, const Size(390, 844));
    final repo = await _seed();
    await tester.pumpWidget(_wrap(repo, const AdminStudentsScreen()));
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AdminStudentTile).at(1));
    await tester.pumpAndSettle();
    expect(find.text('2 محدد'), findsOneWidget);

    await tester.tap(find.text('باركود'));
    await tester.pumpAndSettle();

    expect(find.text('طباعة الباركودات'), findsOneWidget);
    expect(find.text('الطلاب المحددون'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
  });

  testWidgets('barcode sheet search keeps the selection', (tester) async {
    _screen(tester, const Size(390, 844));
    final repo = await _seed();
    await tester.pumpWidget(_wrap(repo, const AdminStudentsScreen()));
    await tester.pumpAndSettle();

    final tiles = tester
        .widgetList<AdminStudentTile>(find.byType(AdminStudentTile))
        .toList();
    final firstName = tiles[0].student.name;
    final secondName = tiles[1].student.name;

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AdminStudentTile).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('باركود'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('barcode-search')),
      secondName,
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(CheckboxListTile, secondName), findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, firstName), findsNothing);
    expect(find.text('2 / 2'), findsOneWidget);
  });

  testWidgets('selection opens the plain phones list', (tester) async {
    _screen(tester, const Size(390, 844));
    final repo = await _seed();
    await tester.pumpWidget(_wrap(repo, const AdminStudentsScreen()));
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('رسالة'));
    await tester.pumpAndSettle();

    expect(find.byType(StudentPhonesSheet), findsOneWidget);
    expect(find.text('عدد المستلمين'), findsNothing);
    expect(find.byKey(const Key('custom-message-body')), findsNothing);
  });

  testWidgets('custom message gear opens the WhatsApp settings', (
    tester,
  ) async {
    _screen(tester, const Size(390, 844));
    final repo = await _seed();
    final router = GoRouter(
      initialLocation: '/admin/students',
      routes: [
        GoRoute(
          path: '/admin/students',
          builder: (context, state) => const AdminStudentsScreen(),
        ),
        GoRoute(
          path: '/admin/whatsapp-settings',
          builder: (context, state) => const WhatsAppSettingsScreen(),
        ),
      ],
    );

    await tester.pumpWidget(_routed(repo, router));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    // A gear only makes sense for a batch; select all first.
    await tester.tap(find.byKey(StudentSelectionHeader.selectAllKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('رسالة مخصصة'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('custom-message-settings')), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-message-settings')));
    await tester.pumpAndSettle();

    expect(find.byType(WhatsAppSettingsScreen), findsOneWidget);
    expect(find.text('إعدادات واتساب'), findsWidgets);
  });

  testWidgets('session page reads one bundle for its roster', (tester) async {
    _screen(tester, const Size(900, 1600));
    final repo = await _seed();
    await tester.pumpWidget(
      _wrap(repo, const AdminSessionScreen(sessionId: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text('قائمة اليوم'), findsOneWidget);
    expect(repo.bundleCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('content exposes the two working segments', (tester) async {
    _screen(tester, const Size(900, 1600));
    final repo = await _seed();
    await tester.pumpWidget(_wrap(repo, const AdminContentScreen()));
    await tester.pumpAndSettle();

    expect(find.text('المتون'), findsWidgets);
    expect(find.text('المواد'), findsOneWidget);
    expect(find.text('الموزّعات'), findsNothing);
    expect(find.text('مكتبة المحتوى'), findsNothing);

    await tester.tap(find.text('المواد'));
    await tester.pumpAndSettle();
    expect(find.text('المواد'), findsWidgets);
  });

  testWidgets('system teachers tile routes to the teachers list', (
    tester,
  ) async {
    _screen(tester, const Size(390, 844));
    final repo = await _seed();
    final router = GoRouter(
      initialLocation: '/admin/system',
      routes: [
        GoRoute(
          path: '/admin/system',
          builder: (context, state) => const AdminSystemScreen(),
        ),
        GoRoute(
          path: '/admin/teachers',
          builder: (context, state) => const AdminTeachersScreen(),
        ),
      ],
    );

    await tester.pumpWidget(_routed(repo, router));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('المدرسون'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('المدرسون'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminTeachersScreen), findsOneWidget);
    expect(find.text('أ. محمود عبد الله'), findsWidgets);
  });

  testWidgets('students/session/course/team fit 320px without overflow', (
    tester,
  ) async {
    _screen(tester, const Size(320, 700));
    final repo = await _seed();

    final screens = <Widget>[
      const AdminStudentsScreen(),
      const AdminSessionScreen(sessionId: 100),
      const AdminCourseDetailScreen(courseId: 1),
      const AdminTeamScreen(teamId: 1),
    ];
    for (final screen in screens) {
      await tester.pumpWidget(_wrap(repo, screen));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(_wrap(repo, const AdminStudentsScreen()));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
