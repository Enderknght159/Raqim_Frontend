import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/utils/date_time_utils.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/search_picker_field.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_exam_screen.dart';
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

  testWidgets('exam page uses the d8 cover (320, deep, back) and real data', (
    tester,
  ) async {
    final repo = await _repo();
    final detail = (await repo.examDetail(500))!;
    final date = formatDate(detail.date);
    await tester.pumpWidget(
      _wrap(repo, const AdminExamScreen(courseId: 1, examId: 500)),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 320);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.title, 'امتحان القرآن الكريم');
    expect(scaffold.subtitle, 'شفهي · $date');
    expect(scaffold.actions.length, 2);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('الإشعارات الإدارية'), findsOneWidget);

    // Cover contract: subject title + ONE meta line (grading rule); the
    // exam type/date stay in the bar subtitle and the chips are gone.
    expect(find.text('شفهي · $date'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsWidgets);
    expect(find.text('الدرجة القصوى 50 · درجة النجاح 25'), findsOneWidget);
    expect(find.text('الدرجة القصوى 50 · درجة النجاح 25 · 20 نقطة'), findsNothing);
    expect(find.text('1 تقديمًا'), findsNothing);
    expect(find.text('نجاح 100%'), findsNothing);

    // Stats grid (prototype `pa-grid2` of four `kv` cells).
    expect(find.text('عدد التقديمات'), findsOneWidget);
    expect(find.text('المتوسط'), findsOneWidget);
    expect(find.text('نسبة النجاح'), findsOneWidget);
    expect(find.text('أعلى / أدنى علامة'), findsOneWidget);
    expect(find.text('44.0 / 50'), findsOneWidget);
    expect(find.text('100% (1/1)'), findsOneWidget);
    expect(find.text('44 / 44'), findsOneWidget);

    // Mark distribution card.
    expect(find.text('توزيع العلامات'), findsOneWidget);
    expect(find.text('5 سلال متساوية'), findsOneWidget);
    expect(find.text('0–20%'), findsOneWidget);
    expect(find.text('81–100%'), findsOneWidget);
    expect(find.textContaining('1 في السلة 5'), findsOneWidget);

    // Add/update button, ranked submissions list and points-rule banner.
    expect(find.text('إضافة / تحديث تقديم'), findsOneWidget);
    expect(find.text('التقديمات'), findsOneWidget);
    expect(find.text('1 طالبًا · مرتبة تنازليًا'), findsOneWidget);
    expect(find.text('عبد الرحمن محمود'), findsOneWidget);
    expect(find.text('ناجح · 18 نقطة'), findsOneWidget);
    expect(find.text('44/50'), findsOneWidget);
    expect(find.text('قاعدة النقاط'), findsOneWidget);
    expect(
      find.textContaining('ناجح: round(20 × العلامة ÷ 50)'),
      findsOneWidget,
    );

    // Editor (existing logic kept).
    expect(find.text('بيانات الامتحان'), findsOneWidget);
    expect(find.text('حفظ التعديلات'), findsOneWidget);
    expect(find.byType(SearchPickerField<String>), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty submissions show the prototype empty state', (
    tester,
  ) async {
    final repo = await _repo();
    final subs = await repo.examSubmissions(500);
    await repo.deleteExamSubmission(subs.first.id);

    await tester.pumpWidget(
      _wrap(repo, const AdminExamScreen(courseId: 1, examId: 500)),
    );
    await tester.pumpAndSettle();

    expect(find.text('0 تقديمًا'), findsNothing);
    expect(find.text('نجاح 0%'), findsNothing);
    expect(find.text('0.0 / 50'), findsOneWidget);
    expect(find.text('0% (0/0)'), findsOneWidget);
    expect(find.text('0 / 0'), findsOneWidget);
    expect(find.text('لا تقديمات بعد'), findsOneWidget);
    expect(
      find.textContaining('يُسمح بتقديم واحد لكل طالب'),
      findsOneWidget,
    );
    expect(find.text('إضافة تقديم'), findsOneWidget);
    expect(find.text('ناجح'), findsNothing);
    expect(find.text('راسب'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('add/update button and rows open the submission sheets', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(repo, const AdminExamScreen(courseId: 1, examId: 500)),
    );
    await tester.pumpAndSettle();

    // Align to the middle of the viewport: the floating app bar overlays the
    // top edge, so a plain ensureVisible would park the target behind it.
    final add = find.text('إضافة / تحديث تقديم');
    await Scrollable.ensureVisible(tester.element(add), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('حفظ التقديم'), findsOneWidget);
    expect(find.text('اختر الطالب'), findsOneWidget);
    Navigator.of(tester.element(find.text('حفظ التقديم'))).pop();
    await tester.pumpAndSettle();

    final row = find.text('ناجح · 18 نقطة');
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('حذف التقديم'), findsOneWidget);
    Navigator.of(tester.element(find.text('حذف التقديم'))).pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('long submission lists collapse behind the show-more toggle', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(repo, const AdminExamScreen(courseId: 1, examId: 502)),
    );
    await tester.pumpAndSettle();

    // Exam 502 has 10 submissions; the first five paint plus the toggle.
    expect(find.text('10 طالبًا · مرتبة تنازليًا'), findsOneWidget);
    expect(find.text('90/100'), findsOneWidget);
    expect(find.text('50/100'), findsNothing);

    final more = find.text('عرض المزيد (10)');
    expect(more, findsOneWidget);
    await Scrollable.ensureVisible(tester.element(more), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();

    expect(find.text('عرض أقل'), findsOneWidget);
    expect(find.text('50/100'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('exam cover and sheet do not overflow at 320px with scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final repo = await _repo();
    for (final examId in const [500, 501, 502]) {
      await tester.pumpWidget(
        _wrap(
          repo,
          AdminExamScreen(
            key: ValueKey('exam-$examId'),
            courseId: 1,
            examId: examId,
          ),
          textScaler: const TextScaler.linear(1.3),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'AdminExamScreen($examId) at 320x640 x1.3',
      );
    }
  });
}
