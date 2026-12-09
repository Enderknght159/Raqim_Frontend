import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_course_detail_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/course_metrics_panel.dart';
import 'package:raqim/features/admin/presentation/widgets/selection_action_bar.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local repository with a deterministic course summary and leaderboard.
///
/// It also records the `withSeries` flag so the test can prove the overview
/// asks for the sparkline again.
class _CourseRepo extends AdminLocalRepository {
  _CourseRepo(super._database);

  bool? requestedWithSeries;
  LeaderboardResult board = const LeaderboardResult([]);

  static final summary = AdminCourseSummary(
    id: 1,
    name: 'دورة',
    startDate: DateTime(2026, 1, 1),
    endDate: DateTime(2026, 12, 31),
    isActive: true,
    sessionsCount: 3,
    studentsCount: 3,
    lastSessionPresent: 3,
    lastSessionTotal: 3,
    attendancePercent: 90,
    series: const [1.0, 2.0, 3.0],
  );

  @override
  Future<List<AdminCourseSummary>> courseBriefs() async => [summary];

  @override
  Future<AdminCourseSummary?> courseSummary(
    int courseId, {
    bool withSeries = true,
    AdminCourseSummary? base,
  }) async {
    requestedWithSeries = withSeries;
    return summary;
  }

  @override
  Future<LeaderboardResult> leaderboard(int courseId) async => board;
}

LeaderboardResult _board() => LeaderboardResult([
  const StudentLeaderboardEntry(
    rank: 1,
    student: StudentBrief(id: 1, name: 'زيد', yearOfBirth: 2010),
    points: 30,
  ),
  const StudentLeaderboardEntry(
    rank: 2,
    student: StudentBrief(id: 2, name: 'أحمد', yearOfBirth: 2011),
    points: 20,
  ),
  const StudentLeaderboardEntry(
    rank: 3,
    student: StudentBrief(id: 3, name: 'بلال', yearOfBirth: 2012),
    points: 0,
  ),
]);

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

const _restrictedProfile = UserProfile(
  id: 9,
  name: 'مشرف',
  role: AppRole.supervisor,
);

Future<void> _pump(
  WidgetTester tester,
  _CourseRepo repo, {
  AuthCubit? auth,
}) async {
  Widget app = AdminRepositoryScope(
    repository: repo,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const AdminCourseDetailScreen(courseId: 1),
    ),
  );
  if (auth != null) {
    app = BlocProvider<AuthCubit>.value(value: auth, child: app);
  }
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

