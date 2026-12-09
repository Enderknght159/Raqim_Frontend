/// Backend-dependent UI gates.
///
/// Phase 3 (2026-12-09) flipped the three flags on: the backend at `4d5b445`
/// serves counters/filters, course student stats and roster stats. The flags
/// stay overridable so tests can still model an old server; consumers must keep
/// tolerating null/missing fields and hide/omit rather than show a fake zero.
class AdminCapabilities {
  const AdminCapabilities({
    this.studentCounters = true,
    this.courseStudentStats = true,
    this.sessionRosterPages = true,
  });

  /// Overridable in tests. Restore the default with
  /// `AdminCapabilities.current = const AdminCapabilities();` in `tearDown`
  /// (or save the previous value in `setUp` and assign it back).
  ///
  /// While a flag is off, counters/stats stay `null` (never 0) so the UI hides
  /// them instead of rendering a fake zero.
  static AdminCapabilities current = const AdminCapabilities();

  final bool studentCounters;
  final bool courseStudentStats;
  final bool sessionRosterPages;
}
