import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_loading.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_reveal.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_notifications_screen.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';

class _FakeAdminRepository implements AdminRepository {
  _FakeAdminRepository(this.items, {this.error});

  final List<AdminNotification> items;
  final Object? error;
  int readCount = 0;
  int undoCount = 0;

  @override
  Future<List<AdminNotification>> notifications({int limit = 200}) async {
    final e = error;
    if (e != null) throw e;
    return items;
  }

  @override
  Future<void> markAdminNotifRead() async {
    readCount++;
  }

  @override
  Future<bool> undoRecord(String model, int recordId) async {
    undoCount++;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingAdminRepository implements AdminRepository {
  final Completer<List<AdminNotification>> _completer =
      Completer<List<AdminNotification>>();

  @override
  Future<List<AdminNotification>> notifications({int limit = 200}) =>
      _completer.future;

  @override
  Future<void> markAdminNotifRead() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AdminNotification _n({
  required String id,
  required String kind,
  required String firstName,
  int extraCount = 0,
  int? recordId,
  String? recordTypeLabelAr,
  TransactionType? transactionType,
  int? pointsValue,
}) => AdminNotification(
  id: id,
  kind: kind,
  day: DateTime(2026, 1, 1),
  when: DateTime(2026, 1, 1, 16, 5),
  firstName: firstName,
  extraCount: extraCount,
  recordId: recordId,
  recordTypeLabelAr: recordTypeLabelAr,
  transactionType: transactionType,
  pointsValue: pointsValue,
);

Widget _wrap(
  AdminRepository repo,
  Widget child, {
  TextScaler? textScaler,
}) {
  return AdminRepositoryScope(
    repository: repo,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: textScaler == null
          ? null
          : (context, widget) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: textScaler),
              child: widget!,
            ),
      home: child,
    ),
  );
}

void main() {
  setUp(ScreenCache.instance.clear);

  testWidgets('admin notifications uses the s11 cover, bar and filter chips', (
    tester,
  ) async {
    final repo = _FakeAdminRepository([
      _n(
        id: 'an1',
        kind: 'Attendance',
        firstName: 'أحمد محمد',
        extraCount: 4,
        recordId: 1,
      ),
      _n(
        id: 'an2',
        kind: 'Transaction',
        firstName: 'يوسف حسن',
        extraCount: 1,
        recordId: 2,
        recordTypeLabelAr: 'معاملة شراء',
        transactionType: TransactionType.reward,
        pointsValue: 40,
      ),
    ]);
    await tester.pumpWidget(_wrap(repo, const AdminNotificationsScreen()));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 286);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.title, 'الإشعارات الإدارية');
    expect(scaffold.subtitle, 'آخر الكتابات · تجميع يومي');
    expect(scaffold.actions.length, 2);
    expect(scaffold.onRefresh, isNotNull);

    // Cover: title (h1) + one meta line, no badge/kicker.
    expect(find.text('جرس الإدارة · auditView'), findsNothing);
    expect(find.text('آخر ما كُتب اليوم'), findsOneWidget);
    expect(
      find.textContaining('كتابات متشابهة في اليوم نفسه تُجمع في إشعار واحد'),
      findsOneWidget,
    );
    // Each row gets its own staggered reveal inside the item builder.
    expect(find.byType(RaqimReveal), findsNWidgets(2));

    // Floating bar: back button + staff bell + account avatar.
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('الإشعارات الإدارية'), findsOneWidget);
    expect(find.byTooltip('حسابي'), findsOneWidget);

    // Kind chips + aggregated prototype titles + undo affordance.
    expect(find.text('الكل'), findsOneWidget);
    expect(find.text('حضور'), findsOneWidget);
    expect(find.text('معاملات'), findsOneWidget);
    expect(find.text('تسجيل حضور لـ أحمد محمد و4 آخرين'), findsOneWidget);
    expect(find.text('معاملة شراء لـ يوسف حسن و1 آخرين'), findsOneWidget);
    expect(find.text('تراجع'), findsNWidgets(2));
    expect(repo.readCount, 1);
    expect(tester.takeException(), isNull);

    // Filtering by kind narrows the list; «الكل» restores it.
    await tester.tap(find.text('معاملات'));
    await tester.pumpAndSettle();
    expect(find.textContaining('معاملة شراء لـ'), findsOneWidget);
    expect(find.textContaining('تسجيل حضور لـ'), findsNothing);
    await tester.tap(find.text('الكل'));
    await tester.pumpAndSettle();
    expect(find.textContaining('تسجيل حضور لـ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin notifications empty state stays inside the cover frame', (
    tester,
  ) async {
    final repo = _FakeAdminRepository(const []);
    await tester.pumpWidget(_wrap(repo, const AdminNotificationsScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.text('الكل'), findsOneWidget);
    expect(
      find.text('لا إشعارات — ستظهر الكتابات الأخيرة هنا'),
      findsOneWidget,
    );
    expect(find.textContaining('تُجمع هنا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading and error render inside the same cover frame', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(_PendingAdminRepository(), const AdminNotificationsScreen()),
    );
    await tester.pump();
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.text('آخر ما كُتب اليوم'), findsOneWidget);
    expect(find.byType(AppLoadingView), findsOneWidget);

    // Swap to a failing repository: the inline error keeps the frame too.
    await tester.pumpWidget(const SizedBox.shrink());
    final failing = _FakeAdminRepository(
      const [],
      error: StateError('boom'),
    );
    await tester.pumpWidget(_wrap(failing, const AdminNotificationsScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.text('تعذر تحميل الإشعارات'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin notifications do not overflow at 320px with scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final repo = _FakeAdminRepository([
      _n(
        id: 'an1',
        kind: 'Attendance',
        firstName: 'أحمد محمد عبد الرحمن',
        extraCount: 54,
        recordId: 1,
      ),
      _n(
        id: 'an2',
        kind: 'Transaction',
        firstName: 'يوسف حسن',
        extraCount: 1,
        recordId: 2,
        recordTypeLabelAr: 'معاملة شراء',
        transactionType: TransactionType.reward,
        pointsValue: 40,
      ),
      _n(
        id: 'an3',
        kind: 'Memorization',
        firstName: 'سارة العمر',
        recordId: 3,
      ),
    ]);
    await tester.pumpWidget(
      _wrap(
        repo,
        const AdminNotificationsScreen(),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
