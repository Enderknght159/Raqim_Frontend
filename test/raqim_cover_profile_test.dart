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
import 'package:raqim/features/student/presentation/screens/profile_screen.dart';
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

  testWidgets('ProfileScreen uses the b7 cover, think character and dock', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repo = await _repo();
    await tester.pumpWidget(_wrap(repo, const ProfileScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.think);
    expect(character.motion, RaqimCharacterMotion.sway);
    expect(character.slow, isTrue);
    expect(character.width, 94);
    expect(character.bottom, 32);
    expect(
      tester
          .widget<RaqimCoverScaffold>(find.byType(RaqimCoverScaffold))
          .coverHeight,
      298,
    );
    expect(find.textContaining('آخر ظهور'), findsOneWidget);
    expect(find.byType(StudentDock), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ProfileScreen does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(
        repo,
        const ProfileScreen(),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);
  });
}
