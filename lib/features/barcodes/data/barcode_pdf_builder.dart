import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr/qr.dart';
import 'package:raqim/core/theme/app_colors.dart';

import '../domain/barcode_sheet_layout.dart';
import '../domain/barcode_student.dart';

/// A print-ready A4 PDF built from QR cards.
class BarcodePdf {
  const BarcodePdf({
    required this.bytes,
    required this.pageCount,
    required this.studentCount,
  });

  final Uint8List bytes;
  final int pageCount;
  final int studentCount;
}

/// Lays the selected students on A4 pages as cards, medium cards or labels.
///
/// Pages are painted with Flutter's own text engine (so Arabic joins and
/// orders correctly) and embedded as full-page PNGs; QR modules are drawn
/// with a four-module quiet zone.
class BarcodePdfBuilder {
  const BarcodePdfBuilder({this.dpi = 200});

  final double dpi;

  static const double _pageWidthMm = 210;
  static const double _pageHeightMm = 297;
  static const double _sideMarginMm = 10;
  static const double _topMarginMm = 9;
  static const double _bottomMarginMm = 8;
  static const double _gapMm = 3;
  static const double _headerMm = 14;
  static const double _ruleGapMm = 3.5;
  static const double _footerMm = 5;

  Future<BarcodePdf> build({
    required List<BarcodeStudent> students,
    required BarcodeSheetLayout layout,
    required String title,
    DateTime? generatedAt,
  }) async {
    final rows = students.where((s) => s.code.trim().isNotEmpty).toList();
    if (rows.isEmpty) {
      throw ArgumentError.value(students, 'students', 'empty');
    }

    final chunks = <List<BarcodeStudent>>[
      for (var i = 0; i < rows.length; i += layout.perPage)
        rows.sublist(
          i,
          i + layout.perPage > rows.length ? rows.length : i + layout.perPage,
        ),
    ];

    final document = pw.Document(
      title: 'رموز QR للطلاب — $title',
      author: 'رقيم',
    );

    for (var page = 0; page < chunks.length; page++) {
      final png = await _renderPage(
        rows: chunks[page],
        layout: layout,
        title: title,
        page: page + 1,
        pages: chunks.length,
        total: rows.length,
      );
      final image = pw.MemoryImage(png);
      document.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (context) => pw.Image(image, fit: pw.BoxFit.fill),
        ),
      );
    }

    return BarcodePdf(
      bytes: await document.save(),
      pageCount: chunks.length,
      studentCount: rows.length,
    );
  }

  Future<Uint8List> _renderPage({
    required List<BarcodeStudent> rows,
    required BarcodeSheetLayout layout,
    required String title,
    required int page,
    required int pages,
    required int total,
  }) async {
    final scale = dpi / 25.4;
    final widthPx = _pageWidthMm * scale;
    final heightPx = _pageHeightMm * scale;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, widthPx, heightPx),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, widthPx, heightPx),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas.scale(scale);

    _paintPage(
      canvas,
      rows: rows,
      layout: layout,
      title: title,
      page: page,
      pages: pages,
      total: total,
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      widthPx.round(),
      heightPx.round(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (data == null) {
      throw StateError('barcode page encoding failed');
    }
    return data.buffer.asUint8List();
  }

  void _paintPage(
    Canvas canvas, {
    required List<BarcodeStudent> rows,
    required BarcodeSheetLayout layout,
    required String title,
    required int page,
    required int pages,
    required int total,
  }) {
    const left = _sideMarginMm;
    const right = _pageWidthMm - _sideMarginMm;
    const contentWidth = right - left;

    _paintHeader(
      canvas,
      left: left,
      right: right,
      title: title,
      page: page,
      pages: pages,
      shown: rows.length,
      perPage: layout.perPage,
      total: total,
    );

    final ruleY = _topMarginMm + _headerMm;
    final gridTop = ruleY + _ruleGapMm;
    final gridBottom =
        _pageHeightMm - _bottomMarginMm - _footerMm;
    final gridHeight = gridBottom - gridTop;
    final cardWidth =
        (contentWidth - _gapMm * (layout.cols - 1)) / layout.cols;
    final cardHeight =
        (gridHeight - _gapMm * (layout.rows - 1)) / layout.rows;

    final borderPaint = Paint()
      ..color = const Color(0xFFCFCFCF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.25;

    for (var i = 0; i < rows.length; i++) {
      final row = i ~/ layout.cols;
      final col = i % layout.cols;
      final x = right - cardWidth - col * (cardWidth + _gapMm);
      final y = gridTop + row * (cardHeight + _gapMm);
      final rect = Rect.fromLTWH(x, y, cardWidth, cardHeight);

      _dashedRRect(
        canvas,
        RRect.fromRectAndRadius(rect, const Radius.circular(1.6)),
        borderPaint,
      );

      _paintCard(
        canvas,
        student: rows[i],
        layout: layout,
        card: rect,
      );
    }

    _paintFooter(canvas, left: left, right: right);
  }

  void _paintHeader(
    Canvas canvas, {
    required double left,
    required double right,
    required String title,
    required int page,
    required int pages,
    required int shown,
    required int perPage,
    required int total,
  }) {
    const top = _topMarginMm;

    final titlePainter = _text(
      'رموز QR للطلاب',
      size: 4.4,
      maxWidth: right - left - 70,
      color: AppColors.textPrimary,
      weight: FontWeight.w700,
      align: TextAlign.right,
    );
    titlePainter.paint(
      canvas,
      Offset(right - titlePainter.width, top + 0.2),
    );

    final subtitle = title.trim().isEmpty
        ? '$total طالبًا'
        : '$title · $total طالبًا';
    final subtitlePainter = _text(
      subtitle,
      size: 2.7,
      maxWidth: right - left - 70,
      color: AppColors.textMuted,
      align: TextAlign.right,
      maxLines: 1,
    );
    subtitlePainter.paint(
      canvas,
      Offset(right - subtitlePainter.width, top + 6.1),
    );

    final pagePainter = _text(
      'صفحة $page من $pages',
      size: 2.7,
      maxWidth: 60,
      color: AppColors.textMuted,
      align: TextAlign.left,
    );
    pagePainter.paint(canvas, Offset(left, top + 0.6));

    final slotsPainter = _text(
      '$shown من $perPage خانة',
      size: 2.7,
      maxWidth: 60,
      color: AppColors.textMuted,
      align: TextAlign.left,
    );
    slotsPainter.paint(canvas, Offset(left, top + 4.3));

    canvas.drawRect(
      Rect.fromLTWH(
        left,
        top + _headerMm,
        right - left,
        0.35,
      ),
      Paint()..color = AppColors.brand,
    );
  }

  void _paintCard(
    Canvas canvas, {
    required BarcodeStudent student,
    required BarcodeSheetLayout layout,
    required Rect card,
  }) {
    final maxTextWidth = card.width - layout.padMm * 2;

    final name = _text(
      student.displayName,
      size: layout.nameMm,
      maxWidth: maxTextWidth,
      color: AppColors.textPrimary,
      weight: FontWeight.w700,
      align: TextAlign.center,
      maxLines: 2,
    );
    final code = _text(
      student.code,
      size: layout.codeMm,
      maxWidth: maxTextWidth,
      color: AppColors.textMuted,
      align: TextAlign.center,
      direction: TextDirection.ltr,
      letterSpacing: 0.15,
    );

    const gapAfterQr = 1.3;
    const gapBeforeCode = 0.4;
    final contentHeight =
        layout.qrMm + gapAfterQr + name.height + gapBeforeCode + code.height;
    final startY = card.top + (card.height - contentHeight) / 2;
    final qrLeft = card.left + (card.width - layout.qrMm) / 2;

    _paintQr(
      canvas,
      value: student.code,
      offset: Offset(qrLeft, startY),
      size: layout.qrMm,
    );

    name.paint(
      canvas,
      Offset(
        card.center.dx - name.width / 2,
        startY + layout.qrMm + gapAfterQr,
      ),
    );
    code.paint(
      canvas,
      Offset(
        card.center.dx - code.width / 2,
        startY + layout.qrMm + gapAfterQr + name.height + gapBeforeCode,
      ),
    );
  }

  void _paintQr(
    Canvas canvas, {
    required String value,
    required Offset offset,
    required double size,
  }) {
    final matrix = QrImage(
      QrCode.fromData(
        data: value,
        errorCorrectLevel: QrErrorCorrectLevel.M,
      ),
    );
    final modules = matrix.moduleCount;
    const quietModules = 4;
    final module = size / (modules + quietModules * 2);
    final originX = offset.dx + quietModules * module;
    final originY = offset.dy + quietModules * module;

    final paint = Paint()
      ..color = const Color(0xFF000000)
      ..isAntiAlias = false;

    for (var row = 0; row < modules; row++) {
      for (var col = 0; col < modules; col++) {
        if (!matrix.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            originX + col * module,
            originY + row * module,
            module + 0.02,
            module + 0.02,
          ),
          paint,
        );
      }
    }
  }

  void _paintFooter(
    Canvas canvas, {
    required double left,
    required double right,
  }) {
    final top = _pageHeightMm - _bottomMarginMm - 3.2;
    _text(
      'A4 · 210 × 297 مم',
      size: 2.4,
      maxWidth: 80,
      color: const Color(0xFF9A9A9A),
      align: TextAlign.left,
      direction: TextDirection.ltr,
    ).paint(canvas, Offset(left, top));

    final brand = _text(
      '— رقيم',
      size: 2.4,
      maxWidth: 40,
      color: const Color(0xFF9A9A9A),
      align: TextAlign.right,
    );
    brand.paint(canvas, Offset(right - brand.width, top));
  }

  TextPainter _text(
    String value, {
    required double size,
    required double maxWidth,
    required Color color,
    FontWeight weight = FontWeight.w400,
    TextAlign align = TextAlign.right,
    int maxLines = 1,
    double letterSpacing = 0,
    TextDirection direction = TextDirection.rtl,
  }) {
    return TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: 'Zain',
          fontSize: size,
          height: 1.15,
          color: color,
          fontWeight: weight,
          letterSpacing: letterSpacing,
        ),
      ),
      textDirection: direction,
      textAlign: align,
      maxLines: maxLines,
      ellipsis: '…',
      textScaler: TextScaler.noScaling,
      locale: const ui.Locale('ar'),
    )..layout(maxWidth: maxWidth);
  }

  void _dashedRRect(Canvas canvas, RRect rrect, Paint paint) {
    const dash = 1.4;
    const gap = 1.1;
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }
}
