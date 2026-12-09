import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/network/api_mappers.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/student/data/student_repository.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';
import 'package:raqim/features/student/presentation/screens/notifications_screen.dart';
import 'package:raqim/features/student/presentation/student_shell.dart';

/// Shape returned by `GET /me/notifications` (live backend, 2026-11-24):
/// `id, when, kind, title, body, recordType, recordId, read`.
Map<String, dynamic> _apiItem({
  required String id,
  required String kind,
  required String title,
  String? body,
}) => {
  'id': id,
  'when': '2026-08-26T19:03:36+00:00',
  'kind': kind,
  'title': title,
  'body': ?body,
  'recordType': 'Transaction',
  'recordId': 2899,
  'read': false,
};

class _FakeStudentRepository implements StudentRepository {
  _FakeStudentRepository(this.items);

  final List<StudentNotification> items;
  int markReadCalls = 0;

  @override
  Future<List<StudentNotification>> notifications() async => items;

  @override
  Future<void> markNotifRead() async {
    markReadCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(StudentRepository repository) => StudentRepositoryScope(
  repository: repository,
  child: MaterialApp(theme: AppTheme.light(), home: const NotificationsScreen()),
);

void main() {
  group('mapNotification', () {
    test('maps the body sent by the API', () {
      final notification = mapNotification(
        _apiItem(
          id: 'tx-2899',
          kind: 'transaction',
          title: 'نقاط',
          body: 'reward 10',
        ),
      );

      expect(notification.title, 'نقاط');
      expect(notification.body, 'reward 10');
      expect(notification.kind, NotificationKind.transaction);
    });

    test('keeps working (empty body) when the field is absent', () {
      final notification = mapNotification(
        _apiItem(id: 'att-1', kind: 'attendance', title: 'تسجيل حضور'),
      );

      expect(notification.title, 'تسجيل حضور');
      expect(notification.body, isEmpty);
    });
  });

  testWidgets('NotificationsScreen renders the body under every title', (
    tester,
  ) async {
    // Feed the exact API payloads through the mapper so this covers the whole
    // online path: payload -> mapNotification -> notifications screen.
    final repo = _FakeStudentRepository([
      mapNotification(
        _apiItem(
          id: 'tx-2899',
          kind: 'transaction',
          title: 'نقاط',
          body: 'reward 10',
        ),
      ),
      mapNotification(
        _apiItem(
          id: 'att-21261',
          kind: 'attendance',
          title: 'تسجيل حضور',
          body: 'الفئة: early',
        ),
      ),
    ]);

    await tester.pumpWidget(_wrap(repo));
    await tester.pumpAndSettle();

    expect(find.text('نقاط'), findsOneWidget);
    expect(find.text('reward 10'), findsOneWidget);
    expect(find.text('تسجيل حضور'), findsOneWidget);
    expect(find.text('الفئة: early'), findsOneWidget);

    // Opening the screen still marks the feed as read.
    expect(repo.markReadCalls, 1);
  });
}
