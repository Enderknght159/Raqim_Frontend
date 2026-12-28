import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/config/app_config.dart';
import 'package:raqim/core/localization/app_localizations.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_content_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_students_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/people_directory.dart';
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

/// Minimal router that mounts the real [AdminShell] around the admin tabs, so
/// bottom-navigation behaviour is exercised end to end.
GoRouter _router(String initialLocation) {
  Widget placeholder(String label) =>
      Scaffold(body: Center(child: Text(label)));

  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        builder: (context, state, child) => AdminShell(child: child),
        routes: [
          GoRoute(
            path: '/admin/courses',
            builder: (context, state) => placeholder('الدورات'),
          ),
          GoRoute(
            path: '/admin/students',
            builder: (context, state) => const AdminStudentsScreen(),
          ),
          GoRoute(
            path: '/admin/students/:id',
            builder: (context, state) =>
                placeholder('student ${state.pathParameters['id']}'),
          ),
          GoRoute(
            path: '/admin/teams',
            builder: (context, state) => placeholder('الحلقات'),
          ),
          GoRoute(
            path: '/admin/teams/:id',
            builder: (context, state) =>
                placeholder('team ${state.pathParameters['id']}'),
          ),
          GoRoute(
            path: '/admin/teachers/:name',
            builder: (context, state) =>
                placeholder('teacher ${state.pathParameters['name']}'),
          ),
          GoRoute(
            path: '/admin/content',
            builder: (context, state) => const AdminContentScreen(),
          ),
          GoRoute(
            path: '/admin/system',
            builder: (context, state) => placeholder('النظام'),
          ),
          GoRoute(
            path: '/admin/account',
            builder: (context, state) => placeholder('حسابي'),
          ),
        ],
      ),
    ],
  );
}

Widget _app(_Repos repos, String initialLocation, {AuthCubit? auth}) {
  final app = AdminRepositoryScope(
    repository: repos.admin,
    child: StudentRepositoryScope(
      repository: repos.student,
      child: MaterialApp.router(
        theme: AppTheme.light(),
        locale: const Locale(AppConfig.defaultLocale),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates(),
        routerConfig: _router(initialLocation),
      ),
    ),
  );
  if (auth == null) return app;
  return BlocProvider<AuthCubit>.value(value: auth, child: app);
}

Future<AuthCubit> _cubit(UserProfile profile) async {
  final cubit = AuthCubit(_FakeAuthRepository(profile));
  await cubit.restoreSession();
  return cubit;
}

const _supervisorStudents = UserProfile(
  id: 7,
  name: 'مشرف الطلاب',
  username: 'frq-7',
  role: AppRole.supervisor,
  permissions: {
    'students': ModulePermission(module: 'students', canView: true),
  },
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('bottom navigation promotes الطلاب to a primary destination', (
    tester,
  ) async {
    final repos = await _repos();
    await tester.pumpWidget(_app(repos, '/admin/content'));
    await tester.pumpAndSettle();

    // The label exists once: on the destination, never inside the content tab.
    expect(find.text('الطلاب'), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);

    await tester.tap(find.text('الطلاب'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminPeopleSwitcher), findsOneWidget);
    // Rail destination label + switcher segment (the prototype cover title is
    // «الطلاب والحلقات», so no third exact «الطلاب» label).
    expect(find.text('الطلاب'), findsNWidgets(2));
    expect(find.text('الحلقات'), findsOneWidget);
    expect(find.text('المدرسون'), findsNothing);
  });

  testWidgets('deep link to /admin/students selects the الطلاب destination', (
    tester,
  ) async {
    final repos = await _repos();
    await tester.pumpWidget(_app(repos, '/admin/students'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminPeopleSwitcher), findsOneWidget);
    expect(find.text('الطلاب'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('content tab keeps a single pane with no people sub-tab', (
    tester,
  ) async {
    final repos = await _repos();
    await tester.pumpWidget(_app(repos, '/admin/content'));
    await tester.pumpAndSettle();

    expect(find.byType(TabBar), findsNothing);
    expect(find.text('الطلاب'), findsOneWidget); // destination label only
    expect(find.text('المتون'), findsWidgets);
    expect(find.text('المواد'), findsOneWidget);
    expect(find.text('الموزّعات'), findsNothing);
    expect(find.text('مكتبة المحتوى'), findsNothing);
    expect(find.text('أدوات المحتوى'), findsNothing);

    // Switching destination away from people hides their switcher.
    await tester.tap(find.text('الطلاب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المحتوى'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminPeopleSwitcher), findsNothing);
    expect(find.text('الموزّعات'), findsNothing);
  });

  testWidgets('people destination survives a narrow RTL layout (no overflow)', (
    tester,
  ) async {
    final repos = await _repos();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(repos, '/admin/students'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AdminPeopleSwitcher), findsOneWidget);

    await tester.tap(find.text('الحلقات'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('المحتوى'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('المواد'), findsOneWidget);
    expect(find.text('الموزّعات'), findsNothing);
  });

  testWidgets('people destination requires students (or teams) visibility', (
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

    await tester.pumpWidget(_app(repos, '/admin/courses', auth: cubit));
    await tester.pumpAndSettle();

    expect(find.text('الطلاب'), findsNothing);
    expect(find.byType(AdminPeopleSwitcher), findsNothing);
    // Content is also scoped away: no matn/import visibility.
    expect(find.text('المحتوى'), findsNothing);
  });

  testWidgets('supervisor with students view sees the students destination', (
    tester,
  ) async {
    final repos = await _repos();
    final cubit = await _cubit(_supervisorStudents);
    addTearDown(cubit.close);

    await tester.pumpWidget(_app(repos, '/admin/students', auth: cubit));
    await tester.pumpAndSettle();

    // Rail destination label only; no teams permission → a single group never
    // renders a redundant switcher.
    expect(find.text('الطلاب'), findsOneWidget);
    expect(find.byType(AdminPeopleSwitcher), findsNothing);
    expect(find.text('الحلقات'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
