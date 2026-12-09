import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_students_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/selection_action_bar.dart';
import 'package:raqim/features/admin/presentation/widgets/student_selection.dart';
import 'package:raqim/features/admin/presentation/widgets/student_tile.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/module_permission.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/student/data/student_local_repository.dart';
import 'package:raqim/features/student/presentation/student_shell.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repos {
  _Repos(this.admin, this.student);
  final AdminLocalRepository admin;
  final StudentLocalRepository student;
}

Future<_Repos> _repos() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return _Repos(AdminLocalRepository(db), StudentLocalRepository(db));
}

/// Single row without a barcode, to prove the list call site drops the QR
/// action instead of opening an empty sheet.
class _EmptyBarcodeRepo extends AdminLocalRepository {
  _EmptyBarcodeRepo(super._database);

  static const row = AdminStudentRow(
    id: 77,
    name: 'طالب بلا باركود',
    teamNames: '',
    barcode: '',
  );

  @override
  Future<PagedResult<AdminStudentRow>?> studentsPageCached({
    String? query,
    int? teamId,
    bool? active,
    int page = 1,
    int pageSize = 30,
  }) async => null;

  @override
  Future<PagedResult<AdminStudentRow>> studentsPage({
    String? query,
    int? teamId,
    bool? active,
    int page = 1,
    int pageSize = 30,
  }) async {
    return const PagedResult(items: [row], page: 1, hasMore: false, total: 1);
  }

  @override
  Future<List<AdminTeamRow>> teams() async => const [];
}

/// A fixed, non-paginated page: scrolling to the end cannot enqueue another
/// page, so the last tile is stable for the action-bar geometry check.
class _StaticListRepo extends AdminLocalRepository {
  _StaticListRepo(super._database);

  static List<AdminStudentRow> get rows => [
    for (var i = 0; i < 14; i++)
      AdminStudentRow(
        id: 100 + i,
        name: 'طالب ${i + 1}',
        teamNames: '',
        barcode: 'B-${100 + i}',
      ),
  ];

  @override
  Future<PagedResult<AdminStudentRow>?> studentsPageCached({
    String? query,
    int? teamId,
    bool? active,
    int page = 1,
    int pageSize = 30,
  }) async => null;

  @override
  Future<PagedResult<AdminStudentRow>> studentsPage({
    String? query,
    int? teamId,
    bool? active,
    int page = 1,
    int pageSize = 30,
  }) async {
    return PagedResult(
      items: rows,
      page: 1,
      hasMore: false,
      total: rows.length,
    );
  }

  @override
  Future<List<AdminTeamRow>> teams() async => const [];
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

Future<AuthCubit> _cubit(UserProfile profile) async {
  final cubit = AuthCubit(_FakeAuthRepository(profile));
  await cubit.restoreSession();
  return cubit;
}

Widget _wrap(_Repos repos, {AuthCubit? auth}) {
  final app = AdminRepositoryScope(
    repository: repos.admin,
    child: StudentRepositoryScope(
      repository: repos.student,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const AdminStudentsScreen(),
      ),
    ),
  );
  if (auth == null) return app;
  return BlocProvider<AuthCubit>.value(value: auth, child: app);
}

