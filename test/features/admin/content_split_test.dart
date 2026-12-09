import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_assets_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_content_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/content_assets_section.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

class _CountingRepo extends AdminLocalRepository {
  _CountingRepo(super.db);

  int matnCalls = 0;
  int subjectCalls = 0;

  @override
  Future<List<AdminContentItem>> matns() {
    matnCalls++;
    return super.matns();
  }

  @override
  Future<List<AdminContentItem>> subjects() {
    subjectCalls++;
    return super.subjects();
  }
}

class _EmptyMatnRepo extends _CountingRepo {
  _EmptyMatnRepo(super.db);

  @override
  Future<List<AdminContentItem>> matns() async {
    matnCalls++;
    return const [];
  }
}

Future<StudentDatabase> _seedDb() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return db;
}

Widget _wrap(AdminLocalRepository repo, Widget child) => AdminRepositoryScope(
  repository: repo,
  child: MaterialApp(theme: AppTheme.light(), home: child),
);

Widget _routed(AdminLocalRepository repo, GoRouter router) =>
    AdminRepositoryScope(
      repository: repo,
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(ScreenCache.instance.clear);

  testWidgets('content segments show their own items', (tester) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = _CountingRepo(db);

    await tester.pumpWidget(_wrap(repo, const AdminContentScreen()));
    await tester.pumpAndSettle();
    expect(find.text('الأربعين النووية'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsNothing);

    await tester.tap(find.text('المواد'));
    await tester.pumpAndSettle();
    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.text('الأربعين النووية'), findsNothing);
    expect(find.text('الموزّعات'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching segments reuses the per-type cache', (tester) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = _CountingRepo(db);

    await tester.pumpWidget(_wrap(repo, const AdminContentScreen()));
    await tester.pumpAndSettle();
    expect(repo.matnCalls, 1);

    await tester.tap(find.text('المواد'));
    await tester.pumpAndSettle();
    expect(repo.subjectCalls, 1);

    await tester.tap(find.text('المتون'));
    await tester.pumpAndSettle();
    expect(repo.matnCalls, 1);
    expect(repo.subjectCalls, 1);
  });

  testWidgets(
    'assets route honours ?type, legacy distributable, and bare routes',
    (tester) async {
      final db = await _seedDb();
      addTearDown(db.close);
      final repo = _CountingRepo(db);
      final router = GoRouter(
        initialLocation: '/admin/assets?type=subject',
        routes: [
          GoRoute(
            path: '/admin/assets',
            builder: (context, state) => const AdminAssetsScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(_routed(repo, router));
      await tester.pumpAndSettle();
      expect(find.text('المواد'), findsOneWidget);
      expect(find.text('القرآن الكريم'), findsOneWidget);
      expect(find.text('الأربعين النووية'), findsNothing);

      router.go('/admin/assets?type=distributable');
      await tester.pumpAndSettle();
      expect(find.text('المتون'), findsOneWidget);
      expect(find.text('الأربعين النووية'), findsOneWidget);
      expect(find.text('القرآن الكريم'), findsNothing);

      router.go('/admin/assets');
      await tester.pumpAndSettle();
      expect(find.text('المتون'), findsOneWidget);
      expect(find.text('الأربعين النووية'), findsOneWidget);
    },
  );

  testWidgets('library and tools rows are gone from the content tab', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    await tester.pumpWidget(
      _wrap(_CountingRepo(db), const AdminContentScreen()),
    );
    await tester.pumpAndSettle();
    expect(find.text('مكتبة المحتوى'), findsNothing);
    expect(find.text('أدوات المحتوى'), findsNothing);
  });

  testWidgets('empty content kind shows its own empty state', (tester) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = _EmptyMatnRepo(db);

    await tester.pumpWidget(_wrap(repo, const AdminContentScreen()));
    await tester.pumpAndSettle();
    expect(find.text('لا متون بعد'), findsOneWidget);
    expect(find.text('الأربعين النووية'), findsNothing);
  });

  testWidgets('content segments fit 320px without overflow', (tester) async {
    final db = await _seedDb();
    addTearDown(db.close);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(_CountingRepo(db), const AdminContentScreen()),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('المواد'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('type parameter maps to the matching content kind', () {
    expect(contentAssetKindFromType('matn'), ContentAssetKind.matn);
    expect(contentAssetKindFromType('subject'), ContentAssetKind.subject);
    expect(contentAssetKindFromType('distributable'), isNull);
    expect(contentAssetKindFromType(null), isNull);
    expect(contentAssetKindFromType('unknown'), isNull);
  });
}
