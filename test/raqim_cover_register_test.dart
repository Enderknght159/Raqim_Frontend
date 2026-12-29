import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_feedback.dart';
import 'package:raqim/features/auth/data/mosque_application_repository.dart';
import 'package:raqim/features/auth/domain/models/mosque_application.dart';
import 'package:raqim/features/auth/presentation/screens/mosque_register_screen.dart';

const _policy = PrivacyPolicy(
  id: 1,
  version: '2.0',
  title: 'سياسة الخصوصية لمساجد رقيم',
  contentAr: 'نص السياسة الكاملة لمساجد رقيم.',
);

class _FakeMosqueRepository extends MosqueApplicationRepository {
  _FakeMosqueRepository() : super(Dio());

  int policyCalls = 0;
  int submitCalls = 0;

  @override
  Future<PrivacyPolicy> currentPolicy() async {
    policyCalls++;
    return _policy;
  }

  @override
  Future<MosqueApplicationReceipt> submit(
    MosqueApplicationRequest request,
  ) async {
    submitCalls++;
    return const MosqueApplicationReceipt(
      applicationId: 42,
      status: 'pending',
    );
  }
}

Widget _wrap(Widget child, {TextScaler? textScaler}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: textScaler == null
        ? null
        : (context, widget) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: widget!,
          ),
    home: child,
  );
}

Future<void> _pumpRegister(
  WidgetTester tester,
  _FakeMosqueRepository repo, {
  Size size = const Size(390, 844),
  TextScaler? textScaler,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _wrap(MosqueRegisterScreen(repository: repo), textScaler: textScaler),
  );
  await tester.pumpAndSettle();
}

Future<void> _fillValid(WidgetTester tester) async {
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
  await tester.pump();
  final checkbox = find.byKey(const Key('register-policy-checkbox'));
  await tester.ensureVisible(checkbox);
  await tester.pumpAndSettle();
  await tester.tap(checkbox);
  await tester.pump();
}

Future<void> _submit(WidgetTester tester) async {
  final submit = find.byKey(const Key('register-submit'));
  await tester.ensureVisible(submit);
  await tester.pumpAndSettle();
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a4-register: form uses the deep 296 cover, back button and '
      'clipboard character (bob slow)', (tester) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);

    expect(repo.policyCalls, 1);
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 296);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.onBack, isNotNull);
    expect(scaffold.title, 'إضافة مسجدي');
    expect(scaffold.bottomBar, isNull);
    expect(scaffold.floatingActionButton, isNull);

    // Prototype back button: arrow-right in the floating bar.
    final barButton = tester.widget<RaqimBarButton>(
      find.byType(RaqimBarButton),
    );
    expect(barButton.iconName, RaqimIcons.arrowRight);
    expect(barButton.tooltip, 'رجوع');
    expect(barButton.onTap, isNotNull);

    final characters = tester
        .widgetList<RaqimCoverCharacter>(find.byType(RaqimCoverCharacter))
        .toList();
    expect(characters, hasLength(1));
    expect(characters.single.pose, RaqimPose.clipboard);
    expect(characters.single.motion, RaqimCharacterMotion.bob);
    expect(characters.single.slow, isTrue);
    expect(characters.single.width, 100);
    expect(characters.single.left, 6);
    expect(characters.single.bottom, 8);

    // New-identity cover: title + one meta line, no badges. The submit
    // action shakes when validation fails.
    expect(find.text('طلب جديد'), findsNothing);
    expect(find.text('أضف مسجدك إلى رقيم'), findsOneWidget);
    expect(find.text('نتواصل معك خلال يوم عمل'), findsOneWidget);
    expect(find.byType(RaqimShake), findsOneWidget);
    expect(find.text('بيانات المسجد'), findsOneWidget);
    expect(find.text('مسؤول التواصل'), findsOneWidget);
    expect(find.text('حساب مدير المسجد'), findsOneWidget);
    expect(find.text('إرسال طلب التسجيل'), findsOneWidget);
    expect(
      find.text('لا تُنشأ بيانات دخول قبل اعتماد الطلب من إدارة المنصة.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a4-register: back button pops back when it can', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repo = _FakeMosqueRepository();
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MosqueRegisterScreen(repository: repo),
                  ),
                ),
                child: const Text('open-register'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open-register'));
    await tester.pumpAndSettle();
    expect(find.byType(MosqueRegisterScreen), findsOneWidget);

    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(find.byType(MosqueRegisterScreen), findsNothing);
    expect(find.text('open-register'), findsOneWidget);
  });

  testWidgets('a4-register: success swaps the cover to the thumbs-up '
      'character and shows prototype steps', (tester) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(tester, repo);
    await _fillValid(tester);
    await _submit(tester);

    expect(repo.submitCalls, 1);
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 296);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.title, 'تم إرسال الطلب');

    final characters = tester
        .widgetList<RaqimCoverCharacter>(find.byType(RaqimCoverCharacter))
        .toList();
    expect(characters, hasLength(1));
    expect(characters.single.pose, RaqimPose.thumbsUp);
    expect(characters.single.semanticLabel, 'تم بنجاح');
    expect(characters.single.width, 104);
    expect(characters.single.hopOnAppear, isTrue);

    // New-identity success cover + fade-pop status card.
    expect(find.text('الخطوة الأخيرة'), findsNothing);
    expect(find.text('تم إرسال طلب تسجيل المسجد'), findsOneWidget);
    expect(find.text('احتفظ برقم الطلب لمتابعة حالته'), findsOneWidget);
    expect(find.byType(RaqimFadePop), findsOneWidget);

    // Prototype success sheet: request id, steps and actions.
    expect(find.text('رقم الطلب'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('register-application-id')))
          .data,
      '42',
    );
    expect(find.text('1. مراجعة الطلب'), findsOneWidget);
    expect(find.text('2. الاعتماد وتوليد كود المسجد'), findsOneWidget);
    expect(find.text('3. بدء الاستخدام'), findsOneWidget);
    expect(find.byKey(const Key('register-follow-status')), findsOneWidget);
    expect(find.byKey(const Key('register-back-welcome')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a4-register: 320x640 at text scale 1.3 renders form and '
      'success without overflow', (tester) async {
    final repo = _FakeMosqueRepository();
    await _pumpRegister(
      tester,
      repo,
      size: const Size(320, 640),
      textScaler: const TextScaler.linear(1.3),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);

    await _fillValid(tester);
    expect(tester.takeException(), isNull);
    await _submit(tester);
    expect(repo.submitCalls, 1);
    expect(tester.takeException(), isNull);
    expect(find.text('تم إرسال طلب تسجيل المسجد'), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);
  });
}
