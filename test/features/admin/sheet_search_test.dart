import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/widgets/absence_notice_sheet.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_send_sheet.dart';

const _recipients = [
  WhatsAppRecipient(name: 'أحمد علي', phoneE164: '+966500000001'),
  WhatsAppRecipient(name: 'بدر سالم', phoneE164: '+966500000002'),
  WhatsAppRecipient(name: 'خالد عمر', phoneE164: '+966500000003'),
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('WhatsApp search filters rows and keeps the selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () =>
                    showWhatsAppSendSheet(context, recipients: _recipients),
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('متابعة (3)'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('whatsapp-search')),
      'بدر',
    );
    await tester.pumpAndSettle();

    expect(find.text('أحمد علي'), findsNothing);
    expect(find.text('بدر سالم'), findsOneWidget);
    expect(find.text('3 / 3'), findsOneWidget);

    await tester.tap(find.text('بدر سالم'));
    await tester.pumpAndSettle();

    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('متابعة (2)'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();

    expect(find.text('أحمد علي'), findsOneWidget);
    expect(find.text('خالد عمر'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);

    final tile = tester.widget<CheckboxListTile>(
      find.ancestor(
        of: find.text('بدر سالم'),
        matching: find.byType(CheckboxListTile),
      ),
    );
    expect(tile.value, isFalse);
  });

  testWidgets('absence search keeps deselected students out of the count', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AbsenceNoticeSheet(
            sessionId: 1,
            absentees: const [
              AdminSessionMember(studentId: 1, name: 'أحمد علي'),
              AdminSessionMember(studentId: 2, name: 'بدر سالم'),
              AdminSessionMember(studentId: 3, name: 'خالد عمر'),
            ],
            repository: AdminLocalRepository(database),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 من 3'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('absence-search')), 'بدر');
    await tester.pumpAndSettle();

    expect(find.text('أحمد علي'), findsNothing);
    expect(find.text('بدر سالم'), findsOneWidget);
    expect(find.text('3 من 3'), findsOneWidget);

    await tester.tap(find.text('بدر سالم'));
    await tester.pumpAndSettle();
    expect(find.text('2 من 3'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();

    expect(find.text('أحمد علي'), findsOneWidget);
    expect(find.text('خالد عمر'), findsOneWidget);
    expect(find.text('2 من 3'), findsOneWidget);

    final tile = tester.widget<CheckboxListTile>(
      find.ancestor(
        of: find.text('بدر سالم'),
        matching: find.byType(CheckboxListTile),
      ),
    );
    expect(tile.value, isFalse);
  });
}
