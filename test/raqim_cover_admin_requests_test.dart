import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_change_requests_screen.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

Future<AdminLocalRepository> _repo() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return AdminLocalRepository(db);
}

Widget _wrap(AdminLocalRepository repo, Widget child, {TextScaler? textScaler}) {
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

  testWidgets('change requests uses the s6 cover: 286, deep, back + staff bar', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(_wrap(repo, const AdminChangeRequestsScreen()));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 286);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.title, 'طلبات التغيير');
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('الإشعارات الإدارية'), findsOneWidget);
    expect(find.byTooltip('حسابي'), findsOneWidget);

    // Cover copy: title (h1) + one rule meta line, no badge.
    expect(find.text('تتطلب dataChangeApproval'), findsNothing);
    expect(find.text('طلبات تعديل البيانات'), findsOneWidget);
    expect(find.text('لا أحد يعتمد طلبه الذاتي'), findsOneWidget);
    expect(find.textContaining('ويُسجَّل في التدقيق'), findsNothing);

    // Filter chips with counts; pending is the default filter.
    expect(find.text('معلّق (3)'), findsOneWidget);
    expect(find.text('الكل (3)'), findsOneWidget);
    expect(find.text('مقبول (0)'), findsOneWidget);
    expect(find.text('مرفوض (0)'), findsOneWidget);

    // Seeded pending requests render with their diff values and actions.
    expect(find.text('عبد الرحمن محمود'), findsOneWidget);
    expect(find.textContaining('رقم الهاتف · '), findsOneWidget);
    expect(find.text('+201001112233'), findsOneWidget);
    expect(find.text('+201005554433'), findsOneWidget);
    expect(find.text('معلّق'), findsNWidgets(3));
    expect(find.text('اعتماد'), findsNWidgets(3));
    expect(find.text('رفض'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('change requests filters and approve/reject still work', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(_wrap(repo, const AdminChangeRequestsScreen()));
    await tester.pumpAndSettle();

    // Approve the newest pending request → it leaves the pending list.
    await tester.ensureVisible(find.text('اعتماد').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('اعتماد').first);
    await tester.pumpAndSettle();
    expect(find.text('عبد الرحمن محمود'), findsNothing);
    expect(find.text('معلّق (2)'), findsOneWidget);
    expect(find.text('مقبول (1)'), findsOneWidget);

    // Reject the next pending request.
    await tester.ensureVisible(find.text('رفض').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('رفض').first);
    await tester.pumpAndSettle();
    expect(find.text('معلّق (1)'), findsOneWidget);
    expect(find.text('مرفوض (1)'), findsOneWidget);

    // «الكل» shows resolved rows: badges but no approve/reject actions.
    await tester.tap(find.text('الكل (3)'));
    await tester.pumpAndSettle();
    expect(find.text('عبد الرحمن محمود'), findsOneWidget);
    expect(find.text('مقبول'), findsOneWidget);
    expect(find.text('مرفوض'), findsOneWidget);
    expect(find.text('معلّق'), findsOneWidget);
    expect(find.text('اعتماد'), findsOneWidget);
    expect(find.text('رفض'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('change requests empty filter + 320px x 1.3 has no overflow', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminChangeRequestsScreen(),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(tester.takeException(), isNull);

    // A filter with no rows shows the prototype empty state under the chips.
    await tester.tap(find.text('مرفوض (0)'));
    await tester.pumpAndSettle();
    expect(find.text('لا توجد طلبات تعديل هنا'), findsOneWidget);
    expect(find.text('جرّب فلترًا آخر لرؤية السجل.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Scroll the sheet to the bottom: still no overflow.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