Future<void> _openStudentsTab(WidgetTester tester) async {
  final tab = find.text('الطلاب');
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

double _top(WidgetTester tester, String name) =>
    tester.getTopLeft(find.text(name)).dy;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late StudentDatabase db;
  late _CourseRepo repo;

  setUp(() {
    ScreenCache.instance.clear();
    db = StudentDatabase.forTesting(NativeDatabase.memory());
    repo = _CourseRepo(db)..board = _board();
  });

  tearDown(() async {
    ScreenCache.instance.clear();
    await db.close();
  });

  testWidgets('course tab is renamed «الطلاب»', (tester) async {
    await _pump(tester, repo);

    expect(find.text('الطلاب الأوائل'), findsNothing);
    expect(find.text('الطلاب'), findsOneWidget);
  });

  testWidgets('overview requests the series and shows last-session counts', (
    tester,
  ) async {
    await _pump(tester, repo);

    expect(repo.requestedWithSeries, isTrue);
    final panel = tester.widget<CourseMetricsPanel>(
      find.byType(CourseMetricsPanel),
    );
    expect(panel.series, isNotEmpty);
    expect(panel.lastPresent, 3);
    expect(panel.lastTotal, 3);
  });

  testWidgets('students tab filters by points and sorts by name', (tester) async {
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    expect(find.text('زيد'), findsOneWidget);
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('بلال'), findsOneWidget);
    // Default order is the leaderboard rank.
    expect(_top(tester, 'زيد'), lessThan(_top(tester, 'أحمد')));

    // Sort by name: أحمد (id 2) moves above زيد (id 1).
    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    expect(find.text('المحصلة'), findsNothing);
    expect(find.text('النقاط'), findsOneWidget);
    // Only points + name exist until the backend exposes course stats, so an
    // advanced sort (attendance/pages/juz) never appears without data.
    expect(find.byKey(const Key('sort-option-1')), findsOneWidget);
    expect(find.byKey(const Key('sort-option-2')), findsNothing);
    await tester.tap(find.text('الاسم'));
    await tester.pumpAndSettle();
    expect(_top(tester, 'أحمد'), lessThan(_top(tester, 'بلال')));
    expect(_top(tester, 'بلال'), lessThan(_top(tester, 'زيد')));

    // «بلا نقاط» keeps only the zero-point student.
    await tester.tap(find.text('بلا نقاط'));
    await tester.pumpAndSettle();
    expect(find.text('بلال'), findsOneWidget);
    expect(find.text('زيد'), findsNothing);
    expect(find.text('أحمد'), findsNothing);

    // Name search narrows the unfiltered list again.
    await tester.tap(find.text('الكل'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'أحمد');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('course-student-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('course-student-1')), findsNothing);
  });

  testWidgets('long-press selects, selects all visible, and gates actions', (
    tester,
  ) async {
    final cubit = AuthCubit(_FakeAuthRepository(_restrictedProfile));
    await cubit.restoreSession();
    addTearDown(cubit.close);

    await _pump(tester, repo, auth: cubit);
    await _openStudentsTab(tester);

    await tester.longPress(find.text('زيد'));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.tap(find.byKey(const Key('course-selection-all')));
    await tester.pumpAndSettle();
    expect(find.text('3 محدد'), findsOneWidget);

    // No barcodeExport / messagesExport ability → no actions anywhere.
    expect(find.byType(SelectionActionBar), findsOneWidget);
    expect(find.text('باركود'), findsNothing);
    expect(find.text('رسالة'), findsNothing);
    expect(find.text('رسالة مخصصة'), findsNothing);
    expect(find.byKey(const Key('course-message-all')), findsNothing);
    // The course message action is permission-gated too.
    expect(find.byKey(const Key('course-messages-action')), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('permissive profile exposes barcode and message actions', (
    tester,
  ) async {
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    expect(find.byKey(const Key('course-message-all')), findsOneWidget);
    await tester.longPress(find.text('زيد'));
    await tester.pumpAndSettle();

    expect(find.text('باركود'), findsOneWidget);
    expect(find.text('رسالة'), findsOneWidget);
    // Bulk header/FAB actions yield to the selection bar.
    expect(find.byKey(const Key('course-message-all')), findsNothing);
    expect(find.byKey(const Key('course-messages-action')), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('selection message opens phones, overflow opens the composer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    await tester.longPress(find.text('زيد'));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.tap(find.text('رسالة'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentPhonesSheet), findsOneWidget);
    expect(find.text('أرقام زيد'), findsOneWidget);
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

  testWidgets('explicit select and search keep the course selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, repo);
    await _openStudentsTab(tester);

    final before = tester.getTopLeft(
      find.byKey(const ValueKey('course-student-1')),
    );
    await tester.tap(find.byKey(const Key('course-selection-start')));
    await tester.pumpAndSettle();
    expect(find.text('0 محدد'), findsOneWidget);
    // Stable header height: entering selection does not move the rows.
    final after = tester.getTopLeft(
      find.byKey(const ValueKey('course-student-1')),
    );
    expect(after.dy, before.dy);
    // The rare bulk-message action yields to selection.
    expect(find.byKey(const Key('course-messages-action')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('course-student-1')));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    // Search hides the selected row but keeps it counted.
    await tester.enterText(find.byType(TextField), 'أحمد');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('course-student-1')), findsNothing);
    expect(find.text('1 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back cancels an active course selection', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, repo);
    await _openStudentsTab(tester);

    await tester.tap(find.byKey(const Key('course-selection-start')));
    await tester.pumpAndSettle();
    expect(find.text('0 محدد'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('الطلاب (3)'), findsOneWidget);
    expect(find.text('0 محدد'), findsNothing);
    expect(find.byKey(const Key('course-selection-start')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student tab controls fit 320px with selection entry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, repo);
    await _openStudentsTab(tester);

    expect(find.byKey(const Key('course-selection-start')), findsOneWidget);
    await tester.tap(find.byKey(const Key('course-selection-start')));
    await tester.pumpAndSettle();
    expect(find.text('0 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('students tab does not overflow at 320px', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, repo);
    await _openStudentsTab(tester);

    await tester.longPress(find.text('زيد'));
    await tester.pumpAndSettle();

    expect(find.text('1 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('inline session summaries never call /summary', () async {
    final adapter = _InlineAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = adapter;
    final repository = AdminApiRepository(dio, ApiSession());

    final summary = await repository.courseSummary(1, withSeries: true);

    expect(adapter.paths.where((p) => p.endsWith('/summary')), isEmpty);
    expect(summary, isNotNull);
    expect(summary!.series, isNotEmpty);
    expect(summary.lastSessionPresent, 4);
    expect(summary.lastSessionTotal, 5);
  });
}

class _InlineAdapter implements HttpClientAdapter {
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
          {
            'id': 1,
            'courseId': 1,
            'date': '2026-01-02',
            'orderInCourse': 1,
            'present': 3,
            'total': 5,
          },
          {
            'id': 2,
            'courseId': 1,
            'date': '2026-01-09',
            'orderInCourse': 2,
            'present': 4,
            'total': 5,
          },
        ],
        'count': 2,
        'next': null,
      };
    }
    if (path == '/reports/course/1/total') {
      return {'students': 5, 'attendanceRate': 80};
    }
    return <String, dynamic>{};
  }
}
