import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_user_detail_screen.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

class _DetailRepo extends AdminLocalRepository {
  // ignore: use_super_parameters
  _DetailRepo(StudentDatabase db) : super(db);

  AdminUserRow? row;
  AdminUserPermissions permissions = const AdminUserPermissions(isAdmin: false);

  @override
  Future<AdminUserRow?> user(int userId) async => row;

  @override
  Future<AdminUserPermissions> userPermissions(int userId) async => permissions;
}

const _studentRow = AdminUserRow(
  id: 5,
  name: 'أ. أحمد',
  username: 'ahmad',
  active: true,
  isAdmin: false,
  isSupervisor: false,
  isTeacher: false,
  isStudent: true,
);

const _adminRow = AdminUserRow(
  id: 1,
  name: 'مدير المسجد',
  username: 'admin',
  active: false,
  isAdmin: true,
  isSupervisor: true,
  isTeacher: true,
  isStudent: false,
);

Future<_DetailRepo> _repo() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return _DetailRepo(db);
}

Widget _wrap(_DetailRepo repo, Widget child, {TextScaler? textScaler}) {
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

void _wideSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1400);
  addTearDown(tester.view.reset);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('user detail uses the s3-user cover (280/deep), back bar and '
      'keeps the access sections', (tester) async {
    _wideSurface(tester);
    final repo = await _repo();
    repo.row = _studentRow;

    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminUserDetailScreen(
          userId: 5,
          name: 'أ. أحمد',
          kind: AdminUserKind.student,
          username: 'ahmad',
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
    expect(frame.actions, isNotEmpty);

    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    // Cover: title + one `username · badges` meta line, no status/role chips.
    expect(find.text('نشط'), findsNothing);
    expect(find.byType(RaqimCoverChip), findsNothing);
    expect(find.byType(RaqimCoverBadge), findsNothing);
    expect(find.text('مستخدم'), findsOneWidget);
    expect(find.textContaining('ahmad'), findsWidgets);
    expect(find.text('صلاحيات الإشراف'), findsOneWidget);
    expect(find.text('صلاحيات التدريس'), findsOneWidget);
    expect(find.text('إدارة الحساب'), findsOneWidget);
    expect(find.text('إلغاء تفعيل الحساب'), findsOneWidget);
    expect(find.text('حذف الحساب'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping صلاحيات الإشراف opens the shared permission editor', (
    tester,
  ) async {
    _wideSurface(tester);
    final repo = await _repo();
    repo.row = _studentRow;

    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminUserDetailScreen(
          userId: 5,
          name: 'أ. أحمد',
          kind: AdminUserKind.student,
          username: 'ahmad',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('صلاحيات الإشراف'));
    await tester.pumpAndSettle();

    expect(find.text('صلاحيات أ. أحمد'), findsOneWidget);
    expect(find.text('حفظ الصلاحيات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin cover shows the مدير عام pill and the meta line', (
    tester,
  ) async {
    _wideSurface(tester);
    final repo = await _repo();
    repo.row = _adminRow;
    repo.permissions = const AdminUserPermissions(isAdmin: true);

    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminUserDetailScreen(
          userId: 1,
          name: 'مدير المسجد',
          kind: AdminUserKind.admin,
          username: 'admin',
          isTeacher: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('مدير عام'), findsOneWidget);
    expect(find.text('حساب موقوف'), findsNothing);
    expect(find.byType(RaqimCoverChip), findsNothing);
    expect(find.textContaining('أدمن · معلم'), findsOneWidget);
    expect(find.text('إلغاء تفعيل الحساب'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('user detail does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final repo = await _repo();
    repo.row = _studentRow;

    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminUserDetailScreen(
          userId: 5,
          name: 'أ. أحمد',
          kind: AdminUserKind.student,
          username: 'ahmad',
        ),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('إدارة الحساب'), findsOneWidget);
  });
}
