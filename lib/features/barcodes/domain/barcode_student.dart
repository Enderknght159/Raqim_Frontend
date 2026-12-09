/// One printable student card. [code] is the value scanned at attendance.
class BarcodeStudent {
  const BarcodeStudent({
    required this.id,
    required this.name,
    required this.code,
  });

  final int id;
  final String name;
  final String code;

  String get displayName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? 'طالب $id' : trimmed;
  }

  /// Drops duplicate ids and any student without a barcode, keeping the order
  /// the caller shows on screen.
  static List<BarcodeStudent> clean(Iterable<BarcodeStudent> source) {
    final seen = <int>{};
    final rows = <BarcodeStudent>[];
    for (final student in source) {
      final code = student.code.trim();
      if (code.isEmpty || !seen.add(student.id)) continue;
      rows.add(
        BarcodeStudent(
          id: student.id,
          name: student.displayName,
          code: code,
        ),
      );
    }
    return List<BarcodeStudent>.unmodifiable(rows);
  }
}
