import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_audit_screen.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/student/data/student_local_repository.dart';
import 'package:raqim/features/student/presentation/student_shell.dart';

class _Repos {
  _Repos(this.admin, this.student);
  final AdminLocalRepository admin;
  final StudentLocalRepository student;
}

Future<_Repos> _repos() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return _Repos(AdminLocalRepository(db), StudentLocalRepository(db));
}

Widget _wrap(_Repos repos, Widget child, {TextScaler? textScaler}) {
  return AdminRepositoryScope(
    repository: repos.admin,
    child: StudentRepositoryScope(
      repository: repos.student,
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
    ),
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  // Sections cache for 15s; a shared cache must not leak across tests.
  setUp(ScreenCache.instance.clear);

  testWidgets('AdminAuditScreen uses the s5-audit deep cover and back bar', (
    tester,
  ) async {
    final repos = await _repos();
    await tester.pumpWidget(_wrap(repos, const AdminAuditScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 286);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);

    // Prototype `s5-audit` bar + cover copy (title + one meta line).
    expect(find.text('سجل التدقيق'), findsOneWidget);
    expect(find.text('كل كتابة مُسجّلة — بلا استثناء'), findsOneWidget);
    expect(find.text('BR-705 · غير قابل للتعديل'), findsNothing);
    expect(find.text('من غيّر ماذا؟'), findsOneWidget);
    expect(find.text('غير قابل للتعديل · يُحفظ بقيمه قبل ← بعد'), findsOneWidget);
    expect(find.textContaining('جديدة مُدقّقة'), findsNothing);

    // Detail back button + staff actions.
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('الإشعارات الإدارية'), findsOneWidget);
    expect(find.byTooltip('حسابي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminAuditScreen keeps search, model chips and filters', (
    tester,
  ) async {
    final repos = await _repos();
    await tester.pumpWidget(_wrap(repos, const AdminAuditScreen()));
    await tester.pumpAndSettle();

    expect(find.text('ابحث في الهدف أو المستخدم…'), findsOneWidget);
    expect(find.text('الكل'), findsOneWidget);
    expect(find.text('الحضور'), findsOneWidget);
    expect(find.textContaining('الحضور · إنشاء'), findsWidgets);

    // Filtering by model keeps only that model's rows.
    await tester.tap(find.text('الحضور'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الحضور · إنشاء'), findsWidgets);

    // Free search; a miss shows the old «لا نتائج» state.
    await tester.enterText(find.byType(TextField), 'حضور');
    await tester.pumpAndSettle();
    expect(find.textContaining('الحضور · إنشاء'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'لا-يوجد-سجل-كهذا');
    await tester.pumpAndSettle();
    expect(find.text('لا نتائج'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminAuditScreen does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final repos = await _repos();
    await tester.pumpWidget(
      _wrap(
        repos,
        const AdminAuditScreen(),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.text('من غيّر ماذا؟'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
