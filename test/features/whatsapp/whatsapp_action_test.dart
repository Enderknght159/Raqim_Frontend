import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(WhatsAppAction action) =>
    MaterialApp(home: Scaffold(body: action));

void _mockSettings(String countryCode) {
  SharedPreferences.setMockInitialValues({
    WhatsAppStore.settingsKey: jsonEncode(
      WhatsAppSettings(defaultCountryCode: countryCode).toJson(),
    ),
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('uses the mosque default country code from settings', (
    tester,
  ) async {
    _mockSettings('+966');
    Uri? opened;

    await tester.pumpWidget(
      _host(
        WhatsAppAction(
          phone: '0501234567',
          iconOnly: true,
          launcher: (uri) async {
            opened = uri;
            return true;
          },
        ),
      ),
    );

    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();

    expect(opened, isNotNull);
    expect(opened.toString(), contains('wa.me/966501234567'));
    // text == null opens an empty chat: never a `?text=` query.
    expect(opened!.hasQuery, isFalse);
    expect(opened.toString(), isNot(contains('?text=')));
  });

  testWidgets('explicit country code overrides the stored setting', (
    tester,
  ) async {
    _mockSettings('+966');
    Uri? opened;

    await tester.pumpWidget(
      _host(
        WhatsAppAction(
          phone: '0501234567',
          iconOnly: true,
          defaultCountryCode: '+963',
          launcher: (uri) async {
            opened = uri;
            return true;
          },
        ),
      ),
    );

    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();

    expect(opened.toString(), contains('wa.me/963501234567'));
  });

  testWidgets('a message keeps the prefilled text query', (tester) async {
    _mockSettings('+966');
    Uri? opened;

    await tester.pumpWidget(
      _host(
        WhatsAppAction(
          phone: '0501234567',
          text: 'ملخص اليوم',
          launcher: (uri) async {
            opened = uri;
            return true;
          },
        ),
      ),
    );

    await tester.tap(find.text('واتساب'));
    await tester.pumpAndSettle();

    expect(opened.toString(), contains('wa.me/966501234567?text='));
    expect(opened!.queryParameters['text'], 'ملخص اليوم');
  });

  testWidgets('invalid number shows the reason and does not launch', (
    tester,
  ) async {
    var launched = false;

    await tester.pumpWidget(
      _host(
        WhatsAppAction(
          phone: '0',
          launcher: (uri) async {
            launched = true;
            return true;
          },
        ),
      ),
    );

    await tester.tap(find.text('واتساب'));
    await tester.pumpAndSettle();

    expect(launched, isFalse);
    expect(find.textContaining('قصير'), findsOneWidget);
  });

  testWidgets('launch failure offers copying the link', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      _host(
        WhatsAppAction(
          phone: '0955123456',
          text: 'اختبار',
          launcher: (uri) async => false,
        ),
      ),
    );

    await tester.tap(find.text('واتساب'));
    await tester.pumpAndSettle();

    expect(find.text('تعذر فتح واتساب على هذا الجهاز'), findsOneWidget);
    expect(find.text('نسخ الرابط'), findsOneWidget);

    await tester.tap(find.text('نسخ الرابط'));
    await tester.pumpAndSettle();

    expect(calls.any((call) => call.method == 'Clipboard.setData'), isTrue);
  });
}
