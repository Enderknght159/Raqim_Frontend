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
    expect(tester.takeException(), isNull);
  });

  test('filters and sorts compose without extra reads', () {
    final views = buildSessionMemberViews(
      roster: const [
        AdminSessionMember(
          studentId: 1,
          name: 'بدر',
          barcode: 'm-1',
          arrivalTime: null,
          category: AttendanceCategory.late,
          points: 3,
        ),
        AdminSessionMember(
          studentId: 2,
          name: 'أحمد',
          barcode: 'm-2',
          arrivalTime: null,
          category: AttendanceCategory.absent,
          points: 0,
        ),
        AdminSessionMember(
          studentId: 3,
          name: 'تامر',
          barcode: 'm-3',
          arrivalTime: null,
          category: AttendanceCategory.early,
          points: 5,
        ),
      ],
      records: [
        _record(id: 1, studentId: 1, kind: 'memorization', pages: 3),
        _record(id: 2, studentId: 1, kind: 'recitation'),
        _record(id: 3, studentId: 3, kind: 'memorization', pages: 2),
        _record(id: 4, studentId: 3, kind: 'test'),
        _record(id: 5, studentId: 2, kind: 'test'),
      ],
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
    expect(
      ids(
        composeSessionMemberViews(
          views,
          pagesFilter: SessionPagesFilter.withPages,
          sort: SessionListSort.pages,
        ),
      ),
      [1, 3],
    );
    expect(
      ids(composeSessionMemberViews(views, sort: SessionListSort.recitations)),
      [1, 2, 3],
    );
    expect(ids(composeSessionMemberViews(views, sort: SessionListSort.tests)), [
      2,
      3,
      1,
    ]);
    // Category + points + pages + sort compose in one pass.
    expect(
      ids(
        composeSessionMemberViews(
          views,
          category: AttendanceCategory.early,
          pointsFilter: SessionPointsFilter.withPoints,
          pagesFilter: SessionPagesFilter.withPages,
          sort: SessionListSort.pages,
        ),
      ),
      [3],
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

    await tester.tap(find.byKey(const ValueKey('session-selection-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('session-member-1')));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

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

    await tester.tap(find.byKey(const ValueKey('session-filter-button')));
    await tester.pumpAndSettle();

    expect(find.text('تصفية القائمة'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('session-filter-apply')),
      findsOneWidget,
    );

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
    await tester.tap(find.byKey(const ValueKey('session-selection-start')));
    await tester.pumpAndSettle();
    expect(find.text('0 محدد'), findsOneWidget);

    // Search composes with the roster and narrows both rows.
    await tester.enterText(
      find.byKey(const ValueKey('session-search-field')),
      'أحمد',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('session-member-2')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('session-member-1')),
      findsNothing,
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
    expect(
      find.byKey(const ValueKey('session-member-2')),
      findsNothing,
    );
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

    await tester.tap(find.byKey(const ValueKey('session-selection-start')));
    await tester.pumpAndSettle();
    // More than the six preview rows, so the sheet entry stays reachable
    // while selecting.
    await tester.ensureVisible(find.text('عرض الكل (8)'));
    await tester.pumpAndSettle();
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

    expect(
      find.byKey(const ValueKey('session-search-field')),
      findsOneWidget,
    );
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
    },
    {
      'studentId': 2,
      'name': 'أحمد',
      'barcode': 'm-2',
      'arrivalTime': null,
      'category': 'absent',
      'points': 0,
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
    'summary': {
      'sessionId': 7,
      'present': 1,
      'absent': 1,
      'total': 2,
      'rosterSize': roster.length,
      'absenteeIds': [2],
      'attendance': {'early': 0, 'onTime': 0, 'late': 1, 'absent': 1},
      'attendancePercent': 50.0,
      'records': {'memorizations': 1, 'tests': 1},
    },
    'roster': roster,
    'attendance': _attendance,
    'records': _records,
  };
}
