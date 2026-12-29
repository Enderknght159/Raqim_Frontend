import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_loading.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
import 'package:raqim/features/admin/presentation/screens/admin_account_screen.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/shared/mode_switcher.dart';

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

/// Never finishes restoring, so the cubit stays in [AuthRestoring].
class _PendingAuthRepository extends _FakeAuthRepository {
  _PendingAuthRepository(super.profile);

  @override
  Future<UserProfile?> cachedProfile() async => null;

  @override
  Future<UserProfile> restoreSession() => Completer<UserProfile>().future;
}

const UserProfile _admin = UserProfile(
  id: 1,
  name: 'عبد الله الحرباوي',
  username: 'frq-admin',
  phone: '0500000001',
  mosqueName: 'جامع الفرقان',
  mosqueCode: 'frq',
  role: AppRole.admin,
);

const UserProfile _supervisor = UserProfile(
  id: 2,
  name: 'سارة العمر',
  username: 'frq-sup',
  mosqueName: 'جامع الفرقان',
  mosqueCode: 'frq',
  role: AppRole.supervisor,
);

Future<void> _pumpAccount(
  WidgetTester tester,
  UserProfile profile, {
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
    BlocProvider<AuthCubit>.value(
      value: cubit,
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: textScaler == null
            ? null
            : (context, widget) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                child: widget!,
              ),
        home: const AdminAccountScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'AdminAccountScreen uses the s10 deep cover, bell action and dock',
    (tester) async {
      await _pumpAccount(tester, _admin);

      final scaffold = tester.widget<RaqimCoverScaffold>(
        find.byType(RaqimCoverScaffold),
      );
      expect(scaffold.coverHeight, 284);
      expect(scaffold.backdrop, RaqimBackdropVariant.deep);
      expect(scaffold.title, 'حسابي');
      expect(scaffold.subtitle, 'جامع الفرقان');
      expect(scaffold.actions.length, 2);
      expect(scaffold.actions.first, isA<ModeSwitcher>());
      final bell = scaffold.actions[1] as RaqimBarButton;
      expect(bell.iconName, RaqimIcons.bell);
      expect(bell.dot, isTrue);

      // Compact window: the staff dock sits inside the scaffold frame.
      expect(scaffold.bottomBar, isA<AdminDock>());
      expect(find.byType(AdminDock), findsOneWidget);
      // No character on the account cover.
      expect(find.byType(RaqimCoverCharacter), findsNothing);

      // Cover identity: name (h2) and LTR username as the only meta line.
      expect(find.text('عبد الله الحرباوي'), findsWidgets);
      expect(find.text('frq-admin'), findsWidgets);
      expect(find.byType(RaqimCoverBadge), findsNothing);
      expect(find.byType(RaqimCoverChip), findsNothing);
      expect(find.text('مشرف عام · مشرف'), findsOneWidget);

      // Identity meta card.
      expect(find.text('المسجد'), findsOneWidget);
      expect(find.text('رمز المسجد'), findsOneWidget);
      expect(find.text('الأدوار'), findsOneWidget);
      expect(find.text('اسم المستخدم'), findsWidgets);
      expect(find.text('frq'), findsOneWidget);
      expect(find.text('مشرف عام · مشرف'), findsOneWidget);

      // Sheet sections and the existing logic keys/texts stay intact.
      expect(find.text('بيانات الحساب'), findsOneWidget);
      expect(find.byKey(const ValueKey('account-name')), findsOneWidget);
      expect(find.byKey(const ValueKey('account-username')), findsOneWidget);
      expect(find.byKey(const ValueKey('account-phone')), findsOneWidget);
      expect(find.text('الأمان والحساب'), findsOneWidget);
      expect(find.text('تغيير كلمة المرور'), findsOneWidget);
      expect(find.text('تبديل الحساب'), findsOneWidget);
      expect(find.text('الإشعارات الإدارية'), findsOneWidget);
      expect(find.text('خروج'), findsOneWidget);
      expect(
        find.text('صلاحياتك تُشتق من الخادم (sections + capabilities)'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AdminAccountScreen does not overflow at 320px with text scale 1.3',
    (tester) async {
      await _pumpAccount(
        tester,
        _supervisor,
        size: const Size(320, 640),
        textScaler: const TextScaler.linear(1.3),
      );

      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
      expect(find.byType(AdminDock), findsOneWidget);
      expect(find.byType(RaqimCoverCharacter), findsNothing);
      expect(find.text('بيانات الحساب'), findsOneWidget);
      // Password is the general supervisor's alone.
      expect(find.text('تغيير كلمة المرور'), findsNothing);
      expect(find.byKey(const ValueKey('account-phone')), findsNothing);
      expect(find.text('الإشعارات الإدارية'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Scroll the whole sheet: no overflow from any section at this scale.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('خروج'), findsOneWidget);
    },
  );

  testWidgets('AdminAccountScreen drops the dock on non-compact windows', (
    tester,
  ) async {
    await _pumpAccount(tester, _admin, size: const Size(900, 800));

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.bottomBar, isNull);
    expect(find.byType(AdminDock), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('restoring session shows the compact loading view in the frame', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final cubit = AuthCubit(_PendingAuthRepository(_admin));
    addTearDown(cubit.close);
    unawaited(cubit.restoreSession());
    await tester.pumpWidget(
      BlocProvider<AuthCubit>.value(
        value: cubit,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AdminAccountScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(AppLoadingView), findsOneWidget);
    final loading = tester.widget<AppLoadingView>(find.byType(AppLoadingView));
    expect(loading.compact, isTrue);
    expect(find.byType(AdminDock), findsOneWidget);
    expect(find.text('بيانات الحساب'), findsNothing);
    expect(tester.takeException(), isNull);

    // Unmount so the repeating loading ticker is disposed cleanly.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
