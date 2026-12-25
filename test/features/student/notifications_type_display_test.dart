import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/network/api_mappers.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/student/data/student_repository.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';
import 'package:raqim/features/student/presentation/screens/notifications_screen.dart';
import 'package:raqim/features/student/presentation/student_shell.dart';
import 'package:raqim/features/student/presentation/widgets/transaction_type_badge.dart';

Map<String, dynamic> _apiTx({
  required String id,
  String title = 'نقاط',
  String body = 'عقوبة −7',
  String? transactionType = 'penalty',
  int? pointsValue = 7,
}) => {
  'id': id,
  'when': '2026-08-26T19:03:36+00:00',
  'kind': 'transaction',
  'title': title,
  'body': body,
  'transactionType': ?transactionType,
  'pointsValue': ?pointsValue,
  'recordType': 'Transaction',
  'recordId': 1,
  'read': false,
};

class _FakeStudentRepository implements StudentRepository {
  _FakeStudentRepository(this.items);

  final List<StudentNotification> items;

  @override
  Future<List<StudentNotification>> notifications() async => items;

  @override
  Future<void> markNotifRead() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(StudentRepository repository) => StudentRepositoryScope(
  repository: repository,
  child: MaterialApp(
    theme: AppTheme.light(),
    home: const NotificationsScreen(),
  ),
);

void main() {
  group('mapNotification transaction fields', () {
    test('maps transactionType and pointsValue when sent', () {
      final n = mapNotification(_apiTx(id: 'tx-1'));

      expect(n.kind, NotificationKind.transaction);
      expect(n.transactionType, TransactionType.penalty);
      expect(n.pointsValue, 7);
    });

    test('leaves them null when absent (backward compatible)', () {
      final n = mapNotification(
        _apiTx(id: 'tx-2', transactionType: null, pointsValue: null),
      );

      expect(n.transactionType, isNull);
      expect(n.pointsValue, isNull);
    });
  });

  group('NotificationsScreen transaction display', () {
    testWidgets('renders the Arabic type badge and signed value', (
      tester,
    ) async {
      final repo = _FakeStudentRepository([
        mapNotification(_apiTx(id: 'tx-1')),
      ]);
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.byType(TransactionTypeBadge), findsOneWidget);
      expect(find.text('عقوبة'), findsOneWidget);
      expect(find.byType(PointsValue), findsOneWidget);
      expect(find.text('−7'), findsOneWidget);
      // Leading tile icon + badge icon share the single style source.
      expect(find.byIcon(Icons.remove_circle_outline), findsNWidgets(2));
      expect(find.byIcon(Icons.payments_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders every transaction type from structured fields', (
      tester,
    ) async {
      final repo = _FakeStudentRepository([
        mapNotification(
          _apiTx(
            id: 'tx-reward',
            transactionType: 'reward',
            pointsValue: 5,
            body: 'مكافأة +5',
          ),
        ),
        mapNotification(
          _apiTx(
            id: 'tx-purchase',
            transactionType: 'purchase',
            pointsValue: 12,
            body: 'شراء −12',
          ),
        ),
        mapNotification(
          _apiTx(
            id: 'tx-collection',
            transactionType: 'collection',
            pointsValue: 20,
            body: 'تحصيل +20',
          ),
        ),
        mapNotification(
          _apiTx(
            id: 'tx-income',
            transactionType: 'incomeExpense',
            pointsValue: 3,
            body: 'دخل صرف +3',
          ),
        ),
      ]);
      await tester.pumpWidget(_wrap(repo));
      await tester.pumpAndSettle();

      expect(find.text('مكافأة'), findsOneWidget);
      expect(find.text('+5'), findsOneWidget);
      expect(find.text('شراء'), findsOneWidget);
      expect(find.text('−12'), findsOneWidget);
      expect(find.text('تحصيل'), findsOneWidget);
      expect(find.text('+20'), findsOneWidget);
      expect(find.text('دخل صرف'), findsOneWidget);
      expect(find.text('+3'), findsOneWidget);
      expect(find.byIcon(Icons.add_circle_outline), findsNWidgets(2));
      expect(find.byIcon(Icons.shopping_bag_outlined), findsNWidgets(2));
      expect(find.byIcon(Icons.savings_outlined), findsNWidgets(2));
      expect(find.byIcon(Icons.swap_horiz), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
