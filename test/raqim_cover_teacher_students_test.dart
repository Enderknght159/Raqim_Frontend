import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/widgets/student_selection.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/teacher/presentation/screens/teacher_students_screen.dart';
import 'package:raqim/features/teacher/presentation/teacher_navigation.dart';
import 'package:raqim/shared/mode_switcher.dart';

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
      builder: (context, widget) {
        final scaled = textScaler == null
            ? widget!
            : MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                child: widget!,
              );
        return Directionality(textDirection: TextDirection.rtl, child: scaled);
      },
      home: child,
    ),
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('TeacherStudentsScreen uses the c3 cover, character and dock', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repo = await _repo();

    await tester.pumpWidget(_wrap(repo, const TeacherStudentsScreen()));
    await tester.pumpAndSettle();

    final scaffoldFinder = find.byType(RaqimCoverScaffold);
    expect(scaffoldFinder, findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(scaffoldFinder);
    expect(scaffold.coverHeight, 306);
    expect(scaffold.backdrop, RaqimBackdropVariant.green);
    expect(scaffold.title, 'طلابي');
    // Mode switcher leads the bar actions; the existing actions stay.
    expect(scaffold.actions, hasLength(3));
    expect(scaffold.actions.first, isA<ModeSwitcher>());

    // Single cover character: wave-book in the start lane (134, bottom 30).
    final coverCharacters = tester
        .widgetList<RaqimCoverCharacter>(find.byType(RaqimCoverCharacter))
        .toList();
    expect(coverCharacters, hasLength(1));
    final coverCharacter = coverCharacters.single;
    expect(coverCharacter.pose, RaqimPose.waveBook);
    expect(coverCharacter.motion, RaqimCharacterMotion.bob);
    expect(coverCharacter.atEnd, isFalse);
    expect(coverCharacter.size, RaqimCoverCharSize.md);
    expect(coverCharacter.width, 134);
    expect(coverCharacter.bottom, 30);

    // Greeting: ONE meta line (`team: count · team: count`), reserving the
    // wave-book lane. No kicker, sub or chips.
    final hello = tester.widget<RaqimCoverHello>(
      find.byType(RaqimCoverHello),
    );
    expect(hello.endReserve, 134);
    expect(hello.kicker, isNull);
    expect(hello.title, 'طلابي');
    expect(hello.subtitle, isNotNull);
    expect(
      hello.subtitle,
      matches(RegExp(r'^\S.*: \d+( · \S.*: \d+)?$')),
    );

    final dock = tester.widget<TeacherDock>(find.byType(TeacherDock));
    expect(dock.selectedIndex, 1);

    expect(find.text('طلابي'), findsWidgets);
    expect(find.text('طلاب حلقتيك'), findsNothing);
    expect(find.textContaining('لكل طالب ملفه الكامل'), findsNothing);
    expect(find.byType(RaqimCoverChip), findsNothing);
    expect(find.text('ابحث بالاسم أو المعرّف أو الباركود'), findsOneWidget);
    expect(find.text('أبجديًا'), findsOneWidget);
    expect(find.byKey(const Key('teacher-select-toggle')), findsOneWidget);
    expect(find.textContaining('طالبًا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'TeacherStudentsScreen no-results empty state shows the think character',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final repo = await _repo();

      await tester.pumpWidget(_wrap(repo, const TeacherStudentsScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'لا يوجد طالب بهذا الاسم',
      );
      await tester.pumpAndSettle();

      expect(find.text('لا طالب بهذا الاسم'), findsOneWidget);
      expect(
        find.text('جرّب كتابة جزء من الاسم أو رقم الطالب.'),
        findsOneWidget,
      );
      final characters = tester
          .widgetList<RaqimCoverCharacter>(find.byType(RaqimCoverCharacter))
          .toList();
      expect(
        characters.where(
          (c) =>
              c.pose == RaqimPose.waveBook &&
              c.motion == RaqimCharacterMotion.bob,
        ),
        hasLength(1),
      );
      final think = characters.singleWhere((c) => c.pose == RaqimPose.think);
      expect(think.motion, RaqimCharacterMotion.bob);
      expect(think.atEnd, isTrue);
      expect(think.size, RaqimCoverCharSize.sm);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TeacherStudentsScreen does not overflow at 320px with text scale 1.3',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final repo = await _repo();

      await tester.pumpWidget(
        _wrap(
          repo,
          const TeacherStudentsScreen(),
          textScaler: const TextScaler.linear(1.3),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
      expect(find.byType(TeacherDock), findsOneWidget);
      final coverCharacter = tester.widget<RaqimCoverCharacter>(
        find.byType(RaqimCoverCharacter),
      );
      expect(coverCharacter.pose, RaqimPose.waveBook);

      // Selection mode fits at 320px + 1.3 (scroll the toggle clear of the
      // floating dock first).
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -180));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('teacher-select-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('0 محدد'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(StudentSelectionHeader.closeKey));
      await tester.pumpAndSettle();

      // The no-results empty state fits too.
      await tester.enterText(find.byType(TextField).first, 'لا يوجد');
      await tester.pumpAndSettle();
      expect(find.text('لا طالب بهذا الاسم'), findsOneWidget);
      expect(
        tester
            .widgetList<RaqimCoverCharacter>(find.byType(RaqimCoverCharacter))
            .where((c) => c.pose == RaqimPose.think),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
