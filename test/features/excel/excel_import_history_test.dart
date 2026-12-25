import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/excel/domain/excel_models.dart';
import 'package:raqim/features/excel/presentation/widgets/excel_import_history.dart';

import 'support/fake_excel.dart';

List<ImportLogEntry> _historyItems() => [
  ImportLogEntry(
    id: 1,
    filename: 'students.xlsx',
    status: ImportLogEntry.statusImported,
    mappedRows: 12,
    errors: 2,
    timestamp: DateTime(2026, 12, 20, 10, 15),
  ),
  const ImportLogEntry(
    id: 2,
    filename: 'teachers.xlsx',
    status: ImportLogEntry.statusValidated,
    mappedRows: 0,
    errors: 3,
  ),
];

Future<void> _pumpHistory(WidgetTester tester, FakeExcelRepository repo) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ExcelImportHistory(repository: repo),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('rows show Arabic status, counts and undo only when imported', (
    tester,
  ) async {
    final repo = FakeExcelRepository()..importHistoryItems = _historyItems();
    await _pumpHistory(tester, repo);

    expect(find.text('سجل الاستيرادات'), findsOneWidget);
    expect(find.text('students.xlsx'), findsOneWidget);
    expect(find.text('teachers.xlsx'), findsOneWidget);
    expect(find.text('تم الاستيراد'), findsOneWidget);
    expect(find.text('تم التحقق'), findsOneWidget);
    expect(find.text('السجلات: 12 · الأخطاء: 2'), findsOneWidget);
    expect(find.text('السجلات: 0 · الأخطاء: 3'), findsOneWidget);
    expect(find.textContaining('2026-12-20'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-undo-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('import-undo-2')), findsNothing);
  });

  testWidgets('undo requires confirmation and refreshes the list', (
    tester,
  ) async {
    final repo = FakeExcelRepository()..importHistoryItems = _historyItems();
    await _pumpHistory(tester, repo);
    expect(repo.importHistoryCalls, 1);

    await _tapKey(tester, 'import-undo-1');
    expect(find.byKey(const ValueKey('undo-confirm-dialog')), findsOneWidget);
    expect(find.textContaining('students.xlsx'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('undo-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('undo-confirm-dialog')), findsNothing);
    expect(repo.undoneIds, isEmpty);
    expect(repo.importHistoryCalls, 1);

    await _tapKey(tester, 'import-undo-1');
    await tester.tap(find.byKey(const ValueKey('undo-confirm')));
    await tester.pumpAndSettle();

    expect(repo.undoneIds, [1]);
    expect(repo.importHistoryCalls, 2);
    expect(find.text('تم التراجع عن الاستيراد'), findsOneWidget);
  });

  testWidgets('E12 undo failure shows the server Arabic message in a dialog', (
    tester,
  ) async {
    final repo = FakeExcelRepository()..importHistoryItems = _historyItems();
    repo.undoError = const ApiException(
      code: 'E12',
      statusCode: 422,
      messageAr: 'لا يمكن التراجع لأن الطلاب مرتبطون بحلقات.',
    );
    await _pumpHistory(tester, repo);

    await _tapKey(tester, 'import-undo-1');
    await tester.tap(find.byKey(const ValueKey('undo-confirm')));
    await tester.pumpAndSettle();

    expect(repo.undoneIds, [1]);
    expect(
      find.byKey(const ValueKey('import-undo-error-dialog')),
      findsOneWidget,
    );
    expect(
      find.text('لا يمكن التراجع لأن الطلاب مرتبطون بحلقات.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('import-undo-error-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-undo-error-dialog')), findsNothing);
  });

  testWidgets('E12 without a server message falls back to Arabic copy', (
    tester,
  ) async {
    final repo = FakeExcelRepository()..importHistoryItems = _historyItems();
    repo.undoError = const ApiException(code: 'E12', statusCode: 422);
    await _pumpHistory(tester, repo);

    await _tapKey(tester, 'import-undo-1');
    await tester.tap(find.byKey(const ValueKey('undo-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-undo-error-dialog')), findsOneWidget);
    expect(
      find.text('تعذّر التراجع عن الاستيراد لوجود بيانات مرتبطة به.'),
      findsOneWidget,
    );
  });

  testWidgets('history load failure shows retry and recovers', (tester) async {
    final repo = FakeExcelRepository()
      ..importHistoryError = const ApiException.network();
    await _pumpHistory(tester, repo);

    expect(find.byKey(const ValueKey('import-history-error')), findsOneWidget);
    expect(find.textContaining('تعذر الاتصال بالخادم'), findsOneWidget);

    repo.importHistoryError = null;
    repo.importHistoryItems = _historyItems();
    await _tapKey(tester, 'import-history-retry');
    expect(find.byKey(const ValueKey('import-history-error')), findsNothing);
    expect(find.byKey(const ValueKey('import-history-1')), findsOneWidget);
  });
}
