import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_teams_screen.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/module_permission.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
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

const _teamEditor = UserProfile(
  id: 41,
  name: 'مشرف الحلقات',
  username: 'frq-41',
  role: AppRole.supervisor,
  permissions: {
    'teams': ModulePermission(module: 'teams', canView: true, canEdit: true),
  },
);

const _teamViewer = UserProfile(
  id: 42,
  name: 'مشاهد الحلقات',
  username: 'frq-42',
  role: AppRole.supervisor,
  permissions: {'teams': ModulePermission(module: 'teams', canView: true)},
);

/// Adds a system team type beside the real custom ones, like the API does.
class _SystemTypeRepo extends AdminLocalRepository {
  _SystemTypeRepo(super._database);

  static const systemType = AdminContentItem(
    id: 9001,
    name: 'نوع أساسي',
    teamTypeIsSystem: true,
  );

  @override
  Future<List<AdminContentItem>> teamTypes() async => [
    ...await super.teamTypes(),
    systemType,
  ];
}

Future<_SystemTypeRepo> _seed() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return _SystemTypeRepo(db);
}

Future<void> _pump(
  WidgetTester tester,
  AdminLocalRepository repository, {
  UserProfile profile = _teamEditor,
}) async {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final auth = AuthCubit(_FakeAuthRepository(profile));
  addTearDown(auth.close);
  await auth.restoreSession();

  await tester.pumpWidget(
    BlocProvider<AuthCubit>.value(
      value: auth,
      child: AdminRepositoryScope(
        repository: repository,
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: const AdminTeamsScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  // The types section is staggered by 120ms; settle its delayed timer too.
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

void main() {
  setUp(ScreenCache.instance.clear);

  testWidgets('view-only teams reads without add or delete affordances', (
    tester,
  ) async {
    final repo = await _seed();
    await repo.addTeamType('نوع مخصص');
    final custom = (await repo.teamTypes()).firstWhere(
      (type) => !type.teamTypeIsSystem,
    );

    await _pump(tester, repo, profile: _teamViewer);

    expect(find.byKey(const Key('legacy-teams-readonly')), findsOneWidget);
    expect(find.byKey(const Key('legacy-add-team')), findsNothing);
    expect(find.byKey(const Key('legacy-add-type')), findsNothing);
    expect(find.byKey(Key('legacy-type-delete-${custom.id}')), findsNothing);
    // The type itself stays visible in the read-only list.
    expect(find.text('نوع مخصص'), findsOneWidget);
  });

  testWidgets('editors get add actions and system types are not deletable', (
    tester,
  ) async {
    final repo = await _seed();
    await repo.addTeamType('نوع مخصص');
    final custom = (await repo.teamTypes()).firstWhere(
      (type) => !type.teamTypeIsSystem,
    );

    await _pump(tester, repo);

    expect(find.byKey(const Key('legacy-teams-readonly')), findsNothing);
    expect(find.byKey(const Key('legacy-add-team')), findsOneWidget);
    expect(find.byKey(const Key('legacy-add-type')), findsOneWidget);
    expect(find.byKey(Key('legacy-type-delete-${custom.id}')), findsOneWidget);
    expect(
      find.byKey(Key('legacy-type-delete-${_SystemTypeRepo.systemType.id}')),
      findsNothing,
    );
    expect(find.text('نوع أساسي'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
  });

  testWidgets('deleting an unused custom type still asks for confirmation', (
    tester,
  ) async {
    final repo = await _seed();
    await repo.addTeamType('نوع مخصص');
    final custom = (await repo.teamTypes()).firstWhere(
      (type) => !type.teamTypeIsSystem,
    );

    await _pump(tester, repo);

    await tester.tap(find.byKey(Key('legacy-type-delete-${custom.id}')));
    await tester.pumpAndSettle();
    expect(find.text('حذف نوع الحلقة'), findsOneWidget);

    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();
    expect(find.text('نوع مخصص'), findsNothing);

    final names = (await repo.teamTypes()).map((type) => type.name);
    expect(names, isNot(contains('نوع مخصص')));
  });
}
