import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_notifications_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/session_records_section.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';
import 'package:raqim/features/student/presentation/widgets/transaction_type_badge.dart';

AdminSessionRecord _tx({
  required String title,
  TransactionType? type,
  int? points,
  String subtitle = 'بدون وصف',
}) => AdminSessionRecord(
  id: 1,
  kind: 'transaction',
  studentId: 1,
  studentName: 'أحمد',
  title: title,
  subtitle: subtitle,
  when: DateTime(2026, 1, 1),
  transactionType: type,
  pointsValue: points,
);

Widget _recordsWrap(List<AdminSessionRecord> records) => MaterialApp(
  theme: AppTheme.light(),
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: SingleChildScrollView(
        child: SessionRecordsSection(records: records),
      ),
    ),
  ),
);

class _FakeAdminRepository implements AdminRepository {
  _FakeAdminRepository(this.items);

  final List<AdminNotification> items;

  @override
  Future<List<AdminNotification>> notifications({int limit = 200}) async =>
      items;

  @override
  Future<void> markAdminNotifRead() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('SessionRecordsSection transaction cell', () {
    testWidgets('uses structured type/points over the title text', (
      tester,
    ) async {
      // The title claims «مكافأة · 5» but the structured fields say penalty 7.
      await tester.pumpWidget(
        _recordsWrap([
          _tx(
            title: 'مكافأة · 5 نقطة',
            type: TransactionType.penalty,
            points: 7,
          ),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TransactionTypeBadge), findsOneWidget);
      expect(find.text('عقوبة'), findsOneWidget);
      expect(find.text('−7'), findsOneWidget);
      expect(find.byIcon(Icons.remove_circle_outline), findsOneWidget);

      // Title parsing must not leak the wrong type/sign.
      expect(find.text('مكافأة'), findsNothing);
      expect(find.text('+5'), findsNothing);
      expect(find.byIcon(Icons.add_circle_outline), findsNothing);
    });

    testWidgets('renders every structured transaction type correctly', (
      tester,
    ) async {
      await tester.pumpWidget(
        _recordsWrap([
          _tx(title: 'x', type: TransactionType.reward, points: 5),
          _tx(title: 'x', type: TransactionType.penalty, points: 7),
          _tx(title: 'x', type: TransactionType.purchase, points: 12),
          _tx(title: 'x', type: TransactionType.collection, points: 20),
          _tx(title: 'x', type: TransactionType.incomeExpense, points: 3),
        ]),
      );
      await tester.pumpAndSettle();

      // Preview shows the first two rows of the group; the rest are behind
      // «عرض الكل». Open it to check all five.
      await tester.tap(find.text('عرض الكل'));
      await tester.pumpAndSettle();

      expect(find.text('مكافأة'), findsWidgets);
      expect(find.text('عقوبة'), findsWidgets);
      expect(find.text('شراء'), findsWidgets);
      expect(find.text('تحصيل'), findsWidgets);
      expect(find.text('دخل صرف'), findsWidgets);
      expect(find.text('+5'), findsWidgets);
      expect(find.text('−7'), findsWidgets);
      expect(find.text('−12'), findsWidgets);
      expect(find.text('+20'), findsWidgets);
      expect(find.text('+3'), findsWidgets);
      expect(find.byType(PointsValue), findsWidgets);
    });

    testWidgets('falls back to legacy title parsing when fields are null', (
      tester,
    ) async {
      await tester.pumpWidget(_recordsWrap([_tx(title: 'مكافأة · 5 نقطة')]));
      await tester.pumpAndSettle();

      expect(find.text('مكافأة'), findsOneWidget);
      expect(find.text('+5'), findsOneWidget);
      expect(find.byIcon(Icons.add_circle_outline), findsOneWidget);
    });
  });

  group('AdminNotificationsScreen transaction display', () {
    testWidgets('renders badge/value and prefers recordTypeLabelAr', (
      tester,
    ) async {
      final repo = _FakeAdminRepository([
        AdminNotification(
          id: 'n1',
          kind: 'Transaction',
          day: DateTime(2026, 1, 1),
          when: DateTime(2026, 1, 1, 10),
          firstName: 'أحمد',
          extraCount: 0,
          recordTypeLabelAr: 'معاملة شراء',
          transactionType: TransactionType.purchase,
          pointsValue: 20,
        ),
      ]);
      await tester.pumpWidget(
        AdminRepositoryScope(
          repository: repo,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const AdminNotificationsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('شراء'), findsOneWidget);
      expect(find.text('−20'), findsOneWidget);
      // Leading tile icon + badge icon share the single style source.
      expect(find.byIcon(Icons.shopping_bag_outlined), findsNWidgets(2));
      expect(find.byType(TransactionTypeBadge), findsOneWidget);
      expect(find.byType(PointsValue), findsOneWidget);
      // Tooltip uses the backend Arabic record-type label, not the generic one.
      expect(find.byTooltip('معاملة شراء'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('falls back to the kind label without structured fields', (
      tester,
    ) async {
      final repo = _FakeAdminRepository([
        AdminNotification(
          id: 'n2',
          kind: 'Transaction',
          day: DateTime(2026, 1, 1),
          when: DateTime(2026, 1, 1, 10),
          firstName: 'سعيد',
          extraCount: 0,
        ),
      ]);
      await tester.pumpWidget(
        AdminRepositoryScope(
          repository: repo,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const AdminNotificationsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('معاملة نقاط'), findsOneWidget);
      expect(find.byType(TransactionTypeBadge), findsNothing);
      expect(find.byType(PointsValue), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
