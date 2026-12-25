import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/search_picker_field.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_content_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_exam_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/content_assets_section.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

Future<StudentDatabase> _seedDb() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return db;
}

Widget _wrap(AdminRepository repo, Widget child) => AdminRepositoryScope(
  repository: repo,
  child: MaterialApp(theme: AppTheme.light(), home: child),
);

Future<AdminLocalRepository> _repoWithLevels(StudentDatabase db) async {
  final repo = AdminLocalRepository(db);
  await repo.addLevel('المستوى الأول', order: 1, note: 'ملاحظة المستوى');
  await repo.addLevel('المستوى الثاني', order: 2);
  final levels = await repo.levels();
  final first = levels.firstWhere((l) => l.name == 'المستوى الأول');
  final second = levels.firstWhere((l) => l.name == 'المستوى الثاني');
  await repo.updateSubject(1, 'القرآن الكريم', 'المصحف', levelId: first.id);
  await repo.updateSubject(2, 'التجويد', 'الجزرية', levelId: first.id);
  await repo.updateSubject(3, 'الحفظ', null, levelId: second.id);
  return repo;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(ScreenCache.instance.clear);

  test('levels repository CRUD keeps subjects and ungroups on delete', () async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = AdminLocalRepository(db);

    expect(await repo.levels(), isEmpty);
    await repo.addLevel('المستوى الثاني', order: 2);
    await repo.addLevel('المستوى الأول', order: 1, note: 'ملاحظة');
    var levels = await repo.levels();
    expect(levels.map((l) => l.name).toList(), [
      'المستوى الأول',
      'المستوى الثاني',
    ]);
    expect(levels.first.order, 1);
    expect(levels.first.note, 'ملاحظة');
    expect(levels.every((l) => l.subjectsCount == 0), isTrue);

    final first = levels.first;
    await repo.updateSubject(1, 'القرآن الكريم', 'المصحف', levelId: first.id);
    levels = await repo.levels();
    expect(levels.first.subjectsCount, 1);
    var subjects = await repo.subjects();
    final linked = subjects.firstWhere((s) => s.id == 1);
    expect(linked.levelId, first.id);
    expect(linked.levelName, 'المستوى الأول');

    await repo.updateLevel(first.id, 'المستوى المعدل', order: 5, note: null);
    levels = await repo.levels();
    final edited = levels.firstWhere((l) => l.id == first.id);
    expect(edited.name, 'المستوى المعدل');
    expect(edited.order, 5);
    expect(edited.note, isNull);

    await repo.deleteLevel(first.id);
    levels = await repo.levels();
    expect(levels.any((l) => l.id == first.id), isFalse);
    subjects = await repo.subjects();
    expect(subjects.length, 4);
    final ungrouped = subjects.firstWhere((s) => s.id == 1);
    expect(ungrouped.levelId, isNull);
    expect(ungrouped.levelName, isNull);
  });

  test('content kind exposes levels for the exams module', () {
    expect(contentAssetKindFromType('levels'), ContentAssetKind.levels);
    expect(ContentAssetKind.levels.module, 'exams');
    expect(ContentAssetKind.levels.label, 'المستويات');
  });

  testWidgets('content tab shows the levels segment and its list', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = await _repoWithLevels(db);

    await tester.pumpWidget(_wrap(repo, const AdminContentScreen()));
    await tester.pumpAndSettle();
    expect(find.text('المستويات'), findsOneWidget);

    await tester.tap(find.text('المستويات'));
    await tester.pumpAndSettle();
    expect(find.text('المستوى الأول'), findsOneWidget);
    expect(find.text('المستوى الثاني'), findsOneWidget);
    expect(find.text('المواد: 2'), findsOneWidget);
    expect(find.text('المواد: 1'), findsOneWidget);
    expect(find.text('ملاحظة المستوى'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('levels section validates, adds and edits a level', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = AdminLocalRepository(db);
    await repo.addLevel('مستوى قديم', order: 4, note: 'قديم');

    await tester.pumpWidget(
      _wrap(
        repo,
        const Scaffold(
          body: ContentAssetsSection(kind: ContentAssetKind.levels),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('مستوى قديم'), findsOneWidget);
    expect(find.text('المواد: 0'), findsOneWidget);
    expect(find.text('قديم'), findsOneWidget);

    // Add: empty name is rejected with an Arabic message.
    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();
    expect(find.text('مستوى جديد'), findsOneWidget);
    await tester.tap(find.text('إضافة').last);
    await tester.pumpAndSettle();
    expect(find.text('اسم المستوى مطلوب'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'مستوى جديد');
    await tester.enterText(find.byType(TextField).at(1), '2');
    await tester.enterText(find.byType(TextField).at(2), 'ملاحظة جديدة');
    await tester.tap(find.text('إضافة').last);
    await tester.pumpAndSettle();
    expect(find.text('مستوى جديد'), findsOneWidget);
    expect(find.text('ملاحظة جديدة'), findsOneWidget);

    var levels = await repo.levels();
    expect(levels.map((l) => l.name), contains('مستوى جديد'));
    expect(levels.map((l) => l.name).toList().first, 'مستوى جديد');

    // Edit through the card tap.
    final old = levels.firstWhere((l) => l.name == 'مستوى قديم');
    await tester.tap(find.byKey(ValueKey('level-card-${old.id}')));
    await tester.pumpAndSettle();
    expect(find.text('تعديل المستوى'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'مستوى معدل');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('مستوى معدل'), findsOneWidget);
    levels = await repo.levels();
    expect(levels.any((l) => l.name == 'مستوى معدل'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting a level warns that its subjects become ungrouped', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = await _repoWithLevels(db);
    final levels = await repo.levels();
    final first = levels.firstWhere((l) => l.name == 'المستوى الأول');

    await tester.pumpWidget(
      _wrap(
        repo,
        const Scaffold(
          body: ContentAssetsSection(kind: ContentAssetKind.levels),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byKey(ValueKey('level-card-${first.id}')),
        matching: find.byIcon(Icons.delete_outline),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('ستصبح مواد هذا المستوى بدون مستوى'),
      findsOneWidget,
    );
    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();

    expect(find.text('المستوى الأول'), findsNothing);
    final remaining = await repo.levels();
    expect(remaining.any((l) => l.id == first.id), isFalse);
    final subjects = await repo.subjects();
    expect(subjects.length, 4);
    expect(subjects.firstWhere((s) => s.id == 1).levelId, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('subjects group under level headers with counts and filters', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = await _repoWithLevels(db);

    await tester.pumpWidget(
      _wrap(
        repo,
        const Scaffold(
          body: ContentAssetsSection(kind: ContentAssetKind.subject),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('المستوى الأول · 2'), findsOneWidget);
    expect(find.text('المستوى الثاني · 1'), findsOneWidget);
    expect(find.text('بدون مستوى · 1'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.text('التجويد'), findsOneWidget);
    expect(find.text('الحفظ'), findsOneWidget);
    expect(find.text('الفقه'), findsOneWidget);
    expect(find.text('المستوى: المستوى الأول'), findsNWidgets(2));

    // Filter by a level.
    await tester.tap(find.text('المستوى الأول'));
    await tester.pumpAndSettle();
    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.text('الفقه'), findsNothing);
    expect(find.text('الحفظ'), findsNothing);

    // Filter ungrouped only.
    await tester.tap(find.text('بدون مستوى'));
    await tester.pumpAndSettle();
    expect(find.text('الفقه'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsNothing);
    expect(find.text('بدون مستوى · 1'), findsOneWidget);

    // Back to all.
    await tester.tap(find.text('الكل'));
    await tester.pumpAndSettle();
    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.text('الفقه'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('subjects stay flat when no levels exist', (tester) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = AdminLocalRepository(db);

    await tester.pumpWidget(
      _wrap(
        repo,
        const Scaffold(
          body: ContentAssetsSection(kind: ContentAssetKind.subject),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.text('الفقه'), findsOneWidget);
    expect(find.text('الكل'), findsNothing);
    expect(find.textContaining('بدون مستوى'), findsNothing);
    expect(find.textContaining('المستوى:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('subject sheet adds a subject with and without a level', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = AdminLocalRepository(db);
    await repo.addLevel('المستوى الأول', order: 1);
    final level = (await repo.levels()).first;

    await tester.pumpWidget(
      _wrap(
        repo,
        const Scaffold(
          body: ContentAssetsSection(kind: ContentAssetKind.subject),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Add without a level (default «بدون مستوى»).
    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();
    expect(find.text('مادة جديدة'), findsOneWidget);
    expect(find.text('المستوى (اختياري)'), findsOneWidget);
    expect(find.text('بدون مستوى'), findsWidgets);
    await tester.enterText(find.byType(TextField).at(0), 'مادة بلا مستوى');
    await tester.tap(find.text('إضافة').last);
    await tester.pumpAndSettle();
    var subjects = await repo.subjects();
    final ungrouped = subjects.firstWhere((s) => s.name == 'مادة بلا مستوى');
    expect(ungrouped.levelId, isNull);

    // Add with a level picked from the dropdown.
    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'مادة بمستوى');
    await tester.tap(find.byKey(const Key('subject-level-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المستوى الأول').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة').last);
    await tester.pumpAndSettle();
    subjects = await repo.subjects();
    final grouped = subjects.firstWhere((s) => s.name == 'مادة بمستوى');
    expect(grouped.levelId, level.id);
    expect(find.text('المستوى: المستوى الأول'), findsOneWidget);
    expect(find.text('بدون مستوى · 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('exam picker groups subjects and labels them by level', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = await _repoWithLevels(db);

    await tester.pumpWidget(
      _wrap(repo, const AdminExamScreen(courseId: 1, examId: 500)),
    );
    await tester.pumpAndSettle();

    final picker = find.byKey(const Key('exam-subject-picker'));
    await tester.ensureVisible(picker);
    await tester.pumpAndSettle();
    expect(find.text('المستوى الأول · القرآن الكريم'), findsOneWidget);
    expect(find.byType(SearchPickerField<String>), findsNothing);

    await tester.tap(picker);
    await tester.pumpAndSettle();
    expect(find.text('بحث في اختر المادة'), findsOneWidget);
    expect(find.text('المستوى الأول'), findsOneWidget);
    expect(find.text('المستوى الأول · القرآن الكريم'), findsWidgets);
    expect(find.text('المستوى الأول · التجويد'), findsOneWidget);
    expect(find.text('المستوى الثاني · الحفظ'), findsOneWidget);
    expect(find.text('بدون مستوى'), findsOneWidget);
    expect(find.text('الفقه'), findsOneWidget);

    // Search narrows both by subject and level name.
    await tester.enterText(find.byType(TextField).last, 'التجويد');
    await tester.pumpAndSettle();
    expect(find.text('المستوى الأول · التجويد'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('exam-subject-option-القرآن الكريم')),
      findsNothing,
    );

    await tester.tap(find.text('المستوى الأول · التجويد'));
    await tester.pumpAndSettle();
    expect(find.text('المستوى الأول · التجويد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('exam picker stays flat when subjects have no levels', (
    tester,
  ) async {
    final db = await _seedDb();
    addTearDown(db.close);
    final repo = AdminLocalRepository(db);

    await tester.pumpWidget(
      _wrap(repo, const AdminExamScreen(courseId: 1, examId: 500)),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.byType(SearchPickerField<String>), findsOneWidget);
    expect(find.byKey(const Key('exam-subject-picker')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
