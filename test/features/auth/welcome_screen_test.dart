import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_failures.dart';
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

  int lookupCalls = 0;
  String? lastLookupUsername;
  Future<UsernameLookup> Function(String username)? onLookup;

  @override
  Future<bool> isLoggedIn() async => false;

  @override
  Future<UserProfile> me() async => const UserProfile(id: 0, name: '');

  @override
  Future<UsernameLookup> lookup(String username) {
    lookupCalls++;
    lastLookupUsername = username;
    final handler = onLookup;
    if (handler != null) return handler(username);
    return Future.value(_sampleLookup);
  }

  @override
  Future<UserProfile> login(String username, String password) async {
    throw const ApiException.unauthorized();
  }
}

GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: '/welcome',
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(
        path: '/login',
        builder: (context, state) {
          final extra = state.extra;
          final username = state.uri.queryParameters['username'] ?? '';
          return Scaffold(
            body: Text(
              'login-route:$username:'
              '${extra is UsernameLookup ? extra.mosqueName : 'no-extra'}',
            ),
          );
        },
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
  WidgetTester tester,
  _FakeAuthRepository repo,
) async {
  tester.view.physicalSize = const Size(500, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = _buildRouter();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    BlocProvider<AuthCubit>(
      create: (_) => AuthCubit(repo),
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('F1 welcome: empty username shows field error and no lookup', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    await _pumpWelcome(tester, repo);

    await tester.tap(find.byKey(const Key('welcome-continue')));
    await tester.pump();

    expect(find.text('أدخل اسم المستخدم'), findsOneWidget);
    expect(repo.lookupCalls, 0);
    expect(find.text('متابعة'), findsOneWidget);
  });

  testWidgets('F1 welcome: successful lookup navigates to /login with result', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    await _pumpWelcome(tester, repo);

    await tester.enterText(find.byType(TextField), '  FRQ-532 ');
    await tester.tap(find.byKey(const Key('welcome-continue')));
    await tester.pumpAndSettle();

    expect(repo.lookupCalls, 1);
    expect(repo.lastLookupUsername, 'frq-532');
    expect(find.text('login-route:frq-532:جامع الفرقان'), findsOneWidget);
  });

  testWidgets('F1 welcome: E27 unknown username stays and explains in Arabic', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    repo.onLookup = (_) async => throw const ApiException(
      code: 'E27',
      messageAr: 'اسم المستخدم غير موجود',
      field: 'username',
      statusCode: 404,
    );
    await _pumpWelcome(tester, repo);

    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.tap(find.byKey(const Key('welcome-continue')));
    await tester.pumpAndSettle();

    expect(repo.lookupCalls, 1);
    expect(
      find.text('اسم المستخدم غير موجود. تحقق من كتابته أو اطلبه من إدارة المسجد.'),
      findsOneWidget,
    );
    expect(find.text('متابعة'), findsOneWidget);
    expect(find.textContaining('login-route'), findsNothing);

    // Editing the field clears the error.
    await tester.enterText(find.byType(TextField), 'frq-532');
    await tester.pump();
    expect(
      find.text('اسم المستخدم غير موجود. تحقق من كتابته أو اطلبه من إدارة المسجد.'),
      findsNothing,
    );
  });

  testWidgets('F1 welcome: E2 deactivated account shows Arabic message', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    repo.onLookup = (_) async => throw const ApiException(
      code: 'E2',
      messageAr: 'الحساب معطّل',
      statusCode: 403,
    );
    await _pumpWelcome(tester, repo);

    await tester.enterText(find.byType(TextField), 'frq-532');
    await tester.tap(find.byKey(const Key('welcome-continue')));
    await tester.pumpAndSettle();

    expect(find.text('هذا الحساب معطّل. تواصل مع إدارة المسجد.'), findsOneWidget);
    expect(find.textContaining('login-route'), findsNothing);
  });

  testWidgets('F1 welcome: E28 unavailable mosque shows Arabic message', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    repo.onLookup = (_) async => throw const ApiException(
      code: 'E28',
      messageAr: 'المسجد غير متاح حاليًا',
      statusCode: 403,
    );
    await _pumpWelcome(tester, repo);

    await tester.enterText(find.byType(TextField), 'frq-532');
    await tester.tap(find.byKey(const Key('welcome-continue')));
    await tester.pumpAndSettle();

    expect(
      find.text('المسجد غير متاح حاليًا. تواصل مع إدارة المسجد.'),
      findsOneWidget,
    );
    expect(find.textContaining('login-route'), findsNothing);
  });

  testWidgets('F1 welcome: 429 throttle shows Arabic message', (tester) async {
    final repo = _FakeAuthRepository();
    repo.onLookup = (_) async => throw const ApiException(
      code: 'THROTTLED',
      messageAr: throttledMessageAr,
      statusCode: 429,
    );
    await _pumpWelcome(tester, repo);

    await tester.enterText(find.byType(TextField), 'frq-532');
    await tester.tap(find.byKey(const Key('welcome-continue')));
    await tester.pumpAndSettle();

    expect(find.text(throttledMessageAr), findsOneWidget);
    expect(find.textContaining('login-route'), findsNothing);
  });

  testWidgets('F1 welcome: network failure shows Arabic message', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    repo.onLookup = (_) async => throw const ApiException.network();
    await _pumpWelcome(tester, repo);

    await tester.enterText(find.byType(TextField), 'frq-532');
    await tester.tap(find.byKey(const Key('welcome-continue')));
    await tester.pumpAndSettle();

    expect(find.text(networkMessageAr), findsOneWidget);
    expect(find.textContaining('login-route'), findsNothing);
  });

  testWidgets('F1 welcome: loading disables the button and blocks duplicates', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    final completer = Completer<UsernameLookup>();
    repo.onLookup = (_) => completer.future;
    await _pumpWelcome(tester, repo);

    await tester.enterText(find.byType(TextField), 'frq-532');
    await tester.tap(find.byKey(const Key('welcome-continue')));
    await tester.pump();

    expect(repo.lookupCalls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Second tap while loading (disabled button + in-flight guard).
    await tester.tap(
      find.byKey(const Key('welcome-continue')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(repo.lookupCalls, 1);

    completer.complete(_sampleLookup);
    await tester.pumpAndSettle();
    expect(find.text('login-route:frq-532:جامع الفرقان'), findsOneWidget);
  });

  testWidgets('F2 welcome: «إضافة مسجدي» opens /register-mosque', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    await _pumpWelcome(tester, repo);

    expect(find.text('إضافة مسجدي'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('welcome-add-mosque')));
    await tester.tap(find.byKey(const Key('welcome-add-mosque')));
    await tester.pumpAndSettle();

    expect(find.text('register-route'), findsOneWidget);
  });

  testWidgets('F2 welcome: «متابعة حالة الطلب» opens /application-status', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    await _pumpWelcome(tester, repo);

    expect(find.text('متابعة حالة الطلب'), findsOneWidget);
    await tester.tap(find.byKey(const Key('welcome-status')));
    await tester.pumpAndSettle();

    expect(find.text('status-route'), findsOneWidget);
  });
}
