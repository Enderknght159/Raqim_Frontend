/// A4 grid used by the QR export sheet.
enum BarcodeSheetLayout {
  cards(
    cols: 2,
    rows: 4,
    qrMm: 38,
    nameMm: 4.2,
    codeMm: 2.9,
    padMm: 3.6,
    label: 'بطاقات',
    hint: '8 لكل صفحة',
  ),
  medium(
    cols: 3,
    rows: 5,
    qrMm: 30,
    nameMm: 3.6,
    codeMm: 2.5,
    padMm: 2.6,
    label: 'متوسطة',
    hint: '15 لكل صفحة',
  ),
  labels(
    cols: 4,
    rows: 7,
    qrMm: 18,
    nameMm: 2.9,
    codeMm: 2.1,
    padMm: 1.6,
    label: 'ملصقات',
    hint: '28 لكل صفحة',
  );

  const BarcodeSheetLayout({
    required this.cols,
    required this.rows,
    required this.qrMm,
    required this.nameMm,
    required this.codeMm,
    required this.padMm,
    required this.label,
    required this.hint,
  });

  final int cols;
  final int rows;

  /// QR block including its four-module quiet zone.
  final double qrMm;
  final double nameMm;
  final double codeMm;
  final double padMm;
  final String label;
  final String hint;

  int get perPage => cols * rows;

  int pagesFor(int count) => (count / perPage).ceil().clamp(1, 1000);
}
