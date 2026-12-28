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
import 'package:raqim/features/admin/domain/student_filters.dart';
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

/// Local repository with deterministic course data.
///
/// `courseStudents` imitates the server contract (sort/filter/pagination and
/// nullable stats) and records the exact query it received.
class _CourseRepo extends AdminLocalRepository {
  _CourseRepo(super._database);

  bool? requestedWithSeries;
  LeaderboardResult board = const LeaderboardResult([]);
  List<AdminCourseStudentRow> statsRows = const [];

  /// Simulates the old route (mapped to a null-stat fallback).
  bool statsMissing = false;

  /// Simulates a network/permission failure of the stats route.
  bool statsFails = false;

  bool hasTeams = true;

  String? lastSort;
  String? lastOrder;
  CourseStudentFilter? lastFilters;
  bool? lastIncludeStats;
  int statsCalls = 0;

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

  @override
  Future<List<AdminTeamRow>> teams() async => hasTeams
      ? const [
          AdminTeamRow(
            id: 7,
            name: 'حلقة أ',
            typeName: 'حلقة',
            teacherName: 'معلم',
            studentsCount: 2,
          ),
        ]
      : const [];

  @override
  Future<PagedResult<AdminCourseStudentRow>> courseStudents(
    int courseId, {
    bool includeStats = true,
    String? sort,
    String? order,
    CourseStudentFilter? filters,
    int page = 1,
    int pageSize = 200,
  }) async {
    statsCalls++;
    lastIncludeStats = includeStats;
    lastSort = sort;
    lastOrder = order;
    lastFilters = filters;
    if (statsFails) throw StateError('stats route failed');

    var rows = <AdminCourseStudentRow>[
      if (statsMissing)
        for (final row in statsRows)
          AdminCourseStudentRow(
            student: row.student,
            rank: row.rank,
            points: row.points,
          )
      else
        ...statsRows,
    ];

    if (!statsMissing) {
      final filter = filters;
      if (filter != null) {
        final query = filter.query.trim().toLowerCase();
        rows = [
          for (final row in rows)
            if ((query.isEmpty || row.name.toLowerCase().contains(query)) &&
                (filter.minPoints == null || row.points >= filter.minPoints!) &&
                (filter.minAttendance == null ||
                    (row.attendancePercent ?? -1) >= filter.minAttendance!) &&
                (filter.minPages == null ||
                    (row.memorizedPages ?? -1) >= filter.minPages!) &&
                (filter.minJuz == null ||
                    (row.testedJuz ?? -1) >= filter.minJuz!) &&
                (filter.hasPoints == null ||
                    (row.points > 0) == filter.hasPoints) &&
                (filter.teamIds.isEmpty ||
                    row.student.teamIds.any(filter.teamIds.contains)))
              row,
        ];
      }
    }

    final descending = (order ?? 'desc') != 'asc';
    int compareNullable(num? a, num? b) {
      if (a == null && b == null) return 0;
      if (a == null) return 1;
      if (b == null) return -1;
      return descending ? b.compareTo(a) : a.compareTo(b);
    }

    rows.sort((a, b) {
      final value = switch (sort) {
        'attendance' => compareNullable(
          a.attendancePercent,
          b.attendancePercent,
        ),
        'pages' => compareNullable(a.memorizedPages, b.memorizedPages),
        'juz' => compareNullable(a.testedJuz, b.testedJuz),
        'name' => a.name.compareTo(b.name),
        _ => compareNullable(a.points, b.points),
      };
      return value == 0 ? a.name.compareTo(b.name) : value;
    });

    final start = (page - 1) * pageSize;
    final end = (start + pageSize).clamp(0, rows.length);
    final items = start >= rows.length
        ? const <AdminCourseStudentRow>[]
        : rows.sublist(start, end);
    return PagedResult(
      items: items,
      page: page,
      hasMore: end < rows.length,
      total: rows.length,
    );
  }
}

