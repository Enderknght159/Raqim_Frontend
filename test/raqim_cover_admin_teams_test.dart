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
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_team_screen.dart';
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
  id: 51,
  name: 'مشرف الحلقات',
  username: 'frq-51',
  role: AppRole.supervisor,
  permissions: {
    'teams': ModulePermission(module: 'teams', canView: true, canEdit: true),
  },
  specialAbilities: ['barcodeExport'],
);

class _Fixture {
  _Fixture(this.repository, this.teamId);

  final AdminLocalRepository repository;
  final int teamId;
}

Future<_Fixture> _seed() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  final repo = AdminLocalRepository(db);
  await repo.addTeamType('القرآن الكريم');
  final type = (await repo.teamTypes()).firstWhere(
    (t) => t.name == 'القرآن الكريم',
  );
  final teamId = await repo.addTeam(
    name: 'حلقة النور',
    teamTypeId: type.id,
    typeName: type.name,
    teacherName: 'أ. محمود عبد الله',
  );
  await repo.addStudent(name: 'أحمد علي', teamId: teamId);
  await repo.addStudent(name: 'بدر سالم', teamId: teamId);
  return _Fixture(repo, teamId);
}

Future<void> _pump(
  WidgetTester tester,
  AdminLocalRepository repo,
  Widget child, {
  Size size = const Size(390, 844),
  TextScaler? textScaler,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final auth = AuthCubit(_FakeAuthRepository(_teamEditor));
  addTearDown(auth.close);
  await auth.restoreSession();

  Widget app = MaterialApp(
    theme: AppTheme.light(),
    builder: (context, widget) {
      final rtl = Directionality(
        textDirection: TextDirection.rtl,
        child: widget!,
      );
      if (textScaler == null) return rtl;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: rtl,
      );
    },
    home: child,
  );
  app = BlocProvider<AuthCubit>.value(value: auth, child: app);
  await tester.pumpWidget(AdminRepositoryScope(repository: repo, child: app));
  await tester.pumpAndSettle();
  // The teams page staggers its last section by 120 ms.
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(ScreenCache.instance.clear);

  testWidgets('AdminTeamsScreen wears the d5 cover (308/green) with the '
      'wave-hi bob character and back bar', (tester) async {
    final fixture = await _seed();
    await _pump(tester, fixture.repository, const AdminTeamsScreen());

    final frame = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(frame.coverHeight, 308);
    expect(frame.backdrop, RaqimBackdropVariant.green);
    expect(frame.showBack, isTrue);
    expect(frame.title, 'الحلقات والمعلمون');

    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.waveHi);
    expect(character.width, 140);
    expect(character.bottom, 30);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.slow, isFalse);

    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('إضافة حلقة'), findsOneWidget);
    expect(find.byKey(const Key('legacy-add-team')), findsOneWidget);
    expect(find.byIcon(Icons.add_home_outlined), findsOneWidget);
    expect(find.text('الحلقات والمعلمون'), findsOneWidget);
    expect(find.text('إدارة الحلقات'), findsNothing);
    expect(find.text('نوع الحلقة إلزامي'), findsNothing);
    expect(find.text('المعلم اختياري'), findsNothing);
    expect(find.text('نوع الحلقة إلزامي · المعلم اختياري'), findsOneWidget);
    expect(find.text('الحلقات'), findsWidgets);
    expect(find.text('المعلمون'), findsOneWidget);
    expect(find.text('أنواع الحلقات'), findsOneWidget);
    expect(find.text('حلقة النور'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.text('أ. محمود عبد الله'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminTeamScreen wears the detail cover (324/deep) with the '
      'clipboard character and meta line', (tester) async {
    final fixture = await _seed();
    await _pump(
      tester,
      fixture.repository,
      AdminTeamScreen(
        teamId: fixture.teamId,
        initialName: 'حلقة النور',
        initialTypeName: 'القرآن الكريم',
      ),
    );

    final frame = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(frame.coverHeight, 324);
    expect(frame.backdrop, RaqimBackdropVariant.deep);
    expect(frame.showBack, isTrue);
    expect(frame.title, 'حلقة النور');
    expect(frame.subtitle, 'القرآن الكريم');

    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.clipboard);
    expect(character.width, 88);
    expect(character.bottom, 30);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.slow, isTrue);

    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('طباعة الباركودات'), findsOneWidget);
    expect(find.byTooltip('إزالة معلم الحلقة'), findsOneWidget);
    expect(find.text('حلقة النور'), findsWidgets);
    expect(find.text('القرآن الكريم'), findsWidgets);
    expect(find.text('أ. محمود عبد الله · 2 طالبًا'), findsOneWidget);
    expect(find.text('الطلاب (2)'), findsOneWidget);
    expect(find.text('معلم الحلقة'), findsOneWidget);
    expect(find.text('ملف المعلم'), findsOneWidget);
    expect(find.text('تحديد'), findsOneWidget);
    expect(find.byKey(const Key('team-member-search')), findsOneWidget);
    expect(find.text('أحمد علي'), findsOneWidget);
    expect(find.text('بدر سالم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminTeamsScreen does not overflow at 320px with text scale 1.3',
      (tester) async {
    final fixture = await _seed();
    await _pump(
      tester,
      fixture.repository,
      const AdminTeamsScreen(),
      size: const Size(320, 640),
      textScaler: const TextScaler.linear(1.3),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);
    expect(find.byKey(const Key('legacy-add-team')), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('AdminTeamScreen does not overflow at 320px with text scale 1.3',
      (tester) async {
    final fixture = await _seed();
    await _pump(
      tester,
      fixture.repository,
      AdminTeamScreen(
        teamId: fixture.teamId,
        initialName: 'حلقة النور',
        initialTypeName: 'القرآن الكريم',
      ),
      size: const Size(320, 640),
      textScaler: const TextScaler.linear(1.3),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('الطلاب (2)'), findsOneWidget);
  });
}
