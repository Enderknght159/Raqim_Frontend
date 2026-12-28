import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/utils/numeral_utils.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_content_screen.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

Future<AdminLocalRepository> _repo() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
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

  testWidgets('AdminContentScreen uses the d7 cover, character and dock', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repo = await _repo();

    await tester.pumpWidget(_wrap(repo, const AdminContentScreen()));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 258);
    expect(scaffold.backdrop, RaqimBackdropVariant.green);
    expect(scaffold.title, 'المحتوى');

    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.readStand);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.slow, isTrue);

    final hello = tester.widget<RaqimCoverHello>(find.byType(RaqimCoverHello));
    expect(hello.kicker, 'متون · مواد · مستويات');
    expect(hello.title, 'المحتوى العلمي');
    expect(hello.highlight, 'العلمي');
    expect(
      hello.subtitle,
      'ابنِ مناهج مسجدك: المتون بنقاط أبياتها، المواد بكتبها ومستوياتها.',
    );

    // Per-family count chips reflect the loaded data.
    final matns = await repo.matns();
    final subjects = await repo.subjects();
    final levels = await repo.levels();
    expect(find.text('${formatNumber(matns.length)} متون'), findsOneWidget);
    expect(find.text('${formatNumber(subjects.length)} مواد'), findsOneWidget);
    expect(
      find.text('${formatNumber(levels.length)} مستويات'),
      findsOneWidget,
    );

    // Compact shell: floating staff dock on /admin/content.
    expect(find.byType(AdminDock), findsOneWidget);
    expect(
      tester.widget<AdminDock>(find.byType(AdminDock)).selectedPath,
      '/admin/content',
    );

    // Family tabs and the shared content section stay intact.
    expect(find.text('المتون'), findsWidgets);
    expect(find.text('المواد'), findsOneWidget);
    expect(find.text('المستويات'), findsOneWidget);
    expect(find.text('الأربعين النووية'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switching to المواد loads subjects (from the prefetched cache).
    await tester.tap(find.text('المواد'));
    await tester.pumpAndSettle();
    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.text('الأربعين النووية'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminContentScreen omits the dock on wide layouts', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 800);
    addTearDown(tester.view.reset);
    final repo = await _repo();

    await tester.pumpWidget(_wrap(repo, const AdminContentScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(AdminDock), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'AdminContentScreen does not overflow at 320px with text scale 1.3',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final repo = await _repo();

      await tester.pumpWidget(
        _wrap(
          repo,
          const AdminContentScreen(),
          textScaler: const TextScaler.linear(1.3),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimCoverCharacter), findsOneWidget);
      expect(find.byType(AdminDock), findsOneWidget);

      await tester.tap(find.text('المواد'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('القرآن الكريم'), findsOneWidget);
    },
  );
}
