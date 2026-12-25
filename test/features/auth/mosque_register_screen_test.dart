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
import 'package:raqim/features/auth/presentation/screens/mosque_register_screen.dart';

const _policy = PrivacyPolicy(
  id: 1,
  version: '2.0',
  title: 'سياسة الخصوصية لمساجد رقيم',
  contentAr:
      'نحن في منصة رقيم نحترم خصوصيتك. تُستخدم بيانات المسجد والمسؤول فقط '
      'لأغراض مراجعة طلب التسجيل وإنشاء حساب المسجد وإدارة الحلقات. '
      'لا نشارك بياناتك مع أي طرف ثالث، ويمكنك طلب حذفها في أي وقت. '
      'باستمرارك في استخدام المنصة فإنك توافق على هذه الشروط. '
      'نهاية السياسة الكاملة.',
);

class _FakeMosqueRepository extends MosqueApplicationRepository {
  _FakeMosqueRepository() : super(Dio());

  bool policyFails = false;
  int policyCalls = 0;
  int submitCalls = 0;
  MosqueApplicationRequest? lastRequest;
  Future<MosqueApplicationReceipt> Function(MosqueApplicationRequest)? onSubmit;

  @override
  Future<PrivacyPolicy> currentPolicy() async {
    policyCalls++;
    if (policyFails) {
      throw const ApiException(
        code: 'NOT_FOUND',
        messageAr: 'لا توجد سياسة خصوصية منشورة',
        statusCode: 404,
      );
    }
    return _policy;
  }

  @override
  Future<MosqueApplicationReceipt> submit(
    MosqueApplicationRequest request,
  ) {
    submitCalls++;
    lastRequest = request;
    final handler = onSubmit;
    if (handler != null) return handler(request);
    return Future.value(
      const MosqueApplicationReceipt(applicationId: 42, status: 'pending'),
    );
  }
}

Future<void> _pumpRegister(
  WidgetTester tester,
  _FakeMosqueRepository repo,
) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: MosqueRegisterScreen(repository: repo),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _fillValid(WidgetTester tester, {bool acceptPolicy = true}) async {
  await tester.enterText(
    find.byKey(const Key('register-mosqueName')),
    'جامع الفرقان',
  );
  await tester.enterText(find.byKey(const Key('register-desiredCode')), 'frq');
  await tester.enterText(find.byKey(const Key('register-city')), 'دمشق');
  await tester.enterText(
    find.byKey(const Key('register-contactName')),
    'أحمد محمد',
  );
  await tester.enterText(
    find.byKey(const Key('register-contactEmail')),
    'owner@example.com',
  );
  await tester.enterText(
    find.byKey(const Key('register-contactPhone')),
    '0991234567',
  );
  await tester.enterText(
    find.byKey(const Key('register-adminUsername')),
    'admin',
  );
  await tester.enterText(
    find.byKey(const Key('register-adminPassword')),
    'secret123',
  );
  await tester.enterText(
    find.byKey(const Key('register-confirmPassword')),
    'secret123',
  );
  await tester.enterText(find.byKey(const Key('register-message')), 'ملاحظة');
  await tester.pump();
  if (acceptPolicy) {
    await tester.tap(find.byKey(const Key('register-policy-checkbox')));
    await tester.pump();
  }
}

Future<void> _tapSubmit(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('register-submit')));
  await tester.pump();
}

String _fieldText(WidgetTester tester, Key key) {
  return tester
      .widget<EditableText>(
        find.descendant(of: find.byKey(key), matching: find.byType(EditableText)),
      )
      .controller
      .text;
}

