import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/router/route_guards.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_mode.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/module_permission.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_state.dart';
import 'package:raqim/shared/mode_switcher.dart';
import 'package:raqim/shared/permissions.dart';

// ── Fixtures ────────────────────────────────────────────────────────────────

class _MemoryStorage extends SecureStorage {
  final Map<int, String> modes = {};

  @override
  Future<String?> readActiveMode(int userId) async => modes[userId];

  @override
  Future<void> writeActiveMode(int userId, String mode) async {
    modes[userId] = mode;
  }
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.profile, this.memory)
    : super(
        remote: AuthRemoteDataSource(dio: Dio()),
        storage: memory,
        session: ApiSession(),
      );

  final UserProfile profile;
  final _MemoryStorage memory;

  @override
  Future<UserProfile?> cachedProfile() async => profile;

  @override
  Future<UserProfile> restoreSession() async => profile;

  @override
  Future<UserProfile> login(String username, String password) async => profile;

  @override
  Future<UserProfile> me() async => profile;

  @override
  Future<UserProfile?> switchAccount(int userId) async => profile;

  @override
  Future<bool> isLoggedIn() async => true;
}

class _MultiAccountRepository extends _FakeAuthRepository {
  _MultiAccountRepository(super.profile, super.memory, this.profiles);

  final Map<int, UserProfile> profiles;

  @override
  Future<UserProfile?> switchAccount(int userId) async => profiles[userId];
}

/// Legacy union-only supervisor (no per-mode capability maps).
const _legacySupervisor = UserProfile(
  id: 13,
  name: 'مشرف الدورات',
  role: AppRole.supervisor,
  permissions: {
    'courses': ModulePermission(module: 'courses', canView: true),
  },
);

/// Supervisor who is also a student (dual student + supervisor).
const _dualStudentSupervisor = UserProfile(
  id: 10,
  name: 'مشرف وطالب',
  role: AppRole.supervisor,
  studentId: 29,
  sections: [AppSection.student, AppSection.supervisor],
  permissions: {
    'students': ModulePermission(module: 'students', canView: true),
    'courses': ModulePermission(module: 'courses', canView: true),
  },
  supervisorCapabilities: {
    'students': ModulePermission(module: 'students', canView: true),
  },
);

/// Dual supervisor + teacher. The union leaks `courses` and `teams`, but the
/// supervisor map only grants `students` and the teacher map only `attendance`.
const _dualSupervisorTeacher = UserProfile(
  id: 11,
  name: 'مشرف ومعلم',
  role: AppRole.supervisor,
  teacherId: 7,
  sections: [AppSection.supervisor, AppSection.teacher],
  permissions: {
    'students': ModulePermission(module: 'students', canView: true),
    'courses': ModulePermission(module: 'courses', canView: true),
    'teams': ModulePermission(module: 'teams', canView: true, canEdit: true),
    'attendance': ModulePermission(
      module: 'attendance',
      canView: true,
      canEdit: true,
    ),
  },
  supervisorCapabilities: {
    'students': ModulePermission(
      module: 'students',
      canView: true,
      canEdit: true,
    ),
  },
  teacherCapabilities: {
    'attendance': ModulePermission(
      module: 'attendance',
      canView: true,
      canEdit: true,
    ),
  },
);

/// Account that can open all three surfaces.
const _tripleMode = UserProfile(
  id: 30,
  name: 'ثلاثي',
  role: AppRole.supervisor,
  studentId: 9,
  teacherId: 4,
  sections: [AppSection.student, AppSection.supervisor, AppSection.teacher],
  permissions: {
    'students': ModulePermission(module: 'students', canView: true),
    'attendance': ModulePermission(module: 'attendance', canView: true),
  },
  supervisorCapabilities: {
    'students': ModulePermission(module: 'students', canView: true),
  },
  teacherCapabilities: {
    'attendance': ModulePermission(module: 'attendance', canView: true),
  },
);

