import 'dart:typed_data';
import 'dart:ui';

import 'package:printing/printing.dart';

/// Names and hands off the generated QR PDF.
class BarcodeExporter {
  const BarcodeExporter();

  String fileName([DateTime? at]) {
    final date = at ?? DateTime.now();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return 'raqim-barcodes-${date.year}-$month-$day.pdf';
  }

  Future<void> share(Uint8List bytes, {DateTime? at, Rect? bounds}) {
    return Printing.sharePdf(
      bytes: bytes,
      filename: fileName(at),
      bounds: bounds,
    );
  }

  Future<void> print(Uint8List bytes, {DateTime? at}) {
    return Printing.layoutPdf(
      name: fileName(at),
      dynamicLayout: false,
      onLayout: (_) async => bytes,
    );
  }
}
