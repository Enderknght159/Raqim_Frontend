import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_settings_screen.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.profile)
    : super(
        remote: AuthRemoteDataSource(dio: Dio()),
        storage: SecureStorage(),
        session: ApiSession(),
      );

  final UserProfile profile;

  @override
  Future<UserProfile?> cachedProfile() async => profile;

  @override
  Future<UserProfile> restoreSession() async => profile;

  @override
  Future<bool> isLoggedIn() async => true;
}

/// Supervisor (non-admin) profile: the screen must render the guard.
const UserProfile _supervisor = UserProfile(
  id: 8,
  name: 'محمود السيد',
  username: 'frq-101',
  mosqueName: 'جامع الفرقان',
  mosqueCode: 'frq',
  role: AppRole.supervisor,
);

/// Local repository that reports an active deletion request.
class _DeletingRepository extends AdminLocalRepository {
  _DeletingRepository(super.database);

  @override
  Future<MosqueDeletionState> mosqueDeletionState() async =>
      const MosqueDeletionState(
        status: 'pendingDeletion',
        deletionMessage: 'المسجد موقوف مؤقتًا بانتظار إعادة التفعيل',
      );
}

Future<StudentDatabase> _db() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return db;
}

Future<AdminLocalRepository> _repo() async => AdminLocalRepository(await _db());

Future<void> _pump(
  WidgetTester tester, {
  required AdminLocalRepository repo,
  UserProfile? profile,
  Size size = const Size(390, 844),
  TextScaler? textScaler,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final cubit = profile == null ? null : AuthCubit(_FakeAuthRepository(profile));
  if (cubit != null) {
    addTearDown(cubit.close);
    await cubit.restoreSession();
  }

  Widget app = AdminRepositoryScope(
    repository: repo,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: textScaler == null
          ? null
          : (context, widget) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: textScaler),
              child: widget!,
            ),
      home: const AdminSettingsScreen(),
    ),
  );
  if (cubit != null) {
    app = BlocProvider<AuthCubit>.value(value: cubit, child: app);
  }
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(ScreenCache.instance.clear);

  testWidgets('AdminSettingsScreen uses the s9 deep cover and floating bar', (
    tester,
  ) async {
    final repo = await _repo();
    await _pump(tester, repo: repo);

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 286);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.title, 'إعدادات المسجد');
    expect(scaffold.subtitle, 'جامع الفرقان');
    expect(scaffold.showBack, isTrue);
    expect(scaffold.onRefresh, isNotNull);
    expect(scaffold.bottomBar, isNull);
    expect(find.byType(RaqimCoverCharacter), findsNothing);

    // Floating bar: back + bell with dot + staff avatar.
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('الإشعارات الإدارية'), findsOneWidget);
    expect(find.byTooltip('حسابي'), findsOneWidget);

    // Cover: title (h1) + one meta line, no supervisor badge.
    expect(find.text('للمشرف العام · تغييرات مُدقّقة'), findsNothing);
    expect(find.text('إعدادات المسجد'), findsWidgets);
    expect(
      find.text('هوية المسجد، السياسة، النسخة الكاملة، ودورة حياة الحذف.'),
      findsOneWidget,
    );

    // Sheet: identity card (prototype labels + existing read-only code key).
    expect(find.text('هوية المسجد'), findsOneWidget);
    expect(find.text('الحفظ يُدقَّق'), findsOneWidget);
    expect(find.text('اسم المسجد'), findsOneWidget);
    expect(find.text('رمز المسجد — ثابت'), findsOneWidget);
    expect(find.text('المدينة'), findsOneWidget);
    expect(find.text('البريد الإلكتروني'), findsOneWidget);
    expect(find.text('الهاتف'), findsOneWidget);
    expect(find.text('حفظ هوية المسجد'), findsOneWidget);

    final code = tester.widget<TextField>(
      find.byKey(const ValueKey('mosque-code-readonly')),
    );
    expect(code.readOnly, isTrue);
    expect(code.controller?.text, 'frq');

    // Policy card.
    expect(find.text('سياسة الخصوصية'), findsOneWidget);
    expect(find.text('الإصدار active'), findsOneWidget);
    expect(find.text('سياسة الخصوصية الحالية'), findsOneWidget);
    expect(find.text('عرض'), findsOneWidget);

    // Export card sits below the fold; scroll to expose it and the danger zone.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('نسخة التصدير الكاملة'), findsOneWidget);
    expect(find.text('كل الكيانات · بلا كلمات مرور'), findsOneWidget);
    expect(find.text('نسخة كاملة من المسجد (xlsx)'), findsOneWidget);
    expect(find.text('بدء التصدير الكامل'), findsOneWidget);
    expect(find.text('منطقة الخطر'), findsOneWidget);
    expect(find.text('حذف المسجد'), findsOneWidget);
    expect(find.text('طلب حذف المسجد'), findsOneWidget);
    expect(find.text('طلب الحذف نشط حاليًا'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminSettingsScreen gates non-admin profiles behind the guard', (
    tester,
  ) async {
    final repo = await _repo();
    await _pump(tester, repo: repo, profile: _supervisor);

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 286);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);

    expect(find.text('للمشرف العام فقط'), findsNothing);
    expect(
      find.text('هوية المسجد والتبرعات والحذف متاحة للمشرف العام فقط.'),
      findsOneWidget,
    );
    expect(find.text('إعدادات المسجد متاحة للمشرف العام فقط'), findsOneWidget);
    expect(
      find.text(
        'حساب المشرف يستطيع إدارة اليومي، أما تغيير هوية المسجد أو طلب '
        'الحذف أو التصدير الكامل فمن صلاحيات المدير.',
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.text('هوية المسجد'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminSettingsScreen surfaces the active deletion state', (
    tester,
  ) async {
    final repo = _DeletingRepository(await _db());
    await _pump(tester, repo: repo, size: const Size(390, 1400));

    // Banner at the top of the sheet.
    expect(find.text('طلب حذف المسجد نشط — 30 يومًا'), findsOneWidget);
    expect(
      find.text(
        'جميع المستخدمين يرون شاشة «المسجد موقوف» فقط (E24). '
        'يمكن إلغاء الطلب قبل انتهاء المهلة.',
      ),
      findsOneWidget,
    );
    expect(find.text('إلغاء طلب الحذف'), findsOneWidget);

    // Danger zone at the bottom of the sheet: request locked, custom stop
    // message shown.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('منطقة الخطر'), findsOneWidget);
    expect(find.text('طلب الحذف نشط حاليًا'), findsOneWidget);
    expect(find.text('طلب حذف المسجد'), findsNothing);
    expect(
      find.text('المسجد موقوف مؤقتًا بانتظار إعادة التفعيل'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminSettingsScreen fits 320px with text scale 1.3', (
    tester,
  ) async {
    final repo = await _repo();
    await _pump(
      tester,
      repo: repo,
      size: const Size(320, 640),
      textScaler: const TextScaler.linear(1.3),
    );
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Lay out the rest of the sheet (export + danger zone).
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1600));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('منطقة الخطر'), findsOneWidget);

    // Guard state at the same tight viewport.
    await _pump(
      tester,
      repo: repo,
      profile: _supervisor,
      size: const Size(320, 640),
      textScaler: const TextScaler.linear(1.3),
    );
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.text('إعدادات المسجد متاحة للمشرف العام فقط'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
