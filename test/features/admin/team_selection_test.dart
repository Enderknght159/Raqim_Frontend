import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_team_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/selection_action_bar.dart';
import 'package:raqim/features/admin/presentation/widgets/student_selection.dart';
import 'package:raqim/features/admin/presentation/widgets/student_tile.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/module_permission.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Fixture {
  _Fixture(this.repository, this.teamId, this.memberIds);

  final AdminLocalRepository repository;
  final int teamId;
  final List<int> memberIds;
}

Future<_Fixture> _seed(List<String> names) async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  final repository = AdminLocalRepository(db);
  await repository.addTeam(name: 'حلقة النور', typeName: 'حلقة');
  final team = (await repository.teams()).single;
  final ids = <int>[];
  for (final name in names) {
    ids.add(await repository.addStudent(name: name, teamId: team.id));
  }
  return _Fixture(repository, team.id, ids);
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

const _teamEditor = UserProfile(
  id: 21,
  name: 'مشرف الحلقات',
  username: 'frq-21',
  role: AppRole.supervisor,
  permissions: {
    'teams': ModulePermission(module: 'teams', canView: true, canEdit: true),
  },
);

const _exporter = UserProfile(
  id: 22,
  name: 'مشرف التصدير',
  username: 'frq-22',
  role: AppRole.supervisor,
  permissions: {
    'teams': ModulePermission(module: 'teams', canView: true, canEdit: true),
  },
  specialAbilities: ['barcodeExport', 'messagesExport'],
);

