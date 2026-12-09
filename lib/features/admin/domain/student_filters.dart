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
/// Server-supported facets (`query`, `teamId`/`teamIds`, `active`, `yearFrom`,
/// `yearTo`, `hasBarcode`, `minPages`, `minSessions`, `minTestedJuz` and the
/// counter sorts) are sent to `/students` by [StudentFilter.toQuery]; every
/// remaining facet (`noTeam`, team/status sort) flips the page to a single full
/// read and filters/sorts in memory. [isDefault] keeps its phase-2 meaning —
/// “only facets the *paginated* path routed by the screen can express” — so the
/// screen's routing does not change while the phase-3 query support ships.
class StudentFilter {
  const StudentFilter({
    this.teamId,
    this.teamIds = const [],
    this.teamName,
    this.yearFrom,
    this.yearTo,
    this.active,
    this.hasBarcode,
    this.query = '',
    this.sort = StudentSort.name,
    this.noTeam = false,
    this.minPages,
    this.minSessions,
    this.minTestedJuz,
  });

  /// Single-team filter (back-compat, used by the deep links and quick chips).
  final int? teamId;

  /// Multi-team filter (`teamIds` server param, cap 50, OR within the list).
  final List<int> teamIds;

  /// Resolved name of [teamId] (rows carry names, not ids). The full/client
  /// filter path matches on this when the server team path is not used.
  final String? teamName;

  final int? yearFrom;
  final int? yearTo;
  final bool? active;

  /// `true`/`false` → `hasBarcode=1|0`; null leaves the facet open.
  final bool? hasBarcode;

  final String query;
  final StudentSort sort;

  /// «بلا حلقة» quick chip: rows with no team at all.
  final bool noTeam;

  /// Minimum counters (advanced sheet, only when `studentCounters` is on).
  /// Sent to the server when this filter reaches the repository, and also
  /// matched locally against [AdminStudentRow.counters] for additivity.
  final int? minPages;
  final int? minSessions;
  final int? minTestedJuz;

  /// Union of [teamId] and [teamIds] (positive ids only, no duplicates).
  List<int> get effectiveTeamIds => {
    for (final id in teamIds)
      if (id > 0) id,
    if (teamId != null && teamId! > 0) teamId!,
  }.toList();

  /// True when the paginated server path can express this filter unchanged.
  bool get isDefault =>
      yearFrom == null &&
      yearTo == null &&
      !noTeam &&
      sort == StudentSort.name &&
      minPages == null &&
      minSessions == null &&
      minTestedJuz == null;

  /// True when the response must include the `counters` object so a local
  /// counter filter/sort has data.
  bool get needsCounters =>
      minPages != null ||
      minSessions != null ||
      minTestedJuz != null ||
      sort == StudentSort.pagesDesc ||
      sort == StudentSort.attendanceDesc ||
      sort == StudentSort.testedJuzDesc;

  /// Server `sort` key (`null` when the backend cannot express the order).
  String? get serverSortKey => switch (sort) {
    StudentSort.name => 'name',
    StudentSort.yearAsc || StudentSort.yearDesc => 'year',
    StudentSort.pagesDesc => 'pages',
    StudentSort.attendanceDesc => 'sessions',
    StudentSort.testedJuzDesc => 'juz',
    StudentSort.team || StudentSort.status => null,
  };

  /// Server `order` for [serverSortKey].
  String? get serverOrder {
    if (serverSortKey == null) return null;
    return switch (sort) {
      StudentSort.yearAsc || StudentSort.name => 'asc',
      _ => 'desc',
    };
  }

  /// Query parameters for `GET /students` (phase-3 server filter/sort).
  ///
  /// [includeText] is false for the full-read path, where text matching stays
  /// local (it also covers barcode/id/phone and must not be narrowed by a
  /// server `q`).
  Map<String, dynamic> toQuery({bool includeText = true}) {
    final ids = effectiveTeamIds;
    return {
      if (includeText && query.trim().isNotEmpty) 'q': query.trim(),
      if (ids.isNotEmpty) 'teamIds': ids.join(','),
      if (active != null) 'active': active! ? 'true' : 'false',
      if (yearFrom != null) 'yearFrom': yearFrom,
      if (yearTo != null) 'yearTo': yearTo,
      if (hasBarcode != null) 'hasBarcode': hasBarcode! ? 1 : 0,
      if (minPages != null) 'minPages': minPages,
      if (minSessions != null) 'minSessions': minSessions,
      if (minTestedJuz != null) 'minTestedJuz': minTestedJuz,
      if (serverSortKey != null) 'sort': serverSortKey,
      if (serverOrder != null) 'order': serverOrder,
    };
  }

