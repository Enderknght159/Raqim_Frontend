import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/widgets/people_directory.dart';
import 'package:raqim/features/admin/presentation/widgets/team_types_sheet.dart';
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
  id: 31,
  name: 'مشرف الحلقات',
  username: 'frq-31',
  role: AppRole.supervisor,
  permissions: {
    'teams': ModulePermission(module: 'teams', canView: true, canEdit: true),
  },
);

const _teamViewer = UserProfile(
  id: 32,
  name: 'مشاهد الحلقات',
  username: 'frq-32',
  role: AppRole.supervisor,
  permissions: {'teams': ModulePermission(module: 'teams', canView: true)},
);

Future<AdminLocalRepository> _seed() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return AdminLocalRepository(db);
}

/// Serves server-shaped type metadata (`kind`, `teamsCount`, `isSystem`) over
/// the demo tables so the sheet's API-driven paths can be exercised.
class _TypeMetaRepository extends AdminLocalRepository {
  _TypeMetaRepository(super._database);

  List<AdminContentItem>? types;
  int? conflictCount;
  Object? deleteError;
  bool _failedDelete = false;
  int loads = 0;

  @override
  Future<List<AdminContentItem>> teamTypes() async {
    loads++;
    final current = types;
    if (current == null) return super.teamTypes();
    return [
      for (final type in current)
        if (_failedDelete && conflictCount != null)
          _copyType(type, teamsCount: conflictCount!)
        else
          type,
    ];
  }

  @override
  Future<void> deleteTeamType(int id) async {
    final error = deleteError;
    if (error != null) {
      _failedDelete = true;
      throw error;
    }
    await super.deleteTeamType(id);
  }
}

AdminContentItem _copyType(
  AdminContentItem type, {
  int? teamsCount,
  String? kind,
  bool? isSystem,
  TeamTypePermissions? permissions,
}) {
  return AdminContentItem(
    id: type.id,
    name: type.name,
    subtitle: type.subtitle,
    teamTypeKind: kind ?? type.teamTypeKind,
    teamTypeIsSystem: isSystem ?? type.teamTypeIsSystem,
    teamTypeTeamsCount: teamsCount ?? type.teamTypeTeamsCount,
    teamTypePermissions: permissions ?? type.teamTypePermissions,
  );
}

Future<_TypeMetaRepository> _seedTypes() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return _TypeMetaRepository(db);
}

