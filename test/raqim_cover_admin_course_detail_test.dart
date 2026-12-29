import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/domain/student_filters.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_course_detail_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/course_metrics_panel.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

/// Deterministic course repository for the d2 cover test.
class _CourseRepo extends AdminLocalRepository {
  _CourseRepo(super._database);

  static final summary = AdminCourseSummary(
    id: 1,
    name: 'دورة القرآن المكثفة',
    startDate: DateTime(2026, 1, 1),
    endDate: DateTime(2026, 12, 31),
    isActive: true,
    sessionsCount: 12,
    studentsCount: 3,
    lastSessionPresent: 2,
    lastSessionTotal: 3,
    attendancePercent: 90,
    series: const [100.0, 80.0, 90.0],
  );

  @override
  Future<List<AdminCourseSummary>> courseBriefs() async => [summary];

  @override
  Future<AdminCourseSummary?> courseSummary(
    int courseId, {
    bool withSeries = true,
    AdminCourseSummary? base,
  }) async => summary;

  @override
  Future<List<AdminSessionRow>> courseSessions(int courseId) async => [
    AdminSessionRow(
      id: 1,
      index: 1,
      date: DateTime(2026, 1, 2),
      present: 2,
      total: 3,
    ),
    AdminSessionRow(
      id: 2,
      index: 2,
      date: DateTime(2026, 1, 9),
      present: 3,
      total: 3,
    ),
  ];

  @override
  Future<List<AdminContentItem>> courseExams(int courseId) async => const [
    AdminContentItem(
      id: 5,
      name: 'القرآن الكريم',
      subtitle: '2026-01-10 · اختبار نهائي · 100 درجة · 10 نقطة',
    ),
  ];

  @override
  Future<List<AdminCertificateRow>> courseCertificates(int courseId) async => [
    AdminCertificateRow(
      id: 1,
      studentId: 1,
      studentName: 'زيد',
      courseId: 1,
      startJuz: 30,
      endJuz: 30,
      mark: 95,
      byHeart: true,
      date: DateTime(2026, 2, 1),
    ),
  ];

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
    return PagedResult<AdminCourseStudentRow>(
      items: const [
        AdminCourseStudentRow(
          student: AdminStudentRow(
            id: 1,
            name: 'زيد',
            teamNames: '',
            yearOfBirth: 2010,
          ),
          rank: 1,
          points: 30,
          attendedSessions: 9,
          sessionsCount: 10,
          attendancePercent: 90,
          memorizedPages: 12,
          testedJuz: 2,
        ),
        AdminCourseStudentRow(
          student: AdminStudentRow(
            id: 2,
            name: 'أحمد',
            teamNames: '',
            yearOfBirth: 2011,
          ),
          rank: 2,
          points: 20,
          attendedSessions: 5,
          sessionsCount: 10,
          attendancePercent: 50,
          memorizedPages: 8,
          testedJuz: 1,
        ),
        AdminCourseStudentRow(
          student: AdminStudentRow(
            id: 3,
            name: 'بلال',
            teamNames: '',
            yearOfBirth: 2012,
          ),
          rank: 3,
          points: 0,
          attendedSessions: 0,
          sessionsCount: 10,
          attendancePercent: 0,
          memorizedPages: 0,
          testedJuz: 0,
        ),
      ],
      page: 1,
      hasMore: false,
      total: 3,
    );
  }
}

Future<_CourseRepo> _repo() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return _CourseRepo(db);
}

Widget _wrap(
  AdminLocalRepository repo,
  Widget child, {
  TextScaler? textScaler,
}) {
  return AdminRepositoryScope(
    repository: repo,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) {
        Widget result = child ?? const SizedBox.shrink();
        if (textScaler != null) {
          result = MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: result,
          );
        }
        return Directionality(textDirection: TextDirection.rtl, child: result);
      },
      home: child,
    ),
  );
}

