import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_student_profile_screen.dart';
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
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';

class _Repos {
  _Repos(this.admin, this.student);
  final AdminLocalRepository admin;
  final StudentLocalRepository student;
}

class _FakePhonesRepository extends AdminLocalRepository {
  _FakePhonesRepository(super._database);

  List<int> lastIds = const [];

  @override
  Future<List<AdminPhoneRow>> phonesForStudents(
    List<int> ids, {
    List<String>? types,
  }) async {
    lastIds = List<int>.from(ids);
    return [
      for (final id in ids)
        AdminPhoneRow(
          studentId: id,
          number: '0955123456',
          type: 'parent',
          isPrimary: true,
        ),
    ];
  }
}

Future<_Repos> _repos() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await seedDemoDataIfNeeded(db);
  return _Repos(_FakePhonesRepository(db), StudentLocalRepository(db));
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

const _supervisorWithMessages = UserProfile(
  id: 9,
  name: 'مشرف الرسائل',
  username: 'frq-9',
  role: AppRole.supervisor,
  permissions: {
    'students': ModulePermission(module: 'students', canView: true),
  },
  specialAbilities: ['messagesExport'],
);

const _supervisorWithoutMessages = UserProfile(
  id: 10,
  name: 'مشرف الطلاب',
  username: 'frq-10',
  role: AppRole.supervisor,
  permissions: {
    'students': ModulePermission(module: 'students', canView: true),
  },
);

Future<AuthCubit> _cubit(UserProfile profile) async {
  final cubit = AuthCubit(_FakeAuthRepository(profile));
  addTearDown(cubit.close);
  await cubit.restoreSession();
  return cubit;
}

Future<void> _pumpProfile(
  WidgetTester tester,
  _Repos repos,
  UserProfile profile,
) async {
  tester.view.physicalSize = const Size(900, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final auth = await _cubit(profile);
  await tester.pumpWidget(
    BlocProvider<AuthCubit>.value(
      value: auth,
      child: AdminRepositoryScope(
        repository: repos.admin,
        child: StudentRepositoryScope(
          repository: repos.student,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const AdminStudentProfileScreen(studentId: 1),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _shellRouter() => MaterialApp.router(
  theme: AppTheme.light(),
  routerConfig: GoRouter(
    initialLocation: '/admin/students',
    routes: [
      ShellRoute(
        builder: (context, state, child) => AdminShell(child: child),
        routes: [
          for (final path in const [
            '/admin/courses',
            '/admin/students',
            '/admin/content',
            '/admin/system',
            '/admin/account',
          ])
            GoRoute(
              path: path,
              builder: (context, state) => Scaffold(body: Text('stub $path')),
            ),
        ],
      ),
    ],
  ),
);

Future<void> _pumpShell(
  WidgetTester tester,
  _Repos repos,
  UserProfile profile,
) async {
  final auth = await _cubit(profile);
  await tester.pumpWidget(
    BlocProvider<AuthCubit>.value(
      value: auth,
      child: AdminRepositoryScope(
        repository: repos.admin,
        child: StudentRepositoryScope(
          repository: repos.student,
          child: _shellRouter(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _admin = UserProfile(id: 1, name: 'مدير المسجد', role: AppRole.admin);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ScreenCache.instance.clear();
  });

  testWidgets('People switcher has two segments and no teachers', (
    tester,
  ) async {
    expect(AdminPeopleSegment.values, [
      AdminPeopleSegment.students,
      AdminPeopleSegment.teams,
    ]);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPeopleSwitcher(
            segments: AdminPeopleSegment.values,
            selected: AdminPeopleSegment.students,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('الطلاب'), findsOneWidget);
    expect(find.text('الحلقات'), findsOneWidget);
    expect(find.text('المدرسون'), findsNothing);
  });

  testWidgets('shell destination label is الطلاب', (tester) async {
    final repos = await _repos();
    await _pumpShell(tester, repos, _admin);

    expect(find.text('الطلاب'), findsWidgets);
    expect(find.text('الأشخاص'), findsNothing);
  });

  testWidgets('teams-only supervisor sees system tab for teachers', (
    tester,
  ) async {
    final repos = await _repos();
    await _pumpShell(
      tester,
      repos,
      const UserProfile(
        id: 11,
        name: 'مشرف حلقات',
        role: AppRole.supervisor,
        permissions: {
          'teams': ModulePermission(module: 'teams', canView: true),
        },
      ),
    );

    expect(find.text('الطلاب'), findsWidgets);
    expect(find.text('النظام'), findsOneWidget);
  });

  testWidgets('content tab is visible for an exams-only supervisor', (
    tester,
  ) async {
    final repos = await _repos();
    await _pumpShell(
      tester,
      repos,
      const UserProfile(
        id: 12,
        name: 'مشرف اختبارات',
        role: AppRole.supervisor,
        permissions: {
          'exams': ModulePermission(module: 'exams', canView: true),
        },
      ),
    );

    expect(find.text('المحتوى'), findsOneWidget);
  });

  testWidgets('profile messaging opens the phones sheet, not the queue', (
    tester,
  ) async {
    final repos = await _repos();
    await _pumpProfile(tester, repos, _supervisorWithMessages);

    expect(find.text('ملخص عبر واتساب'), findsNothing);
    expect(find.text('أرقام واتساب'), findsOneWidget);

    await tester.tap(find.text('أرقام واتساب'));
    await tester.pumpAndSettle();

    expect(find.byType(StudentPhonesSheet), findsOneWidget);
    expect(find.text('+963955123456'), findsOneWidget);
    expect(find.byType(WhatsAppAction), findsWidgets);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.textContaining('مستلم'), findsNothing);
    expect(find.textContaining('إعدادات'), findsNothing);
    expect(find.textContaining('قائمة'), findsNothing);

    final repository = repos.admin as _FakePhonesRepository;
    expect(repository.lastIds, [1]);
  });

  testWidgets('messaging is hidden without messagesExport', (tester) async {
    final repos = await _repos();
    await _pumpProfile(tester, repos, _supervisorWithoutMessages);

    expect(find.text('أرقام واتساب'), findsNothing);
    expect(find.text('رسالة مخصصة'), findsNothing);
    expect(find.text('ملخص عبر واتساب'), findsNothing);
  });
}