Future<void> _pump(
  WidgetTester tester,
  _Fixture fixture, {
  UserProfile? profile,
  Size size = const Size(900, 1600),
  bool push = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final teamScreen = AdminTeamScreen(
    teamId: fixture.teamId,
    initialName: 'حلقة النور',
  );
  Widget app = MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: push
        ? Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute<void>(builder: (_) => teamScreen)),
                  child: const Text('فتح'),
                ),
              ),
            ),
          )
        : teamScreen,
  );
  if (profile != null) {
    final auth = AuthCubit(_FakeAuthRepository(profile));
    addTearDown(auth.close);
    await auth.restoreSession();
    app = BlocProvider<AuthCubit>.value(value: auth, child: app);
  }
  await tester.pumpWidget(
    AdminRepositoryScope(repository: fixture.repository, child: app),
  );
  await tester.pumpAndSettle();
  if (push) {
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUp(ScreenCache.instance.clear);

  testWidgets('تحديد enters selection, select-all covers the visible members '
      'and a search keeps hidden picks', (tester) async {
    final fixture = await _seed(const ['أحمد علي', 'بدر سالم', 'خالد عمر']);
    await _pump(tester, fixture);

    expect(find.text('الطلاب (3)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('team-select-toggle')));
    await tester.pumpAndSettle();
    expect(find.byType(AdminStudentTile), findsNWidgets(3));
    expect(
      find.byKey(AdminStudentTile.checkboxKey(fixture.memberIds.first)),
      findsOneWidget,
    );

    await tester.tap(find.byKey(StudentSelectionHeader.selectAllKey));
    await tester.pumpAndSettle();
    expect(find.text('3 محدد'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('team-member-search')), 'بدر');
    await tester.pumpAndSettle();

    expect(find.text('أحمد علي'), findsNothing);
    expect(find.text('بدر سالم'), findsOneWidget);
    expect(find.text('3 محدد'), findsOneWidget);
    expect(find.text('إلغاء التحديد'), findsOneWidget);

    await tester.tap(find.byKey(StudentSelectionHeader.closeKey));
    await tester.pumpAndSettle();
    expect(find.text('تحديد'), findsOneWidget);
    expect(find.byType(AdminStudentTile), findsOneWidget);
  });

  testWidgets('long-press starts a selection with that member', (tester) async {
    final fixture = await _seed(const ['أحمد علي', 'بدر سالم']);
    await _pump(tester, fixture);

    await tester.longPress(find.text('بدر سالم'));
    await tester.pumpAndSettle();

    expect(find.text('1 محدد'), findsOneWidget);
    expect(find.text('الطلاب (2)'), findsOneWidget);
  });

  testWidgets('barcode and message are hidden without their abilities', (
    tester,
  ) async {
    final fixture = await _seed(const ['أحمد علي', 'بدر سالم']);
    await _pump(tester, fixture, profile: _teamEditor);

    await tester.tap(find.byKey(const Key('team-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أحمد علي'));
    await tester.pumpAndSettle();

    expect(find.text('1 محدد'), findsOneWidget);
    expect(find.text('باركود'), findsNothing);
    expect(find.text('رسالة'), findsNothing);
    expect(find.byKey(SelectionActionBar.moreKey), findsOneWidget);

    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();
    expect(find.text('إزالة من الحلقة'), findsOneWidget);
    expect(find.text('رسالة مخصصة'), findsNothing);
  });

  testWidgets('barcode and message appear with their abilities', (
    tester,
  ) async {
    final fixture = await _seed(const ['أحمد علي', 'بدر سالم']);
    await _pump(tester, fixture, profile: _exporter);

    await tester.tap(find.byKey(const Key('team-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أحمد علي'));
    await tester.pumpAndSettle();

    expect(find.text('باركود'), findsOneWidget);
    expect(find.text('رسالة'), findsOneWidget);
  });

  testWidgets('selection message opens phones, overflow opens the composer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final fixture = await _seed(const ['أحمد علي']);
    await _pump(tester, fixture, profile: _exporter);

    await tester.tap(find.byKey(const Key('team-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أحمد علي'));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.tap(find.text('رسالة'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentPhonesSheet), findsOneWidget);
    expect(find.text('أرقام أحمد علي'), findsOneWidget);
    expect(find.text('عدد المستلمين'), findsNothing);
    expect(find.byKey(const Key('custom-message-body')), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(StudentPhonesSheet),
        matching: find.byTooltip('إغلاق'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(SelectionActionBar.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('رسالة مخصصة'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('custom-message-body')), findsOneWidget);
    expect(find.text('رسالة مخصصة (1)'), findsOneWidget);
    expect(find.byType(StudentPhonesSheet), findsNothing);
  });

  testWidgets(
    'removing a member confirms, refreshes the roster and the count',
    (tester) async {
      final fixture = await _seed(const ['أحمد علي', 'بدر سالم', 'خالد عمر']);
      await _pump(tester, fixture);
      expect(find.textContaining('3 طالبًا'), findsOneWidget);

      await tester.tap(find.byKey(const Key('team-select-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أحمد علي'));
      await tester.pumpAndSettle();
      expect(find.text('1 محدد'), findsOneWidget);

      await tester.tap(find.byKey(SelectionActionBar.moreKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إزالة من الحلقة'));
      await tester.pumpAndSettle();

      expect(find.textContaining('إزالة 1 طالب'), findsOneWidget);
      await tester.tap(find.text('إزالة'));
      await tester.pumpAndSettle();

      expect(find.text('الطلاب (2)'), findsOneWidget);
      expect(find.text('أحمد علي'), findsNothing);
      // The team cover meta carries the refreshed roster count.
      expect(find.textContaining('2 طالبًا'), findsOneWidget);
      expect(find.textContaining('3 طالبًا'), findsNothing);
      expect(
        await fixture.repository.teamStudents(fixture.teamId),
        hasLength(2),
      );
      expect((await fixture.repository.team(fixture.teamId))!.studentsCount, 2);
    },
  );

  testWidgets('back cancels selection instead of popping the team page', (
    tester,
  ) async {
    final fixture = await _seed(const ['أحمد علي', 'بدر سالم']);
    await _pump(tester, fixture, push: true);

    await tester.tap(find.byKey(const Key('team-select-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أحمد علي'));
    await tester.pumpAndSettle();
    expect(find.text('1 محدد'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('1 محدد'), findsNothing);
    expect(
      find.byKey(AdminStudentTile.checkboxKey(fixture.memberIds.first)),
      findsNothing,
    );
    expect(find.text('الطلاب (2)'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('الطلاب (2)'), findsNothing);
    expect(find.text('فتح'), findsOneWidget);
  });

  testWidgets('members list and selection bar fit at 320px', (tester) async {
    final fixture = await _seed(const [
      'عبد الرحمن عبد الله محمد الأحمدي الطويل',
      'بدر سالم',
    ]);
    await _pump(tester, fixture, size: const Size(320, 1600));
    expect(tester.takeException(), isNull, reason: 'initial layout');

    await tester.tap(find.byKey(const Key('team-select-toggle')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(StudentSelectionHeader.selectAllKey));
    await tester.pumpAndSettle();

    expect(find.text('2 محدد'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'selected layout');
  });
}
