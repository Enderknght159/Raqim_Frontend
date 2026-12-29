import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_session_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/selection_action_bar.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/module_permission.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late _SessionAdapter adapter;
  late AdminApiRepository repository;

  setUp(() {
    ScreenCache.instance.clear();
    adapter = _SessionAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = adapter;
    repository = AdminApiRepository(dio, ApiSession());
  });

  tearDown(() => ScreenCache.instance.clear());

  testWidgets('loads the session from exactly one bundle request', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    expect(find.text('قائمة اليوم'), findsOneWidget);
    expect(find.text('بدر'), findsWidgets);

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
    expect(adapter.paths, isNot(contains('/sessions/7')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('falls back to the legacy reads when the bundle is forbidden', (
    tester,
  ) async {
    adapter.bundleForbidden = true;

    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    expect(find.text('قائمة اليوم'), findsOneWidget);
    expect(find.text('بدر'), findsWidgets);
    expect(
      adapter.requests.where((uri) => uri.path == '/sessions/7/bundle'),
      hasLength(1),
    );
    expect(adapter.paths, contains('/sessions/7'));
    expect(adapter.paths, contains('/sessions/7/roster'));
    expect(adapter.paths, contains('/sessions/7/attendance'));
    expect(adapter.paths, contains('/sessions/7/records'));
    // Old servers omit `permissions`, so the normal attendance UI stays.
    expect(find.text('الحضور اللحظي'), findsOneWidget);
    expect(find.text('لا صلاحية للحضور'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sort by تسميعات uses the backend roster stats', (tester) async {
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-sort-button')),
    );
    await tester.tap(find.byKey(const ValueKey('session-sort-button')));
    await tester.pumpAndSettle();
    expect(find.text('تسميعات'), findsOneWidget);
    await tester.tap(find.text('تسميعات'));
    await tester.pumpAndSettle();

    // بدر has 0 records, أحمد has 3 → أحمد first.
    final first = tester
        .getTopLeft(find.byKey(const ValueKey('session-member-2')))
        .dy;
    final second = tester
        .getTopLeft(find.byKey(const ValueKey('session-member-1')))
        .dy;
    expect(first, lessThan(second));
    expect(tester.takeException(), isNull);
  });

  testWidgets('تسميعات filter treats a backend zero as a real zero', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-filter-button')),
    );
    await tester.tap(find.byKey(const ValueKey('session-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text('تسميعات'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('session-filter-pages-with')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('session-filter-apply')));
    await tester.pumpAndSettle();

    // بدر pages = 0 is sent by the server; it is filtered out, not guessed.
    expect(find.byKey(const ValueKey('session-member-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('session-member-1')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('record-only permissions show the session and its records', (
    tester,
  ) async {
    adapter.recordOnly = true;

    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    expect(find.text('لا صلاحية للحضور'), findsOneWidget);
    expect(find.text('يمكنك الاطلاع على سجلات الجلسة فقط'), findsOneWidget);
    expect(find.text('ملخص السجلات'), findsOneWidget);

    // The 322 cover puts the records card below the 600px fold; scroll to it.
    await _revealInCover(tester, find.text('سجلات الجلسة'));
    expect(find.text('سجلات الجلسة'), findsOneWidget);
    expect(find.text('بدر'), findsWidgets);

    // No attendance marking, roster or attendance-only filters.
    expect(find.text('الحضور اللحظي'), findsNothing);
    expect(find.text('قائمة اليوم'), findsNothing);
    expect(find.text('تسجيل الحضور (مسح + يدوي)'), findsNothing);
    expect(find.byKey(const ValueKey('session-sort-button')), findsNothing);
    expect(find.byKey(const ValueKey('session-filter-button')), findsNothing);
    expect(find.byKey(const ValueKey('session-search-field')), findsNothing);

    // Still one bundle request, no legacy reads and no error/retry page.
    expect(
      adapter.requests.where((uri) => uri.path == '/sessions/7/bundle'),
      hasLength(1),
    );
    expect(adapter.paths, isNot(contains('/sessions/7/roster')));
    expect(adapter.paths, isNot(contains('/sessions/7/attendance')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('summary shows attendance points and windows when sent', (
    tester,
  ) async {
    adapter.summaryPoints = true;

    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    expect(
      find.text('نقاط الحضور: مبكر 2 · في الوقت 1 · متأخر 0'),
      findsOneWidget,
    );
    expect(
      find.text('وقت الحضور: مبكر حتى 16:00 · متأخر من 16:20'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('summary omits points instead of inventing session defaults', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    expect(find.textContaining('نقاط الحضور'), findsNothing);
    expect(find.textContaining('وقت الحضور'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('record-only state fits 320px', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    adapter.recordOnly = true;

    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    expect(find.text('لا صلاحية للحضور'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('backend roster stats drive filters and sorts; zeros are real', () {
    final views = buildSessionMemberViews(
      roster: const [
        AdminSessionMember(
          studentId: 1,
          name: 'بدر',
          barcode: 'm-1',
          category: AttendanceCategory.late,
          points: 3,
          pages: 0,
          recitations: 0,
          tests: 2,
        ),
        AdminSessionMember(
          studentId: 2,
          name: 'أحمد',
          barcode: 'm-2',
          category: AttendanceCategory.absent,
          points: 0,
          pages: 3,
          recitations: 1,
          tests: 0,
        ),
        AdminSessionMember(
          studentId: 3,
          name: 'تامر',
          barcode: 'm-3',
          category: AttendanceCategory.early,
          points: 5,
          pages: 1,
          recitations: 2,
          tests: 1,
        ),
      ],
      records: const [],
      attendance: const [],
    );

    List<int> ids(List<SessionMemberView> rows) => [
      for (final row in rows) row.member.studentId,
    ];

    expect(ids(composeSessionMemberViews(views)), [1, 2, 3]);
    expect(ids(composeSessionMemberViews(views, sort: SessionListSort.name)), [
      2,
      1,
      3,
    ]);
    // «تسميعات» = backend pages: 3, 1, 0.
    expect(
      ids(composeSessionMemberViews(views, sort: SessionListSort.records)),
      [2, 3, 1],
    );
    expect(
      ids(composeSessionMemberViews(views, sort: SessionListSort.recitations)),
      [3, 2, 1],
    );
    expect(ids(composeSessionMemberViews(views, sort: SessionListSort.tests)), [
      1,
      3,
      2,
    ]);
    // The zero row is excluded by a value filter — it is a real zero, not null.
    expect(
      ids(
        composeSessionMemberViews(
          views,
          pagesFilter: SessionPagesFilter.withPages,
          sort: SessionListSort.records,
        ),
      ),
      [2, 3],
    );
    expect(
      ids(
        composeSessionMemberViews(
          views,
          pointsFilter: SessionPointsFilter.withPoints,
          sort: SessionListSort.points,
        ),
      ),
      [3, 1],
    );
    // Category + stats + sort compose in one pass.
    expect(
      ids(
        composeSessionMemberViews(
          views,
          category: AttendanceCategory.early,
          pagesFilter: SessionPagesFilter.withPages,
        ),
      ),
      [3],
    );
  });

  test('rows without backend stats derive them from the bundle records', () {
    final views = buildSessionMemberViews(
      roster: const [
        AdminSessionMember(studentId: 1, name: 'بدر', barcode: 'm-1'),
        AdminSessionMember(studentId: 2, name: 'أحمد', barcode: 'm-2'),
        AdminSessionMember(studentId: 3, name: 'تامر', barcode: 'm-3'),
      ],
      records: [
        _record(id: 1, studentId: 1, kind: 'memorization', pages: 3),
        _record(id: 2, studentId: 1, kind: 'recitation'),
        _record(id: 3, studentId: 1, kind: 'test'),
        _record(id: 4, studentId: 2, kind: 'memorization'),
        _record(id: 5, studentId: 2, kind: 'memorization'),
      ],
      attendance: const [],
    );

    expect([for (final v in views) v.pages], [1, 2, 0]);
    expect([for (final v in views) v.recitations], [1, 0, 0]);
    expect([for (final v in views) v.tests], [1, 0, 0]);
    expect(views.every((v) => !v.hasStats), isTrue);
    expect(
      [
        for (final v in composeSessionMemberViews(
          views,
          sort: SessionListSort.records,
        ))
          v.member.studentId,
      ],
      [2, 1, 3],
    );
  });

  testWidgets('selection actions are gated by barcode/message abilities', (
    tester,
  ) async {
    final profile = UserProfile(
      id: 9,
      name: 'مشرف',
      role: AppRole.supervisor,
      sections: const [AppSection.admin],
      permissions: const {
        'attendance': ModulePermission(module: 'attendance', canView: true),
      },
      specialAbilities: const ['barcodeExport'],
    );
    final cubit = AuthCubit(_FakeAuthRepository(profile));
    addTearDown(cubit.close);
    await cubit.restoreSession();

    await tester.pumpWidget(_wrap(repository, auth: cubit));
    await tester.pumpAndSettle();

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-member-1')),
    );
    await tester.longPress(find.byKey(const ValueKey('session-member-1')));
    await tester.pumpAndSettle();

    expect(find.text('تحديد الكل (2)'), findsOneWidget);
    expect(find.text('باركود'), findsOneWidget);
    expect(find.text('رسالة'), findsNothing);
    expect(find.text('رسالة مخصصة'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selection message opens phones, overflow opens the composer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-selection-start')),
    );
    await tester.tap(find.byKey(const ValueKey('session-selection-start')));
    await tester.pumpAndSettle();
    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-member-1')),
    );
    await tester.tap(find.byKey(const ValueKey('session-member-1')));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    // Scrolling down hides the selection bar; nudge back up to tap it.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 90));
    await tester.pumpAndSettle();
    await tester.tap(find.text('رسالة'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentPhonesSheet), findsOneWidget);
    expect(find.text('أرقام بدر'), findsOneWidget);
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

  testWidgets('filter button opens the staged filter sheet', (tester) async {
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-filter-button')),
    );
    await tester.tap(find.byKey(const ValueKey('session-filter-button')));
    await tester.pumpAndSettle();

    expect(find.text('تصفية القائمة'), findsOneWidget);
    expect(find.byKey(const ValueKey('session-filter-apply')), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('session-filter-category-late')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('session-filter-apply')));
    await tester.pumpAndSettle();

    expect(find.text('تصفية القائمة'), findsNothing);
    expect(find.byKey(const ValueKey('session-member-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back cancels an active session selection', (tester) async {
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-selection-start')),
    );
    await tester.tap(find.byKey(const ValueKey('session-selection-start')));
    await tester.pumpAndSettle();
    expect(find.text('0 محدد'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('قائمة اليوم'), findsOneWidget);
    expect(find.text('0 محدد'), findsNothing);
    expect(find.text('تحديد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starting selection does not shift the roster', (tester) async {
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-selection-start')),
    );
    final before = tester.getTopLeft(
      find.byKey(const ValueKey('session-member-1')),
    );
    await tester.tap(find.byKey(const ValueKey('session-selection-start')));
    await tester.pumpAndSettle();
    final after = tester.getTopLeft(
      find.byKey(const ValueKey('session-member-1')),
    );
    expect(after.dy, before.dy);
  });

  testWidgets('explicit select and roster search keep the selection', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    // Visible entry point instead of long-press only.
    expect(find.text('تحديد'), findsOneWidget);
    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-selection-start')),
    );
    await tester.tap(find.byKey(const ValueKey('session-selection-start')));
    await tester.pumpAndSettle();
    expect(find.text('0 محدد'), findsOneWidget);

    // Search composes with the roster and narrows both rows.
    await tester.enterText(
      find.byKey(const ValueKey('session-search-field')),
      'أحمد',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('session-member-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('session-member-1')), findsNothing);

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-member-2')),
    );
    await tester.tap(find.byKey(const ValueKey('session-member-2')));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    // Changing the search hides the selected row without dropping it.
    await tester.enterText(
      find.byKey(const ValueKey('session-search-field')),
      'بدر',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('session-member-2')), findsNothing);
    expect(find.text('1 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('show-all sheet rows rebuild when selection toggles', (
    tester,
  ) async {
    adapter.roster = [
      ..._SessionAdapter._defaultRoster,
      for (var id = 3; id <= 8; id++)
        {
          'studentId': id,
          'name': 'طالب $id',
          'barcode': 'm-$id',
          'arrivalTime': null,
          'category': 'absent',
          'points': 0,
        },
    ];
    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-selection-start')),
    );
    await tester.tap(find.byKey(const ValueKey('session-selection-start')));
    await tester.pumpAndSettle();
    // More than the six preview rows, so the sheet entry stays reachable
    // while selecting. Scroll it into a tappable band: ensureVisible would
    // park it under the floating app bar.
    await _revealInCover(tester, find.text('عرض الكل (8)'));
    await tester.tap(find.text('عرض الكل (8)'));
    await tester.pumpAndSettle();

    final sheet = find.byType(DraggableScrollableSheet);
    expect(sheet, findsOneWidget);
    Checkbox box() => tester.widget<Checkbox>(
      find.descendant(
        of: sheet,
        matching: find.byKey(const ValueKey('session-member-check-1')),
      ),
    );
    expect(box().value, isFalse);

    await tester.tap(
      find.descendant(
        of: sheet,
        matching: find.byKey(const ValueKey('session-member-1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(box().value, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selection bar stays overflow-free at 320px', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    await _revealInCover(
      tester,
      find.byKey(const ValueKey('session-member-1')),
    );
    await tester.longPress(find.byKey(const ValueKey('session-member-1')));
    await tester.pumpAndSettle();

    // Permissive test profile: both actions render at the narrowest width.
    expect(find.text('باركود'), findsOneWidget);
    expect(find.text('رسالة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search and select entry fit 320px', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(repository));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('session-search-field')), findsOneWidget);
    // The filter sheet must render in the compact bottom-sheet host too.
    await tester.tap(find.byKey(const ValueKey('session-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text('تصفية القائمة'), findsOneWidget);
    await tester.tap(find.byKey(const Key('session-filter-close')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('session-selection-start')));
    await tester.pumpAndSettle();
    expect(find.text('0 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Scrolls the cover's [CustomScrollView] until [finder] sits in a band clear
/// of the floating app bar (top) and the bottom selection bar, so taps land on
/// the target itself instead of under an overlay.
Future<void> _revealInCover(WidgetTester tester, Finder finder) async {
  const low = 140.0;
  const high = 420.0;
  for (var pass = 0; pass < 12; pass++) {
    double step;
    if (finder.evaluate().isEmpty) {
      step = -220;
    } else {
      final rect = tester.getRect(finder);
      if (rect.top >= low && rect.bottom <= high) return;
      final delta = rect.center.dy - ((low + high) / 2);
      if (delta.abs() < 1) return;
      final clamped = delta < -220
          ? -220.0
          : (delta > 220 ? 220.0 : delta);
      step = -clamped;
    }
    await tester.drag(find.byType(CustomScrollView), Offset(0, step));
    await tester.pumpAndSettle();
  }
}

AdminSessionRecord _record({
  required int id,
  required int studentId,
  required String kind,
  int? pages,
}) {
  return AdminSessionRecord(
    id: id,
    kind: kind,
    studentId: studentId,
    studentName: '',
    title: '',
    subtitle: '',
    when: DateTime(2026, 1, 2, 16),
    pages: pages,
  );
}

Widget _wrap(AdminRepository repository, {AuthCubit? auth}) {
  final app = AdminRepositoryScope(
    repository: repository,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const AdminSessionScreen(sessionId: 7),
    ),
  );
  if (auth == null) return app;
  return BlocProvider<AuthCubit>.value(value: auth, child: app);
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

class _SessionAdapter implements HttpClientAdapter {
  bool bundleForbidden = false;
  bool recordOnly = false;
  bool summaryPoints = false;
  final List<Uri> requests = [];

  /// Overridable roster so the sheet-truncation path (more than the six
  /// preview rows) can be exercised without touching the bundle shape.
  List<Map<String, dynamic>> roster = List.of(_defaultRoster);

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
    var status = 200;
    if (path == '/sessions/7/bundle' && bundleForbidden) status = 403;
    final body = status >= 400 ? {'message': 'error'} : _body(path);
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
    if (path == '/sessions/7/bundle') return _bundle;
    if (path == '/sessions/7') return _session;
    if (path == '/sessions/7/roster') return roster;
    if (path == '/sessions/7/attendance') {
      return {
        'results': _attendance,
        'count': _attendance.length,
        'next': null,
      };
    }
    if (path == '/sessions/7/records') return _records;
    return <String, dynamic>{};
  }

  static const Map<String, dynamic> _session = {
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

  static const List<Map<String, dynamic>> _defaultRoster = [
    {
      'studentId': 1,
      'name': 'بدر',
      'barcode': 'm-1',
      'arrivalTime': '2026-01-02T16:25:00+03:00',
      'category': 'late',
      'points': 3,
      'pages': 0,
      'recitations': 0,
      'tests': 2,
    },
    {
      'studentId': 2,
      'name': 'أحمد',
      'barcode': 'm-2',
      'arrivalTime': null,
      'category': 'absent',
      'points': 0,
      'pages': 3,
      'recitations': 1,
      'tests': 0,
    },
  ];

  static const List<Map<String, dynamic>> _attendance = [
    {
      'id': 900,
      'studentId': 1,
      'sessionId': 7,
      'arrivalTime': '2026-01-02T16:25:00+03:00',
      'category': 'late',
      'name': 'بدر',
    },
  ];

  static const List<Map<String, dynamic>> _records = [
    {
      'id': 1,
      'kind': 'memorization',
      'studentId': 1,
      'studentName': 'بدر',
      'title': 'حفظ',
      'subtitle': '',
      'when': '2026-01-02T16:10:00+03:00',
      'pages': 3,
    },
    {
      'id': 2,
      'kind': 'test',
      'studentId': 2,
      'studentName': 'أحمد',
      'title': 'اختبار',
      'subtitle': '',
      'when': '2026-01-02T16:15:00+03:00',
    },
  ];

  Map<String, dynamic> get _bundle => {
    'session': _session,
    'summary': recordOnly ? _recordOnlySummary : _summary,
    'roster': recordOnly ? const <Map<String, dynamic>>[] : roster,
    'attendance': recordOnly ? const <Map<String, dynamic>>[] : _attendance,
    'records': _records,
    if (recordOnly) 'permissions': const {'attendance': false, 'records': true},
  };

  Map<String, dynamic> get _summary => {
    'sessionId': 7,
    'present': 1,
    'absent': 1,
    'total': 2,
    'rosterSize': roster.length,
    'absenteeIds': [2],
    'attendance': {'early': 0, 'onTime': 0, 'late': 1, 'absent': 1},
    'attendancePercent': 50.0,
    'records': {'memorizations': 1, 'tests': 1},
    if (summaryPoints) ...{
      'earlyPoints': 2,
      'midPoints': 1,
      'latePoints': 0,
      'earlyUntil': '16:00:00',
      'lateFrom': '16:20:00',
    },
  };

  static const Map<String, dynamic> _recordOnlySummary = {
    'sessionId': 7,
    'present': 0,
    'absent': 0,
    'total': 0,
    'rosterSize': 0,
    'absenteeIds': [],
    'attendance': null,
    'attendancePercent': null,
    'records': {
      'memorization': 1,
      'matn': 0,
      'transactions': 0,
      'memorizations': 1,
      'recitations': 0,
      'tajweed': 0,
      'tests': 1,
    },
  };
}