void main() {
  testWidgets('F2 register: loads and displays the current policy', (
    tester,
  ) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);

    expect(repo.policyCalls, 1);
    expect(find.text('سياسة الخصوصية لمساجد رقيم'), findsOneWidget);
    expect(find.text('الإصدار 2.0'), findsOneWidget);
    expect(find.text(_policy.excerpt), findsOneWidget);
    expect(find.text('قراءة السياسة كاملة'), findsOneWidget);
  });

  testWidgets('F2 register: full policy opens in a sheet and closes', (
    tester,
  ) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);

    await tester.tap(find.byKey(const Key('register-read-policy')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('policy-full-content')), findsOneWidget);
    expect(find.textContaining('نهاية السياسة الكاملة.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('policy-close')));
    await tester.tap(find.byKey(const Key('policy-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('policy-full-content')), findsNothing);
  });

  testWidgets('F2 register: empty form shows Arabic validation and no request', (
    tester,
  ) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);

    await _tapSubmit(tester);

    expect(find.text('أدخل اسم المسجد'), findsOneWidget);
    expect(find.text('أدخل اسم المسؤول'), findsOneWidget);
    expect(find.text('أدخل البريد الإلكتروني'), findsOneWidget);
    expect(find.text('أدخل رقم الهاتف'), findsOneWidget);
    expect(find.text('أدخل اسم مستخدم المدير'), findsOneWidget);
    expect(find.text('أدخل كلمة المرور'), findsOneWidget);
    expect(find.text('أعد إدخال كلمة المرور'), findsOneWidget);
    expect(
      find.text('يجب الموافقة على سياسة الخصوصية قبل إرسال الطلب'),
      findsOneWidget,
    );
    expect(repo.submitCalls, 0);
  });

  testWidgets('F2 register: rejects mismatched passwords, bad email and code', (
    tester,
  ) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);
    await _fillValid(tester);

    await tester.enterText(
      find.byKey(const Key('register-desiredCode')),
      'رمز عربي',
    );
    await tester.enterText(
      find.byKey(const Key('register-contactEmail')),
      'not-an-email',
    );
    await tester.enterText(
      find.byKey(const Key('register-confirmPassword')),
      'different1',
    );
    await tester.pump();
    await _tapSubmit(tester);

    expect(find.text('كلمتا المرور غير متطابقتين'), findsOneWidget);
    expect(find.text('أدخل بريدًا إلكترونيًا صحيحًا'), findsOneWidget);
    expect(
      find.text('الكود يقبل الحروف اللاتينية والأرقام والشرطة فقط (10 أحرف كحد أقصى)'),
      findsOneWidget,
    );
    expect(repo.submitCalls, 0);
  });

  testWidgets('F2 register: unchecked policy blocks submit even when valid', (
    tester,
  ) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);
    await _fillValid(tester, acceptPolicy: false);

    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('يجب الموافقة على سياسة الخصوصية قبل إرسال الطلب'),
      findsOneWidget,
    );
    expect(repo.submitCalls, 0);
    expect(find.text('تم إرسال طلب التسجيل'), findsNothing);

    // Accepting the policy then submitting succeeds.
    await tester.tap(find.byKey(const Key('register-policy-checkbox')));
    await tester.pump();
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(repo.submitCalls, 1);
    expect(find.text('تم إرسال طلب التسجيل'), findsOneWidget);
  });

  testWidgets('F2 register: success shows applicationId, pending status and '
      'instructions without auto-login', (tester) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);
    await _fillValid(tester);

    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(repo.submitCalls, 1);
    final request = repo.lastRequest!;
    expect(request.mosqueName, 'جامع الفرقان');
    expect(request.desiredCode, 'frq');
    expect(request.city, 'دمشق');
    expect(request.contactName, 'أحمد محمد');
    expect(request.contactEmail, 'owner@example.com');
    expect(request.contactPhone, '0991234567');
    expect(request.adminUsername, 'admin');
    expect(request.adminPassword, 'secret123');
    expect(request.message, 'ملاحظة');
    expect(request.policyAccepted, isTrue);
    expect(request.toJson()['policyAccepted'], isTrue);

    expect(find.text('تم إرسال طلب التسجيل'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('register-application-id'))).data,
      '42',
    );
    expect(
      find.text('الحالة: قيد المراجعة'),
      findsOneWidget,
    );
    expect(find.textContaining('لا يمكن تسجيل الدخول'), findsWidgets);
    expect(find.textContaining('owner@example.com'), findsWidgets);
    // Still on the registration screen: no auto-login / no password form.
    expect(find.text('تسجيل الدخول'), findsNothing);
    expect(find.byKey(const Key('register-submit')), findsNothing);
    expect(find.byKey(const Key('register-follow-status')), findsOneWidget);
  });

  testWidgets('F2 register: loading blocks the submit button (no duplicates)', (
    tester,
  ) async {
    final repo = _FakeMosqueRepository();
    final completer = Completer<MosqueApplicationReceipt>();
    repo.onSubmit = (_) => completer.future;
    await _pumpRegister(tester, repo);
    await _fillValid(tester);

    await _tapSubmit(tester);
    expect(repo.submitCalls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('register-submit')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(repo.submitCalls, 1);

    completer.complete(
      const MosqueApplicationReceipt(applicationId: 7, status: 'pending'),
    );
    await tester.pumpAndSettle();
    expect(find.text('تم إرسال طلب التسجيل'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('F2 register: password visibility toggles', (tester) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);

    bool obscureOf(Key key) => tester
        .widget<EditableText>(
          find.descendant(
            of: find.byKey(key),
            matching: find.byType(EditableText),
          ),
        )
        .obscureText;

    expect(obscureOf(const Key('register-adminPassword')), isTrue);
    expect(obscureOf(const Key('register-confirmPassword')), isTrue);

    await tester.tap(find.byKey(const Key('register-toggle-password')));
    await tester.pump();
    expect(obscureOf(const Key('register-adminPassword')), isFalse);
    expect(obscureOf(const Key('register-confirmPassword')), isTrue);

    await tester.tap(find.byKey(const Key('register-toggle-confirm')));
    await tester.pump();
    expect(obscureOf(const Key('register-confirmPassword')), isFalse);
  });

  testWidgets('F2 register: server validation errors show in Arabic and keep '
      'form data', (tester) async {
    final repo = _FakeMosqueRepository();
    repo.onSubmit = (_) async => throw const FieldErrorsException(
      fieldErrors: {
        'desiredCode': 'رمز المسجد مستخدم بالفعل',
        'adminUsername': 'اسم مستخدم المدير مستخدم بالفعل',
      },
      code: 'VALIDATION_ERROR',
      messageAr: 'رمز المسجد مستخدم بالفعل',
      statusCode: 422,
    );
    await _pumpRegister(tester, repo);
    await _fillValid(tester);

    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(repo.submitCalls, 1);
    expect(find.byKey(const Key('register-error-banner')), findsOneWidget);
    expect(find.textContaining('رمز المسجد مستخدم بالفعل'), findsOneWidget);
    expect(
      find.textContaining('اسم مستخدم المدير مستخدم بالفعل'),
      findsOneWidget,
    );
    expect(find.text('تم إرسال طلب التسجيل'), findsNothing);
    // Form data is preserved.
    expect(_fieldText(tester, const Key('register-mosqueName')), 'جامع الفرقان');
    expect(
      _fieldText(tester, const Key('register-contactEmail')),
      'owner@example.com',
    );
    expect(_fieldText(tester, const Key('register-adminUsername')), 'admin');
    expect(
      _fieldText(tester, const Key('register-adminPassword')),
      'secret123',
    );
    expect(_fieldText(tester, const Key('register-desiredCode')), 'frq');

    // The form can be resubmitted after fixing the data.
    repo.onSubmit = null;
    await tester.enterText(
      find.byKey(const Key('register-desiredCode')),
      'frq2',
    );
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(repo.submitCalls, 2);
    expect(repo.lastRequest!.desiredCode, 'frq2');
    expect(find.text('تم إرسال طلب التسجيل'), findsOneWidget);
  });

  testWidgets('F2 register: 429 throttle and network errors show Arabic', (
    tester,
  ) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);
    await _fillValid(tester);

    repo.onSubmit = (_) async => throw const ApiException(
      code: 'THROTTLED',
      messageAr: throttledMessageAr,
      statusCode: 429,
    );
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(find.text(throttledMessageAr), findsOneWidget);
    expect(
      _fieldText(tester, const Key('register-mosqueName')),
      'جامع الفرقان',
    );

    repo.onSubmit = (_) async => throw const ApiException.network();
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(find.text(networkMessageAr), findsOneWidget);
    expect(
      _fieldText(tester, const Key('register-mosqueName')),
      'جامع الفرقان',
    );
    expect(find.text('تم إرسال طلب التسجيل'), findsNothing);
  });

  testWidgets('F2 register: policy load failure shows retry and recovers', (
    tester,
  ) async {
    final repo = _FakeMosqueRepository()..policyFails = true;
    await _pumpRegister(tester, repo);

    expect(find.text('لا توجد سياسة خصوصية منشورة'), findsOneWidget);
    expect(find.byKey(const Key('register-policy-retry')), findsOneWidget);
    expect(find.byKey(const Key('register-policy-checkbox')), findsNothing);

    repo.policyFails = false;
    await tester.tap(find.byKey(const Key('register-policy-retry')));
    await tester.pumpAndSettle();

    expect(repo.policyCalls, 2);
    expect(find.text('سياسة الخصوصية لمساجد رقيم'), findsOneWidget);
    expect(find.byKey(const Key('register-policy-checkbox')), findsOneWidget);
  });

  testWidgets('F2 register: success «متابعة حالة الطلب» passes id and email', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _FakeMosqueRepository();
    final router = GoRouter(
      initialLocation: '/register-mosque',
      routes: [
        GoRoute(
          path: '/register-mosque',
          builder: (_, _) => MosqueRegisterScreen(repository: repo),
        ),
        GoRoute(
          path: '/application-status',
          builder: (context, state) {
            final extra = state.extra;
            final query = extra is ApplicationStatusQuery ? extra : null;
            return Scaffold(
              body: Text(
                'status-route:${query?.applicationId}:${query?.email}',
              ),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );
    await tester.pumpAndSettle();

    await _fillValid(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(find.text('تم إرسال طلب التسجيل'), findsOneWidget);

    await tester.tap(find.byKey(const Key('register-follow-status')));
    await tester.pumpAndSettle();

    expect(
      find.text('status-route:42:owner@example.com'),
      findsOneWidget,
    );
  });
}