AdminCourseStudentRow _stat({
  required int id,
  required String name,
  required int rank,
  required int points,
  int? attended = 0,
  int? sessions = 10,
  double? percent = 0,
  int? pages = 0,
  int? juz = 0,
  int? year = 2010,
  List<int> teamIds = const [7],
  List<String> teamList = const ['حلقة أ'],
}) {
  return AdminCourseStudentRow(
    student: AdminStudentRow(
      id: id,
      name: name,
      teamNames: teamList.join(' · '),
      yearOfBirth: year,
      teamList: teamList,
      teamIds: teamIds,
    ),
    rank: rank,
    points: points,
    attendedSessions: attended,
    sessionsCount: sessions,
    attendancePercent: percent,
    memorizedPages: pages,
    testedJuz: juz,
  );
}

List<AdminCourseStudentRow> _statsRows() => [
  _stat(
    id: 1,
    name: 'زيد',
    rank: 1,
    points: 30,
    attended: 9,
    percent: 90,
    pages: 12,
    juz: 2,
  ),
  _stat(
    id: 2,
    name: 'أحمد',
    rank: 2,
    points: 20,
    attended: 5,
    percent: 50,
    pages: 8,
    juz: 1,
  ),
  _stat(
    id: 3,
    name: 'بلال',
    rank: 3,
    points: 0,
    attended: 0,
    percent: 0,
    pages: 0,
    juz: 0,
    teamIds: const [8],
    teamList: const ['حلقة ب'],
  ),
];

