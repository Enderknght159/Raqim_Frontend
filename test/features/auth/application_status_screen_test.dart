import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/auth/data/mosque_application_repository.dart';
import 'package:raqim/features/auth/domain/auth_failures.dart';
import 'package:raqim/features/auth/domain/models/mosque_application.dart';
import 'package:raqim/features/auth/presentation/screens/application_status_screen.dart';

class _FakeStatusRepository extends MosqueApplicationRepository {
  _FakeStatusRepository() : super(Dio());

  int calls = 0;
  int? lastId;
  String? lastEmail;
  ApplicationStatus? result;
  ApiException? error;
  Completer<ApplicationStatus>? pending;

  @override
  Future<ApplicationStatus> status({
    required int applicationId,
    required String email,
  }) {
    calls++;
    lastId = applicationId;
    lastEmail = email;
    final pending = this.pending;
    if (pending != null) return pending.future;
    final err = error;
    if (err != null) return Future.error(err);
    return Future.value(
      result ??
          ApplicationStatus(applicationId: applicationId, status: 'pending'),
    );
  }
}

Future<void> _pumpStatus(
  WidgetTester tester,
  _FakeStatusRepository repo, {
  int? initialId,
  String? initialEmail,
}) async {
  tester.view.physicalSize = const Size(700, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: ApplicationStatusScreen(
        initialApplicationId: initialId,
        initialEmail: initialEmail,
        repository: repo,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('F2 status: requires application id and a valid email', (
    tester,
  ) async {
    final repo = _FakeStatusRepository();
    await _pumpStatus(tester, repo);

    await tester.tap(find.byKey(const Key('status-submit')));
    await tester.pump();

    expect(find.text('أدخل رقم الطلب'), findsOneWidget);
    expect(find.text('أدخل البريد الإلكتروني'), findsOneWidget);
    expect(repo.calls, 0);

    await tester.enterText(
      find.byKey(const Key('status-applicationId')),
      'abc',
    );
    await tester.enterText(find.byKey(const Key('status-email')), 'bad');
    await tester.tap(find.byKey(const Key('status-submit')));
    await tester.pump();

    expect(find.text('رقم الطلب يجب أن يكون رقمًا صحيحًا'), findsOneWidget);
    expect(find.text('أدخل بريدًا إلكترونيًا صحيحًا'), findsOneWidget);
    expect(repo.calls, 0);
  });

  testWidgets('F2 status: prefilled id + email auto-queries and shows pending', (
    tester,
  ) async {
    final repo = _FakeStatusRepository()
      ..result = const ApplicationStatus(
        applicationId: 12,
        status: 'pending',
        mosqueCode: null,
        adminUsername: null,
      );

    await _pumpStatus(
      tester,
      repo,
      initialId: 12,
      initialEmail: 'owner@example.com',
    );

    expect(repo.calls, 1);
    expect(repo.lastId, 12);
    expect(repo.lastEmail, 'owner@example.com');
    expect(find.byKey(const Key('status-result')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('status-label'))).data,
      'قيد المراجعة',
    );
    expect(find.text('رقم الطلب: 12'), findsOneWidget);
    expect(find.textContaining('بانتظار مراجعة إدارة المنصة'), findsOneWidget);
    expect(find.byKey(const Key('status-go-login')), findsNothing);
  });

  testWidgets('F2 status: manual query works without prefill', (tester) async {
    final repo = _FakeStatusRepository();
    await _pumpStatus(tester, repo);

    await tester.enterText(
      find.byKey(const Key('status-applicationId')),
      '7',
    );
    await tester.enterText(
      find.byKey(const Key('status-email')),
      'OWNER@example.com',
    );
    await tester.tap(find.byKey(const Key('status-submit')));
    await tester.pumpAndSettle();

    expect(repo.calls, 1);
    expect(repo.lastId, 7);
    expect(repo.lastEmail, 'OWNER@example.com');
    expect(find.text('قيد المراجعة'), findsWidgets);
  });

  testWidgets('F2 status: approved shows mosque code and admin username', (
    tester,
  ) async {
    final repo = _FakeStatusRepository()
      ..result = const ApplicationStatus(
        applicationId: 12,
        status: 'approved',
        mosqueCode: 'newmosque',
        adminUsername: 'newmosque-admin',
      );

    await _pumpStatus(
      tester,
      repo,
      initialId: 12,
      initialEmail: 'owner@example.com',
    );

    expect(find.text('تمت الموافقة'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('status-mosque-code')))
          .data,
      'newmosque',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('status-admin-username')))
          .data,
      'newmosque-admin',
    );
    expect(find.text('رمز المسجد'), findsOneWidget);
    expect(find.text('اسم مستخدم المدير'), findsOneWidget);
    expect(find.byKey(const Key('status-go-login')), findsOneWidget);
    expect(find.byKey(const Key('status-rejection-reason')), findsNothing);
  });

  testWidgets('F2 status: rejected shows the rejection reason', (tester) async {
    final repo = _FakeStatusRepository()
      ..result = const ApplicationStatus(
        applicationId: 12,
        status: 'rejected',
        rejectionReason: 'بيانات التواصل غير مكتملة',
      );

    await _pumpStatus(
      tester,
      repo,
      initialId: 12,
      initialEmail: 'owner@example.com',
    );

    expect(find.text('مرفوض'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('status-rejection-reason')))
          .data,
      'بيانات التواصل غير مكتملة',
    );
    expect(find.byKey(const Key('status-go-login')), findsNothing);
    expect(find.byKey(const Key('status-new-application')), findsOneWidget);
  });

  testWidgets('F2 status: rejected without a reason shows a fallback', (
    tester,
  ) async {
    final repo = _FakeStatusRepository()
      ..result = const ApplicationStatus(applicationId: 12, status: 'rejected');

    await _pumpStatus(
      tester,
      repo,
      initialId: 12,
      initialEmail: 'owner@example.com',
    );

    expect(find.text('مرفوض'), findsOneWidget);
    expect(
      find.textContaining('لم يذكر فريق المنصة سببًا للرفض'),
      findsOneWidget,
    );
  });

  testWidgets('F2 status: 404 E5 mismatch shows Arabic error and allows retry', (
    tester,
  ) async {
    final repo = _FakeStatusRepository()
      ..error = const ApiException(
        code: 'E5',
        messageAr: 'الطلب غير موجود',
        statusCode: 404,
      );

    await _pumpStatus(
      tester,
      repo,
      initialId: 12,
      initialEmail: 'wrong@example.com',
    );

    expect(repo.calls, 1);
    expect(find.byKey(const Key('status-result')), findsNothing);
    expect(
      find.text('لا يوجد طلب مطابق لهذا الرقم والبريد. تحقق من البيانات المدخلة.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('status-error')), findsOneWidget);
    // Inputs are kept so the visitor can correct the email.
    expect(find.text('wrong@example.com'), findsOneWidget);

    repo
      ..error = null
      ..result = const ApplicationStatus(applicationId: 12, status: 'pending');
    await tester.enterText(
      find.byKey(const Key('status-email')),
      'owner@example.com',
    );
    await tester.tap(find.byKey(const Key('status-submit')));
    await tester.pumpAndSettle();

    expect(repo.calls, 2);
    expect(repo.lastEmail, 'owner@example.com');
    expect(find.byKey(const Key('status-error')), findsNothing);
    expect(find.byKey(const Key('status-result')), findsOneWidget);
    expect(find.text('قيد المراجعة'), findsWidgets);
  });

  testWidgets('F2 status: 429 and network failures show Arabic messages', (
    tester,
  ) async {
    final repo = _FakeStatusRepository()
      ..error = const ApiException(
        code: 'THROTTLED',
        messageAr: throttledMessageAr,
        statusCode: 429,
      );

    await _pumpStatus(
      tester,
      repo,
      initialId: 12,
      initialEmail: 'owner@example.com',
    );
    expect(find.text(throttledMessageAr), findsOneWidget);

    repo.error = const ApiException.network();
    await tester.tap(find.byKey(const Key('status-submit')));
    await tester.pumpAndSettle();
    expect(find.text(networkMessageAr), findsOneWidget);
  });

  testWidgets('F2 status: approved «الذهاب لتسجيل الدخول» opens login for the '
      'admin username', (tester) async {
    tester.view.physicalSize = const Size(700, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _FakeStatusRepository()
      ..result = const ApplicationStatus(
        applicationId: 12,
        status: 'approved',
        mosqueCode: 'newmosque',
        adminUsername: 'newmosque-admin',
      );
    final router = GoRouter(
      initialLocation: '/application-status',
      routes: [
        GoRoute(
          path: '/application-status',
          builder: (_, _) => ApplicationStatusScreen(
            initialApplicationId: 12,
            initialEmail: 'owner@example.com',
            repository: repo,
          ),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => Scaffold(
            body: Text(
              'login-route:${state.uri.queryParameters['username'] ?? ''}',
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('status-go-login')));
    await tester.pumpAndSettle();

    expect(find.text('login-route:newmosque-admin'), findsOneWidget);
  });
}
