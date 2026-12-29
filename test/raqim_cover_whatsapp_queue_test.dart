import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/screens/whatsapp_queue_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _recipients = [
  WhatsAppRecipient(
    studentId: 1,
    name: 'أحمد',
    phoneE164: '+963944000001',
    childrenNames: ['أحمد'],
    message: 'السلام عليكم\nرسالة تجريبية للطابور',
    linkUrl: 'https://raqim.app/s/abc',
  ),
  WhatsAppRecipient(
    studentId: 2,
    name: 'سارة',
    phoneE164: '+963944000002',
    childrenNames: ['سارة', 'خالد'],
    phoneLabel: 'ولي الأمر',
    message: 'رسالة ثانية',
  ),
];

Widget _wrap(Widget child, {TextScaler? textScaler}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: textScaler == null
        ? null
        : (context, widget) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: widget!,
          ),
    home: Directionality(textDirection: TextDirection.rtl, child: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('queue screen paints the d9 frame, cover and point character', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const WhatsAppQueueScreen(recipients: _recipients)),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 284);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.title, 'الرسائل وواتساب');
    expect(scaffold.subtitle, 'إرسال يدوي عبر wa.me — لا إرسال تلقائي');
    expect(scaffold.actions, hasLength(1));
    expect(find.byType(RaqimBarPill), findsOneWidget);
    expect(find.text('إرسال يدوي P1'), findsOneWidget);
    expect(find.byTooltip('رجوع'), findsOneWidget);

    expect(find.text('رسائل الجلسة والدورة'), findsNothing);
    expect(find.text('مركز الرسائل'), findsOneWidget);
    expect(
      find.text('جهّز الرسالة، راجع المستلمين، ثم أرسل يدويًا عبر واتساب.'),
      findsNothing,
    );
    expect(find.text('إرسال يدوي عبر wa.me — لا إرسال تلقائي'), findsWidgets);

    final characters = tester
        .widgetList<RaqimCoverCharacter>(find.byType(RaqimCoverCharacter))
        .toList();
    expect(characters, hasLength(1));
    expect(characters.single.pose, RaqimPose.point);
    expect(characters.single.motion, RaqimCharacterMotion.bob);
    expect(characters.single.slow, isTrue);
    expect(characters.single.size, RaqimCoverCharSize.xs);
    expect(characters.single.width, 100);
    expect(characters.single.bottom, 32);
    expect(characters.single.semanticLabel, 'شخصية رقيم');

    expect(find.text('المستلم 1 من 2'), findsOneWidget);
    expect(find.text('فتح واتساب'), findsOneWidget);
    expect(find.text('تم الإرسال'), findsOneWidget);
    expect(find.text('السابق'), findsOneWidget);
    expect(find.text('التالي'), findsOneWidget);
    expect(find.text('نسخ النص'), findsOneWidget);
    expect(find.text('تخطي'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('ولي أمر أحمد'), findsOneWidget);
    expect(find.textContaining('https://raqim.app/s/abc'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('completing the queue shows the jump character and done card', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const WhatsAppQueueScreen(recipients: _recipients)),
    );
    await tester.pumpAndSettle();

    for (var i = 0; i < _recipients.length; i++) {
      final sent = find.text('تم الإرسال');
      await tester.ensureVisible(sent);
      await tester.pumpAndSettle();
      await tester.tap(sent);
      await tester.pumpAndSettle();
    }

    expect(find.text('اكتمل الطابور'), findsOneWidget);
    expect(
      find.text('راجع النتائج ثم عد إلى السجل لمتابعة الحالات.'),
      findsOneWidget,
    );
    final jump = tester.widget<RaqimCharacter>(
      find.byWidgetPredicate(
        (widget) => widget is RaqimCharacter && widget.pose == RaqimPose.jump,
      ),
    );
    expect(jump.size, 124);
    expect(jump.motion, RaqimCharacterMotion.bob);
    expect(jump.semanticLabel, 'اكتمل الطابور');

    expect(find.text('عرض السجل'), findsOneWidget);
    expect(find.text('رسالة جديدة'), findsOneWidget);
    expect(find.text('عودة'), findsOneWidget);
    expect(find.text('المستلمون'), findsOneWidget);
    expect(find.text('تم 2'), findsWidgets);
    expect(find.text('المستلم 1 من 2'), findsNothing);
    // The pointing cover character stays in the cover.
    expect(
      find.byType(RaqimCoverCharacter, skipOffstage: false),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('restores a saved queue with the resumed banner', (tester) async {
    final saved = WhatsAppQueueState(
      recipients: _recipients,
      index: 1,
      statuses: const [WhatsAppQueueStatus.sent, null],
      updatedAt: DateTime(2026, 1, 1),
    );
    SharedPreferences.setMockInitialValues({
      WhatsAppStore.queueKey: jsonEncode(saved.toJson()),
    });
    await tester.pumpWidget(_wrap(const WhatsAppQueueScreen(recipients: [])));
    await tester.pumpAndSettle();

    expect(find.text('استُئنف الطابور المحفوظ'), findsOneWidget);
    expect(find.text('المستلم 2 من 2'), findsOneWidget);
    expect(find.text('تم 1'), findsWidgets);
    expect(find.text('متبقي 1'), findsWidgets);
    expect(find.text('رسالة ثانية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sensitive batch keeps the credentials title and memory only', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const WhatsAppQueueScreen(
          recipients: [
            WhatsAppRecipient(
              studentIds: [1],
              name: 'أحمد',
              phoneE164: '+963991234567',
              message: 'كلمة المرور: secret-pass',
              sensitive: true,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.title, 'إرسال بيانات الدخول');
    expect(find.text('إرسال بيانات الدخول'), findsOneWidget);
    expect(find.text('مركز الرسائل'), findsOneWidget);
    expect(await WhatsAppStore.instance.loadQueue(), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty queue renders inside the same cover frame', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const WhatsAppQueueScreen(recipients: [])));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.text('مركز الرسائل'), findsOneWidget);
    expect(find.text('لا يوجد طابور'), findsOneWidget);
    expect(find.text('ابدأ من شيت الإرسال.'), findsOneWidget);
    expect(find.text('عودة'), findsOneWidget);
    final empty = tester.widget<RaqimCharacter>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RaqimCharacter && widget.pose == RaqimPose.readRug,
      ),
    );
    expect(empty.motion, RaqimCharacterMotion.bob);
    expect(tester.takeException(), isNull);
  });

  testWidgets('queue screen does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        const WhatsAppQueueScreen(recipients: _recipients),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'queue at 320x640 x1.3');

    for (var i = 0; i < _recipients.length; i++) {
      final sent = find.text('تم الإرسال');
      await tester.ensureVisible(sent);
      await tester.pumpAndSettle();
      await tester.tap(sent);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'after send $i at 320x640 x1.3',
      );
    }
    expect(find.text('اكتمل الطابور'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'done at 320x640 x1.3');

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      _wrap(
        WhatsAppQueueScreen(key: UniqueKey(), recipients: const []),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('لا يوجد طابور'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'empty at 320x640 x1.3');
  });
}
