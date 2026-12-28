import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_capabilities.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/domain/student_filters.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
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
    StudentFilter? filter,
    bool includeCounters = false,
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
    StudentFilter? filter,
    bool includeCounters = false,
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

AdminStudentRow _recRow(int i) {
  final hasTeam = i % 5 != 0;
  return AdminStudentRow(
    id: i,
    name: 'طالب $i',
    teamNames: hasTeam ? 'حلقة أ' : '',
    teamList: hasTeam ? const ['حلقة أ'] : const [],
    teamIds: hasTeam ? const [1] : const [],
    barcode: 'B-$i',
    yearOfBirth: 2000 + (i % 10),
    counters: StudentCounters(
      memorizedPages: i,
      attendedSessions: i * 2,
      testedJuz: i % 5,
    ),
  );
}

/// Records exactly what the screen asks the repository for, so the tests can
/// prove the server path, the filter carried on every page, and the bulk calls.
class _RecordingStudentsRepo extends AdminLocalRepository {
  _RecordingStudentsRepo(super._database, {List<AdminStudentRow>? rows})
    : rows = rows ?? [for (var i = 1; i <= 45; i++) _recRow(i)];

  final List<AdminStudentRow> rows;

  final pageCalls =
      <({StudentFilter? filter, int page, bool includeCounters})>[];
  final List<StudentFilter?> fullReads = [];
  final activeCalls = <({List<int> ids, bool active})>[];
  final addCalls = <({int teamId, List<int> ids})>[];
  final removeCalls = <({int teamId, List<int> ids})>[];
  AdminBulkStudentResult bulkResult = const AdminBulkStudentResult(updated: 2);

  @override
  Future<PagedResult<AdminStudentRow>> studentsPage({
    String? query,
    int? teamId,
    bool? active,
    StudentFilter? filter,
    bool includeCounters = false,
    int page = 1,
    int pageSize = 30,
  }) async {
    pageCalls.add((
      filter: filter,
      page: page,
      includeCounters: includeCounters,
    ));
    final activeFilter = filter;
    List<AdminStudentRow> filtered;
    if (activeFilter == null) {
      filtered = List<AdminStudentRow>.of(rows);
    } else {
      filtered = rows.where(activeFilter.matches).toList()
        ..sort(activeFilter.compare);
    }
    final start = (page - 1) * pageSize;
    final end = (start + pageSize).clamp(0, filtered.length);
    final items = start >= filtered.length
        ? <AdminStudentRow>[]
        : filtered.sublist(start, end);
    return PagedResult(
      items: items,
      page: page,
      hasMore: end < filtered.length,
      total: filtered.length,
    );
  }

  @override
  Future<PagedResult<AdminStudentRow>?> studentsPageCached({
    String? query,
    int? teamId,
    bool? active,
    int page = 1,
    int pageSize = 30,
  }) async => null;

  @override
  Future<List<AdminStudentRow>> students({
    String? query,
    int? teamId,
    StudentFilter? filter,
    bool includeCounters = false,
  }) async {
    fullReads.add(filter);
    return List<AdminStudentRow>.of(rows);
  }

  @override
  Future<List<AdminTeamRow>> teams() async => const [
    AdminTeamRow(
      id: 1,
      name: 'حلقة أ',
      typeName: 'تحفيظ',
      teacherName: 'أحمد',
      studentsCount: 36,
    ),
    AdminTeamRow(
      id: 2,
      name: 'حلقة ب',
      typeName: 'تحفيظ',
      teacherName: 'محمود',
      studentsCount: 4,
    ),
  ];

  @override
  Future<AdminBulkStudentResult> bulkSetStudentsActive(
    List<int> studentIds,
    bool active,
  ) async {
    activeCalls.add((ids: studentIds, active: active));
    return bulkResult;
  }