void _phone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _openScreen(
  WidgetTester tester,
  _Repos repos, {
  AuthCubit? auth,
}) async {
  await tester.pumpWidget(_wrap(repos, auth: auth));
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('long-press enters selection and shows the contextual header', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    expect(find.byType(AdminStudentTile), findsWidgets);
    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();

    expect(find.text('1 محدد'), findsOneWidget);
    expect(find.byKey(StudentSelectionHeader.selectAllKey), findsOneWidget);
    expect(find.byKey(SelectionActionBar.moreKey), findsOneWidget);
  });

  testWidgets('تحديد الكل selects only the visible filtered rows', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(StudentSelectionHeader.selectAllKey));
    await tester.pumpAndSettle();

    // First page holds 30 rows; select-all is scoped to them.
    expect(find.text('30 محدد'), findsOneWidget);
  });

  testWidgets('barcode/message/overflow actions respect permissions', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    final cubit = await _cubit(
      const UserProfile(
        id: 7,
        name: 'مشرف الطلاب',
        username: 'frq-7',
        role: AppRole.supervisor,
        permissions: {
          'students': ModulePermission(module: 'students', canView: true),
        },
      ),
    );
    addTearDown(cubit.close);

    await _openScreen(tester, repos, auth: cubit);
    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();

    expect(find.text('1 محدد'), findsOneWidget);
    expect(find.text('باركود'), findsNothing);
    expect(find.text('رسالة'), findsNothing);
    expect(find.byKey(SelectionActionBar.moreKey), findsNothing);
    // WhatsApp is a messagesExport action, so this profile never sees it.
    expect(find.byTooltip('واتساب'), findsNothing);
  });

  testWidgets('tile WhatsApp opens the plain phones sheet', (tester) async {
    SharedPreferences.setMockInitialValues({});
    _phone(tester);
    final repos = await _repos();
    final cubit = await _cubit(
      const UserProfile(
        id: 8,
        name: 'مشرف الرسائل',
        username: 'frq-8',
        role: AppRole.supervisor,
        permissions: {
          'students': ModulePermission(module: 'students', canView: true),
        },
        specialAbilities: ['messagesExport'],
      ),
    );
    addTearDown(cubit.close);

    await _openScreen(tester, repos, auth: cubit);
    await tester.enterText(find.byType(TextField).first, 'عبد الرحمن');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(AdminStudentTile.whatsAppKey(1)));
    await tester.pumpAndSettle();

    expect(find.byType(StudentPhonesSheet), findsOneWidget);
    expect(find.text('أرقام عبد الرحمن محمود'), findsOneWidget);
    expect(find.text('عدد المستلمين'), findsNothing);
  });

  testWidgets('selection message opens phones, overflow opens the composer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();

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

  testWidgets('team selection actions need a teams write permission', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    final cubit = await _cubit(
      const UserProfile(
        id: 9,
        name: 'مشرف الطلاب',
        username: 'frq-9',
        role: AppRole.supervisor,
        permissions: {
          'students': ModulePermission(
            module: 'students',
            canView: true,
            canEdit: true,
            canDelete: true,
          ),
          'teams': ModulePermission(module: 'teams', canView: true),
        },
      ),
    );
    addTearDown(cubit.close);

    await _openScreen(tester, repos, auth: cubit);
    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();

    expect(find.text('تعطيل'), findsOneWidget);
    expect(find.text('إضافة إلى حلقة'), findsNothing);
    expect(find.text('إزالة من حلقة'), findsNothing);
  });

  testWidgets('there is no explicit select button; long-press is the entry', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    expect(find.byKey(const Key('students-select-button')), findsNothing);
    expect(find.text('تحديد'), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);
  });

  testWidgets('back cancels selection instead of popping the page', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('1 محدد'), findsNothing);
    expect(find.byType(AdminStudentsScreen), findsOneWidget);
  });

  testWidgets('selection reserves space for the overlaid action bar', (
    tester,
  ) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repos = _Repos(_StaticListRepo(db), StudentLocalRepository(db));
    await _openScreen(tester, repos);

    ListView listView() => tester.widget<ListView>(find.byType(ListView));
    double bottomPadding() => (listView().padding! as EdgeInsets).bottom;

    // At rest nothing is reserved, so the list keeps its usual position.
    expect(bottomPadding(), 0);

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();

    expect(bottomPadding(), 88.0);

    // Jump to the end: the last tile must sit above the overlaid bar.
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();

    expect(find.byType(SelectionActionBar), findsOneWidget);
    final barTop = tester.getTopLeft(find.byType(SelectionActionBar)).dy;
    final lastTileBottom = tester
        .getBottomLeft(find.byType(AdminStudentTile).last)
        .dy;
    expect(lastTileBottom, lessThanOrEqualTo(barTop));
  });

  testWidgets('a row without a barcode has no QR action', (tester) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repos = _Repos(_EmptyBarcodeRepo(db), StudentLocalRepository(db));
    await _openScreen(tester, repos);

    expect(find.byType(AdminStudentTile), findsOneWidget);
    final tile = tester.widget<AdminStudentTile>(find.byType(AdminStudentTile));
    expect(tile.student.id, _EmptyBarcodeRepo.row.id);
    expect(tile.onBarcode, isNull);
    expect(
      find.byKey(AdminStudentTile.barcodeKey(_EmptyBarcodeRepo.row.id)),
      findsNothing,
    );
  });

  testWidgets('selecting a row does not move the list vertically', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    final first = find.byType(AdminStudentTile).first;
    final beforeTop = tester.getTopLeft(first).dy;
    final beforeHeight = tester.getSize(first).height;

    await tester.longPress(first);
    await tester.pumpAndSettle();

    final after = find.byType(AdminStudentTile).first;
    expect(tester.getTopLeft(after).dy, beforeTop);
    expect(tester.getSize(after).height, beforeHeight);
  });

  testWidgets('advanced team filter applies and shows an active count', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    await tester.tap(find.byKey(const Key('students-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-filter-advanced-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-filter-team-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حلقة القرآن - أ').last);
    await tester.pumpAndSettle();

    expect(find.text('تطبيق (1)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('student-filter-apply')));
    await tester.pumpAndSettle();

    // Team 1 does not contain this team-3 student.
    expect(find.text('خالد إبراهيم'), findsNothing);
    expect(find.text('حلقة القرآن - أ'), findsWidgets);
  });

  testWidgets('team filter keeps working after a client-only facet', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    await tester.tap(find.byKey(const Key('students-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-filter-advanced-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-filter-team-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حلقة القرآن - أ').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-filter-apply')));
    await tester.pumpAndSettle();

    // Sorting by birth year is a client facet, so the list switches to the
    // full read; the team chip must still constrain the visible rows.
    await tester.tap(find.byKey(const Key('students-sort-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سنة الميلاد (الأقدم)'));
    await tester.pumpAndSettle();

    final tiles = tester
        .widgetList<AdminStudentTile>(find.byType(AdminStudentTile))
        .toList();
    expect(tiles, isNotEmpty);
    expect(
      tiles.every((tile) => tile.student.teamList.contains('حلقة القرآن - أ')),
      isTrue,
    );
    expect(find.text('خالد إبراهيم'), findsNothing);
    expect(find.text('يوسف أحمد'), findsWidgets);
  });

  testWidgets('sort by birth year reorders the loaded page', (tester) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    await tester.tap(find.byKey(const Key('students-sort-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سنة الميلاد (الأقدم)'));
    await tester.pumpAndSettle();

    final first = tester
        .widgetList<AdminStudentTile>(find.byType(AdminStudentTile))
        .first;
    expect(first.student.yearOfBirth, 2009);
  });

  testWidgets('selection survives a search that hides the selected row', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'عبد الرحمن');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('1 محدد'), findsOneWidget);
    expect(find.textContaining('عبد الرحمن'), findsWidgets);
  });

  testWidgets('search filters the page by barcode', (tester) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    await tester.enterText(find.byType(TextField).first, 'frq-5');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('زياد طارق'), findsOneWidget);
    expect(find.byType(AdminStudentTile), findsOneWidget);
  });

  testWidgets('deactivate asks for confirmation and updates the row', (
    tester,
  ) async {
    _phone(tester);
    final repos = await _repos();
    await _openScreen(tester, repos);

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعطيل'));
    await tester.pumpAndSettle();

    expect(find.text('تعطيل 1 طالب؟'), findsOneWidget);
    expect(find.text('سيبقون في السجلات.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('student-confirm-action')));
    await tester.pumpAndSettle();

    expect(find.text('تم تعطيل 1'), findsOneWidget);
    expect(find.text('معطّل'), findsWidgets);
  });
}