const _teacherOnly = UserProfile(
  id: 12,
  name: 'معلم',
  role: AppRole.teacher,
  teacherCapabilities: {
    'attendance': ModulePermission(module: 'attendance', canView: true),
  },
);

const _teacherWithExcel = UserProfile(
  id: 17,
  name: 'معلم',
  role: AppRole.teacher,
  specialAbilities: ['excelImportExport'],
);

/// Admin handed a teacher section but no teacher capabilities (the backend
/// gives admins an empty teacher map): not a teacher surface.
const _adminWithTeacherSection = UserProfile(
  id: 15,
  name: 'مدير',
  role: AppRole.admin,
  teacherId: 3,
  sections: [AppSection.admin, AppSection.teacher],
);

/// Admin who actually teaches (non-empty teacher capabilities).
const _adminWhoTeaches = UserProfile(
  id: 16,
  name: 'مدير معلم',
  role: AppRole.admin,
  teacherId: 3,
  sections: [AppSection.admin, AppSection.teacher],
  teacherCapabilities: {
    'matn': ModulePermission(module: 'matn', canView: true),
  },
);

const _noAccess = UserProfile(
  id: 14,
  name: 'بلا وصول',
  role: AppRole.student,
  accountState: 'noAccess',
);

const _dualTeacherA = UserProfile(
  id: 11,
  name: 'مشرف ومعلم',
  role: AppRole.supervisor,
  teacherId: 7,
  sections: [AppSection.supervisor, AppSection.teacher],
  permissions: {
    'students': ModulePermission(module: 'students', canView: true),
    'attendance': ModulePermission(module: 'attendance', canView: true),
  },
  supervisorCapabilities: {
    'students': ModulePermission(module: 'students', canView: true),
  },
  teacherCapabilities: {
    'attendance': ModulePermission(module: 'attendance', canView: true),
  },
);

// ── Helpers ─────────────────────────────────────────────────────────────────

Future<AuthCubit> _cubitFor(
  UserProfile profile, {
  ActiveModeStore? modeStore,
  VoidCallback? onChanged,
  AuthRepository? repository,
}) async {
  final cubit = AuthCubit(
    repository ?? _FakeAuthRepository(profile, _MemoryStorage()),
    onAuthChanged: onChanged,
    modeStore: modeStore ?? InMemoryActiveModeStore(),
  );
  addTearDown(cubit.close);
  await cubit.restoreSession();
  return cubit;
}

Widget _app(AuthCubit? cubit, GoRouter router) {
  final app = MaterialApp.router(
    theme: AppTheme.light(),
    routerConfig: router,
  );
  if (cubit == null) return app;
  return BlocProvider<AuthCubit>.value(value: cubit, child: app);
}

FutureOr<String?> _guardRedirect(BuildContext context, GoRouterState state) {
  final authResult = authRedirect(context, state);
  if (authResult != null) return authResult;
  return surfaceRedirect(context, state);
}

GoRouter _router({String initialLocation = '/'}) {
  Widget page(String label) => Scaffold(body: Center(child: Text(label)));
  return GoRouter(
    initialLocation: initialLocation,
    redirect: _guardRedirect,
    routes: [
      GoRoute(path: '/', builder: (_, _) => page('splash')),
      GoRoute(path: '/welcome', builder: (_, _) => page('welcome')),
      GoRoute(path: '/not-allowed', builder: (_, _) => page('not-allowed')),
      GoRoute(path: '/my-progress', builder: (_, _) => page('student-home')),
      GoRoute(
        path: '/my-progress/profile',
        builder: (_, _) => page('student-profile'),
      ),
      GoRoute(path: '/admin/courses', builder: (_, _) => page('admin-courses')),
      GoRoute(path: '/admin/content', builder: (_, _) => page('admin-content')),
      GoRoute(path: '/admin/account', builder: (_, _) => page('admin-account')),
      GoRoute(path: '/admin/excel', builder: (_, _) => page('admin-excel')),
      GoRoute(
        path: '/admin/whatsapp-queue',
        builder: (_, _) => page('admin-whatsapp-queue'),
      ),
      GoRoute(path: '/teacher/today', builder: (_, _) => page('teacher-today')),
      GoRoute(
        path: '/teacher/account',
        builder: (_, _) => page('teacher-account'),
      ),
    ],
  );
}

