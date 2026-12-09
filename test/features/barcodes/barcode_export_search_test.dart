import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/barcodes/domain/barcode_student.dart';
import 'package:raqim/features/barcodes/presentation/barcode_export_sheet.dart';

final _students = [
  for (var i = 0; i < 14; i++)
    BarcodeStudent(
      id: 1041 + i,
      name: 'الطالب ${1041 + i}',
      code: 'st${1041 + i}',
    ),
];

Widget _app() {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => showBarcodeExportSheet(
              context,
              title: 'دورة القرآن',
              students: _students,
            ),
            child: const Text('فتح'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openSheet(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(_app());
  await tester.tap(find.text('فتح'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('search filters by name or code and keeps the selection', (
    tester,
  ) async {
    await _openSheet(tester);

    expect(find.text('14 / 14'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('barcode-search')),
      '1045',
    );
    await tester.pumpAndSettle();

    expect(find.text('الطالب 1045'), findsOneWidget);
    expect(find.text('الطالب 1042'), findsNothing);
    expect(find.text('14 / 14'), findsOneWidget);

    await tester.tap(find.text('الطالب 1045'));
    await tester.pumpAndSettle();
    expect(find.text('13 / 14'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();

    expect(find.text('الطالب 1042'), findsOneWidget);
    expect(find.text('مشاركة PDF (13)'), findsOneWidget);
  });

  testWidgets('select all only applies to the filtered rows', (tester) async {
    await _openSheet(tester);

    await tester.enterText(
      find.byKey(const ValueKey('barcode-search')),
      '1041',
    );
    await tester.pumpAndSettle();

    expect(find.text('الطالب 1041'), findsOneWidget);
    expect(find.text('الطالب 1042'), findsNothing);
    expect(find.text('14 / 14'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    expect(find.text('13 / 14'), findsOneWidget);
    expect(find.text('مشاركة PDF (13)'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();

    final tile = tester.widget<CheckboxListTile>(
      find.ancestor(
        of: find.text('الطالب 1041'),
        matching: find.byType(CheckboxListTile),
      ),
    );
    expect(tile.value, isFalse);
    expect(find.text('13 / 14'), findsOneWidget);
  });
}
