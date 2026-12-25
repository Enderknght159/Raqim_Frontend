import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/deep_links/deep_link_service.dart';
import 'package:raqim/core/router/route_guards.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_state.dart';
import 'package:raqim/features/links/data/public_app_api.dart';
import 'package:raqim/features/links/presentation/deep_link_screen.dart';

/// Public links repository stub — no network calls in tests.
class _FakePublicAppRepository implements PublicAppRepository {
  _FakePublicAppRepository([PublicLinkSummary? summary])
    : summary = summary ?? _defaultSummary();

  static PublicLinkSummary _defaultSummary() => PublicLinkSummary(
    mosqueName: 'مسجد النور',
    students: const ['أحمد محمد'],
    courseName: 'دورة الحفظ',
    expiresAt: DateTime.now().add(const Duration(days: 30)),
    app: const PublicAppLinks(
      apkUrl: 'https://raqim.app/app.apk',
      downloadPageUrl: 'https://raqim.app/download',
    ),
  );

  final PublicLinkSummary summary;

  @override
  Future<PublicLinkSummary> fetchLinkSummary(String token) async => summary;

  @override
  Future<PublicAppInfo> fetchAppInfo({bool forceRefresh = false}) async =>
      const PublicAppInfo();
}

/// Auth cubit that only needs to hold a state — no network calls in tests.
class _StubAuthCubit extends AuthCubit {
  _StubAuthCubit()
    : super(
        AuthRepository(
          remote: AuthRemoteDataSource(dio: Dio()),
          storage: SecureStorage(),
          session: ApiSession(),
        ),
      );

  void force(AuthState state) => emit(state);
}

GoRouter _guardedRouter({required String initialLocation}) {
  return GoRouter(
    initialLocation: initialLocation,
    redirect: authRedirect,
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(body: Text('الجذر')),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const Scaffold(body: Text('الترحيب')),
      ),
      GoRoute(
        path: '/g',
        builder: (context, state) => const Scaffold(body: Text('بدون رمز')),
      ),
      GoRoute(
        path: '/g/:token',
        builder: (context, state) => DeepLinkScreen(
          token: state.pathParameters['token']!,
          repository: _FakePublicAppRepository(),
        ),
      ),
      GoRoute(
        path: '/admin/tools',
        builder: (context, state) => const Scaffold(body: Text('الأدوات')),
      ),
    ],
  );
}

Widget _app(AuthCubit cubit, GoRouter router) => BlocProvider<AuthCubit>.value(
  value: cubit,
  child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
);

void main() {
  group('DeepLinkService token parsing', () {
    test('reads the token from a universal link', () {
      final uri = Uri.parse('https://links.raqim.app/g/abc123');
      expect(DeepLinkService.tokenFrom(uri), 'abc123');
      expect(DeepLinkService.locationFor(uri), '/g/abc123');
    });

    test('reads the token from the raqim:// scheme', () {
      final uri = Uri.parse('raqim://g/tok_987');
      expect(DeepLinkService.tokenFrom(uri), 'tok_987');
      expect(DeepLinkService.locationFor(uri), '/g/tok_987');
    });

    test('ignores links that are not group links', () {
      expect(
        DeepLinkService.tokenFrom(Uri.parse('https://links.raqim.app/other/x')),
        isNull,
      );
      expect(DeepLinkService.tokenFrom(Uri.parse('raqim://home')), isNull);
      expect(
        DeepLinkService.tokenFrom(Uri.parse('https://links.raqim.app/g/')),
        isNull,
      );
      expect(DeepLinkService.tokenFrom(null), isNull);
      expect(DeepLinkService.locationFor(null), isNull);
    });

    test('encodes the token when building the location', () {
      final uri = Uri.parse('https://links.raqim.app/g/a%2Fb');
      expect(DeepLinkService.locationFor(uri), '/g/a%2Fb');
    });
  });

  group('authRedirect group links', () {
    testWidgets('lets /g/<token> through without a session', (tester) async {
      final cubit = _StubAuthCubit()..force(const AuthUnauthenticated());
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _app(cubit, _guardedRouter(initialLocation: '/g/abc123')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('deep-link-success')), findsOneWidget);
      expect(find.text('مسجد النور'), findsWidgets);
      expect(find.text('الترحيب'), findsNothing);
    });

    testWidgets('lets /g through without a session', (tester) async {
      final cubit = _StubAuthCubit()..force(const AuthUnauthenticated());
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _app(cubit, _guardedRouter(initialLocation: '/g')),
      );
      await tester.pumpAndSettle();

      expect(find.text('بدون رمز'), findsOneWidget);
    });

    testWidgets('still sends other paths to the welcome screen', (
      tester,
    ) async {
      final cubit = _StubAuthCubit()..force(const AuthUnauthenticated());
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _app(cubit, _guardedRouter(initialLocation: '/admin/tools')),
      );
      await tester.pumpAndSettle();

      expect(find.text('الترحيب'), findsOneWidget);
      expect(find.text('الأدوات'), findsNothing);
    });
  });

  group('DeepLinkScreen', () {
    testWidgets('fetches the summary, masks the token and offers downloads', (
      tester,
    ) async {
      const token = 'abcdefgh12345678';
      final router = GoRouter(
        initialLocation: '/g/$token',
        routes: [
          GoRoute(
            path: '/g/:token',
            builder: (context, state) => DeepLinkScreen(
              token: state.pathParameters['token']!,
              repository: _FakePublicAppRepository(),
            ),
          ),
          GoRoute(
            path: '/',
            builder: (context, state) => const Scaffold(body: Text('الجذر')),
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('deep-link-success')), findsOneWidget);
      expect(find.text('مسجد النور'), findsWidgets);
      expect(find.text('دورة الحفظ'), findsOneWidget);
      expect(find.text('أحمد محمد'), findsOneWidget);
      expect(find.text('abcd••••5678'), findsOneWidget);
      expect(find.text(token), findsNothing);
      expect(find.text('تحميل التطبيق (APK)'), findsOneWidget);
      expect(find.text('صفحة التحميل'), findsOneWidget);
    });

    testWidgets('unmasked short tokens stay hidden', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: DeepLinkScreen(
            token: 'abc',
            repository: _FakePublicAppRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('•••'), findsOneWidget);
      expect(find.text('abc'), findsNothing);
    });
  });
}
