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
import 'package:raqim/core/widgets/raqim_fab.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_courses_screen.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

Future<AdminLocalRepository> _repo() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return AdminLocalRepository(db);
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
      builder: textScaler == null
          ? null
          : (context, widget) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: textScaler),
              child: widget!,
            ),
      home: child,
    ),
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(ScreenCache.instance.clear);
  tearDown(ScreenCache.instance.clear);

  testWidgets(
    'AdminCoursesScreen uses the d1 cover, point character, dock and FAB',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final repo = await _repo();

      await tester.pumpWidget(_wrap(repo, const AdminCoursesScreen()));
      await tester.pumpAndSettle();

      final scaffold = tester.widget<RaqimCoverScaffold>(
        find.byType(RaqimCoverScaffold),
      );
      expect(scaffold.coverHeight, 252);
      expect(scaffold.backdrop, RaqimBackdropVariant.green);
      expect(scaffold.title, 'الدورات');

      final character = tester.widget<RaqimCoverCharacter>(
        find.byType(RaqimCoverCharacter),
      );
      expect(character.pose, RaqimPose.point);
      expect(character.motion, RaqimCharacterMotion.bob);
      expect(character.atEnd, isFalse);

      final dock = tester.widget<AdminDock>(find.byType(AdminDock));
      expect(dock.selectedPath, '/admin/courses');

      expect(find.byType(RaqimFab), findsOneWidget);

      expect(find.text('الدورات'), findsWidgets);
      expect(find.textContaining('أهلًا'), findsOneWidget);
      expect(find.textContaining('نظرة سريعة على المسجد اليوم'), findsOneWidget);
      expect(find.textContaining('دورات نشطة'), findsOneWidget);
      expect(find.text('آخر جلسة مضافة'), findsOneWidget);
      expect(find.text('دورة الحفظ الصيفية'), findsWidgets);

      // The course list and the prototype footnote sit below the fold.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(find.textContaining('جلسة · '), findsWidgets);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1400));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('لا حقول حالة يدوية'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AdminCoursesScreen hides the dock on wide windows', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    final repo = await _repo();

    await tester.pumpWidget(_wrap(repo, const AdminCoursesScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(AdminDock), findsNothing);
    expect(find.byType(RaqimFab), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminCoursesScreen FAB menu opens the new-course sheet', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repo = await _repo();

    await tester.pumpWidget(_wrap(repo, const AdminCoursesScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(RaqimFab));
    await tester.pumpAndSettle();
    expect(find.text('دورة جديدة'), findsOneWidget);
    expect(find.text('طالب جديد'), findsOneWidget);

    await tester.tap(find.text('دورة جديدة'));
    await tester.pumpAndSettle();
    expect(find.text('اسم الدورة'), findsOneWidget);
    expect(find.text('إنشاء'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'AdminCoursesScreen does not overflow at 320px with text scale 1.3',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final repo = await _repo();

      await tester.pumpWidget(
        _wrap(
          repo,
          const AdminCoursesScreen(),
          textScaler: const TextScaler.linear(1.3),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
      expect(find.byType(RaqimCoverCharacter), findsOneWidget);
      expect(find.byType(AdminDock), findsOneWidget);

      await tester.drag(
        find.byType(CustomScrollView),
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.drag(
        find.byType(CustomScrollView),
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    },
  );
}