GoRouter _switcherRouter({String initialLocation = '/my-progress'}) {
  Widget page(String label) => Scaffold(
    body: Column(
      children: [
        const ModeSwitcher(),
        Expanded(child: Center(child: Text(label))),
      ],
    ),
  );
  return GoRouter(
    initialLocation: initialLocation,
    redirect: _guardRedirect,
    routes: [
      GoRoute(path: '/', builder: (_, _) => page('splash')),
      GoRoute(path: '/my-progress', builder: (_, _) => page('student-home')),
      GoRoute(path: '/admin/content', builder: (_, _) => page('admin-content')),
      GoRoute(path: '/teacher/today', builder: (_, _) => page('teacher-today')),
      GoRoute(path: '/not-allowed', builder: (_, _) => page('not-allowed')),
    ],
  );
}

void main() {
  setUp(ScreenCache.instance.clear);

  // ── AppMode ───────────────────────────────────────────────────────────────

  group('AppMode', () {
    test('labels are masculine (never «المشرفة»)', () {
      expect(AppMode.student.label, 'الطالب');
      expect(AppMode.supervisor.label, 'المشرف');
      expect(AppMode.teacher.label, 'المدرس');
      for (final mode in AppMode.values) {
        expect(mode.label.contains('المشرفة'), isFalse, reason: mode.name);
      }
    });

    test('parses persisted values and maps route paths to surfaces', () {
      expect(AppMode.fromValue('student'), AppMode.student);
      expect(AppMode.fromValue('supervisor'), AppMode.supervisor);
      expect(AppMode.fromValue('teacher'), AppMode.teacher);
      expect(AppMode.fromValue('admin'), isNull);
      expect(AppMode.fromValue(null), isNull);

      expect(AppMode.modeForPath('/my-progress'), AppMode.student);
      expect(AppMode.modeForPath('/my-progress/quran'), AppMode.student);
      expect(AppMode.modeForPath('/admin'), AppMode.supervisor);
      expect(AppMode.modeForPath('/admin/courses/3'), AppMode.supervisor);
      expect(AppMode.modeForPath('/teacher'), AppMode.teacher);
      expect(AppMode.modeForPath('/teacher/students/3'), AppMode.teacher);
      expect(AppMode.modeForPath('/'), isNull);
      expect(AppMode.modeForPath('/welcome'), isNull);
      expect(AppMode.modeForPath('/not-allowed'), isNull);
      expect(AppMode.modeForPath('/teacher-soon'), isNull);
    });
  });

  // ── Mode availability ─────────────────────────────────────────────────────

  group('UserProfile mode availability', () {
    test('student surface', () {
      const student = UserProfile(id: 1, name: 'طالب', role: AppRole.student);
      expect(student.availableModes, [AppMode.student]);
      expect(student.defaultMode, AppMode.student);
      expect(student.landingPathForMode(AppMode.student), '/my-progress');

      final demo = UserProfile.demo();
      expect(demo.availableModes, [AppMode.student]);

      const parent = UserProfile(id: 2, name: 'ولي', role: AppRole.parent);
      expect(parent.availableModes, [AppMode.student]);

      // A pure supervisor never gets the student surface.
      expect(_legacySupervisor.availableModes, [AppMode.supervisor]);
      expect(_legacySupervisor.supportsMode(AppMode.student), isFalse);
    });

    test('supervisor surface', () {
      expect(_legacySupervisor.availableModes, [AppMode.supervisor]);
      expect(_legacySupervisor.defaultMode, AppMode.supervisor);
      expect(_legacySupervisor.landingPathForMode(AppMode.supervisor), '/admin/courses');

      const admin = UserProfile(id: 3, name: 'مدير', role: AppRole.admin);
      expect(admin.availableModes, [AppMode.supervisor]);
      expect(admin.landingPathForMode(AppMode.supervisor), '/admin/courses');

      // Supervisor with students only lands on content.
      expect(
        _dualSupervisorTeacher.landingPathForMode(AppMode.supervisor),
        '/admin/content',
      );
    });

    test('teacher surface', () {
      expect(_teacherOnly.availableModes, [AppMode.teacher]);
      expect(_teacherOnly.defaultMode, AppMode.teacher);
      expect(_teacherOnly.landingPathForMode(AppMode.teacher), '/teacher/today');

      // Legacy teacher-only profile (no mode maps) keeps the teacher surface.
      const legacyTeacher = UserProfile(
        id: 4,
        name: 'معلم',
        role: AppRole.teacher,
        sections: [AppSection.teacher],
      );
      expect(legacyTeacher.availableModes, [AppMode.teacher]);
    });

    test('pure admin with an empty teacher map is excluded from teacher mode', () {
      expect(_adminWithTeacherSection.availableModes, [AppMode.supervisor]);
      expect(_adminWithTeacherSection.supportsMode(AppMode.teacher), isFalse);
    });

    test('dual supervisor + teacher keeps the teacher surface', () {
      expect(_dualSupervisorTeacher.availableModes, [
        AppMode.supervisor,
        AppMode.teacher,
      ]);
      expect(_dualSupervisorTeacher.supportsMode(AppMode.teacher), isTrue);
      expect(_dualSupervisorTeacher.supportsMode(AppMode.student), isFalse);
    });

    test('admin who actually teaches keeps the teacher surface', () {
      expect(_adminWhoTeaches.availableModes, [
        AppMode.supervisor,
        AppMode.teacher,
      ]);
    });

    test('dual student + supervisor defaults to student like firstSectionPath', () {
      expect(_dualStudentSupervisor.availableModes, [
        AppMode.student,
        AppMode.supervisor,
      ]);
      expect(_dualStudentSupervisor.defaultMode, AppMode.student);
      expect(firstSectionPath(_dualStudentSupervisor), '/my-progress');
      expect(
        _dualStudentSupervisor.landingPathForMode(AppMode.supervisor),
        '/admin/content',
      );
    });

    test('triple-mode account lists all three surfaces in order', () {
      expect(_tripleMode.availableModes, [
        AppMode.student,
        AppMode.supervisor,
        AppMode.teacher,
      ]);
      expect(_tripleMode.defaultMode, AppMode.student);
    });

    test('no-access accounts keep a safe landing', () {
      expect(landingPathForActiveMode(_noAccess, AppMode.student), '/admin/account');
      expect(landingPathForActiveMode(_noAccess, _noAccess.defaultMode), '/admin/account');
      expect(
        landingPathForActiveMode(_dualStudentSupervisor, AppMode.supervisor),
        '/admin/content',
      );
      // An unsupported explicit mode falls back to the profile default.
      expect(
        landingPathForActiveMode(_dualStudentSupervisor, AppMode.teacher),
        '/my-progress',
      );
    });

    test('AuthAuthenticated.activeMode ignores an unsupported explicit mode', () {
      const auth = AuthAuthenticated(_dualStudentSupervisor, mode: AppMode.teacher);
      expect(auth.activeMode, AppMode.student);
      const explicit = AuthAuthenticated(_dualStudentSupervisor, mode: AppMode.supervisor);
      expect(explicit.activeMode, AppMode.supervisor);
    });
  });

  // ── Capability isolation ──────────────────────────────────────────────────

  group('Capability isolation', () {
    test('supervisor surface ignores teacher-only caps on a dual account', () {
      final caps = _dualSupervisorTeacher.capabilitiesForMode(teacher: false);
      expect(caps.keys, ['students']);
      expect(_dualSupervisorTeacher.supervisorCanView('students'), isTrue);
      expect(_dualSupervisorTeacher.supervisorCanView('courses'), isFalse);
      expect(_dualSupervisorTeacher.supervisorCanView('teams'), isFalse);
      expect(_dualSupervisorTeacher.supervisorCanView('attendance'), isFalse);
      expect(adminLandingPath(_dualSupervisorTeacher), '/admin/content');
    });

    test('teacher surface ignores supervisor grants on a dual account', () {
      final caps = _dualSupervisorTeacher.capabilitiesForMode(teacher: true);
      expect(caps.keys, ['attendance']);
      expect(_dualSupervisorTeacher.teacherCanView('students'), isFalse);
      expect(_dualSupervisorTeacher.teacherCanEdit('students'), isFalse);
      expect(_dualSupervisorTeacher.teacherCanEdit('attendance'), isTrue);
    });

    test('supervisor map never falls back to the union when teacher caps exist', () {
      const partial = UserProfile(
        id: 21,
        name: 'مزدوج',
        role: AppRole.supervisor,
        sections: [AppSection.supervisor, AppSection.teacher],
        permissions: {
          'students': ModulePermission(module: 'students', canView: true),
          'attendance': ModulePermission(module: 'attendance', canView: true),
        },
        teacherCapabilities: {
          'attendance': ModulePermission(module: 'attendance', canView: true),
        },
      );
      expect(partial.capabilitiesForMode(teacher: false), isEmpty);
      expect(partial.supervisorCanView('students'), isFalse);
      expect(partial.capabilitiesForMode(teacher: true).keys, ['attendance']);
    });

    test('admin dock reads the supervisor map only', () {
      final dualTabs = adminTabsFor(_dualSupervisorTeacher).map((t) => t.path);
      expect(dualTabs, ['/admin/students', '/admin/account']);
    });

    test('legacy union-only profiles keep the union fallback', () {
      expect(
        _legacySupervisor.capabilitiesForMode(teacher: false).keys,
        ['courses'],
      );
      expect(adminLandingPath(_legacySupervisor), '/admin/courses');
      expect(
        adminTabsFor(_legacySupervisor).map((t) => t.path),
        ['/admin/courses', '/admin/account'],
      );

      const legacyTeacher = UserProfile(
        id: 22,
        name: 'معلم',
        role: AppRole.teacher,
        sections: [AppSection.teacher],
        permissions: {
          'attendance': ModulePermission(module: 'attendance', canView: true),
        },
      );
      expect(
        legacyTeacher.capabilitiesForMode(teacher: true).keys,
        ['attendance'],
      );
      expect(
        legacyTeacher.capabilitiesForMode(teacher: false).keys,
        ['attendance'],
      );
    });

    testWidgets('canViewModule resolves capabilities for the surface on screen', (
      tester,
    ) async {
      final cubit = await _cubitFor(_dualSupervisorTeacher);
      Widget probe(String tag) => Scaffold(
        body: Builder(
          builder: (context) => Text(
            '$tag:'
            '${canViewModule(context, 'students')}:'
            '${canViewModule(context, 'attendance')}:'
            '${canEditModule(context, 'attendance')}',
          ),
        ),
      );
      final router = GoRouter(
        initialLocation: '/admin/probe',
        routes: [
          GoRoute(path: '/admin/probe', builder: (_, _) => probe('admin')),
          GoRoute(path: '/teacher/probe', builder: (_, _) => probe('teacher')),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(cubit, router));
      await tester.pumpAndSettle();
      expect(find.text('admin:true:false:false'), findsOneWidget);

      router.go('/teacher/probe');
      await tester.pumpAndSettle();
      expect(find.text('teacher:false:true:true'), findsOneWidget);

      // The probe routes are not guarded; the active mode stays untouched.
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.supervisor);
    });
  });

  // ── AuthCubit active mode ─────────────────────────────────────────────────

  group('AuthCubit active mode', () {
    test('switchMode updates state, notifies, clears cache and persists', () async {
      final memory = _MemoryStorage();
      var notifies = 0;
      final cubit = await _cubitFor(
        _dualStudentSupervisor,
        modeStore: memory,
        onChanged: () => notifies++,
      );

      final restored = cubit.state as AuthAuthenticated;
      expect(restored.mode, isNull);
      expect(restored.activeMode, AppMode.student);

      ScreenCache.instance.write('cached', 'value');
      expect(ScreenCache.instance.read<String>('cached'), 'value');

      final before = notifies;
      expect(cubit.switchMode(AppMode.supervisor), isTrue);
      final switched = cubit.state as AuthAuthenticated;
      expect(switched.mode, AppMode.supervisor);
      expect(switched.activeMode, AppMode.supervisor);
      expect(notifies, before + 1, reason: 'router must re-evaluate redirects');
      expect(ScreenCache.instance.read<String>('cached'), isNull);

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(memory.modes[10], 'supervisor');

      // Unsupported mode: no-op (no state change, no notify).
      final after = notifies;
      expect(cubit.switchMode(AppMode.teacher), isFalse);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.supervisor);
      expect(notifies, after);

      // The saved mode is restored for the same account on the next session.
      final next = await _cubitFor(_dualStudentSupervisor, modeStore: memory);
      expect((next.state as AuthAuthenticated).activeMode, AppMode.supervisor);
    });

    test('stale saved mode falls back to the derived default', () async {
      final memory = _MemoryStorage()..modes[10] = 'teacher';
      final cubit = await _cubitFor(_dualStudentSupervisor, modeStore: memory);
      final auth = cubit.state as AuthAuthenticated;
      expect(auth.mode, isNull);
      expect(auth.activeMode, AppMode.student);
    });

    test('syncModeForSurface aligns the mode without notifying the router', () async {
      var notifies = 0;
      final cubit = await _cubitFor(
        _dualStudentSupervisor,
        onChanged: () => notifies++,
      );
      final before = notifies;
      expect(cubit.syncModeForSurface(AppMode.supervisor), isTrue);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.supervisor);
      expect(notifies, before, reason: 'must not re-enter the router redirect');
      expect(cubit.syncModeForSurface(AppMode.supervisor), isFalse);
      expect(cubit.syncModeForSurface(AppMode.teacher), isFalse);
    });

    test('switchAccount restores each account its own saved mode', () async {
      const accountB = UserProfile(
        id: 20,
        name: 'طالبة ومشرفة',
        role: AppRole.supervisor,
        studentId: 8,
        sections: [AppSection.student, AppSection.supervisor],
        permissions: {
          'students': ModulePermission(module: 'students', canView: true),
        },
        supervisorCapabilities: {
          'students': ModulePermission(module: 'students', canView: true),
        },
      );
      final memory = _MemoryStorage()..modes[20] = 'supervisor';
      final repo = _MultiAccountRepository(_dualTeacherA, memory, {
        11: _dualTeacherA,
        20: accountB,
      });
      final cubit = await _cubitFor(
        _dualTeacherA,
        repository: repo,
        modeStore: memory,
      );
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.supervisor);

      expect(cubit.switchMode(AppMode.teacher), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(memory.modes[11], 'teacher');

      await cubit.switchAccount(20);
      expect((cubit.state as AuthAuthenticated).profile.id, 20);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.supervisor);

      await cubit.switchAccount(11);
      expect((cubit.state as AuthAuthenticated).profile.id, 11);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.teacher);
    });

    test('refreshProfile keeps the current mode while still supported', () async {
      final memory = _MemoryStorage();
      final cubit = await _cubitFor(_dualStudentSupervisor, modeStore: memory);
      expect(cubit.switchMode(AppMode.supervisor), isTrue);
      await cubit.refreshProfile();
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.supervisor);
    });
  });

  // ── Route guards ──────────────────────────────────────────────────────────

  group('Route guards', () {
    testWidgets("'/' lands on the active mode landing when still valid", (
      tester,
    ) async {
      final cubit = await _cubitFor(_dualStudentSupervisor);
      cubit.switchMode(AppMode.supervisor);
      final router = _router(initialLocation: '/');
      addTearDown(router.dispose);

      await tester.pumpWidget(_app(cubit, router));
      await tester.pumpAndSettle();
      expect(find.text('admin-content'), findsOneWidget);
      expect(find.text('student-home'), findsNothing);
    });

    testWidgets("'/' keeps firstSectionPath when no explicit mode was chosen", (
      tester,
    ) async {
      final student = await _cubitFor(
        const UserProfile(id: 40, name: 'طالب', role: AppRole.student),
      );
      final router = _router(initialLocation: '/');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(student, router));
      await tester.pumpAndSettle();
      expect(find.text('student-home'), findsOneWidget);
    });

    testWidgets('hitting another available surface syncs the active mode', (
      tester,
    ) async {
      final cubit = await _cubitFor(_dualStudentSupervisor);
      final router = _router(initialLocation: '/my-progress');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(cubit, router));
      await tester.pumpAndSettle();
      expect(find.text('student-home'), findsOneWidget);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.student);

      router.go('/admin/courses');
      await tester.pumpAndSettle();
      expect(find.text('admin-courses'), findsOneWidget);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.supervisor);

      router.go('/my-progress');
      await tester.pumpAndSettle();
      expect(find.text('student-home'), findsOneWidget);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.student);
    });

    testWidgets('unavailable surfaces redirect to /not-allowed', (tester) async {
      // Supervisor-only hitting the student surface.
      final supervisor = await _cubitFor(_legacySupervisor);
      final router = _router(initialLocation: '/my-progress');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(supervisor, router));
      await tester.pumpAndSettle();
      expect(find.text('not-allowed'), findsOneWidget);

      // Teacher-only hitting admin routes (account included: teachers have
      // /teacher/account) but keeping /teacher/today.
      final teacher = await _cubitFor(_teacherOnly);
      final router2 = _router(initialLocation: '/admin/courses');
      addTearDown(router2.dispose);
      await tester.pumpWidget(_app(teacher, router2));
      await tester.pumpAndSettle();
      expect(find.text('not-allowed'), findsOneWidget);

      router2.go('/admin/account');
      await tester.pumpAndSettle();
      expect(find.text('not-allowed'), findsOneWidget);

      router2.go('/teacher/today');
      await tester.pumpAndSettle();
      expect(find.text('teacher-today'), findsOneWidget);
      expect((teacher.state as AuthAuthenticated).activeMode, AppMode.teacher);
    });

    testWidgets('pure admin with empty teacher caps cannot enter teacher surface', (
      tester,
    ) async {
      final cubit = await _cubitFor(_adminWithTeacherSection);
      final router = _router(initialLocation: '/teacher/today');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(cubit, router));
      await tester.pumpAndSettle();
      expect(find.text('not-allowed'), findsOneWidget);

      router.go('/admin/courses');
      await tester.pumpAndSettle();
      expect(find.text('admin-courses'), findsOneWidget);
    });

    testWidgets('dual supervisor + teacher switches between both surfaces', (
      tester,
    ) async {
      final cubit = await _cubitFor(_dualSupervisorTeacher);
      final router = _router(initialLocation: '/admin/content');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(cubit, router));
      await tester.pumpAndSettle();
      expect(find.text('admin-content'), findsOneWidget);

      router.go('/teacher/today');
      await tester.pumpAndSettle();
      expect(find.text('teacher-today'), findsOneWidget);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.teacher);

      // '/'-style landing after the switch follows the teacher mode.
      router.go('/');
      await tester.pumpAndSettle();
      expect(find.text('teacher-today'), findsOneWidget);

      router.go('/my-progress');
      await tester.pumpAndSettle();
      expect(find.text('not-allowed'), findsOneWidget);
    });

    testWidgets('no-access account still reaches its profile/logout page', (
      tester,
    ) async {
      final cubit = await _cubitFor(_noAccess);
      final router = _router(initialLocation: '/');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(cubit, router));
      await tester.pumpAndSettle();
      expect(find.text('admin-account'), findsOneWidget);
    });

    testWidgets('shared follow-up pages stay reachable from other surfaces', (
      tester,
    ) async {
      // Teacher with the Excel ability (own route guard allows it).
      final excelTeacher = await _cubitFor(_teacherWithExcel);
      final router = _router(initialLocation: '/teacher/today');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(excelTeacher, router));
      await tester.pumpAndSettle();
      expect(find.text('teacher-today'), findsOneWidget);

      router.go('/admin/excel');
      await tester.pumpAndSettle();
      expect(find.text('admin-excel'), findsOneWidget);
      expect(
        (excelTeacher.state as AuthAuthenticated).activeMode,
        AppMode.teacher,
      );

      router.go('/admin/whatsapp-queue');
      await tester.pumpAndSettle();
      expect(find.text('admin-whatsapp-queue'), findsOneWidget);
      expect(
        (excelTeacher.state as AuthAuthenticated).activeMode,
        AppMode.teacher,
      );

      router.go('/admin/courses');
      await tester.pumpAndSettle();
      expect(find.text('not-allowed'), findsOneWidget);
    });

    testWidgets('guards stay permissive when AuthCubit is absent', (
      tester,
    ) async {
      final router = _router(initialLocation: '/my-progress');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(null, router));
      await tester.pumpAndSettle();
      expect(find.text('student-home'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  // ── ModeSwitcher ──────────────────────────────────────────────────────────

  group('ModeSwitcher', () {
    testWidgets('switches the real mode and routes to that mode landing', (
      tester,
    ) async {
      final cubit = await _cubitFor(_tripleMode);
      final router = _switcherRouter(initialLocation: '/my-progress');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(cubit, router));
      await tester.pumpAndSettle();

      expect(find.text('student-home'), findsOneWidget);
      for (final label in const ['الطالب', 'المشرف', 'المدرس']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.byTooltip('التبديل إلى وضع المدرس'), findsOneWidget);

      await tester.tap(find.text('المدرس'));
      await tester.pumpAndSettle();
      expect(find.text('teacher-today'), findsOneWidget);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.teacher);

      await tester.tap(find.text('المشرف'));
      await tester.pumpAndSettle();
      expect(find.text('admin-content'), findsOneWidget);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.supervisor);

      await tester.tap(find.text('الطالب'));
      await tester.pumpAndSettle();
      expect(find.text('student-home'), findsOneWidget);
      expect((cubit.state as AuthAuthenticated).activeMode, AppMode.student);
    });

    testWidgets('shows only the modes the account supports', (tester) async {
      final cubit = await _cubitFor(_dualStudentSupervisor);
      final router = _switcherRouter(initialLocation: '/my-progress');
      addTearDown(router.dispose);
      await tester.pumpWidget(_app(cubit, router));
      await tester.pumpAndSettle();

      expect(find.text('الطالب'), findsOneWidget);
      expect(find.text('المشرف'), findsOneWidget);
      expect(find.text('المدرس'), findsNothing);
    });

    testWidgets('hidden when the account has a single surface', (tester) async {
      final cubit = await _cubitFor(_legacySupervisor);
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const MaterialApp(
            home: Scaffold(body: Center(child: ModeSwitcher())),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ModeSwitcher), findsOneWidget);
      for (final label in const ['الطالب', 'المشرف', 'المدرس']) {
        expect(find.text(label), findsNothing, reason: label);
      }
    });

    testWidgets('fits a 320px app bar with three modes at text scale 1.3', (
      tester,
    ) async {
      final cubit = await _cubitFor(_tripleMode);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: const RaqimCoverScaffold(
              title: 'دوراتي',
              actions: [
                ModeSwitcher(),
                RaqimBarButton(iconName: RaqimIcons.bell),
                RaqimBarAvatar(label: 'ع'),
              ],
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final label in const ['الطالب', 'المشرف', 'المدرس']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });
  });
}