  @override
  Future<AdminBulkStudentResult> bulkAddStudentsToTeam(
    int teamId,
    List<int> studentIds,
  ) async {
    addCalls.add((teamId: teamId, ids: studentIds));
    return bulkResult;
  }

  @override
  Future<AdminBulkStudentResult> bulkRemoveStudentsFromTeam(
    int teamId,
    List<int> studentIds,
  ) async {
    removeCalls.add((teamId: teamId, ids: studentIds));
    return bulkResult;
  }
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
  setUp(() => AdminCapabilities.current = const AdminCapabilities());
  tearDown(() => AdminCapabilities.current = const AdminCapabilities());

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

    ScrollableState coverScroll() => tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );

    // At rest nothing is reserved: no bulk bar and no extra scroll extent.
    expect(find.byType(SelectionActionBar), findsNothing);
    final restExtent = coverScroll().position.maxScrollExtent;

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();

    // Selecting shows the bar above the dock and extends the cover scroll's
    // content by the 68px kept clear for it.
    expect(find.byType(SelectionActionBar), findsOneWidget);
    expect(coverScroll().position.maxScrollExtent - restExtent, 68.0);

    // Jump to the end: the last tile must sit above the overlaid bar, which
    // itself sits above the dock.
    final scrollable = coverScroll();
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();

    final barTop = tester.getTopLeft(find.byType(SelectionActionBar)).dy;
    final dockTop = tester.getTopLeft(find.byType(AdminDock)).dy;
    expect(barTop, lessThanOrEqualTo(dockTop));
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

  testWidgets('the default list uses the paginated server path with counters', (
    tester,
  ) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(db);
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));

    expect(repo.pageCalls, isNotEmpty);
    final call = repo.pageCalls.first;
    expect(call.page, 1);
    expect(call.includeCounters, isTrue);
    expect(call.filter, isNotNull);
    expect(call.filter!.query, isEmpty);
    // No full read for a filter the server can express.
    expect(repo.fullReads, isEmpty);
  });

  testWidgets('load-more carries the same filter to page 2', (tester) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(db);
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));

    // Facet that must survive the page change (text search, server `q`).
    await tester.enterText(find.byType(TextField).first, 'طالب');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repo.pageCalls.last.page, 1);
    expect(repo.pageCalls.last.filter!.query, 'طالب');

    // The list lives in the cover's CustomScrollView; scrolling to its end
    // fires the load-more notification.
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();

    expect(repo.pageCalls.length, greaterThanOrEqualTo(2));
    final last = repo.pageCalls.last;
    expect(last.page, 2);
    expect(last.includeCounters, isTrue);
    expect(last.filter!.query, 'طالب');
  });

  testWidgets('filter facets are mapped onto the server query', (tester) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(db);
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));

    await tester.tap(find.byKey(const Key('students-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-filter-advanced-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-filter-team-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حلقة أ').last);
    await tester.pumpAndSettle();

    final pagesField = find.byKey(
      const Key('student-filter-counter-pages-field'),
    );
    await tester.ensureVisible(pagesField);
    await tester.enterText(pagesField, '10');
    await tester.pump();

    await tester.tap(find.byKey(const Key('student-filter-apply')));
    await tester.pumpAndSettle();

    final filter = repo.pageCalls.last.filter!;
    expect(filter.teamId, 1);
    expect(filter.minPages, 10);
    final query = filter.toQuery();
    expect(query['teamIds'], '1');
    expect(query['minPages'], 10);
    expect(query['counters'], isNull); // counters is added by the repository
    expect(repo.pageCalls.last.page, 1);
  });

  testWidgets('clearing the filter resets to page 1 on the server path', (
    tester,
  ) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(db);
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));

    await tester.tap(find.byKey(const Key('students-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-filter-quick-disabled')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('student-filter-apply')));
    await tester.pumpAndSettle();
    expect(repo.pageCalls.last.filter!.active, isFalse);

    await tester.tap(find.byKey(const Key('students-clear-filters')));
    await tester.pumpAndSettle();

    final last = repo.pageCalls.last;
    expect(last.page, 1);
    expect(last.filter!.active, isNull);
    expect(last.filter!.activeCount, 0);
  });

  testWidgets('counter sorts are mapped to the server sort key', (
    tester,
  ) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(db);
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));

    await tester.tap(find.byKey(const Key('students-sort-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الصفحات المحفوظة'));
    await tester.pumpAndSettle();

    final filter = repo.pageCalls.last.filter!;
    expect(filter.sort, StudentSort.pagesDesc);
    expect(filter.toQuery()['sort'], 'pages');
    expect(filter.toQuery()['order'], 'desc');
    expect(repo.pageCalls.last.page, 1);
    expect(find.text('طالب 45'), findsOneWidget);
  });

  testWidgets('«بلا حلقة» keeps the single full read', (tester) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(db);
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));
    final before = repo.pageCalls.length;

    await tester.tap(find.text('بلا حلقة'));
    await tester.pumpAndSettle();

    expect(repo.pageCalls.length, before);
    expect(repo.fullReads, isNotEmpty);
    final tiles = tester
        .widgetList<AdminStudentTile>(find.byType(AdminStudentTile))
        .toList();
    expect(tiles, isNotEmpty);
    expect(tiles.every((tile) => tile.student.teamList.isEmpty), isTrue);
  });

  testWidgets('an old server without counters stays honest', (tester) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(
      db,
      rows: [
        for (var i = 1; i <= 3; i++)
          AdminStudentRow(
            id: i,
            name: 'طالب $i',
            teamNames: 'حلقة أ',
            teamList: const ['حلقة أ'],
            teamIds: const [1],
            barcode: 'B-$i',
          ),
      ],
    );
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));

    expect(find.byType(AdminStudentTile), findsWidgets);
    expect(find.byIcon(Icons.menu_book_outlined), findsNothing);

    await tester.tap(find.byKey(const Key('students-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-filter-advanced-toggle')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('student-filter-counter-pages-field')),
      findsNothing,
    );
    expect(
      find.text('فلاتر الصفحات والجلسات والأجزاء غير متاحة بعد.'),
      findsOneWidget,
    );
  });

  testWidgets('bulk add calls the bulk endpoint and summarises skips', (
    tester,
  ) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(db)
      ..bulkResult = const AdminBulkStudentResult(
        updated: 2,
        skipped: [
          AdminBulkSkip(id: 9, reason: 'forbidden'),
          AdminBulkSkip(id: 10, reason: 'typeConflict'),
        ],
      );
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة إلى حلقة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-team-option-1')));
    await tester.pumpAndSettle();

    expect(repo.addCalls.single.teamId, 1);
    expect(repo.addCalls.single.ids, [1]);
    expect(find.textContaining('تمت إضافة 2'), findsOneWidget);
    expect(find.textContaining('تُخطّي 2'), findsOneWidget);
    expect(find.textContaining('تعارض نوع 1'), findsOneWidget);
  });

  testWidgets('bulk remove calls the bulk endpoint after confirmation', (
    tester,
  ) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(db)
      ..bulkResult = const AdminBulkStudentResult(updated: 1);
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إزالة من حلقة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-team-option-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-confirm-action')));
    await tester.pumpAndSettle();

    expect(repo.removeCalls.single.teamId, 1);
    expect(repo.removeCalls.single.ids, [1]);
    expect(find.text('تمت إزالة 1'), findsOneWidget);
  });

  testWidgets('bulk activation uses one call and shows skipped reasons', (
    tester,
  ) async {
    _phone(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _RecordingStudentsRepo(db)
      ..bulkResult = const AdminBulkStudentResult(
        updated: 0,
        skipped: [AdminBulkSkip(id: 1, reason: 'forbidden')],
      );
    await _openScreen(tester, _Repos(repo, StudentLocalRepository(db)));

    await tester.longPress(find.byType(AdminStudentTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعطيل'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('student-confirm-action')));
    await tester.pumpAndSettle();

    expect(repo.activeCalls.single.ids, [1]);
    expect(repo.activeCalls.single.active, isFalse);
    expect(find.textContaining('تم تعطيل 0'), findsOneWidget);
    expect(find.textContaining('بلا صلاحية 1'), findsOneWidget);
  });

  group('server page contract', () {
    late _PageAdapter adapter;
    late AdminApiRepository repository;

    setUp(() {
      adapter = _PageAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      repository = AdminApiRepository(dio, ApiSession());
    });

    test('sends every filter key and keeps them on page 2', () async {
      const filter = StudentFilter(
        teamIds: [3],
        yearFrom: 2005,
        yearTo: 2012,
        active: true,
        hasBarcode: true,
        minPages: 10,
        minSessions: 2,
        minTestedJuz: 1,
        sort: StudentSort.pagesDesc,
      );

      final first = await repository.studentsPage(
        filter: filter,
        includeCounters: true,
        page: 1,
        pageSize: 30,
      );

      final firstQuery = adapter.requests.last.queryParameters;
      expect(adapter.requests.last.path, '/students');
      expect(firstQuery['page'], 1);
      expect(firstQuery['page_size'], 30);
      expect(firstQuery['teamIds'], '3');
      expect(firstQuery['yearFrom'], 2005);
      expect(firstQuery['yearTo'], 2012);
      expect(firstQuery['active'], 'true');
      expect(firstQuery['hasBarcode'], 1);
      expect(firstQuery['minPages'], 10);
      expect(firstQuery['minSessions'], 2);
      expect(firstQuery['minTestedJuz'], 1);
      expect(firstQuery['sort'], 'pages');
      expect(firstQuery['order'], 'desc');
      expect(firstQuery['counters'], 1);
      expect(first.hasMore, isTrue);
      expect(first.items.first.counters?.memorizedPages, 10);

      final second = await repository.studentsPage(
        filter: filter,
        includeCounters: true,
        page: 2,
        pageSize: 30,
      );

      final secondQuery = adapter.requests.last.queryParameters;
      expect(secondQuery['page'], 2);
      expect(secondQuery['teamIds'], '3');
      expect(secondQuery['minPages'], 10);
      expect(secondQuery['sort'], 'pages');
      expect(second.hasMore, isFalse);
    });

    test('old server omitting counters leaves them null, never zero', () async {
      adapter.omitCounters = true;

      final page = await repository.studentsPage(
        filter: const StudentFilter(),
        includeCounters: true,
      );

      expect(adapter.requests.last.queryParameters['counters'], 1);
      expect(page.items, isNotEmpty);
      expect(page.items.every((row) => row.counters == null), isTrue);
    });
  });
}

/// Serves `/students` pages and records the query of every request.
class _PageAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  bool omitCounters = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final page = int.tryParse('${options.queryParameters['page']}') ?? 1;
    final body = <String, dynamic>{
      'count': 3,
      'next': page == 1 ? 'https://raqim.test/students?page=2' : null,
      'previous': page == 1 ? null : 'https://raqim.test/students?page=1',
      'results': [
        if (page == 1) ...[
          _row(1, withCounters: !omitCounters),
          _row(2, withCounters: !omitCounters),
        ] else
          _row(3, withCounters: !omitCounters),
      ],
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  static Map<String, dynamic> _row(int id, {required bool withCounters}) => {
    'id': id,
    'name': 'طالب $id',
    'yearOfBirth': 2010 + id,
    'barcode': 'B-$id',
    'active': true,
    'teams': [
      {'id': 3, 'name': 'حلقة أ'},
    ],
    if (withCounters)
      'counters': {
        'memorizedPages': 10 * id,
        'attendedSessions': 3 * id,
        'testedJuz': id,
        'sessionsHeld': 4 * id,
      },
  };

  @override
  void close({bool force = false}) {}
}
