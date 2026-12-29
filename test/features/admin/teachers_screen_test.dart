import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/config/app_config.dart';
import 'package:raqim/core/localization/app_localizations.dart';
import 'package:raqim/core/router/app_router.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_system_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_teachers_screen.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/module_permission.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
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

Future<AuthCubit> _cubit(UserProfile profile) async {
  final cubit = AuthCubit(_FakeAuthRepository(profile));
  await cubit.restoreSession();
  return cubit;
}

/// Mounts the real router and lands on [path] (deep-link behaviour).
Future<void> _pumpAt(
  WidgetTester tester,
  _Repos repos,
  AuthCubit auth,
  String path,
) async {
  final router = createAppRouter();
  await tester.pumpWidget(
    AdminRepositoryScope(
      repository: repos.admin,
      child: StudentRepositoryScope(
        repository: repos.student,
        child: BlocProvider<AuthCubit>.value(
          value: auth,
          child: MaterialApp.router(
            theme: AppTheme.light(),
            locale: const Locale(AppConfig.defaultLocale),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationsDelegates(),
            routerConfig: router,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  router.go(path);
  await tester.pumpAndSettle();
}

const _admin = UserProfile(
  id: 1,
  name: 'مدير المسجد',
  username: 'frq-1',
  role: AppRole.admin,
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('system tab has no barcode/WhatsApp tiles and opens teachers', (
    tester,
  ) async {
    final repos = await _repos();
    final cubit = await _cubit(_admin);
    addTearDown(cubit.close);

    await _pumpAt(tester, repos, cubit, '/admin/system');

    expect(find.byType(AdminSystemScreen), findsOneWidget);
    expect(find.text('باركود PDF'), findsNothing);
    expect(find.text('واتساب'), findsNothing);
    expect(find.text('الاستيراد والتصدير'), findsOneWidget);
    expect(find.text('المدرسون'), findsOneWidget);

    // The taller system cover pushes the management grid below the fold at
    // 800x600; reveal the teachers tile to mid-viewport before tapping.
    final teachersTile = find.text('المدرسون');
    await Scrollable.ensureVisible(
      tester.element(teachersTile),
      alignment: 0.3,
    );
    await tester.pumpAndSettle();
    await tester.tap(teachersTile);
    await tester.pumpAndSettle();

    expect(find.byType(AdminTeachersScreen), findsOneWidget);
    expect(find.text('أ. محمود عبد الله'), findsOneWidget);
  });

  testWidgets('deep link /admin/teachers lists the teachers', (tester) async {
    final repos = await _repos();
    final cubit = await _cubit(_admin);
    addTearDown(cubit.close);

    await _pumpAt(tester, repos, cubit, '/admin/teachers');

    expect(find.byType(AdminTeachersScreen), findsOneWidget);
    expect(find.text('المدرسون'), findsOneWidget);
    expect(find.text('أ. سامي حسن'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('teachers route redirects an account without teams access', (
    tester,
  ) async {
    final repos = await _repos();
    final cubit = await _cubit(
      const UserProfile(
        id: 8,
        name: 'مشرف الدورات',
        username: 'frq-8',
        role: AppRole.supervisor,
        permissions: {
          'courses': ModulePermission(module: 'courses', canView: true),
        },
      ),
    );
    addTearDown(cubit.close);

    await _pumpAt(tester, repos, cubit, '/admin/teachers');

    expect(find.byType(AdminTeachersScreen), findsNothing);
    expect(find.textContaining('لا تملك الصلاحية'), findsOneWidget);
  });

  testWidgets('teachers list fits a 320px window without overflow', (
    tester,
  ) async {
    final repos = await _repos();
    final cubit = await _cubit(_admin);
    addTearDown(cubit.close);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpAt(tester, repos, cubit, '/admin/teachers');

    expect(tester.takeException(), isNull);
    expect(find.text('أ. محمود عبد الله'), findsOneWidget);
  });
}