LeaderboardResult _board() => const LeaderboardResult([
  StudentLeaderboardEntry(
    rank: 1,
    student: StudentBrief(id: 1, name: 'زيد', yearOfBirth: 2010),
    points: 30,
  ),
  StudentLeaderboardEntry(
    rank: 2,
    student: StudentBrief(id: 2, name: 'أحمد', yearOfBirth: 2011),
    points: 20,
  ),
  StudentLeaderboardEntry(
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

Future<void> _applyStudentFilter(
  WidgetTester tester, {
  String? points,
  String? attendance,
  String? pages,
  String? juz,
}) async {
  await tester.tap(find.byKey(const Key('course-filter-open')));
  await tester.pumpAndSettle();
  if (points != null) {
    await tester.enterText(
      find.byKey(const Key('course-filter-min-points')),
      points,
    );
  }
  if (attendance != null) {
    await tester.enterText(
      find.byKey(const Key('course-filter-min-attendance')),
      attendance,
    );
  }
  if (pages != null) {
    await tester.enterText(
      find.byKey(const Key('course-filter-min-pages')),
      pages,
    );
  }
  if (juz != null) {
    await tester.enterText(find.byKey(const Key('course-filter-min-juz')), juz);
  }
  final apply = find.byKey(const Key('course-filter-apply'));
  await tester.ensureVisible(apply);
  await tester.pumpAndSettle();
  await tester.tap(apply);
  await tester.pumpAndSettle();
}

Finder _inRow(int id, Finder matching) => find.descendant(
  of: find.byKey(ValueKey('course-student-$id')),
  matching: matching,
);

/// The metric widget must sit fully inside its row and keep its natural
/// width (no ellipsis/truncation).
void _expectMetricFits(WidgetTester tester, int id, Finder metric) {
  expect(metric, findsOneWidget);
  final tile = tester.getRect(find.byKey(ValueKey('course-student-$id')));
  final rect = tester.getRect(metric);
  expect(rect.left, greaterThanOrEqualTo(tile.left));
  expect(rect.right, lessThanOrEqualTo(tile.right));
  expect(rect.top, greaterThanOrEqualTo(tile.top));
  expect(rect.bottom, lessThanOrEqualTo(tile.bottom));
  expect(rect.width, greaterThan(0));
}

double _top(WidgetTester tester, String name) =>
    tester.getTopLeft(find.text(name)).dy;

void _useTallSurface(WidgetTester tester, {Size size = const Size(1000, 900)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late StudentDatabase db;
  late _CourseRepo repo;

  setUp(() {
    ScreenCache.instance.clear();
    db = StudentDatabase.forTesting(NativeDatabase.memory());
    repo = _CourseRepo(db)
      ..board = _board()
      ..statsRows = _statsRows();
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

  testWidgets('students tab starts from the stats endpoint', (tester) async {
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    expect(repo.statsCalls, greaterThan(0));
    expect(repo.lastIncludeStats, isTrue);
    expect(repo.lastSort, 'points');
    expect(repo.lastOrder, 'desc');
    expect(find.text('زيد'), findsOneWidget);
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('بلال'), findsOneWidget);
    expect(_top(tester, 'زيد'), lessThan(_top(tester, 'أحمد')));
  });

  testWidgets('all course students show their rank and real stats', (
    tester,
  ) async {
    _useTallSurface(tester, size: const Size(900, 2200));
    repo.statsRows = [
      for (var i = 0; i < 12; i++)
        _stat(
          id: i + 1,
          name: 'طالب ${i + 1}',
          rank: i + 1,
          points: 120 - i * 5,
          attended: 9,
          percent: 90,
          pages: 12,
          juz: 2,
        ),
    ];
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    // The full set (not a top-10 slice) is rendered.
    expect(find.text('الطلاب (12)'), findsOneWidget);
    expect(find.byKey(const ValueKey('course-student-12')), findsOneWidget);
    expect(find.textContaining('حضر 9/10 (90%)'), findsWidgets);
    expect(find.textContaining('12 صفحة'), findsWidgets);
    expect(find.textContaining('2 جزء'), findsWidgets);
  });

  testWidgets('sorts are sent to the server with explicit order', (
    tester,
  ) async {
    _useTallSurface(tester);
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    expect(find.text('النقاط'), findsOneWidget);
    expect(find.text('الاسم'), findsOneWidget);
    expect(find.text('نسبة الحضور'), findsOneWidget);
    expect(find.text('صفحات القرآن'), findsOneWidget);
    expect(find.text('الأجزاء'), findsOneWidget);
    await tester.tap(find.text('نسبة الحضور'));
    await tester.pumpAndSettle();
    expect(repo.lastSort, 'attendance');
    expect(repo.lastOrder, 'desc');

    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    await tester.tap(find.text('صفحات القرآن'));
    await tester.pumpAndSettle();
    expect(repo.lastSort, 'pages');
    expect(repo.lastOrder, 'desc');

    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأجزاء'));
    await tester.pumpAndSettle();
    expect(repo.lastSort, 'juz');

    // Name sorts ascending.
    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الاسم'));
    await tester.pumpAndSettle();
    expect(repo.lastSort, 'name');
    expect(repo.lastOrder, 'asc');
    expect(_top(tester, 'أحمد'), lessThan(_top(tester, 'بلال')));
    expect(_top(tester, 'بلال'), lessThan(_top(tester, 'زيد')));
  });

  testWidgets('staged filters are mapped to server params and applied', (
    tester,
  ) async {
    _useTallSurface(tester, size: const Size(900, 1200));
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    await tester.tap(find.byKey(const Key('course-filter-open')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('course-filter-min-points')),
      '10',
    );
    await tester.enterText(
      find.byKey(const Key('course-filter-min-attendance')),
      '40',
    );
    await tester.enterText(
      find.byKey(const Key('course-filter-min-pages')),
      '5',
    );
    await tester.enterText(find.byKey(const Key('course-filter-min-juz')), '1');
    await tester.tap(find.byKey(const Key('course-filter-has-points-yes')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('course-filter-team-7')));
    await tester.pumpAndSettle();
    final apply = find.byKey(const Key('course-filter-apply'));
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pumpAndSettle();

    final filters = repo.lastFilters!;
    expect(filters.minPoints, 10);
    expect(filters.minAttendance, 40);
    expect(filters.minPages, 5);
    expect(filters.minJuz, 1);
    expect(filters.hasPoints, isTrue);
    expect(filters.teamIds, [7]);

    expect(find.text('زيد'), findsOneWidget);
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('بلال'), findsNothing);
    // Active facets are visible and clearable.
    expect(
      find.byKey(const ValueKey('course-filter-chip-attendance')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('course-filter-chip-team')),
      findsOneWidget,
    );

    // While filtered, the row keeps only the filtered metrics — as icons plus
    // the value — so the filtered number can never be ellipsised away.
    final zid = find.byKey(const ValueKey('course-student-1'));
    expect(
      find.descendant(of: zid, matching: find.byIcon(Icons.menu_book_outlined)),
      findsOneWidget,
    );
    expect(find.descendant(of: zid, matching: find.text('12')), findsOneWidget);
    expect(
      find.descendant(of: zid, matching: find.textContaining('صفحة')),
      findsNothing,
    );
  });

  testWidgets('rank medal distinguishes the podium from later ranks', (
    tester,
  ) async {
    _useTallSurface(tester);
    repo.statsRows = [
      for (var i = 0; i < 4; i++)
        _stat(
          id: i + 1,
          name: ['زيد', 'أحمد', 'بلال', 'سامي'][i],
          rank: i + 1,
          points: 40 - i * 10,
        ),
    ];
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    Color? rankColor(int id) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(ValueKey('course-rank-$id')),
            matching: find.byType(Text),
          ),
        )
        .style
        ?.color;
    expect(rankColor(1), isNotNull);
    expect(rankColor(1), isNot(rankColor(4)));
  });

  testWidgets('missing stats fall back to the leaderboard mapping', (
    tester,
  ) async {
    _useTallSurface(tester);
    repo.statsMissing = true;
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    expect(find.text('زيد'), findsOneWidget);
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('بلال'), findsOneWidget);
    // No invented attendance/pages/juz values.
    expect(find.textContaining('حضر'), findsNothing);
    // The prototype bar subtitle is «صفحة الدورة»; only the sheet body must
    // stay free of invented page values.
    expect(
      find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.textContaining('صفحة'),
      ),
      findsNothing,
    );

    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sort-option-2')), findsNothing);
    expect(find.text('نسبة الحضور'), findsNothing);
    expect(find.text('النقاط'), findsOneWidget);
    expect(find.text('الاسم'), findsOneWidget);
  });

  testWidgets('stats route failure falls back to the leaderboard mapping', (
    tester,
  ) async {
    _useTallSurface(tester);
    repo.statsFails = true;
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    expect(find.text('زيد'), findsOneWidget);
    expect(find.text('بلال'), findsOneWidget);
    expect(find.textContaining('حضر'), findsNothing);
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
    _useTallSurface(tester);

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

  testWidgets('sorting and filtering keep the current selection', (
    tester,
  ) async {
    _useTallSurface(tester);
    await _pump(tester, repo);
    await _openStudentsTab(tester);

    await tester.tap(find.byKey(const Key('course-selection-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('course-student-1')));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.tap(find.byKey(const Key('course-selection-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الاسم'));
    await tester.pumpAndSettle();
    expect(repo.lastSort, 'name');
    expect(find.text('1 محدد'), findsOneWidget);
    expect(find.byKey(const ValueKey('course-student-1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('course-filter-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('course-filter-has-points-yes')));
    await tester.pumpAndSettle();
    final apply = find.byKey(const Key('course-filter-apply'));
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);
  });

  testWidgets('back cancels an active course selection', (tester) async {
    _useTallSurface(tester);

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
    _useTallSurface(tester, size: const Size(320, 900));

    await _pump(tester, repo);
    await _openStudentsTab(tester);

    expect(find.byKey(const Key('course-selection-start')), findsOneWidget);
    expect(find.byKey(const Key('course-filter-open')), findsOneWidget);
    await tester.tap(find.byKey(const Key('course-selection-start')));
    await tester.pumpAndSettle();
    expect(find.text('0 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('students tab does not overflow at 320px', (tester) async {
    _useTallSurface(tester, size: const Size(320, 900));

    await _pump(tester, repo);
    await _openStudentsTab(tester);

    await tester.longPress(find.text('زيد'));
    await tester.pumpAndSettle();

    expect(find.text('1 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('F10 filtered metrics at 360px', () {
    testWidgets('points filter shows only the star and points', (tester) async {
      _useTallSurface(tester, size: const Size(360, 1000));
      await _pump(tester, repo);
      await _openStudentsTab(tester);
      await _applyStudentFilter(tester, points: '10');

      expect(find.byKey(const ValueKey('course-student-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('course-student-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('course-student-3')), findsNothing);

      expect(_inRow(1, find.byIcon(Icons.star_rounded)), findsOneWidget);
      expect(_inRow(1, find.text('30')), findsOneWidget);
      expect(_inRow(2, find.byIcon(Icons.star_rounded)), findsOneWidget);
      expect(_inRow(2, find.text('20')), findsOneWidget);
      expect(_inRow(1, find.byIcon(Icons.percent_rounded)), findsNothing);
      expect(_inRow(1, find.byIcon(Icons.menu_book_outlined)), findsNothing);
      expect(
        _inRow(1, find.byIcon(Icons.auto_stories_outlined)),
        findsNothing,
      );
      expect(_inRow(1, find.textContaining('نقطة')), findsNothing);
      expect(_inRow(1, find.textContaining('حضر')), findsNothing);
      expect(_inRow(1, find.byTooltip('النقاط')), findsOneWidget);
      _expectMetricFits(tester, 1, _inRow(1, find.text('30')));
      _expectMetricFits(tester, 2, _inRow(2, find.text('20')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('attendance filter shows only the percent and value', (
      tester,
    ) async {
      _useTallSurface(tester, size: const Size(360, 1000));
      await _pump(tester, repo);
      await _openStudentsTab(tester);
      await _applyStudentFilter(tester, attendance: '60');

      expect(find.byKey(const ValueKey('course-student-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('course-student-2')), findsNothing);
      expect(find.byKey(const ValueKey('course-student-3')), findsNothing);

      expect(_inRow(1, find.byIcon(Icons.percent_rounded)), findsOneWidget);
      expect(_inRow(1, find.text('90%')), findsOneWidget);
      expect(_inRow(1, find.byIcon(Icons.star_rounded)), findsNothing);
      expect(_inRow(1, find.byIcon(Icons.menu_book_outlined)), findsNothing);
      expect(
        _inRow(1, find.byIcon(Icons.auto_stories_outlined)),
        findsNothing,
      );
      expect(_inRow(1, find.textContaining('حضر')), findsNothing);
      expect(_inRow(1, find.textContaining('نقطة')), findsNothing);
      expect(_inRow(1, find.byTooltip('الحضور')), findsOneWidget);
      _expectMetricFits(tester, 1, _inRow(1, find.text('90%')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('pages filter shows only the book icon and pages', (
      tester,
    ) async {
      _useTallSurface(tester, size: const Size(360, 1000));
      await _pump(tester, repo);
      await _openStudentsTab(tester);
      await _applyStudentFilter(tester, pages: '10');

      expect(find.byKey(const ValueKey('course-student-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('course-student-2')), findsNothing);
      expect(find.byKey(const ValueKey('course-student-3')), findsNothing);

      expect(_inRow(1, find.byIcon(Icons.menu_book_outlined)), findsOneWidget);
      expect(_inRow(1, find.text('12')), findsOneWidget);
      expect(_inRow(1, find.byIcon(Icons.star_rounded)), findsNothing);
      expect(_inRow(1, find.byIcon(Icons.percent_rounded)), findsNothing);
      expect(
        _inRow(1, find.byIcon(Icons.auto_stories_outlined)),
        findsNothing,
      );
      expect(_inRow(1, find.textContaining('صفحة')), findsNothing);
      expect(_inRow(1, find.textContaining('نقطة')), findsNothing);
      expect(_inRow(1, find.byTooltip('الصفحات')), findsOneWidget);
      _expectMetricFits(tester, 1, _inRow(1, find.text('12')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('juz filter shows only the juz icon and count', (
      tester,
    ) async {
      _useTallSurface(tester, size: const Size(360, 1000));
      await _pump(tester, repo);
      await _openStudentsTab(tester);
      await _applyStudentFilter(tester, juz: '2');

      expect(find.byKey(const ValueKey('course-student-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('course-student-2')), findsNothing);
      expect(find.byKey(const ValueKey('course-student-3')), findsNothing);

      expect(
        _inRow(1, find.byIcon(Icons.auto_stories_outlined)),
        findsOneWidget,
      );
      expect(_inRow(1, find.text('2')), findsOneWidget);
      expect(_inRow(1, find.byIcon(Icons.star_rounded)), findsNothing);
      expect(_inRow(1, find.byIcon(Icons.percent_rounded)), findsNothing);
      expect(_inRow(1, find.byIcon(Icons.menu_book_outlined)), findsNothing);
      expect(_inRow(1, find.textContaining('جزء')), findsNothing);
      expect(_inRow(1, find.textContaining('نقطة')), findsNothing);
      expect(_inRow(1, find.byTooltip('الأجزاء')), findsOneWidget);
      _expectMetricFits(tester, 1, _inRow(1, find.text('2')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('multiple filters show every metric within two lines', (
      tester,
    ) async {
      _useTallSurface(tester, size: const Size(360, 1000));
      await _pump(tester, repo);
      await _openStudentsTab(tester);
      await _applyStudentFilter(
        tester,
        points: '10',
        attendance: '40',
        pages: '5',
        juz: '1',
      );

      expect(find.byKey(const ValueKey('course-student-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('course-student-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('course-student-3')), findsNothing);

      for (final (id, values) in [
        (1, ['30', '90%', '12', '2']),
        (2, ['20', '50%', '8', '1']),
      ]) {
        expect(_inRow(id, find.byIcon(Icons.star_rounded)), findsOneWidget);
        expect(_inRow(id, find.byIcon(Icons.percent_rounded)), findsOneWidget);
        expect(
          _inRow(id, find.byIcon(Icons.menu_book_outlined)),
          findsOneWidget,
        );
        expect(
          _inRow(id, find.byIcon(Icons.auto_stories_outlined)),
          findsOneWidget,
        );
        expect(_inRow(id, find.byTooltip('النقاط')), findsOneWidget);
        expect(_inRow(id, find.byTooltip('الحضور')), findsOneWidget);
        expect(_inRow(id, find.byTooltip('الصفحات')), findsOneWidget);
        expect(_inRow(id, find.byTooltip('الأجزاء')), findsOneWidget);
        expect(_inRow(id, find.textContaining('نقطة')), findsNothing);
        expect(_inRow(id, find.textContaining('حضر')), findsNothing);
        final lines = <int>{};
        for (final value in values) {
          final metric = _inRow(id, find.text(value));
          _expectMetricFits(tester, id, metric);
          lines.add(tester.getTopLeft(metric).dy.round());
        }
        expect(lines.length, lessThanOrEqualTo(2));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('clearing the info filter restores the default meta', (
      tester,
    ) async {
      _useTallSurface(tester, size: const Size(360, 1000));
      await _pump(tester, repo);
      await _openStudentsTab(tester);
      await _applyStudentFilter(tester, pages: '10');

      expect(_inRow(1, find.text('12')), findsOneWidget);
      expect(find.textContaining('12 صفحة'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey('course-filter-chip-pages')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('course-student-3')), findsOneWidget);
      expect(find.textContaining('12 صفحة'), findsWidgets);
      expect(find.textContaining('نقطة'), findsWidgets);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('filtered metrics expose an Arabic semantics label', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      _useTallSurface(tester, size: const Size(360, 1000));
      await _pump(tester, repo);
      await _openStudentsTab(tester);
      await _applyStudentFilter(tester, pages: '10');

      expect(find.bySemanticsLabel('الصفحات 12'), findsOneWidget);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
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
