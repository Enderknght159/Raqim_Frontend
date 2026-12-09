import 'admin_models.dart';

/// Sort keys shared by the students list (and mirrors of the course tab).
enum StudentSort {
  name,
  yearAsc,
  yearDesc,
  team,
  status,
  pagesDesc,
  attendanceDesc,
  testedJuzDesc,
}

/// Client-side student filter + sort.
///
/// Server-supported facets (`query`, `teamId`, `active`) are sent to
/// `/students`; every other facet flips the page to a single full read and
/// filters/sorts in memory. [isDefault] therefore means "only facets the
/// paginated server path can express, with the default sort".
class StudentFilter {
  const StudentFilter({
    this.teamId,
    this.teamName,
    this.yearFrom,
    this.yearTo,
    this.active,
    this.query = '',
    this.sort = StudentSort.name,
    this.noTeam = false,
    this.minPages,
    this.minSessions,
    this.minTestedJuz,
  });

  final int? teamId;

  /// Resolved name of [teamId] (rows carry names, not ids). The full/client
  /// filter path matches on this when the server team path is not used.
  final String? teamName;

  final int? yearFrom;
  final int? yearTo;
  final bool? active;
  final String query;
  final StudentSort sort;

  /// «بلا حلقة» quick chip: rows with no team at all.
  final bool noTeam;

  /// Minimum counters (advanced sheet, only when `studentCounters` is on).
  /// Never sent to the server; matched locally against [AdminStudentRow.counters].
  final int? minPages;
  final int? minSessions;
  final int? minTestedJuz;

  /// True when the paginated server path can express this filter unchanged.
  bool get isDefault =>
      yearFrom == null &&
      yearTo == null &&
      !noTeam &&
      sort == StudentSort.name &&
      minPages == null &&
      minSessions == null &&
      minTestedJuz == null;

  /// Badge count for the filter icon (each facet counts once).
  int get activeCount {
    var count = 0;
    if (teamId != null || noTeam) count++;
    if (yearFrom != null || yearTo != null) count++;
    if (active != null) count++;
    if (minPages != null || minSessions != null || minTestedJuz != null) {
      count++;
    }
    return count;
  }

  /// `teamId` is applied by the server when [isDefault] and by the client
  /// otherwise (via [teamName]); every other facet is always evaluated here.
  bool matches(AdminStudentRow row) {
    if (query.trim().isNotEmpty && !studentMatchesQuery(row, query)) {
      return false;
    }
    if (teamId != null && teamName != null && !_hasTeam(row, teamName!)) {
      return false;
    }
    if (noTeam &&
        (row.teamList.isNotEmpty || row.teamNames.trim().isNotEmpty)) {
      return false;
    }
    if (yearFrom != null || yearTo != null) {
      final year = row.yearOfBirth;
      if (year == null) return false;
      if (yearFrom != null && year < yearFrom!) return false;
      if (yearTo != null && year > yearTo!) return false;
    }
    if (active != null && row.active != active) return false;
    if (!_atLeast(row.counters?.memorizedPages, minPages)) return false;
    if (!_atLeast(row.counters?.attendedSessions, minSessions)) return false;
    if (!_atLeast(row.counters?.testedJuz, minTestedJuz)) return false;
    return true;
  }

  static bool _hasTeam(AdminStudentRow row, String name) {
    final needle = name.trim();
    if (needle.isEmpty) return false;
    if (row.teamList.any((team) => team.trim() == needle)) return true;
    return row.teamNames
        .split(' · ')
        .any((team) => team.trim() == needle);
  }

  static bool _atLeast(int? value, int? minimum) {
    if (minimum == null) return true;
    return value != null && value >= minimum;
  }

  /// Sort comparator; nulls (year, counters, team) always sort last.
  int compare(AdminStudentRow a, AdminStudentRow b) {
    final byName = a.name.compareTo(b.name);
    switch (sort) {
      case StudentSort.name:
        return byName;
      case StudentSort.yearAsc:
        return _compareInt(a.yearOfBirth, b.yearOfBirth, byName);
      case StudentSort.yearDesc:
        return _compareInt(a.yearOfBirth, b.yearOfBirth, byName, descending: true);
      case StudentSort.team:
        return _compareText(_firstTeam(a), _firstTeam(b), byName);
      case StudentSort.status:
        if (a.active == b.active) return byName;
        return a.active ? -1 : 1;
      case StudentSort.pagesDesc:
        return _compareNullableDesc(
          a.counters?.memorizedPages,
          b.counters?.memorizedPages,
          byName,
        );
      case StudentSort.attendanceDesc:
        return _compareNullableDesc(
          a.counters?.attendedSessions,
          b.counters?.attendedSessions,
          byName,
        );
      case StudentSort.testedJuzDesc:
        return _compareNullableDesc(
          a.counters?.testedJuz,
          b.counters?.testedJuz,
          byName,
        );
    }
  }

  StudentFilter copyWith({
    int? teamId,
    String? teamName,
    int? yearFrom,
    int? yearTo,
    bool? active,
    String? query,
    StudentSort? sort,
    bool? noTeam,
    int? minPages,
    int? minSessions,
    int? minTestedJuz,
    bool clearTeam = false,
    bool clearTeamName = false,
    bool clearYear = false,
    bool clearActive = false,
    bool clearMinPages = false,
    bool clearMinSessions = false,
    bool clearMinTestedJuz = false,
  }) {
    final clearTeamValue = clearTeam || clearTeamName;
    return StudentFilter(
      teamId: clearTeam ? null : (teamId ?? this.teamId),
      teamName: clearTeamValue ? null : (teamName ?? this.teamName),
      yearFrom: clearYear ? null : (yearFrom ?? this.yearFrom),
      yearTo: clearYear ? null : (yearTo ?? this.yearTo),
      active: clearActive ? null : (active ?? this.active),
      query: query ?? this.query,
      sort: sort ?? this.sort,
      noTeam: noTeam ?? this.noTeam,
      minPages: clearMinPages ? null : (minPages ?? this.minPages),
      minSessions: clearMinSessions ? null : (minSessions ?? this.minSessions),
      minTestedJuz: clearMinTestedJuz
          ? null
          : (minTestedJuz ?? this.minTestedJuz),
    );
  }

  static String _firstTeam(AdminStudentRow row) =>
      row.teamList.isEmpty ? '' : row.teamList.first.trim();

  static int _compareInt(
    int? a,
    int? b,
    int tie, {
    bool descending = false,
  }) {
    if (a == null && b == null) return tie;
    // Nulls last for both directions.
    if (a == null) return 1;
    if (b == null) return -1;
    if (a == b) return tie;
    return descending ? b.compareTo(a) : a.compareTo(b);
  }

  static int _compareText(String a, String b, int tie) {
    if (a.isEmpty && b.isEmpty) return tie;
    if (a.isEmpty) return 1;
    if (b.isEmpty) return -1;
    final value = a.compareTo(b);
    return value == 0 ? tie : value;
  }

  static int _compareNullableDesc(int? a, int? b, int tie) {
    if (a == null && b == null) return tie;
    if (a == null) return 1;
    if (b == null) return -1;
    if (a == b) return tie;
    return b.compareTo(a);
  }
}
