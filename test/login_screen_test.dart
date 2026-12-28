import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/storage/secure_storage.dart';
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

  int loginCalls = 0;
  int lookupCalls = 0;
  String? lastUsername;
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
    loginCalls++;
    lastUsername = username;
    throw const ApiException.unauthorized();
  }
}

const _sampleLookup = UsernameLookup(
  displayName: 'أحمد محمد',
  role: 'admin',
  mosqueName: 'جامع الفرقان',
  mosqueCode: 'frq',
  mosqueCity: 'دمشق',
  mosqueLogoUrl: 'https://raqim.test/logo.png',
);

Future<void> _pumpLogin(
  WidgetTester tester,
  _FakeAuthRepository repo, {
  UsernameLookup? initialLookup,
  String username = 'frq-532',
}) async {
  tester.view.physicalSize = const Size(500, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: BlocProvider<AuthCubit>(
        create: (_) => AuthCubit(repo),
        child: LoginScreen(username: username, initialLookup: initialLookup),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('A3 login: requires password and shows the E1 error', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    await _pumpLogin(tester, repo, initialLookup: _sampleLookup);

    // Username (read-only) is shown with the real card.
    expect(find.textContaining('frq-532'), findsOneWidget);
    expect(repo.lookupCalls, 0);

    // Empty submit → field error, no repository call.
    await tester.tap(find.text('دخول'));
    await tester.pump();
    expect(find.text('أدخل كلمة المرور'), findsOneWidget);
    expect(repo.loginCalls, 0);

    // Fill password, submit → repo called with the passed username;
    // fake throws → error banner appears with its Arabic message.
    await tester.enterText(find.byType(TextField).first, 'secret');
    await tester.pump();
    await tester.tap(find.text('دخول'));
    await tester.pumpAndSettle();

    expect(repo.loginCalls, 1);
    expect(repo.lastUsername, 'frq-532');
    expect(find.text('انتهت صلاحية الجلسة'), findsOneWidget);
  });

  testWidgets('F1 login: shows the real mosque and account card', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    await _pumpLogin(tester, repo, initialLookup: _sampleLookup);

    expect(find.text('جامع الفرقان'), findsOneWidget);
    expect(find.text('دمشق'), findsOneWidget);
    expect(find.textContaining('frq'), findsWidgets);
    expect(find.textContaining('رمز المسجد: frq'), findsOneWidget);
    expect(find.text('أحمد محمد'), findsOneWidget);
    expect(find.textContaining('مدير المسجد'), findsOneWidget);
    // No static placeholder text remains.
    expect(find.textContaining('يتم تحديد المسجد تلقائيًا'), findsNothing);
    // Logo image rendered when logoUrl is present.
    expect(find.byType(Image), findsOneWidget);
    // Password field is present (cover title + field label).
    expect(find.text('كلمة المرور'), findsNWidgets(2));
  });

  testWidgets('F1 login: hides logo and city gracefully when absent', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    const lookup = UsernameLookup(
      displayName: 'سالم',
      role: 'student',
      mosqueName: 'جامع النور',
      mosqueCode: 'nur',
    );
    await _pumpLogin(tester, repo, initialLookup: lookup);

    expect(find.text('جامع النور'), findsOneWidget);
    expect(find.text('سالم'), findsOneWidget);
    expect(find.textContaining('طالب'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.textContaining('رمز المسجد: nur'), findsOneWidget);
  });

  testWidgets('F1 login: direct /login?username= runs lookup with skeleton', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    final completer = Completer<UsernameLookup>();
    repo.onLookup = (_) => completer.future;

    await _pumpLogin(tester, repo);

    expect(repo.lookupCalls, 1);
    expect(repo.lastLookupUsername, 'frq-532');
    expect(find.text('جارٍ التعرف على المسجد…'), findsOneWidget);
    expect(find.text('كلمة المرور'), findsOneWidget);
    expect(find.text('دخول'), findsNothing);

    completer.complete(_sampleLookup);
    await tester.pumpAndSettle();

    expect(find.text('جامع الفرقان'), findsOneWidget);
    expect(find.text('كلمة المرور'), findsNWidgets(2));
    expect(find.text('دخول'), findsOneWidget);
  });

  testWidgets('F1 login: direct lookup failure shows Arabic error + change '
      'username', (tester) async {
    final repo = _FakeAuthRepository();
    repo.onLookup = (_) async => throw const ApiException(
      code: 'E27',
      messageAr: 'اسم المستخدم غير موجود',
      statusCode: 404,
    );

    await _pumpLogin(tester, repo);
    await tester.pumpAndSettle();

    expect(repo.lookupCalls, 1);
    expect(
      find.text('اسم المستخدم غير موجود. تحقق من كتابته أو اطلبه من إدارة المسجد.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('login-change-username')), findsOneWidget);
    expect(find.text('تغيير اسم المستخدم'), findsOneWidget);
    expect(find.text('كلمة المرور'), findsOneWidget);
  });

  testWidgets('F1 login: retry after lookup failure recovers', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    var calls = 0;
    repo.onLookup = (_) async {
      calls++;
      if (calls == 1) {
        throw const ApiException.network();
      }
      return _sampleLookup;
    };

    await _pumpLogin(tester, repo);
    await tester.pumpAndSettle();
    expect(
      find.text('تعذر الاتصال بالخادم. تحقق من اتصالك بالإنترنت ثم حاول مجددًا.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('login-retry-lookup')));
    await tester.pumpAndSettle();
    expect(repo.lookupCalls, 2);
    expect(find.text('جامع الفرقان'), findsOneWidget);
  });
}
