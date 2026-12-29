import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/student/data/student_local_repository.dart';
import 'package:raqim/features/student/presentation/screens/course_detail_screen.dart';
import 'package:raqim/features/student/presentation/screens/notifications_screen.dart';
import 'package:raqim/features/student/presentation/screens/points_screen.dart';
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

  testWidgets('course detail uses the b2 cover, back button and no dock', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(_wrap(repo, const CourseDetailScreen(courseId: 1)));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(
      tester
          .widget<RaqimCoverScaffold>(find.byType(RaqimCoverScaffold))
          .coverHeight,
      320,
    );
    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.width, 116);
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('الإشعارات'), findsOneWidget);
    expect(find.textContaining('نقطة'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('points screen uses the b3 cover and keeps the breakdown', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(repo, const StudentPointsScreen(courseId: 1)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(
      tester
          .widget<RaqimCoverScaffold>(find.byType(RaqimCoverScaffold))
          .coverHeight,
      284,
    );
    expect(find.text('من أين جاءت نقاطك؟'), findsOneWidget);
    expect(
      find.text('المحصلة للترتيب، والمتاح للشراء للصرف في الأنشطة.'),
      findsNothing,
    );
    expect(find.text('محصلة النقاط'), findsOneWidget);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notifications uses the b8 cover and lists the feed', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(_wrap(repo, const NotificationsScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(
      tester
          .widget<RaqimCoverScaffold>(find.byType(RaqimCoverScaffold))
          .coverHeight,
      260,
    );
    expect(find.text('الإشعارات'), findsWidgets);
    expect(find.textContaining('كل ما جدّ'), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('detail covers do not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final repo = await _repo();
    const screens = <Widget>[
      CourseDetailScreen(courseId: 1),
      StudentPointsScreen(courseId: 1),
      NotificationsScreen(),
    ];
    for (final screen in screens) {
      await tester.pumpWidget(
        _wrap(repo, screen, textScaler: const TextScaler.linear(1.3)),
      );
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: '${screen.runtimeType} at 320x640 x1.3',
      );
    }
  });
}
