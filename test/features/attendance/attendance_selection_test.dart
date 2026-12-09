import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/widgets/selection_action_bar.dart';
import 'package:raqim/features/admin/presentation/widgets/student_selection.dart';
import 'package:raqim/features/attendance/presentation/screens/session_attendance_screen.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/teacher/presentation/screens/teacher_students_screen.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Fixture {
  _Fixture(this.admin);
  final AdminLocalRepository admin;
}

Future<_Fixture> _fixture() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await seedDemoDataIfNeeded(db);
  return _Fixture(AdminLocalRepository(db));
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.profile)
    : super(
        remote: AuthRemoteDataSource(dio: Dio()),
        storage: SecureStorage(),
        session: ApiSession(),
      );

  final UserProfile profile;

  @override
  Future<UserProfile?> cachedProfile() async => profile;

  @override
  Future<UserProfile> restoreSession() async => profile;

  @override
  Future<bool> isLoggedIn() async => true;
}

const _noAbilities = UserProfile(
  id: 31,
  name: 'مشرف بلا تصدير',
  username: 'frq-31',
  role: AppRole.supervisor,
);

const _exporter = UserProfile(
  id: 32,
  name: 'مشرف التصدير',
  username: 'frq-32',
  role: AppRole.supervisor,
  specialAbilities: ['barcodeExport', 'messagesExport'],
);

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _withAuth(
  WidgetTester tester,
  Widget app, {
  required UserProfile profile,
  required Widget Function(Widget child) wrap,
}) async {
  final auth = AuthCubit(_FakeAuthRepository(profile));
  addTearDown(auth.close);
  await auth.restoreSession();
  await tester.pumpWidget(
    wrap(BlocProvider<AuthCubit>.value(value: auth, child: app)),
  );
}

Future<void> _pumpAttendance(
  WidgetTester tester,
  _Fixture fixture, {
  UserProfile? profile,
  Size size = const Size(900, 1600),
}) async {
  _setSize(tester, size);
  final app = MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: const SessionAttendanceScreen(sessionId: 100),
  );
  if (profile != null) {
    await _withAuth(
      tester,
      app,
      profile: profile,
      wrap: (child) =>
          AdminRepositoryScope(repository: fixture.admin, child: child),
    );
  } else {
    await tester.pumpWidget(
      AdminRepositoryScope(repository: fixture.admin, child: app),
    );
  }
  await tester.pumpAndSettle();
}

Future<void> _pumpTeacher(
  WidgetTester tester,
  _Fixture fixture, {
  UserProfile? profile,
  Size size = const Size(900, 1600),
}) async {
  _setSize(tester, size);
  final app = MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: const Scaffold(body: TeacherStudentsScreen()),
  );
  if (profile != null) {
    await _withAuth(
      tester,
      app,
      profile: profile,
      wrap: (child) =>
          AdminRepositoryScope(repository: fixture.admin, child: child),
    );
  } else {
    await tester.pumpWidget(
      AdminRepositoryScope(repository: fixture.admin, child: app),
    );
  }
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(TextField).first, query);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

