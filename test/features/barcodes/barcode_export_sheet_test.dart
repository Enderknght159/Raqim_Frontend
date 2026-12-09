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
  testWidgets('shows every student selected and the page count', (
    tester,
  ) async {
    await _openSheet(tester);

    expect(find.text('طباعة الباركودات'), findsOneWidget);
    expect(find.text('14 / 14'), findsOneWidget);
    expect(find.text('2 صفحة · A4'), findsOneWidget);
    expect(find.text('مشاركة PDF (14)'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsWidgets);
  });

  testWidgets('clear all disables the export and keeps the file name', (
    tester,
  ) async {
    await _openSheet(tester);

    expect(find.textContaining('raqim-barcodes-'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    expect(find.text('0 / 14'), findsOneWidget);
    expect(find.text('مشاركة PDF (0)'), findsOneWidget);
  });

  testWidgets('switching to labels shows one page for 14 students', (
    tester,
  ) async {
    await _openSheet(tester);

    await tester.tap(find.text('ملصقات'));
    await tester.pumpAndSettle();

    expect(find.text('1 صفحة · A4'), findsOneWidget);
  });
}
