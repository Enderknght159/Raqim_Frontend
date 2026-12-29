import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/student/data/student_local_repository.dart';
import 'package:raqim/features/student/presentation/screens/my_courses_screen.dart';
import 'package:raqim/features/student/presentation/student_navigation.dart';
import 'package:raqim/features/student/presentation/student_shell.dart';

Future<StudentLocalRepository> _repo() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return StudentLocalRepository(db);
}

Widget _wrap(
  StudentLocalRepository repo,
  Widget child, {
  TextScaler? textScaler,
}) {
  return StudentRepositoryScope(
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

  testWidgets('MyCoursesScreen uses the b1 cover, character and dock', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repo = await _repo();

    await tester.pumpWidget(_wrap(repo, const MyCoursesScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.readRug);
    expect(character.width, 148);
    expect(
      tester
          .widget<RaqimCoverScaffold>(find.byType(RaqimCoverScaffold))
          .coverHeight,
      298,
    );
    expect(find.byType(StudentDock), findsOneWidget);
    expect(find.text('دوراتي'), findsWidgets);
    expect(find.text('مرتبة بآخر تحديث'), findsOneWidget);
    expect(find.textContaining('دورات نشطة'), findsWidgets);
    // The note sits below the lazily built grid; scroll the sheet to it.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.textContaining('أرقامك محسوبة من سجلاتك'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'MyCoursesScreen does not overflow at 320px with text scale 1.3',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final repo = await _repo();

      await tester.pumpWidget(
        _wrap(
          repo,
          const MyCoursesScreen(),
          textScaler: const TextScaler.linear(1.3),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimCoverCharacter), findsOneWidget);
    },
  );
}