Future<void> _pumpTypesSheet(
  WidgetTester tester,
  AdminLocalRepository repository, {
  UserProfile profile = _teamEditor,
  Size size = const Size(1000, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final auth = AuthCubit(_FakeAuthRepository(profile));
  addTearDown(auth.close);
  await auth.restoreSession();

  await tester.pumpWidget(
    BlocProvider<AuthCubit>.value(
      value: auth,
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Scaffold(
          body: AdminRepositoryScope(
            repository: repository,
            child: TeamTypesSheet(repository: repository),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<List<String>> _pump(
  WidgetTester tester,
  AdminLocalRepository repository, {
  UserProfile profile = _teamEditor,
  Size size = const Size(1000, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final routes = <String>[];
  Widget app = MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: Scaffold(
      body: AdminPeopleTeamsPane(
        revision: 0,
        openRoute: (path) async => routes.add(path),
      ),
    ),
  );
  final auth = AuthCubit(_FakeAuthRepository(profile));
  addTearDown(auth.close);
  await auth.restoreSession();
  app = BlocProvider<AuthCubit>.value(value: auth, child: app);

  await tester.pumpWidget(
    AdminRepositoryScope(repository: repository, child: app),
  );
  await tester.pumpAndSettle();
  return routes;
}

void main() {
  setUp(ScreenCache.instance.clear);

  testWidgets('create and type actions are gated by teams edit permission', (
    tester,
  ) async {
    final repo = await _seed();
    await _pump(tester, repo, profile: _teamViewer);

    expect(find.byKey(const Key('teams-create')), findsNothing);
    expect(find.byKey(const Key('teams-types')), findsNothing);

    await _pump(tester, repo);
    expect(find.byKey(const Key('teams-create')), findsOneWidget);
    expect(find.byKey(const Key('teams-types')), findsOneWidget);
  });

  testWidgets('create validates name and type, saves, and opens the new team', (
    tester,
  ) async {
    final repo = await _seed();
    await repo.addTeamType('تسميع');
    final routes = await _pump(tester, repo);

    await tester.tap(find.byKey(const Key('teams-create')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('team-name-field')), findsOneWidget);

    await tester.tap(find.byKey(const Key('team-save')));
    await tester.pump();
    expect(find.text('أدخل اسم الحلقة أولًا.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('team-name-field')),
      'حلقة الفجر',
    );
    await tester.tap(find.byKey(const Key('team-save')));
    await tester.pump();
    expect(find.text('اختر نوع الحلقة.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('team-type-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسميع').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('team-open-after')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('team-save')));
    await tester.pumpAndSettle();

    final teams = await repo.teams();
    expect(teams.single.name, 'حلقة الفجر');
    expect(teams.single.typeName, 'تسميع');
    expect(find.text('حلقة الفجر'), findsOneWidget);
    expect(routes, ['/admin/teams/${teams.single.id}']);
  });

  testWidgets('edit pre-fills the team and persists the rename', (
    tester,
  ) async {
    final repo = await _seed();
    await repo.addTeamType('تسميع');
    final type = (await repo.teamTypes()).single;
    await repo.addTeam(
      name: 'حلقة النور',
      teamTypeId: type.id,
      typeName: type.name,
    );
    final team = (await repo.teams()).single;
    await _pump(tester, repo);

    await tester.tap(find.byKey(Key('team-edit-${team.id}')));
    await tester.pumpAndSettle();
    expect(find.text('تعديل الحلقة'), findsOneWidget);
    final field = tester.widget<TextField>(
      find.byKey(const Key('team-name-field')),
    );
    expect(field.controller?.text, 'حلقة النور');

    await tester.enterText(
      find.byKey(const Key('team-name-field')),
      'حلقة الفجر',
    );
    await tester.tap(find.byKey(const Key('team-save')));
    await tester.pumpAndSettle();

    expect((await repo.teams()).single.name, 'حلقة الفجر');
    expect(find.text('حلقة الفجر'), findsOneWidget);
  });

  testWidgets('adds a new team type from the types manager', (tester) async {
    final repo = await _seed();
    await repo.addTeamType('تسميع');
    await _pump(tester, repo);

    await tester.tap(find.byKey(const Key('teams-types')));
    await tester.pumpAndSettle();
    expect(find.text('أنواع الحلقات'), findsOneWidget);

    await tester.tap(find.text('نوع جديد'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('type-name-field')),
      'نوع تجريبي',
    );
    await tester.tap(find.byKey(const Key('type-save')));
    await tester.pumpAndSettle();

    expect(find.text('نوع تجريبي'), findsOneWidget);
    final names = (await repo.teamTypes()).map((type) => type.name);
    expect(names, contains('نوع تجريبي'));
  });

  testWidgets('used types cannot be deleted; unused ones are confirmed', (
    tester,
  ) async {
    final repo = await _seed();
    await repo.addTeamType('مستخدم');
    await repo.addTeamType('حر');
    final types = await repo.teamTypes();
    final used = types.firstWhere((type) => type.name == 'مستخدم');
    final free = types.firstWhere((type) => type.name == 'حر');
    await repo.addTeam(
      name: 'حلقة النور',
      teamTypeId: used.id,
      typeName: used.name,
    );
    await _pump(tester, repo);

    await tester.tap(find.byKey(const Key('teams-types')));
    await tester.pumpAndSettle();
    expect(find.text('مستخدم في 1 حلقة'), findsOneWidget);

    await tester.tap(find.byKey(Key('type-delete-${used.id}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('مستخدم في 1 حلقة'), findsWidgets);
    expect(find.byKey(Key('type-delete-${used.id}')), findsOneWidget);

    await tester.tap(find.byKey(Key('type-delete-${free.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'حذف'));
    await tester.pumpAndSettle();

    expect(find.byKey(Key('type-delete-${free.id}')), findsNothing);
    final names = (await repo.teamTypes()).map((type) => type.name);
    expect(names, isNot(contains('حر')));
  });

  testWidgets('the teams segment and create form fit a 320px window', (
    tester,
  ) async {
    final repo = await _seed();
    await repo.addTeamType('تسميع');
    await _pump(tester, repo, size: const Size(320, 1600));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('teams-create')), findsOneWidget);

    await tester.tap(find.byKey(const Key('teams-create')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('team-name-field')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the API teamsCount instead of the derived team count', (
    tester,
  ) async {
    final repo = await _seedTypes();
    await repo.addTeamType('تسميع');
    final base = (await repo.teamTypes()).single;
    await repo.addTeam(name: 'حلقة ١', teamTypeId: base.id, typeName: base.name);
    await repo.addTeam(name: 'حلقة ٢', teamTypeId: base.id, typeName: base.name);
    repo.types = [_copyType(base, teamsCount: 3)];

    await _pumpTypesSheet(tester, repo);

    expect(find.text('مستخدم في 3 حلقة'), findsOneWidget);
    expect(find.text('مستخدم في 2 حلقة'), findsNothing);
  });

  testWidgets('falls back to the derived count when teamsCount is absent', (
    tester,
  ) async {
    final repo = await _seedTypes();
    await repo.addTeamType('تسميع');
    final base = (await repo.teamTypes()).single;
    await repo.addTeam(name: 'حلقة ١', teamTypeId: base.id, typeName: base.name);
    await repo.addTeam(name: 'حلقة ٢', teamTypeId: base.id, typeName: base.name);
    repo.types = [_copyType(base, teamsCount: 0)];

    await _pumpTypesSheet(tester, repo);

    expect(find.text('مستخدم في 2 حلقة'), findsOneWidget);
  });

  testWidgets('system types stay read-only and non-deletable', (tester) async {
    final repo = await _seedTypes();
    repo.types = const [
      AdminContentItem(
        id: 9001,
        name: 'القرآن الكريم',
        teamTypeKind: 'quran',
        teamTypeIsSystem: true,
        teamTypeTeamsCount: 4,
      ),
    ];

    await _pumpTypesSheet(tester, repo);

    expect(find.text('نظامي'), findsOneWidget);
    expect(find.byKey(const Key('type-delete-9001')), findsNothing);
    expect(find.byKey(const Key('type-edit-9001')), findsNothing);
    expect(find.text('مستخدم في 4 حلقة'), findsOneWidget);
  });

  testWidgets('surfaces a 409 delete conflict from the server', (
    tester,
  ) async {
    final repo = await _seedTypes();
    await repo.addTeamType('نوع حر');
    final base = (await repo.teamTypes()).single;
    repo.types = [_copyType(base, teamsCount: 0)];
    repo.conflictCount = 2;
    repo.deleteError = const ApiException(
      code: 'E10',
      statusCode: 409,
      messageAr: 'النوع مستخدم من قبل حلقات',
    );

    await _pumpTypesSheet(tester, repo);

    await tester.tap(find.byKey(Key('type-delete-${base.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'حذف'));
    await tester.pumpAndSettle();

    expect(find.textContaining('مستخدم في 2 حلقة'), findsWidgets);
    expect(find.byKey(Key('type-delete-${base.id}')), findsOneWidget);
  });

  testWidgets('maps the stable kind to the type icon', (tester) async {
    final repo = await _seedTypes();
    repo.types = const [
      AdminContentItem(
        id: 101,
        name: 'القرآن الكريم',
        teamTypeKind: 'quran',
        teamTypeIsSystem: true,
      ),
      AdminContentItem(
        id: 102,
        name: 'العلوم الشرعية',
        teamTypeKind: 'general',
        teamTypeIsSystem: true,
      ),
      AdminContentItem(id: 103, name: 'حلقة متون', teamTypeKind: 'matn'),
      AdminContentItem(id: 104, name: 'حلقة تحفيظ', teamTypeKind: 'halaqa'),
      AdminContentItem(id: 105, name: 'نوع مخصص', teamTypeKind: 'custom'),
    ];

    await _pumpTypesSheet(tester, repo);

    Icon iconOf(int id) =>
        tester.widget<Icon>(find.byKey(Key('type-icon-$id')));

    expect(iconOf(101).icon, Icons.menu_book_outlined);
    expect(iconOf(102).icon, Icons.auto_stories_outlined);
    expect(iconOf(103).icon, Icons.auto_stories_outlined);
    expect(iconOf(104).icon, Icons.menu_book_outlined);
    expect(iconOf(105).icon, Icons.category_outlined);
  });

  testWidgets('the types sheet fits a 320px window', (tester) async {
    final repo = await _seedTypes();
    await repo.addTeamType('تسميع');
    final base = (await repo.teamTypes()).single;
    repo.types = [_copyType(base, teamsCount: 1)];

    await _pumpTypesSheet(tester, repo, size: const Size(320, 1200));

    expect(tester.takeException(), isNull);
    expect(find.byKey(Key('type-delete-${base.id}')), findsOneWidget);
  });
}