void _useSurface(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(ScreenCache.instance.clear);
  tearDown(ScreenCache.instance.clear);

  testWidgets('course detail uses the d2 cover (324/deep) and clipboard char', (
    tester,
  ) async {
    _useSurface(tester, const Size(390, 900));
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(repo, const AdminCourseDetailScreen(courseId: 1)),
    );
    await tester.pumpAndSettle();

    final frame = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(frame.coverHeight, 324);
    expect(frame.backdrop, RaqimBackdropVariant.deep);
    expect(frame.showBack, isTrue);
    expect(frame.title, 'دورة القرآن المكثفة');
    expect(frame.subtitle, 'صفحة الدورة');
    expect(frame.onRefresh, isNotNull);
    expect(frame.actions, hasLength(3));

    // Floating bar: back button + staff actions (edit, bell, avatar).
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('تعديل الدورة'), findsOneWidget);
    expect(find.byTooltip('الإشعارات'), findsOneWidget);
    expect(find.byTooltip('حسابي'), findsOneWidget);

    // Cover character: clipboard, bob + slow, start side (not atEnd).
    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.clipboard);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.slow, isTrue);
    expect(character.atEnd, isFalse);
    expect(character.width, 104);
    expect(character.left, 10);
    expect(character.bottom, 34);

    // Cover content from the loaded summary: title + LTR date range only.
    expect(find.text('دورة القرآن المكثفة'), findsWidgets);
    expect(find.text('2026-01-01 ← 2026-12-31'), findsOneWidget);
    expect(find.text('نشطة · 12 جلسة'), findsNothing);
    expect(find.text('3 طالبًا'), findsNothing);
    expect(find.text('حضور 90%'), findsNothing);

    // Sheet header: the three prototype stat tiles, action row, tabs.
    expect(find.text('حضور اليوم'), findsOneWidget);
    expect(find.text('جلسة'), findsWidgets);
    expect(find.text('متوسط الحضور'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('/3'), findsOneWidget);
    expect(find.text('90'), findsOneWidget);
    expect(find.text('إنشاء جلسة اليوم'), findsOneWidget);
    expect(find.byTooltip('باركود الطلاب'), findsOneWidget);
    expect(find.byKey(const Key('course-messages-action')), findsOneWidget);
    expect(find.byType(CourseMetricsPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tabs expose the five prototype sections', (tester) async {
    _useSurface(tester, const Size(390, 900));
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(repo, const AdminCourseDetailScreen(courseId: 1)),
    );
    await tester.pumpAndSettle();

    for (final key in const [
      'sessions',
      'students',
      'exams',
      'certs',
      'more',
    ]) {
      expect(find.byKey(ValueKey<String>('course-tab-$key')), findsOneWidget);
    }
    expect(find.text('الطلاب'), findsOneWidget);
    expect(find.text('الامتحانات'), findsOneWidget);
    expect(find.text('الشهادات'), findsOneWidget);
    expect(find.text('المزيد'), findsOneWidget);

    // Sessions (default): rows + the «لا يوجد إغلاق جلسة» note.
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('لا يوجد «إغلاق جلسة»'), findsOneWidget);

    // Students.
    await tester.tap(
      find.byKey(const ValueKey<String>('course-tab-students')),
    );
    await tester.pumpAndSettle();
    expect(find.text('الطلاب (3)'), findsOneWidget);
    expect(find.text('زيد'), findsOneWidget);
    expect(find.text('بلال'), findsOneWidget);
    expect(find.byKey(const Key('course-selection-start')), findsOneWidget);

    // Exams.
    await tester.tap(find.byKey(const ValueKey<String>('course-tab-exams')));
    await tester.pumpAndSettle();
    expect(find.text('إضافة امتحان'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsOneWidget);

    // Certificates.
    await tester.tap(find.byKey(const ValueKey<String>('course-tab-certs')));
    await tester.pumpAndSettle();
    expect(find.text('إضافة شهادة قرآن'), findsOneWidget);
    expect(find.text('95/100'), findsOneWidget);
    expect(find.text('عن ظهر قلب'), findsOneWidget);

    // More: course messages + barcode cards.
    await tester.tap(find.byKey(const ValueKey<String>('course-tab-more')));
    await tester.pumpAndSettle();
    expect(find.text('رسائل الدورة وواتساب'), findsOneWidget);
    expect(find.text('فتح مركز الرسائل'), findsOneWidget);
    expect(find.text('باركود الطلاب'), findsWidgets);
    expect(find.text('طباعة الباركودات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('course detail does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    _useSurface(tester, const Size(320, 640));
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminCourseDetailScreen(courseId: 1),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'd2 sessions');

    for (final key in const ['students', 'exams', 'certs', 'more']) {
      await tester.tap(find.byKey(ValueKey<String>('course-tab-$key')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'd2 tab $key');
    }
  });
}
