import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_loading.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_feedback.dart';
import 'package:raqim/features/auth/data/mosque_application_repository.dart';
import 'package:raqim/features/auth/domain/models/mosque_application.dart';
import 'package:raqim/features/auth/presentation/screens/application_status_screen.dart';

class _FakeStatusRepository extends MosqueApplicationRepository {
  _FakeStatusRepository() : super(Dio());

  int calls = 0;
  int? lastId;
  String? lastEmail;
  ApplicationStatus? result;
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
  Size size = const Size(390, 844),
  TextScaler? textScaler,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: textScaler == null
          ? null
          : (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: textScaler),
              child: child ?? const SizedBox.shrink(),
            ),
      home: ApplicationStatusScreen(
        initialApplicationId: initialId,
        initialEmail: initialEmail,
        repository: repo,
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

void main() {
  testWidgets('a5 cover: deep 270 scaffold, back button, prototype copy, '
      'no character', (tester) async {
    final repo = _FakeStatusRepository();
    await _pumpStatus(tester, repo);

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 270);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.onBack, isNotNull);
    expect(scaffold.title, 'متابعة حالة الطلب');

    expect(find.byType(RaqimCoverBadge), findsNothing);
    expect(find.text('استعلام سريع'), findsNothing);
    expect(find.text('أين وصل طلب مسجدك؟'), findsOneWidget);
    expect(
      find.text('أدخل رقم الطلب والبريد الإلكتروني المسجّلين'),
      findsOneWidget,
    );
    // a5-status prototype cover has no character.
    expect(find.byType(RaqimCharacter), findsNothing);
    // Submit action shakes on validation / query errors.
    expect(find.byType(RaqimShake), findsOneWidget);

    expect(find.byKey(const Key('status-applicationId')), findsOneWidget);
    expect(find.byKey(const Key('status-email')), findsOneWidget);
    expect(find.byKey(const Key('status-submit')), findsOneWidget);
    expect(find.text('استعلام'), findsOneWidget);
    expect(find.byKey(const Key('status-result')), findsNothing);
  });

  testWidgets('cover back button is the arrow-right bar button and pops '
      'safely', (tester) async {
    final repo = _FakeStatusRepository();
    await _pumpStatus(tester, repo);

    final back = tester.widget<RaqimBarButton>(find.byType(RaqimBarButton));
    expect(back.iconName, RaqimIcons.arrowRight);
    await tester.tap(find.byType(RaqimBarButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(ApplicationStatusScreen), findsOneWidget);
  });

  testWidgets('loading state uses the compact AppLoadingView in a sliver', (
    tester,
  ) async {
    final repo = _FakeStatusRepository()
      ..pending = Completer<ApplicationStatus>();
    await _pumpStatus(
      tester,
      repo,
      initialId: 12,
      initialEmail: 'owner@example.com',
      settle: false,
    );
    await tester.pump();

    final loading = tester.widget<AppLoadingView>(
      find.byType(AppLoadingView),
    );
    expect(loading.compact, isTrue);

    repo.pending!.complete(
      const ApplicationStatus(applicationId: 12, status: 'pending'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppLoadingView), findsNothing);
    expect(find.byKey(const Key('status-result')), findsOneWidget);
  });

  testWidgets('pending result: amber card, status pill and info banner', (
    tester,
  ) async {
    final repo = _FakeStatusRepository()
      ..result = const ApplicationStatus(applicationId: 12, status: 'pending');
    await _pumpStatus(
      tester,
      repo,
      initialId: 12,
      initialEmail: 'owner@example.com',
    );

    expect(find.byKey(const Key('status-result')), findsOneWidget);
    // Result card is wrapped in the core fade-pop.
    expect(
      find.descendant(
        of: find.byType(RaqimFadePop),
        matching: find.byKey(const Key('status-result')),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('status-label'))).data,
      'قيد المراجعة',
    );
    expect(find.text('طلبك'), findsOneWidget);
    expect(find.text('معلّق'), findsOneWidget);
    expect(find.text('يُراجع يدويًا خلال يوم عمل'), findsOneWidget);
    expect(find.text('رقم الطلب: 12'), findsOneWidget);
    expect(find.text('لا يمكن تسجيل الدخول قبل الاعتماد'), findsOneWidget);
    expect(find.textContaining('بانتظار مراجعة إدارة المنصة'), findsOneWidget);
    expect(find.text('العودة إلى الترحيب'), findsOneWidget);
    expect(find.byKey(const Key('status-go-login')), findsNothing);
    expect(find.byType(RaqimCharacter), findsNothing);
  });

  testWidgets('approved result: green card, mosque code + admin username, '
      'login CTA', (tester) async {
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

    expect(find.byKey(const Key('status-result')), findsOneWidget);
    expect(find.text('تم اعتماد مسجدك'), findsOneWidget);
    expect(find.text('أهلًا بك في رقيم — بيانات الدخول جاهزة'), findsOneWidget);
    expect(find.text('تمت الموافقة'), findsOneWidget);
    expect(find.text('رمز المسجد'), findsOneWidget);
    expect(find.text('اسم مستخدم المدير'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('status-mosque-code'))).data,
      'newmosque',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('status-admin-username'))).data,
      'newmosque-admin',
    );
    expect(find.text('الذهاب إلى تسجيل الدخول'), findsOneWidget);
    expect(find.byKey(const Key('status-go-login')), findsOneWidget);
    expect(find.byKey(const Key('status-rejection-reason')), findsNothing);
    expect(find.byType(RaqimCharacter), findsNothing);
  });

  testWidgets('rejected result: danger card, reason card, new application CTA', (
    tester,
  ) async {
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

    expect(find.byKey(const Key('status-result')), findsOneWidget);
    expect(find.text('تم رفض طلب تسجيل المسجد'), findsOneWidget);
    expect(find.text('مرفوض'), findsOneWidget);
    expect(find.text('سبب الرفض'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('status-rejection-reason')))
          .data,
      'بيانات التواصل غير مكتملة',
    );
    expect(find.text('تسجيل طلب جديد'), findsOneWidget);
    expect(find.byKey(const Key('status-new-application')), findsOneWidget);
    expect(find.byKey(const Key('status-go-login')), findsNothing);
    expect(find.byType(RaqimCharacter), findsNothing);
  });

  final states = <String, ApplicationStatus?>{
    'form': null,
    'pending': const ApplicationStatus(applicationId: 12, status: 'pending'),
    'approved': const ApplicationStatus(
      applicationId: 12,
      status: 'approved',
      mosqueCode: 'newmosque',
      adminUsername: 'newmosque-admin',
    ),
    'rejected': const ApplicationStatus(
      applicationId: 12,
      status: 'rejected',
      rejectionReason: 'بيانات التواصل غير مكتملة',
    ),
  };

  for (final entry in states.entries) {
    testWidgets(
      'no overflow at 320x640 textScale 1.3 (${entry.key})',
      (tester) async {
        final isForm = entry.value == null;
        final repo = _FakeStatusRepository()..result = entry.value;
        await _pumpStatus(
          tester,
          repo,
          initialId: isForm ? null : 12,
          initialEmail: isForm ? null : 'owner@example.com',
          size: const Size(320, 640),
          textScaler: const TextScaler.linear(1.3),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(RaqimCoverScaffold), findsOneWidget);

        if (isForm) {
          await tester.tap(find.byKey(const Key('status-submit')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('أدخل رقم الطلب'), findsOneWidget);
          expect(find.text('أدخل البريد الإلكتروني'), findsOneWidget);
        } else {
          expect(find.byKey(const Key('status-result')), findsOneWidget);
        }
      },
    );
  }
}