  /// Badge count for the filter icon (each facet counts once).
  int get activeCount {
    var count = 0;
    if (teamId != null || teamIds.isNotEmpty || noTeam) count++;
    if (yearFrom != null || yearTo != null) count++;
    if (active != null) count++;
    if (hasBarcode != null) count++;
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
    final ids = effectiveTeamIds;
    if (ids.isNotEmpty) {
      if (row.teamIds.isNotEmpty) {
        if (!row.teamIds.any(ids.contains)) return false;
      } else if (teamName != null && !_hasTeam(row, teamName!)) {
        return false;
      }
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
    if (hasBarcode != null && row.hasBarcode != hasBarcode) return false;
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
    List<int>? teamIds,
    String? teamName,
    int? yearFrom,
    int? yearTo,
    bool? active,
    bool? hasBarcode,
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
    bool clearBarcode = false,
    bool clearMinPages = false,
    bool clearMinSessions = false,
    bool clearMinTestedJuz = false,
  }) {
    final clearTeamValue = clearTeam || clearTeamName;
    return StudentFilter(
      teamId: clearTeam ? null : (teamId ?? this.teamId),
      teamIds: clearTeam ? const [] : (teamIds ?? this.teamIds),
      teamName: clearTeamValue ? null : (teamName ?? this.teamName),
      yearFrom: clearYear ? null : (yearFrom ?? this.yearFrom),
      yearTo: clearYear ? null : (yearTo ?? this.yearTo),
      active: clearActive ? null : (active ?? this.active),
      hasBarcode: clearBarcode ? null : (hasBarcode ?? this.hasBarcode),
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

/// Server filter set of `GET /courses/{id}/students?include=stats`.
///
/// The course tab has its own facets (points/attendance/pages/juz) instead of
/// the student-list year/barcode facets. Empty/default → omit every key.
class CourseStudentFilter {
  const CourseStudentFilter({
    this.query = '',
    this.teamIds = const [],
    this.minPoints,
    this.minAttendance,
    this.minPages,
    this.minJuz,
    this.hasPoints,
  });

  final String query;
  final List<int> teamIds;
  final int? minPoints;

  /// Minimum `attendancePercent` (0..100).
  final int? minAttendance;
  final int? minPages;
  final int? minJuz;

  /// `hasPoints=1|0`; null leaves the facet open.
  final bool? hasPoints;

  bool get isDefault =>
      query.trim().isEmpty &&
      teamIds.isEmpty &&
      minPoints == null &&
      minAttendance == null &&
      minPages == null &&
      minJuz == null &&
      hasPoints == null;

  int get activeCount {
    var count = 0;
    if (query.trim().isNotEmpty) count++;
    if (teamIds.isNotEmpty) count++;
    if (minPoints != null || hasPoints != null) count++;
    if (minAttendance != null) count++;
    if (minPages != null) count++;
    if (minJuz != null) count++;
    return count;
  }

  Map<String, dynamic> toQuery() {
    final ids = {
      for (final id in teamIds)
        if (id > 0) id,
    }.toList();
    return {
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (ids.isNotEmpty) 'teamIds': ids.join(','),
      if (minPoints != null) 'minPoints': minPoints,
      if (minAttendance != null) 'minAttendance': minAttendance,
      if (minPages != null) 'minPages': minPages,
      if (minJuz != null) 'minJuz': minJuz,
      if (hasPoints != null) 'hasPoints': hasPoints! ? 1 : 0,
    };
  }

  CourseStudentFilter copyWith({
    String? query,
    List<int>? teamIds,
    int? minPoints,
    int? minAttendance,
    int? minPages,
    int? minJuz,
    bool? hasPoints,
    bool clearPoints = false,
    bool clearAttendance = false,
    bool clearPages = false,
    bool clearJuz = false,
    bool clearHasPoints = false,
  }) {
    return CourseStudentFilter(
      query: query ?? this.query,
      teamIds: teamIds ?? this.teamIds,
      minPoints: clearPoints ? null : (minPoints ?? this.minPoints),
      minAttendance: clearAttendance
          ? null
          : (minAttendance ?? this.minAttendance),
      minPages: clearPages ? null : (minPages ?? this.minPages),
      minJuz: clearJuz ? null : (minJuz ?? this.minJuz),
      hasPoints: clearHasPoints ? null : (hasPoints ?? this.hasPoints),
    );
  }
}
