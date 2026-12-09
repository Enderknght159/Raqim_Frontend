import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/custom_message_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_send_sheet.dart';

const _studentA = AdminStudentRow(id: 1, name: 'أحمد', teamNames: '');
const _studentB = AdminStudentRow(id: 2, name: 'خالد', teamNames: '');

AdminLocalRepository _repo() {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return AdminLocalRepository(db);
}

Widget _sheetHost(Widget sheet) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: sheet),
    ),
  );
}

WhatsAppRecipient _recipient(String phone, {String message = 'مرحبا'}) {
  return WhatsAppRecipient(
    studentIds: const [1],
    name: 'أحمد',
    phoneE164: phone,
    childrenNames: const ['أحمد'],
    message: message,
  );
}

void main() {
  testWidgets('single-recipient composer hides settings and launches', (
    tester,
  ) async {
    await tester.pumpWidget(
      _sheetHost(
        CustomMessageSheet(repository: _repo(), students: const [_studentA]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('custom-message-settings')), findsNothing);
    expect(find.text('فتح واتساب'), findsOneWidget);
    expect(find.textContaining('متابعة إلى الأرقام'), findsNothing);
  });

  testWidgets('multi-recipient composer keeps settings and the queue label', (
    tester,
  ) async {
    await tester.pumpWidget(
      _sheetHost(
        CustomMessageSheet(
          repository: _repo(),
          students: const [_studentA, _studentB],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('custom-message-settings')), findsOneWidget);
    expect(find.text('متابعة إلى الأرقام (2)'), findsOneWidget);
    expect(find.text('فتح واتساب'), findsNothing);
  });

  testWidgets('send sheet launches WhatsApp directly for one recipient', (
    tester,
  ) async {
    final launched = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showWhatsAppSendSheet(
                context,
                recipients: [_recipient('+963955123456')],
                launcher: (uri) async {
                  launched.add(uri);
                  return true;
                },
              ),
              child: const Text('فتح'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
    expect(find.text('متابعة (1)'), findsOneWidget);

    await tester.tap(find.text('متابعة (1)'));
    await tester.pumpAndSettle();

    expect(launched, hasLength(1));
    expect(launched.single.host, 'wa.me');
    expect(launched.single.toString(), contains('963955123456'));
    expect(find.text('متابعة (1)'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('send sheet keeps the queue for two recipients', (tester) async {
    final launched = <Uri>[];
    final router = GoRouter(
      initialLocation: '/start',
      routes: [
        GoRoute(
          path: '/start',
          builder: (context, state) => Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showWhatsAppSendSheet(
                  context,
                  recipients: [
                    _recipient('+963955123456'),
                    _recipient('+963955654321'),
                  ],
                  launcher: (uri) async {
                    launched.add(uri);
                    return true;
                  },
                ),
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/admin/whatsapp-queue',
          builder: (context, state) =>
              const Scaffold(body: Text('QUEUE_SCREEN')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('متابعة (2)'));
    await tester.pumpAndSettle();

    expect(find.text('QUEUE_SCREEN'), findsOneWidget);
    expect(launched, isEmpty);
  });
}
