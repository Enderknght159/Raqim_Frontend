import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/config/app_config.dart';
import 'package:raqim/core/localization/app_localizations.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/widgets/people_directory.dart';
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

Future<Widget> _paneApp(
  AdminLocalRepository repository, {
  TextScaler? textScaler,
}) async {
  final auth = AuthCubit(_FakeAuthRepository(_teamEditor));
  addTearDown(auth.close);
  await auth.restoreSession();
  return AdminRepositoryScope(
    repository: repository,
    child: BlocProvider<AuthCubit>.value(
      value: auth,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale(AppConfig.defaultLocale),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates(),
        builder: textScaler == null
            ? null
            : (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: textScaler),
                child: child!,
              ),
        home: Scaffold(
          body: AdminPeopleTeamsPane(
            revision: 0,
            openRoute: (path) async {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('teams pane header fits 320px at text scale 1.3', (
    tester,
  ) async {
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = AdminLocalRepository(db);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      await _paneApp(repo, textScaler: const TextScaler.linear(1.3)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('الحلقات'), findsOneWidget);
    // Compact icon-only actions keep keys/tooltips and callbacks.
    expect(find.byKey(const Key('teams-create')), findsOneWidget);
    expect(find.byKey(const Key('teams-types')), findsOneWidget);
    expect(find.byTooltip('حلقة جديدة'), findsOneWidget);
    expect(find.byTooltip('أنواع الحلقات'), findsOneWidget);
  });

  testWidgets('teams pane keeps the labelled create button on wide layouts', (
    tester,
  ) async {
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = AdminLocalRepository(db);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 1000);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await _paneApp(repo));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('teams-create')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('teams-create')),
        matching: find.text('حلقة جديدة'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('teams-types')), findsOneWidget);
  });

  group('owned shared widgets use identity tokens only', () {
    const files = <String>[
      'lib/features/admin/presentation/widgets/people_directory.dart',
      'lib/features/admin/presentation/widgets/admin_role_badges.dart',
      'lib/features/admin/presentation/widgets/sort_sheet.dart',
      'lib/features/admin/presentation/widgets/selection_action_bar.dart',
      'lib/features/admin/presentation/widgets/student_selection.dart',
      'lib/features/admin/presentation/widgets/student_picker_field.dart',
      'lib/features/admin/presentation/widgets/student_team_actions_sheet.dart',
      'lib/features/admin/presentation/sheets/student_session_records_sheet.dart',
      'lib/shared/account_details_card.dart',
      'lib/shared/notifications_bell.dart',
      'lib/shared/mosque_account_avatar.dart',
      'lib/shared/coming_soon_screen.dart',
      'lib/shared/teacher_soon_screen.dart',
    ];
    const banned = <String>[
      'fontSize:',
      'BoxShadow(',
      'BackdropFilter(',
      'withValues(',
      'withOpacity(',
      'Gradient(',
      'Color(0x',
    ];

    for (final path in files) {
      test('$path has no raw sizes, alpha fills, shadows or gradients', () {
        final source = File(path).readAsStringSync();
        for (final token in banned) {
          expect(
            source.contains(token),
            isFalse,
            reason: '$path still contains `$token`',
          );
        }
      });
    }
  });
}
