import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/student/data/student_local_repository.dart';
import 'package:raqim/features/student/presentation/screens/quran_screen.dart';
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
  // Each test builds its own in-memory StudentDatabase (expected in tests).
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('QuranScreen uses the b4-quran cover (character, dock, sheet)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = await _repo();
    await tester.pumpWidget(_wrap(repo, const QuranScreen()));
    await tester.pumpAndSettle();

    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.readStand);
    expect(character.width, 146);
    expect(
      tester
          .widget<RaqimCoverScaffold>(find.byType(RaqimCoverScaffold))
          .coverHeight,
      308,
    );
    expect(find.byType(StudentDock), findsOneWidget);
    expect(find.text('خريطة الحفظ'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.textContaining('صفحة محفوظة'), findsNothing);
    expect(find.textContaining('أجزاء مختبرة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'QuranScreen cover never overflows at 320px with text scale 1.3',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = await _repo();

      const cases = <({Size size, double scale})>[
        (size: Size(320, 640), scale: 1.3),
        (size: Size(390, 844), scale: 1.3),
        (size: Size(320, 640), scale: 1.0),
        (size: Size(844, 390), scale: 1.3),
      ];
      for (final c in cases) {
        tester.view.physicalSize = c.size;
        await tester.pumpWidget(
          _wrap(
            repo,
            const QuranScreen(),
            textScaler: TextScaler.linear(c.scale),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'QuranScreen @ ${c.size.width}x${c.size.height} x${c.scale}',
        );
        expect(find.byType(RaqimCoverCharacter), findsOneWidget);
        expect(find.text('القرآن الكريم'), findsOneWidget);
        // Landscape (dense) viewports only build the lazily-cached slivers near
        // the fold, so the sheet header is asserted on portrait sizes.
        if (c.size.height >= 600) {
          expect(find.text('خريطة الحفظ'), findsOneWidget);
        }
      }
    },
  );
}
