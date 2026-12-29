import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_loading.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_feedback.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/domain/models/username_lookup.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/auth/presentation/screens/login_screen.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository()
    : super(
        remote: AuthRemoteDataSource(dio: Dio()),
        storage: SecureStorage(),
        session: ApiSession(),
      );

  Future<UsernameLookup> Function(String username)? onLookup;

  @override
  Future<bool> isLoggedIn() async => false;

  @override
  Future<UserProfile> me() async => const UserProfile(id: 0, name: '');

  @override
  Future<UsernameLookup> lookup(String username) {
    final handler = onLookup;
    if (handler != null) return handler(username);
    return Future.value(_sampleLookup);
  }

  @override
  Future<UserProfile> login(String username, String password) async =>
      const UserProfile(id: 0, name: '');
}

const _sampleLookup = UsernameLookup(
  displayName: 'أحمد محمد',
  role: 'admin',
  mosqueName: 'جامع الفرقان',
  mosqueCode: 'frq',
  mosqueCity: 'دمشق',
  mosqueLogoUrl: 'https://raqim.test/logo.png',
);

Widget _wrap(
  Widget child, {
  _FakeAuthRepository? repo,
  TextScaler? textScaler,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: textScaler == null
        ? null
        : (context, widget) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: widget!,
          ),
    home: BlocProvider<AuthCubit>(
      create: (_) => AuthCubit(repo ?? _FakeAuthRepository()),
      child: child,
    ),
  );
}

void main() {
  testWidgets('LoginScreen uses the a3 deep cover and waveBook character', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        const LoginScreen(
          username: 'frq-532',
          initialLookup: _sampleLookup,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 356);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.title, 'تسجيل الدخول');
    expect(scaffold.onBack, isNotNull);

    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.waveBook);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.slow, isTrue);
    expect(character.atEnd, isFalse);
    expect(character.width, 110);
    expect(character.left, 4);
    expect(character.bottom, 34);

    // Cover texts: h1 title, plain step meta line, no badge, no sub line.
    expect(find.byType(RaqimCoverBadge), findsNothing);
    expect(find.text('خطوة 2 من 2'), findsOneWidget);
    expect(find.text('كلمة المرور'), findsNWidgets(2)); // cover + field label
    expect(
      find.text('أهلًا بعودتك — أدخل كلمة المرور للمتابعة'),
      findsNothing,
    );

    // Motion hooks: account card fades/pops in, password field can shake.
    expect(find.byType(RaqimFadePop), findsOneWidget);
    expect(find.byType(RaqimShake), findsOneWidget);

    // Sheet: account card, field, submit and return to welcome.
    expect(find.text('جامع الفرقان'), findsOneWidget);
    expect(find.text('أحمد محمد'), findsOneWidget);
    expect(find.textContaining('frq-532'), findsOneWidget);
    expect(find.textContaining('رمز المسجد: frq'), findsOneWidget);
    expect(find.text('دخول'), findsOneWidget);
    expect(find.text('لست أنت؟'), findsOneWidget);
    expect(find.text('العودة إلى الترحيب'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LoginScreen does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        const LoginScreen(
          username: 'frq-532',
          initialLookup: _sampleLookup,
        ),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);
    expect(find.text('دخول'), findsOneWidget);
    expect(find.text('العودة إلى الترحيب'), findsOneWidget);
  });

  testWidgets('LoginScreen keeps the deep cover while the lookup loads', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    final repo = _FakeAuthRepository();
    final completer = Completer<UsernameLookup>();
    repo.onLookup = (_) => completer.future;

    await tester.pumpWidget(
      _wrap(const LoginScreen(username: 'frq-532'), repo: repo),
    );
    await tester.pump();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 356);
    expect(find.text('خطوة 2 من 2'), findsOneWidget);
    expect(find.text('جارٍ التعرف على المسجد…'), findsOneWidget);
    expect(find.byType(AppLoadingView), findsOneWidget);
    expect(find.text('دخول'), findsNothing);

    completer.complete(_sampleLookup);
    await tester.pumpAndSettle();

    expect(find.text('جامع الفرقان'), findsOneWidget);
    expect(find.text('دخول'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
