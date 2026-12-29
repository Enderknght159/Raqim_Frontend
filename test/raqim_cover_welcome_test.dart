import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/domain/models/username_lookup.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/auth/presentation/screens/welcome_screen.dart';

const _sampleLookup = UsernameLookup(
  displayName: 'أحمد محمد',
  role: 'admin',
  mosqueName: 'جامع الفرقان',
  mosqueCode: 'frq',
  mosqueCity: 'دمشق',
);

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository()
    : super(
        remote: AuthRemoteDataSource(dio: Dio()),
        storage: SecureStorage(),
        session: ApiSession(),
      );

  @override
  Future<bool> isLoggedIn() async => false;

  @override
  Future<UserProfile> me() async => const UserProfile(id: 0, name: '');

  @override
  Future<UsernameLookup> lookup(String username) async => _sampleLookup;

  @override
  Future<UserProfile> login(String username, String password) async {
    throw UnimplementedError();
  }
}

GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: '/welcome',
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(
        path: '/login',
        builder: (_, _) => const Scaffold(body: Text('login-route')),
      ),
      GoRoute(
        path: '/register-mosque',
        builder: (_, _) => const Scaffold(body: Text('register-route')),
      ),
      GoRoute(
        path: '/application-status',
        builder: (_, _) => const Scaffold(body: Text('status-route')),
      ),
    ],
  );
}

Future<GoRouter> _pumpWelcome(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  TextScaler? textScaler,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = _buildRouter();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    BlocProvider<AuthCubit>(
      create: (_) => AuthCubit(_FakeAuthRepository()),
      child: MaterialApp.router(
        theme: AppTheme.light(),
        builder: textScaler == null
            ? null
            : (context, widget) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                child: widget!,
              ),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('WelcomeScreen uses the a2-welcome green cover (560) and the '
      'waveHi hero character (182)', (tester) async {
    await _pumpWelcome(tester);

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 560);
    expect(scaffold.backdrop, RaqimBackdropVariant.green);
    expect(scaffold.title, 'الترحيب واسم المستخدم');
    expect(scaffold.bottomBar, isNull);
    expect(scaffold.floatingActionButton, isNull);

    final backdrop = tester.widget<RaqimBackdrop>(find.byType(RaqimBackdrop));
    expect(backdrop.variant, RaqimBackdropVariant.green);
    expect(backdrop.coverHeight, 560);

    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.waveHi);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.atEnd, isFalse);
    expect(character.width, 182);
    expect(character.left, 2);
    expect(character.bottom, 38);
    expect(character.say, kRaqimCharPhrases);

    // New-identity cover copy: logo, headline with the «رقيم» sun highlight
    // and ONE meta line; the old badge is gone.
    expect(find.byType(RaqimCoverBadge), findsNothing);
    expect(find.text('منصة إدارة الحلقات'), findsNothing);
    expect(find.text('أهلًا بك في رقيم', findRichText: true), findsOneWidget);
    expect(
      find.text(
        'كل ما تحتاجه حلقتك: الحضور، التسميع، النقاط، والقرآن — في مكان واحد هادئ.',
      ),
      findsOneWidget,
    );
    final meta = tester.widget<Text>(
      find.text(
        'كل ما تحتاجه حلقتك: الحضور، التسميع، النقاط، والقرآن — في مكان واحد هادئ.',
      ),
    );
    expect(meta.maxLines, 3);

    // Sheet: header, help chip, field, continue and secondary actions.
    expect(find.text('ابدأ رحلتك'), findsOneWidget);
    expect(find.text('أدخل اسم المستخدم للمتابعة'), findsOneWidget);
    expect(find.text('من أين آتي به؟'), findsOneWidget);
    expect(find.text('كود المسجد + رقمك'), findsOneWidget);
    expect(find.text('متابعة'), findsOneWidget);
    expect(find.text('أو'), findsOneWidget);
    expect(find.text('متابعة حالة الطلب'), findsOneWidget);
    expect(find.text('إضافة مسجدي'), findsOneWidget);
    expect(find.byKey(const Key('welcome-continue')), findsOneWidget);
    expect(find.byKey(const Key('welcome-status')), findsOneWidget);
    expect(find.byKey(const Key('welcome-add-mosque')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WelcomeScreen hero character hops and speaks a phrase on tap', (
    tester,
  ) async {
    await _pumpWelcome(tester);

    expect(find.text(kRaqimCharPhrases.first), findsNothing);
    await tester.tap(find.byType(RaqimCoverCharacter));
    await tester.pumpAndSettle();
    expect(find.text(kRaqimCharPhrases.first), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Let the bubble dwell timer elapse and fade out cleanly.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text(kRaqimCharPhrases.first), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WelcomeScreen help chip opens the username help sheet', (
    tester,
  ) async {
    await _pumpWelcome(tester);

    await tester.tap(find.text('من أين آتي به؟'));
    await tester.pumpAndSettle();

    expect(find.text('من أين آتي باسم المستخدم؟'), findsOneWidget);
    expect(find.text('اسم المستخدم يبدأ دائمًا بكود مسجدك'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WelcomeScreen does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    await _pumpWelcome(
      tester,
      size: const Size(320, 640),
      textScaler: const TextScaler.linear(1.3),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);

    // The secondary actions stay reachable and tappable at the smallest size.
    await tester.ensureVisible(find.byKey(const Key('welcome-add-mosque')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('welcome-add-mosque')));
    await tester.pumpAndSettle();
    expect(find.text('register-route'), findsOneWidget);
  });
}
