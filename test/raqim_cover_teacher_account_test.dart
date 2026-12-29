import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/shared/mode_switcher.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/module_permission.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/teacher/presentation/screens/teacher_account_screen.dart';
import 'package:raqim/features/teacher/presentation/teacher_navigation.dart';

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

const UserProfile _teacher = UserProfile(
  id: 7,
  name: 'محمود السيد',
  username: 'frq-101',
  mosqueName: 'جامع الفرقان',
  mosqueCode: 'frq',
  role: AppRole.teacher,
  teacherCapabilities: {
    'teams': ModulePermission(module: 'teams', canView: true),
  },
);

/// Dual supervisor + teacher account: the teacher surface must keep the
/// masculine teacher label «معلم» (never «مشرف») and offer the mode switcher.
const UserProfile _dualSupervisorTeacher = UserProfile(
  id: 8,
  name: 'سلمى عبد الله',
  username: 'frq-202',
  mosqueName: 'جامع الفرقان',
  mosqueCode: 'frq',
  role: AppRole.supervisor,
  sections: [AppSection.teacher],
  teacherCapabilities: {
    'teams': ModulePermission(module: 'teams', canView: true),
  },
  supervisorCapabilities: {
    'courses': ModulePermission(module: 'courses', canView: true),
  },
);

Future<AdminLocalRepository> _repo() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return AdminLocalRepository(db);
}

Future<void> _pump(
  WidgetTester tester, {
  required AdminLocalRepository repo,
  UserProfile profile = _teacher,
  Size size = const Size(390, 844),
  TextScaler? textScaler,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final cubit = AuthCubit(_FakeAuthRepository(profile));
  addTearDown(cubit.close);
  await cubit.restoreSession();
  await tester.pumpWidget(
    AdminRepositoryScope(
      repository: repo,
      child: BlocProvider<AuthCubit>.value(
        value: cubit,
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: textScaler == null
              ? null
              : (context, widget) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                  child: widget!,
                ),
          home: const Scaffold(body: TeacherAccountScreen()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('TeacherAccountScreen uses the c4 deep cover, action and dock', (
    tester,
  ) async {
    final repo = await _repo();
    await _pump(tester, repo: repo);

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 292);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.title, 'حسابي');
    expect(scaffold.subtitle, 'المعلم');
    expect(scaffold.bottomBar, isA<TeacherDock>());
    expect(find.byType(RaqimCoverCharacter), findsNothing);

    // Floating bar: mode switcher first, then the existing calendar action.
    expect(scaffold.actions, hasLength(2));
    expect(scaffold.actions.first, isA<ModeSwitcher>());
    final action = tester.widget<RaqimBarButton>(find.byType(RaqimBarButton));
    expect(action.iconName, RaqimIcons.calendarCheck);
    expect(action.tooltip, 'اليوم');

    // Compact dock, selected on حسابي (index 2).
    final dock = tester.widget<TeacherDock>(find.byType(TeacherDock));
    expect(dock.selectedIndex, 2);

    // Cover identity: avatar letter, name, ONE meta line `@username · معلم`.
    // No mosque chip in the cover; the mosque stays in the sheet row.
    expect(find.text('م'), findsOneWidget);
    expect(find.text('محمود السيد'), findsWidgets);
    expect(find.text('@frq-101'), findsOneWidget);
    expect(find.text('معلم'), findsOneWidget);
    expect(find.byType(RaqimCoverChip), findsNothing);
    expect(find.byType(RaqimCoverBadge), findsNothing);

    // Prototype sheet texts + existing account editing fields and keys.
    expect(find.text('بيانات الحساب'), findsOneWidget);
    expect(find.byKey(const ValueKey('account-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('account-username')), findsOneWidget);
    expect(find.text('حلقاتي'), findsOneWidget);
    expect(find.text('حلقة القرآن - أ'), findsOneWidget);

    // Scroll to the write-keys section.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
    await tester.pumpAndSettle();
    expect(find.text('مفاتيح الكتابة'), findsOneWidget);
    expect(find.text('مشتقة من نوع الحلقة'), findsOneWidget);
    expect(find.text('لا CRUD على الكيانات'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('teacher-write-key-quranTasmi')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('teacher-write-key-matn')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('teacher-write-key-attendance')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('teacher-write-key-points')),
      findsOneWidget,
    );

    // Scroll to the account rows and the logout button (mosque row lives
    // here in the sheet, not in the cover).
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('تبديل الحساب'), findsOneWidget);
    expect(find.text('جامع الفرقان'), findsOneWidget);
    expect(find.text('تسجيل الخروج'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TeacherAccountScreen fits 320px with text scale 1.3', (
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
    expect(find.byType(TeacherDock), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Lay out the rest of the sheet (teams, keys, account rows, logout).
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('تسجيل الخروج'), findsOneWidget);
  });

  testWidgets(
    'dual supervisor + teacher stays masculine «معلم» with the mode switcher',
    (tester) async {
      final repo = await _repo();
      await _pump(
        tester,
        repo: repo,
        profile: _dualSupervisorTeacher,
        size: const Size(320, 640),
        textScaler: const TextScaler.linear(1.3),
      );

      final scaffold = tester.widget<RaqimCoverScaffold>(
        find.byType(RaqimCoverScaffold),
      );
      expect(scaffold.coverHeight, 292);
      expect(scaffold.actions.first, isA<ModeSwitcher>());
      expect(find.byType(ModeSwitcher), findsOneWidget);
      // Two surfaces (supervisor + teacher): the switcher renders its pill.
      expect(find.text('المشرف'), findsOneWidget);
      expect(find.text('المدرس'), findsOneWidget);

      // Cover identity stays on the teacher surface label.
      expect(find.text('@frq-202'), findsOneWidget);
      expect(find.text('معلم'), findsOneWidget);
      expect(find.text('مشرف'), findsNothing);
      expect(find.text('المشرفة'), findsNothing);
      expect(find.byType(RaqimCoverChip), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('تسجيل الخروج'), findsOneWidget);
    },
  );
}