Future<Set<int>> _registered(_Fixture fixture) async => {
  for (final row in await fixture.admin.sessionAttendance(100)) row.studentId,
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(ScreenCache.instance.clear);

  testWidgets(
    'attendance: تحديد selects instead of registering and exit restores taps',
    (tester) async {
      final fixture = await _fixture();
      await _pumpAttendance(tester, fixture);

      expect(find.byKey(const Key('attendance-select-toggle')), findsOneWidget);
      await tester.tap(find.byKey(const Key('attendance-select-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('0 محدد'), findsOneWidget);
      expect(find.byKey(StudentSelectionHeader.countKey), findsOneWidget);

      // «حمزة فؤاد» is in the course roster but missed this session, so a
      // normal tap would register him.
      await _search(tester, 'حمزة');
      expect(find.text('حمزة فؤاد'), findsOneWidget);
      final before = await _registered(fixture);

      await tester.tap(find.text('حمزة فؤاد'));
      await tester.pumpAndSettle();
      expect(find.text('1 محدد'), findsOneWidget);
      expect(await _registered(fixture), before);
      expect(await _registered(fixture), isNot(contains(7)));

      await tester.tap(find.byKey(StudentSelectionHeader.closeKey));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('attendance-select-toggle')), findsOneWidget);
      expect(find.text('باركود'), findsNothing);

      // Normal behaviour is intact: tap registers again.
      await tester.tap(find.text('حمزة فؤاد'));
      await tester.pumpAndSettle();
      expect(await _registered(fixture), contains(7));
      expect(find.textContaining('سُجّل حضور'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'attendance: system back cancels selection instead of leaving the page',
    (tester) async {
      final fixture = await _fixture();
      await _pumpAttendance(tester, fixture);
      await _search(tester, 'حمزة');

      await tester.tap(find.byKey(const Key('attendance-select-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حمزة فؤاد'));
      await tester.pumpAndSettle();
      expect(find.text('1 محدد'), findsOneWidget);
      expect(find.byType(SelectionActionBar), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // The page survived; only the selection was cancelled.
      expect(find.byType(SessionAttendanceScreen), findsOneWidget);
      expect(find.byKey(StudentSelectionHeader.countKey), findsNothing);
      expect(find.byType(SelectionActionBar), findsNothing);
      expect(find.byKey(const Key('attendance-select-toggle')), findsOneWidget);

      // Normal tap-to-register is restored after the back-cancel.
      await tester.tap(find.text('حمزة فؤاد'));
      await tester.pumpAndSettle();
      expect(await _registered(fixture), contains(7));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'attendance: select-all covers visible rows, survives search and fits 320px',
    (tester) async {
      final fixture = await _fixture();
      await _pumpAttendance(tester, fixture, size: const Size(320, 1600));

      await tester.tap(find.byKey(const Key('attendance-select-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(StudentSelectionHeader.selectAllKey));
      await tester.pumpAndSettle();
      expect(find.text('40 محدد'), findsOneWidget);

      await _search(tester, 'حمزة');
      expect(find.text('40 محدد'), findsOneWidget);
      expect(find.text('حمزة فؤاد'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('attendance: barcode and message follow their abilities', (
    tester,
  ) async {
    final fixture = await _fixture();
    await _pumpAttendance(tester, fixture, profile: _noAbilities);

    await tester.tap(find.byKey(const Key('attendance-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);
    expect(find.byType(SelectionActionBar), findsNothing);
    expect(find.text('باركود'), findsNothing);
    expect(find.text('رسالة'), findsNothing);
    expect(find.text('رسالة مخصصة'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _pumpAttendance(tester, fixture, profile: _exporter);
    await tester.tap(find.byKey(const Key('attendance-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('باركود'), findsOneWidget);
    expect(find.text('رسالة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('attendance: selection message opens phones, overflow the composer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final fixture = await _fixture();
    await _pumpAttendance(tester, fixture, profile: _exporter);

    await tester.tap(find.byKey(const Key('attendance-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.tap(find.text('رسالة'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentPhonesSheet), findsOneWidget);
    expect(find.textContaining('أرقام '), findsOneWidget);
    expect(find.text('عدد المستلمين'), findsNothing);
    expect(find.byKey(const Key('custom-message-body')), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(StudentPhonesSheet),
        matching: find.byTooltip('إغلاق'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('رسالة مخصصة'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('custom-message-body')), findsOneWidget);
    expect(find.text('رسالة مخصصة (1)'), findsOneWidget);
    expect(find.byType(StudentPhonesSheet), findsNothing);
  });

  testWidgets(
    'teacher students: تحديد selects without navigating and select-all is visible',
    (tester) async {
      final fixture = await _fixture();
      await _pumpTeacher(tester, fixture);

      expect(find.byKey(const Key('teacher-select-toggle')), findsOneWidget);
      await tester.tap(find.byKey(const Key('teacher-select-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('0 محدد'), findsOneWidget);
      expect(find.byType(Checkbox), findsWidgets);

      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(find.text('1 محدد'), findsOneWidget);

      // A long-press in selection mode is inert: no navigation, no re-selection.
      await tester.longPress(find.text('أحمد سمير'));
      await tester.pumpAndSettle();
      expect(find.text('1 محدد'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(StudentSelectionHeader.selectAllKey));
      await tester.pumpAndSettle();
      expect(find.text('40 محدد'), findsOneWidget);

      await tester.tap(find.byKey(StudentSelectionHeader.closeKey));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('teacher-select-toggle')), findsOneWidget);
    },
  );

  testWidgets('teacher students: barcode and message follow their abilities', (
    tester,
  ) async {
    final fixture = await _fixture();
    await _pumpTeacher(tester, fixture, profile: _noAbilities);

    await tester.tap(find.byKey(const Key('teacher-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);
    expect(find.byType(SelectionActionBar), findsNothing);
    expect(find.text('باركود'), findsNothing);
    expect(find.text('رسالة'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _pumpTeacher(tester, fixture, profile: _exporter);
    await tester.tap(find.byKey(const Key('teacher-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('باركود'), findsOneWidget);
    expect(find.text('رسالة'), findsOneWidget);
  });

  testWidgets('teacher students: selection message opens phones, overflow composer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final fixture = await _fixture();
    await _pumpTeacher(tester, fixture, profile: _exporter);

    await tester.tap(find.byKey(const Key('teacher-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.tap(find.text('رسالة'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentPhonesSheet), findsOneWidget);
    expect(find.textContaining('أرقام '), findsOneWidget);
    expect(find.text('عدد المستلمين'), findsNothing);
    expect(find.byKey(const Key('custom-message-body')), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(StudentPhonesSheet),
        matching: find.byTooltip('إغلاق'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('رسالة مخصصة'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('custom-message-body')), findsOneWidget);
    expect(find.text('رسالة مخصصة (1)'), findsOneWidget);
    expect(find.byType(StudentPhonesSheet), findsNothing);
  });

  testWidgets('teacher students selection fits 320px', (tester) async {
    final fixture = await _fixture();
    await _pumpTeacher(tester, fixture, size: const Size(320, 1600));

    await tester.tap(find.byKey(const Key('teacher-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
