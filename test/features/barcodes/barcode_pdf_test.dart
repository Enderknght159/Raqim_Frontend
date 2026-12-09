import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/barcodes/data/barcode_pdf_builder.dart';
import 'package:raqim/features/barcodes/domain/barcode_sheet_layout.dart';
import 'package:raqim/features/barcodes/domain/barcode_student.dart';

List<BarcodeStudent> _students(int count) => [
  for (var i = 0; i < count; i++)
    BarcodeStudent(
      id: 1041 + i,
      name: 'الطالب ${1041 + i}',
      code: 'st${1041 + i}',
    ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final bytes = File('assets/fonts/Zain-Regular.ttf').readAsBytesSync();
    final loader = FontLoader('Zain')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  });

  test('cards: 14 students become two A4 pages', () async {
    final pdf = await const BarcodePdfBuilder().build(
      students: _students(14),
      layout: BarcodeSheetLayout.cards,
      title: 'دورة القرآن',
    );
    expect(pdf.pageCount, 2);
    expect(pdf.studentCount, 14);
    expect(String.fromCharCodes(pdf.bytes.take(4)), '%PDF');
  });

  test('medium and labels fit a single page', () async {
    for (final layout in [
      BarcodeSheetLayout.medium,
      BarcodeSheetLayout.labels,
    ]) {
      final pdf = await const BarcodePdfBuilder().build(
        students: _students(14),
        layout: layout,
        title: 'الحلقة',
      );
      expect(pdf.pageCount, 1, reason: layout.name);
      expect(pdf.studentCount, 14, reason: layout.name);
    }
  });

  test('labels split every 28 students', () async {
    final pdf = await const BarcodePdfBuilder().build(
      students: _students(29),
      layout: BarcodeSheetLayout.labels,
      title: 'الحلقة',
    );
    expect(pdf.pageCount, 2);
  });

  test('students without a barcode are dropped', () async {
    final pdf = await const BarcodePdfBuilder().build(
      students: const [
        BarcodeStudent(id: 1, name: 'أحمد', code: 'st1'),
        BarcodeStudent(id: 2, name: 'عمر', code: '  '),
      ],
      layout: BarcodeSheetLayout.cards,
      title: 'دورة',
    );
    expect(pdf.studentCount, 1);
  });

  test('an empty selection is rejected', () async {
    await expectLater(
      const BarcodePdfBuilder().build(
        students: const [],
        layout: BarcodeSheetLayout.cards,
        title: 'دورة',
      ),
      throwsArgumentError,
    );
  });
}
