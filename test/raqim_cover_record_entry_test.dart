import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_confetti.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_feedback.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/record_entry_sheet.dart';

/// Minimal repository: teachers, matns and transaction writes.
class _FakeAdminRepository implements AdminRepository {
  final List<({int studentId, int value, String type})> transactions = [];

  @override
  Future<List<AdminTeacherRow>> teachers() async => const [
    AdminTeacherRow(id: 4, name: 'أ. محمود السيد', teamsCount: 1),
  ];

  @override
  Future<List<AdminContentItem>> matns() async => const [
    AdminContentItem(id: 1, name: 'تحفة الأطفال', subtitle: 'سليمان الجمزوري'),
  ];

  @override
  Future<void> addTransaction({
    required int studentId,
    required int sessionId,
    required String type,
    required int value,
    String? description,
  }) async {
    transactions.add((studentId: studentId, value: value, type: type));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const AdminStudentRow _student = AdminStudentRow(
  id: 1,
  name: 'بدر',
  teamNames: 'حلقة الصفوة',
  barcode: 'frq-101',
);

Future<_FakeAdminRepository> _openSheet(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  TextScaler? textScaler,
  AdminStudentRow? student,
  List<RecordEntryKind> kinds = const [
    RecordEntryKind.memorization,
    RecordEntryKind.matn,
    RecordEntryKind.transaction,
  ],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final repo = _FakeAdminRepository();
  await tester.pumpWidget(
    AdminRepositoryScope(
      repository: repo,
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: textScaler == null
                  ? media
                  : media.copyWith(textScaler: textScaler),
              child: child!,
            ),
          );
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showRecordEntrySheet(
                  context,
                  7,
                  initialStudent: student,
                  allowedKinds: kinds,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('record entry uses the c2 deep 270 cover and prototype texts', (
    tester,
  ) async {
    await _openSheet(tester);

    // The prototype page frame: coverH 270, deep backdrop, no character.
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 270);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.title, 'إدخال سجل');
    expect(scaffold.subtitle, 'حفظ · متون · معاملة');
    expect(scaffold.showBack, isTrue);
    expect(find.byType(RaqimCoverCharacter), findsNothing);

    // Compact host: the motion sheet route wraps a BottomSheet, not a Dialog.
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);

    // Floating bar: back button (arrow-right) + always-visible title.
    final barButton = tester.widget<RaqimBarButton>(
      find.byType(RaqimBarButton),
    );
    expect(barButton.iconName, RaqimIcons.arrowRight);
    expect(barButton.tooltip, 'رجوع');

    // Cover: ONE h1 title + ONE meta line. No badge, no old sub.
    expect(find.text('نموذج الإدخال'), findsNothing);
    expect(
      find.text('تظهر الأنواع المسموحة فقط حسب مفاتيح نوع الحلقة.'),
      findsNothing,
    );
    expect(find.text('سجّل تسميعًا أو معاملة'), findsOneWidget);
    expect(find.text('الأنواع المتاحة حسب نوع الحلقة'), findsOneWidget);

    // Prototype write-keys banner + existing form and logic strings.
    expect(find.text('مفاتيح الكتابة لحلقتك (القرآن الكريم)'), findsOneWidget);
    expect(find.text('حفظ وتسميع ✓ · نقاط ✓ · المتون ✓'), findsOneWidget);
    expect(find.text('اختر الطالب'), findsOneWidget);
    expect(find.text('الصفحة من خريطة الحفظ'), findsOneWidget);
    expect(find.text('التقييم'), findsOneWidget);
    expect(find.text('الأحدث لكل وحدة هو المعتمد'), findsOneWidget);
    expect(find.text('المسمِّع (افتراضي: معلم الحلقة)'), findsOneWidget);
    expect(find.text('إضافة تسجيل'), findsOneWidget);
    expect(find.text('يبقى الـSheet مفتوحًا لإدخال المزيد'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Back button closes the modal.
    await tester.tap(find.byType(RaqimBarButton));
    await tester.pumpAndSettle();
    expect(find.byType(RaqimCoverScaffold), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('record entry fits 320x640 at text scale 1.3 across all kinds', (
    tester,
  ) async {
    await _openSheet(
      tester,
      size: const Size(320, 640),
      textScaler: const TextScaler.linear(1.3),
      student: _student,
    );

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.text('سجّل تسميعًا أو معاملة'), findsOneWidget);
    expect(find.text('بدر'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Lay out the whole memorization form (picker, rating, reciter, save).
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('إضافة تسجيل'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Matn kind: matn picker, last-verse field, teacher picker.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.format_quote_outlined));
    await tester.pumpAndSettle();
    expect(find.text('المتن'), findsOneWidget);
    expect(find.text('آخر بيت'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('إضافة تسجيل'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Transaction kind: five type options, value + description fields.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.payments_outlined));
    await tester.pumpAndSettle();
    expect(find.text('نوع المعاملة'), findsOneWidget);
    expect(find.text('القيمة'), findsOneWidget);
    expect(find.text('وصف (اختياري)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('إضافة تسجيل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('transaction-only sheet hides the matn write key in the banner', (
    tester,
  ) async {
    await _openSheet(
      tester,
      kinds: const [RecordEntryKind.transaction],
    );

    expect(find.text('نقاط ✓ · المتون قراءة فقط'), findsOneWidget);
    // Only the transaction kind option is offered.
    expect(find.byIcon(Icons.payments_outlined), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_outlined), findsNothing);
    expect(find.byIcon(Icons.format_quote_outlined), findsNothing);
    expect(find.text('نوع المعاملة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide window hosts the record entry sheet in a Dialog', (
    tester,
  ) async {
    await _openSheet(tester, size: const Size(1000, 800));

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 270);
    expect(find.text('سجّل تسميعًا أو معاملة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saving a transaction shows feedback, pop and confetti', (
    tester,
  ) async {
    final repo = await _openSheet(
      tester,
      student: _student,
      kinds: const [RecordEntryKind.transaction],
    );

    await tester.enterText(find.byType(TextField).first, '5');
    await tester.pump();
    await tester.ensureVisible(find.text('إضافة تسجيل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة تسجيل'));
    // Discrete pumps keep the confetti burst on screen for the assertion.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    await tester.pump(const Duration(milliseconds: 32));

    expect(repo.transactions, hasLength(1));
    expect(repo.transactions.single.studentId, 1);
    expect(repo.transactions.single.value, 5);
    expect(find.text('تم حفظ تسجيل بدر'), findsOneWidget);
    expect(find.byKey(raqimConfettiKey), findsOneWidget);
    expect(find.byType(RaqimFadePop), findsWidgets);
    final shake = tester.widget<RaqimShake>(find.byType(RaqimShake));
    expect(shake.enabled, isFalse);

    await tester.pumpAndSettle();
    expect(find.byKey(raqimConfettiKey), findsNothing);
    expect(find.text('تم حفظ تسجيل بدر'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('validation error shakes the feedback notice and keeps the form', (
    tester,
  ) async {
    final repo = await _openSheet(
      tester,
      student: _student,
      kinds: const [RecordEntryKind.transaction],
    );

    await tester.ensureVisible(find.text('إضافة تسجيل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة تسجيل'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));

    expect(repo.transactions, isEmpty);
    expect(find.text('أدخل قيمة غير صفرية'), findsOneWidget);
    final shake = tester.widget<RaqimShake>(find.byType(RaqimShake));
    expect(shake.enabled, isTrue);
    expect(shake.trigger, isNot(0));

    await tester.pumpAndSettle();
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.text('إضافة تسجيل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
