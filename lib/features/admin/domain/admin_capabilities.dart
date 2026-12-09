/// Backend-dependent UI gates.
///
/// All flags default to `false`; nothing may render a zero/fake placeholder
/// while a flag is off. Flip them (wave 5) when the backend contract ships.
class AdminCapabilities {
  const AdminCapabilities({
    this.studentCounters = false,
    this.courseStudentStats = false,
    this.sessionRosterPages = false,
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
