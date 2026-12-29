import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_count_up.dart';
import 'package:raqim/core/widgets/raqim_fab.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/teacher/presentation/screens/teacher_today_screen.dart';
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
    'TeacherTodayScreen uses the c1 cover, clipboard character, FAB and dock',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final repo = await _repo();

      await tester.pumpWidget(_wrap(repo, const TeacherTodayScreen()));
      await tester.pumpAndSettle();

      final scaffold = tester.widget<RaqimCoverScaffold>(
        find.byType(RaqimCoverScaffold),
      );
      expect(scaffold.coverHeight, 306);
      expect(scaffold.backdrop, RaqimBackdropVariant.green);
      expect(scaffold.title, 'اليوم');
      // Mode switcher leads the bar actions; the account controls stay.
      expect(scaffold.actions, hasLength(3));
      expect(scaffold.actions.first, isA<ModeSwitcher>());
      expect(find.byType(RaqimBarButton), findsOneWidget);
      expect(find.byType(RaqimBarAvatar), findsOneWidget);

      // One character: the start-lane clipboard (142, bottom 30). No think.
      final characters = tester
          .widgetList<RaqimCoverCharacter>(find.byType(RaqimCoverCharacter))
          .toList();
      expect(characters, hasLength(1));
      final clipboard = characters.single;
      expect(clipboard.pose, RaqimPose.clipboard);
      expect(clipboard.motion, RaqimCharacterMotion.bob);
      expect(clipboard.width, 142);
      expect(clipboard.bottom, 30);
      expect(clipboard.atEnd, isFalse);

      // Greeting: ONE meta line, reserving the clipboard lane. No kicker,
      // chips or second line.
      final hello = tester.widget<RaqimCoverHello>(
        find.byType(RaqimCoverHello),
      );
      expect(hello.endReserve, 142);
      expect(hello.kicker, isNull);
      expect(hello.title, contains('أهلًا يا أستاذ'));
      expect(hello.subtitle, contains('طالبًا'));
      expect(find.byType(RaqimCoverChip), findsNothing);
      expect(find.textContaining('جلسة اليوم جاهزة'), findsNothing);
      expect(find.byType(RaqimCoverBadge), findsNothing);

      expect(find.byType(TeacherDock), findsOneWidget);
      final dock = tester.widget<TeacherDock>(find.byType(TeacherDock));
      expect(dock.selectedIndex, 0);
      expect(find.byType(RaqimFab), findsOneWidget);

      expect(find.text('اليوم'), findsWidgets);
      expect(find.textContaining('طالبًا'), findsWidgets);
      expect(find.text('ابدأ باختيار الدورة والجلسة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TeacherTodayScreen keeps the frame when a session is selected',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final repo = await _repo();

      await tester.pumpWidget(_wrap(repo, const TeacherTodayScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('الدورة أولًا، ثم الجلسة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('دورة الحفظ الصيفية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الجلسة 14'));
      await tester.pumpAndSettle();

      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
      expect(find.byType(TeacherDock), findsOneWidget);
      expect(find.textContaining('الجلسة 14'), findsWidgets);
      expect(find.text('الكل حاضر'), findsOneWidget);
      // The three session stats count up once.
      expect(find.byType(RaqimCountUp), findsNWidgets(3));
      final countUp = tester.widget<RaqimCountUp>(
        find.byType(RaqimCountUp).first,
      );
      expect(countUp.countOnce, isTrue);
      expect(repo, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TeacherTodayScreen does not overflow at 320px with text scale 1.3',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final repo = await _repo();

      await tester.pumpWidget(
        _wrap(
          repo,
          const TeacherTodayScreen(),
          textScaler: const TextScaler.linear(1.3),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
      expect(find.byType(RaqimCoverCharacter), findsOneWidget);
      expect(find.byType(TeacherDock), findsOneWidget);

      await tester.tap(find.text('الدورة أولًا، ثم الجلسة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('دورة الحفظ الصيفية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الجلسة 14'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    },
  );
}
