import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_chip.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/presentation/screens/whatsapp_log_screen.dart';
import 'package:raqim/features/whatsapp/presentation/screens/whatsapp_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _logJson() => jsonEncode([
  WhatsAppLogEntry(
    name: 'أحمد',
    phoneE164: '+963944000001',
    status: WhatsAppLogEntry.sent,
    at: DateTime(2026, 12, 28, 9, 5),
  ).toJson(),
  WhatsAppLogEntry(
    name: 'سارة',
    phoneE164: '+963944000002',
    status: WhatsAppLogEntry.sent,
    at: DateTime(2026, 12, 28, 9, 10),
  ).toJson(),
  WhatsAppLogEntry(
    name: 'خالد',
    phoneE164: '+963944000003',
    status: WhatsAppLogEntry.skipped,
    at: DateTime(2026, 12, 27, 18, 30),
    reason: 'رفض ولي الأمر',
  ).toJson(),
]);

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

void _expectD9Cover(
  WidgetTester tester, {
  required String title,
  required String coverTitle,
}) {
  final scaffold = tester.widget<RaqimCoverScaffold>(
    find.byType(RaqimCoverScaffold),
  );
  expect(scaffold.coverHeight, 284);
  expect(scaffold.backdrop, RaqimBackdropVariant.deep);
  expect(scaffold.showBack, isTrue);
  expect(scaffold.title, title);
  expect(scaffold.subtitle, 'إرسال يدوي عبر wa.me — لا إرسال تلقائي');

  expect(find.byType(BackButton), findsNothing);
  expect(find.byTooltip('رجوع'), findsOneWidget);

  expect(find.text('رسائل الجلسة والدورة'), findsNothing);
  expect(find.text(coverTitle), findsOneWidget);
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('log screen paints the d9 frame, cover and log body', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({WhatsAppStore.logKey: _logJson()});
    await tester.pumpWidget(_wrap(const WhatsAppLogScreen()));
    await tester.pumpAndSettle();

    _expectD9Cover(tester, title: 'سجل واتساب', coverTitle: 'مركز الرسائل');
    expect(find.byTooltip('الطابور'), findsOneWidget);
    expect(find.byTooltip('مسح السجل'), findsOneWidget);

    // Sheet: caption, count tiles, filter chips and grouped rows.
    expect(find.text('سجل الإرسال — الحالات النهائية فقط'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.widgetWithText(AppChip, 'الكل'), findsOneWidget);
    expect(find.widgetWithText(AppChip, 'تم'), findsOneWidget);
    expect(find.widgetWithText(AppChip, 'تخطي'), findsOneWidget);
    expect(find.widgetWithText(AppChip, 'فشل'), findsOneWidget);

    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('سارة'), findsOneWidget);
    expect(find.text('خالد'), findsOneWidget);
    expect(find.textContaining('…0001'), findsOneWidget);
    expect(find.textContaining('…0003'), findsOneWidget);

    // Filtering to an empty status shows the inline «لا نتائج» state.
    await tester.tap(find.widgetWithText(AppChip, 'فشل'));
    await tester.pumpAndSettle();
    expect(find.text('لا نتائج'), findsOneWidget);
    expect(find.text('أحمد'), findsNothing);

    await tester.tap(find.widgetWithText(AppChip, 'الكل'));
    await tester.pumpAndSettle();
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('لا نتائج'), findsNothing);

    // Clear-log confirmation keeps the existing dialog copy and can cancel.
    await tester.tap(find.byTooltip('مسح السجل'));
    await tester.pumpAndSettle();
    expect(find.text('سيُحذف السجل بالكامل.'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(find.text('سيُحذف السجل بالكامل.'), findsNothing);
    expect(find.text('أحمد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('log empty state renders inside the same cover frame', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const WhatsAppLogScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    _expectD9Cover(tester, title: 'سجل واتساب', coverTitle: 'مركز الرسائل');
    expect(find.text('السجل فارغ'), findsOneWidget);
    expect(find.text('ستظهر النتائج بعد الإرسال.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings screen paints the d9 frame, cover and sections', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const WhatsAppSettingsScreen()));
    await tester.pumpAndSettle();

    _expectD9Cover(
      tester,
      title: 'إعدادات واتساب',
      coverTitle: 'إعدادات الرسائل',
    );
    expect(find.byTooltip('السجل'), findsOneWidget);
    expect(find.text('السجل'), findsOneWidget);
    expect(find.text('إعدادات واتساب'), findsOneWidget);

    // Activation section.
    expect(find.text('التفعيل'), findsOneWidget);
    expect(find.text('تفعيل واتساب'), findsOneWidget);
    expect(find.text('فتح wa.me وإدارة الطابور والسجل'), findsOneWidget);

    // Messages section.
    expect(find.text('الرسائل'), findsOneWidget);
    expect(find.text('روابط الملخص'), findsOneWidget);
    expect(find.text('رابط /g/:token صالح 14 يومًا لكل طالب'), findsOneWidget);
    expect(find.text('كل الأرقام'), findsOneWidget);
    expect(find.text('ولي الأمر والطالب'), findsOneWidget);

    // Scroll through the rest of the form.
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('ساعات الهدوء'),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();

    expect(find.text('الغياب'), findsOneWidget);
    expect(find.text('الغياب المتتالي'), findsOneWidget);
    expect(find.text('0 = تعطيل'), findsOneWidget);
    expect(find.text('رمز الدولة'), findsOneWidget);
    expect(find.text('ساعات الهدوء'), findsOneWidget);
    expect(find.textContaining('ساعات الهدوء (21:00 – 06:00)'), findsOneWidget);
    expect(find.text('حفظ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings validation, quiet hours toggle and save work', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const WhatsAppSettingsScreen()));
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;
    final codeField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == '+963',
    );
    await tester.scrollUntilVisible(
      find.text('رمز الدولة'),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();

    // Invalid country code is rejected with the existing message.
    await tester.enterText(codeField, '+12345');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('حفظ'),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('رمز الدولة غير صحيح'), findsOneWidget);
    expect(
      await WhatsAppStore.instance.loadSettings(),
      isA<WhatsAppSettings>(),
    );
    expect(
      (await WhatsAppStore.instance.loadSettings()).defaultCountryCode,
      '+963',
    );

    // Let the error snack bar dismiss, then enable quiet hours.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('ساعات الهدوء'),
      -150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ساعات الهدوء'));
    await tester.pumpAndSettle();
    expect(find.text('من'), findsOneWidget);
    expect(find.text('إلى'), findsOneWidget);
    expect(find.text('21:00'), findsOneWidget);
    expect(find.text('06:00'), findsOneWidget);

    // A valid code saves and persists.
    await tester.enterText(codeField, '+964');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('حفظ'),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('تم الحفظ'), findsOneWidget);
    final saved = await WhatsAppStore.instance.loadSettings();
    expect(saved.defaultCountryCode, '+964');
    expect(saved.quietHoursEnabled, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('both WhatsApp pages fit 320px at text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    const scaler = TextScaler.linear(1.3);

    // Log with entries.
    SharedPreferences.setMockInitialValues({WhatsAppStore.logKey: _logJson()});
    await tester.pumpWidget(
      _wrap(const WhatsAppLogScreen(), textScaler: scaler),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.text('أحمد'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'log at 320x640 x1.3');

    // Log empty.
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      _wrap(
        const WhatsAppLogScreen(key: ValueKey('log-empty')),
        textScaler: scaler,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('السجل فارغ'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'log empty at 320x640 x1.3');

    // Settings with quiet hours enabled so the time row is laid out too.
    await tester.pumpWidget(
      _wrap(const WhatsAppSettingsScreen(), textScaler: scaler),
    );
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('ساعات الهدوء'),
      120,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ساعات الهدوء'));
    await tester.pumpAndSettle();
    expect(find.text('إلى'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'settings at 320x640 x1.3');

    await tester.scrollUntilVisible(
      find.text('حفظ'),
      120,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'settings bottom 320x640');
  });
}
