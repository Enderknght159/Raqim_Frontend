import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_tabs.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_teacher_management_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_users_screen.dart';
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

  testWidgets('admin users uses the s2-users cover (274/deep) and tabs', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(_wrap(repo, const AdminUsersScreen()));
    await tester.pumpAndSettle();

    final frame = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(frame.coverHeight, 324);
    expect(frame.backdrop, RaqimBackdropVariant.deep);
    expect(frame.showBack, isTrue);
    expect(frame.title, 'المستخدمون والصلاحيات');
    expect(frame.onRefresh, isNotNull);
    expect(frame.actions, hasLength(2));

    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    // Cover: title (h1) + one counts meta line, no badge/sub/chips.
    expect(find.textContaining('حسابًا'), findsOneWidget);
    expect(find.textContaining('معلمين'), findsOneWidget);
    expect(find.text('المستخدمون والصلاحيات'), findsWidgets);
    expect(
      find.text('الأدوار تُشتق من الارتباطات والمنح — والحساب قد يجمع أكثر من دور.'),
      findsNothing,
    );
    expect(find.text('7 حزم صلاحيات'), findsNothing);
    expect(find.text('3 مستويات'), findsNothing);
    // Sheet: sliding tabs, filters, search and the first rows.
    expect(find.byType(RaqimSlidingTabs), findsOneWidget);
    expect(find.text('المستخدمون'), findsOneWidget);
    expect(find.text('المدرسون'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('المشرفون'), findsOneWidget);
    expect(find.text('مدير المسجد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('teachers tab lists teachers with the permission banner', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(_wrap(repo, const AdminUsersScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('users-tab-teachers')));
    await tester.pumpAndSettle();

    expect(find.text('صلاحيات المعلم لا تُضبط يدويًا'), findsOneWidget);
    expect(find.text('أ. محمود عبد الله'), findsOneWidget);
    expect(find.text('المدرسون'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('teacher management uses a 280/deep detail cover with back', (
    tester,
  ) async {
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminTeacherManagementScreen(
          teacherName: 'أ. أحمد',
          initialUsername: 'ahmad',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final frame = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(frame.coverHeight, 280);
    expect(frame.backdrop, RaqimBackdropVariant.deep);
    expect(frame.showBack, isTrue);
    expect(frame.title, 'أ. أحمد');
    expect(frame.subtitle, 'ahmad');
    expect(frame.onRefresh, isNotNull);

    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.text('ملف المعلم'), findsNothing);
    expect(find.text('@ahmad · بلا حلقات'), findsOneWidget);
    expect(find.textContaining('@ahmad'), findsWidgets);
    expect(find.text('صلاحيات التدريس'), findsOneWidget);
    expect(find.text('هذا الحساب ليس مدرّسًا بعد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cover screens do not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final repo = await _repo();

    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminUsersScreen(),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'AdminUsersScreen users');

    await tester.tap(find.byKey(const ValueKey<String>('users-tab-teachers')));
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'AdminUsersScreen teachers tab',
    );

    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminTeacherManagementScreen(
          teacherName: 'أ. أحمد',
          initialUsername: 'ahmad',
        ),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'AdminTeacherManagementScreen',
    );
  });
}
