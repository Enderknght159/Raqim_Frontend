import '../../../core/config/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_mappers.dart';
import '../../../core/network/api_repository_base.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../auth/domain/auth_session.dart';
import '../../student/domain/models/student_models.dart';
import '../../student/domain/quran_units.dart';
import '../../student/domain/student_stats.dart';
import '../domain/admin_models.dart';
import '../domain/student_filters.dart';
import 'admin_repository.dart';

/// API-backed implementation of [AdminRepository].
class AdminApiRepository extends ApiRepositoryBase implements AdminRepository {
  AdminApiRepository(super.dio, this.session, {super.cache});

  final ApiSession session;

  List<Map<String, dynamic>>? _studentsRaw;
  List<Map<String, dynamic>>? _teamsRaw;
  List<Map<String, dynamic>>? _teachersRaw;
  List<Map<String, dynamic>>? _teamTypesRaw;
  List<Map<String, dynamic>>? _subjectsRaw;
  List<Map<String, dynamic>>? _matnsRaw;
  List<Map<String, dynamic>>? _candidatesRaw;
  final Map<int, String> _studentNames = {};
  final Map<int, String> _teacherNames = {};
  Future<List<Map<String, dynamic>>>? _studentsInFlight;
  Future<List<Map<String, dynamic>>>? _teachersInFlight;
  Future<List<Map<String, dynamic>>>? _matnsInFlight;
  Future<List<Map<String, dynamic>>>? _teamsInFlight;
  Future<List<Map<String, dynamic>>>? _teamTypesInFlight;
  Future<List<Map<String, dynamic>>>? _subjectsInFlight;
  Future<List<AdminTeamRow>>? _teamRowsInFlight;
  final Map<String, PagedResult<AdminStudentRow>> _studentPages = {};
  final Map<String, PagedResult<AdminUserRow>> _userPages = {};
  List<AdminCourseSummary>? _coursesCache;
  DateTime? _coursesAt;
  DateTime? _cacheAt;

  // 90s TTL for the student reads the WhatsApp builders repeat; every student,
  // phone, record and course write below clears it so a send never goes stale.
  static const Duration _studentReadTtl = Duration(seconds: 90);

  /// Server cap for `/students?ids=` and `/phones?studentIds=`.
  static const int _batchCap = 200;
  final Map<int, ({AdminStudentProfile profile, DateTime at})> _profileCache =
      {};
  List<AdminStudentRow>? _studentRowsCache;
  DateTime? _studentRowsAt;
  int _studentCacheEpoch = 0;

  bool get _cacheFresh {
    final at = _cacheAt;
    return at != null && DateTime.now().difference(at).inSeconds < 30;
  }

  void _touchCache() => _cacheAt = DateTime.now();

  void _invalidateStudentCache() {
    _studentCacheEpoch++;
    _studentsRaw = null;
    _studentsInFlight = null;
    _studentRowsCache = null;
    _studentRowsAt = null;
    _profileCache.clear();
    _studentNames.clear();
    _studentPages.clear();
  }

  Future<Map<String, dynamic>> _safeGetMap(String path) async {
    try {
      return await getMap(path);
    } catch (_) {
      return const {};
    }
  }

  Future<List<Map<String, dynamic>>> _allStudents() async {
    if (_studentsRaw != null && _cacheFresh) return _studentsRaw!;
    final inFlight = _studentsInFlight;
    if (inFlight != null) return inFlight;
    final epoch = _studentCacheEpoch;
    final future = getAllPages(ApiEndpoints.students, pageSize: 500);
    _studentsInFlight = future;
    try {
      final items = await future;
      if (epoch == _studentCacheEpoch) {
        _studentsRaw = items;
        for (final item in items) {
          _studentNames[asInt(item['id'])] = asString(item['name']);
        }
        _touchCache();
      }
      return items;
    } finally {
      _studentsInFlight = null;
    }
  }

  Future<List<Map<String, dynamic>>> _allTeams() async {
    if (_teamsRaw != null && _cacheFresh) return _teamsRaw!;
    final inFlight = _teamsInFlight;
    if (inFlight != null) return inFlight;
    final future = getAllPages(ApiEndpoints.teams);
    _teamsInFlight = future;
    try {
      final items = await future;
      _teamsRaw = items;
      _touchCache();
      return items;
    } finally {
      _teamsInFlight = null;
    }
  }

  Future<List<Map<String, dynamic>>> _allTeachers() async {
    if (_teachersRaw != null && _cacheFresh) return _teachersRaw!;
    final inFlight = _teachersInFlight;
    if (inFlight != null) return inFlight;
    final future = getAllPages(ApiEndpoints.teachers);
    _teachersInFlight = future;
    try {
      final items = await future;
      _teachersRaw = items;
      for (final item in items) {
        _teacherNames[asInt(item['id'])] = asString(item['name']);
      }
      _touchCache();
      return items;
    } finally {
      _teachersInFlight = null;
    }
  }

  Future<String?> _studentNameOrNull(int id) async {
    try {
      await _allStudents();
      final name = _studentNames[id];
      return name == null || name.isEmpty ? null : name;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _teacherNameOrNull(int id) async {
    try {
      await _allTeachers();
      final name = _teacherNames[id];
      return name == null || name.isEmpty ? null : name;
    } catch (_) {
      return null;
    }
  }

  String _pageKey(String kind, Map<String, dynamic> query) =>
      '$kind:${query.entries.map((e) => '${e.key}=${e.value}').join('&')}';

  Future<List<Map<String, dynamic>>> _allTeamTypes() async {
    if (_teamTypesRaw != null && _cacheFresh) return _teamTypesRaw!;
    final inFlight = _teamTypesInFlight;
    if (inFlight != null) return inFlight;
    final future = getAllPages(ApiEndpoints.teamTypes);
    _teamTypesInFlight = future;
    try {
      final items = await future;
      _teamTypesRaw = items;
      _touchCache();
      return items;
    } finally {
      _teamTypesInFlight = null;
    }
  }

  Future<List<Map<String, dynamic>>> _allSubjects() async {
    if (_subjectsRaw != null && _cacheFresh) return _subjectsRaw!;
    final inFlight = _subjectsInFlight;
    if (inFlight != null) return inFlight;
    final future = getAllPages(ApiEndpoints.subjects);
    _subjectsInFlight = future;
    try {
      final items = await future;
      _subjectsRaw = items;
      _touchCache();
      return items;
    } finally {
      _subjectsInFlight = null;
    }
  }

  Future<List<Map<String, dynamic>>> _allMatns() async {
    if (_matnsRaw != null && _cacheFresh) return _matnsRaw!;
    final inFlight = _matnsInFlight;
    if (inFlight != null) return inFlight;
    final future = getAllPages(ApiEndpoints.matns);
    _matnsInFlight = future;
    try {
      final items = await future;
      _matnsRaw = items;
      _touchCache();
      return items;
    } finally {
      _matnsInFlight = null;
    }
  }

  Future<List<Map<String, dynamic>>> _allCandidates() async {
    if (_candidatesRaw != null && _cacheFresh) return _candidatesRaw!;
    final items = await getAllPages(ApiEndpoints.teacherCandidates);
    _candidatesRaw = items;
    _touchCache();
    return items;
  }

  Future<String> _studentName(int id) async {
    final cached = _studentNames[id];
    if (cached != null && cached.isNotEmpty) return cached;
    try {
      // One bulk read beats one request per certificate/submission row.
      await _allStudents();
      final known = _studentNames[id];
      if (known != null && known.isNotEmpty) return known;
      final json = await getMap(ApiEndpoints.studentDetail(id));
      final name = asString(json['name'], '#$id');
      _studentNames[id] = name;
      return name;
    } catch (_) {
      return '#$id';
    }
  }

  Future<int?> _teacherIdByName(String name) async {
    final items = await _allTeachers();
    for (final item in items) {
      if (asString(item['name']) == name) return asInt(item['id']);
    }
    return null;
  }

  Future<int?> _teacherUserIdByName(String name) async {
    final items = await _allCandidates();
    for (final item in items) {
      if (asString(item['name']) == name) return asInt(item['userId']);
    }
    return null;
  }

  Future<int?> _teamTypeIdByName(String name) async {
    final items = await _allTeamTypes();
    for (final item in items) {
      if (asString(item['name']) == name) return asInt(item['id']);
    }
    return null;
  }

  Future<int?> _subjectIdByName(String name) async {
    final items = await _allSubjects();
    for (final item in items) {
      if (asString(item['name']) == name) return asInt(item['id']);
    }
    return null;
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _examTypeLabel(String type) => switch (type) {
    'oral' => 'شفهي',
    'writtenProbe' => 'سبر كتابي',
    'final' || 'finalExam' => 'اختبار نهائي',
    _ => 'اختبار',
  };

  String _fieldLabel(String field) => switch (field) {
    'name' => 'الاسم',
    'fatherName' => 'اسم الأب',
    'yearOfBirth' => 'سنة الميلاد',
    'phoneNumber' => 'رقم الهاتف',
    _ => 'حقل',
  };

  // ── Dashboard / courses ─────────────────────────────────────────────────

  @override
  Future<GeneralStats> generalStats() async {
    final json = await getMap(ApiEndpoints.adminOverview);
    return _statsFrom(json);
  }

  GeneralStats _statsFrom(Map<String, dynamic> json) {
    return GeneralStats(
      students: asInt(json['students']),
      teams: asInt(json['teams']),
      teachers: asInt(json['teachers']),
      courses: asInt(json['courses']),
      pendingRequests: asInt(json['pendingChangeRequests']),
      memorizedPages: asInt(json['memorizedPages']),
    );
  }

  @override
  Future<AdminHomeData?> homeCached() async {
    final courses = _coursesCache;
    if (courses == null || courses.isEmpty) return null;
    final statsJson =
        await cachedMap(ApiEndpoints.adminOverview) ??
        const <String, dynamic>{};
    final lastJson = await cachedMap(ApiEndpoints.sessionsLast);
    return AdminHomeData(
      stats: _statsFrom(statsJson),
      courses: courses,
      last: lastJson == null ? null : _sessionRowFrom(lastJson),
    );
  }

  @override
  Future<AdminHomeData?> home() async {
    try {
      final json = await getMap(
        ApiEndpoints.adminOverview,
        query: {'include': 'courses'},
      );
      final rawCards = json['courseCards'];
      if (rawCards is! List) return null;
      final courses = [
        for (final item in rawCards.whereType<Map>())
          _courseCardSummary(Map<String, dynamic>.from(item)),
      ];
      if (courses.isEmpty) return null;
      final lastJson = asMap(json['lastSession']);
      return AdminHomeData(
        stats: _statsFrom(json),
        courses: courses,
        last: lastJson.isEmpty ? null : _sessionRowFrom(lastJson),
      );
    } catch (_) {
      // Missing/old aggregate: the landing keeps its 3+2N fallback path.
      return null;
    }
  }

  AdminCourseSummary _courseCardSummary(Map<String, dynamic> item) {
    final series = item['series'];
    return AdminCourseSummary(
      id: asInt(item['id']),
      name: asString(item['name']),
      startDate: asDate(item['startDate'], DateTime(1970)),
      endDate: asDate(item['endDate'], DateTime(1970)),
      isActive: item['active'] == true,
      sessionsCount: asInt(item['sessionsCount']),
      studentsCount: asInt(item['studentsCount']),
      lastSessionPresent: asInt(item['lastSessionPresent']),
      lastSessionTotal: asInt(item['lastSessionTotal']),
      attendancePercent: asDouble(item['attendanceRate']).round(),
      // `series` is `(number|null)[]`: null is "no data" and stays null.
      series: series is List
          ? [
              for (final value in series)
                value is num ? value.toDouble() : null,
            ]
          : const <double?>[],
    );
  }

  @override
  Future<List<AdminCourseSummary>> courses() async {
    final cached = _coursesCache;
    if (cached != null &&
        _coursesAt != null &&
        DateTime.now().difference(_coursesAt!).inSeconds < 30) {
      return cached;
    }
    final items = await getAllPages(ApiEndpoints.courses);
    final result = <AdminCourseSummary>[];
    // Four courses at a time: each summary already runs its two reads in
    // parallel, so this stays one short wave for small mosques.
    const batch = 4;
    for (var start = 0; start < items.length; start += batch) {
      final end = (start + batch).clamp(0, items.length);
      final slice = items.sublist(start, end);
      result.addAll(
        await Future.wait([for (final item in slice) _courseSummary(item)]),
      );
    }
    result.sort(_sortCourses);
    _coursesCache = result;
    _coursesAt = DateTime.now();
    return result;
  }

  @override
  Future<List<AdminCourseSummary>> courseBriefs() async {
    final items = await getAllPages(ApiEndpoints.courses);
    final result = [for (final item in items) _courseBrief(item)];
    result.sort(_sortCourses);
    return result;
  }

  AdminCourseSummary _courseBrief(Map<String, dynamic> item) {
    final id = asInt(item['id']);
    return AdminCourseSummary(
      id: id,
      name: asString(item['name']),
      startDate: asDate(item['startDate'], DateTime(1970)),
      endDate: asDate(item['endDate'], DateTime(1970)),
      isActive:
          item['active'] == true ||
          !DateTime.now().isAfter(asDate(item['endDate'], DateTime(1970))),
      sessionsCount: 0,
      studentsCount: 0,
      lastSessionPresent: 0,
      lastSessionTotal: 0,
      attendancePercent: 0,
      series: const [],
      goodPoints: asInt(item['goodMemorizationPoints']),
      veryGoodPoints: asInt(item['veryGoodMemorizationPoints']),
      excellentPoints: asInt(item['excellentMemorizationPoints']),
      certificatePoints: asInt(item['quranCertificatePoints']),
    );
  }

  @override
  Future<List<AdminCourseSummary>?> coursesCached() async {
    final memory = _coursesCache;
    if (memory != null && memory.isNotEmpty) return memory;
    return null;
  }

  int _sortCourses(AdminCourseSummary a, AdminCourseSummary b) {
    if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
    return b.startDate.compareTo(a.startDate);
  }

  void _replaceCourseSummary(AdminCourseSummary summary) {
    final list = _coursesCache;
    if (list == null) return;
    _coursesCache = [
      for (final item in list)
        if (item.id != summary.id) item,
      summary,
    ]..sort(_sortCourses);
    _coursesAt = DateTime.now();
  }

  @override
  Future<AdminCourseSummary?> courseSummary(
    int courseId, {
    bool withSeries = true,
    AdminCourseSummary? base,
  }) async {
    try {
      final Map<String, dynamic> item;
      final ({List<Map<String, dynamic>> items, bool usedLegacy}) sessions;
      final Map<String, dynamic> total;
      if (base == null) {
        // The detail row, the session list and the totals are independent:
        // one round-trip instead of three.
        final results = await Future.wait<Object?>([
          getMap(ApiEndpoints.courseDetail(courseId)),
          _courseSessionRows(courseId),
          _safeGetMap(ApiEndpoints.reportCourseTotal(courseId)),
        ]);
        item = results[0] as Map<String, dynamic>;
        sessions =
            results[1] as ({List<Map<String, dynamic>> items, bool usedLegacy});
        total = results[2] as Map<String, dynamic>;
      } else {
        // The landing card already has the full course row; skip re-reading it.
        final results = await Future.wait<Object?>([
          _courseSessionRows(courseId),
          _safeGetMap(ApiEndpoints.reportCourseTotal(courseId)),
        ]);
        sessions =
            results[0] as ({List<Map<String, dynamic>> items, bool usedLegacy});
        total = results[1] as Map<String, dynamic>;
        item = {
          'id': base.id,
          'name': base.name,
          'startDate': base.startDate.toIso8601String(),
          'endDate': base.endDate.toIso8601String(),
          'active': base.isActive,
          'goodMemorizationPoints': base.goodPoints,
          'veryGoodMemorizationPoints': base.veryGoodPoints,
          'excellentMemorizationPoints': base.excellentPoints,
          'quranCertificatePoints': base.certificatePoints,
        };
      }
      final summary = await _buildCourseSummary(
        item,
        sessions: sessions.items,
        total: total,
        withSeries: withSeries,
        legacyFallback: sessions.usedLegacy,
      );
      _replaceCourseSummary(summary);
      return summary;
    } catch (_) {
      return null;
    }
  }

  Future<AdminCourseSummary> _courseSummary(
    Map<String, dynamic> item, {
    bool withSeries = false,
  }) async {
    final id = asInt(item['id']);
    final results = await Future.wait<Object?>([
      _courseSessionRows(id),
      _safeGetMap(ApiEndpoints.reportCourseTotal(id)),
    ]);
    final sessions =
        results[0] as ({List<Map<String, dynamic>> items, bool usedLegacy});
    return _buildCourseSummary(
      item,
      sessions: sessions.items,
      total: results[1] as Map<String, dynamic>,
      withSeries: withSeries,
      legacyFallback: sessions.usedLegacy,
    );
  }

  Future<AdminCourseSummary> _buildCourseSummary(
    Map<String, dynamic> item, {
    required List<Map<String, dynamic>> sessions,
    required Map<String, dynamic> total,
    required bool withSeries,
    bool legacyFallback = false,
  }) async {
    // Inline `present` (from `?include=summary`) replaces the per-session
    // `/summary` fan-out. The chart needs attendance history, not the last
    // session, and downsamples to 8 points.
    //
    // Series rule: one point per HELD session with real data, as a percentage
    // (`attendancePercent`). Future sessions (`held == false`) and sessions
    // with no roster/expected (`attendancePercent == null`) are skipped, never
    // stored as 0; a held session with `present == 0` and expected > 0 is a
    // real 0 and is kept.
    List<AdminSessionRow> rows = const [];
    var series = const <double?>[];
    final hasInline = sessions.any((s) => s['present'] != null);
    if (hasInline) {
      if (withSeries) {
        series = _inlineAttendanceSeries(sessions);
        const window = 8;
        final chartSessions = sessions.length > window
            ? sessions.sublist(sessions.length - window)
            : sessions;
        rows = [for (final session in chartSessions) _sessionRowFrom(session)];
      } else if (sessions.isNotEmpty) {
        rows = [_sessionRowFrom(sessions.last)];
      }
    } else if ((withSeries || legacyFallback) && sessions.isNotEmpty) {
      // The include was rejected, so the rows are the plain list and the
      // summaries must come from the legacy per-session path. Without a
      // series, only the last session is needed. A failed summary yields an
      // empty map: it has no total and no percent, so it is skipped (unknown,
      // not zero).
      const window = 8;
      final chartSessions = withSeries && sessions.length > window
          ? sessions.sublist(sessions.length - window)
          : (withSeries ? sessions : [sessions.last]);
      final legacy = await _legacyRowsAndSeries(
        chartSessions,
        withSeries: withSeries,
      );
      rows = legacy.rows;
      series = legacy.series;
    }
    final last = rows.isEmpty ? null : rows.last;
    return AdminCourseSummary(
      id: asInt(item['id']),
      name: asString(item['name']),
      startDate: asDate(item['startDate'], DateTime(1970)),
      endDate: asDate(item['endDate'], DateTime(1970)),
      isActive:
          item['active'] == true ||
          !DateTime.now().isAfter(asDate(item['endDate'], DateTime(1970))),
      sessionsCount: sessions.length,
      studentsCount: asInt(total['students']),
      lastSessionPresent: last?.present ?? 0,
      lastSessionTotal: last?.total ?? 0,
      attendancePercent: asDouble(total['attendanceRate']).round(),
      series: series,
      goodPoints: asInt(item['goodMemorizationPoints']),
      veryGoodPoints: asInt(item['veryGoodMemorizationPoints']),
      excellentPoints: asInt(item['excellentMemorizationPoints']),
      certificatePoints: asInt(item['quranCertificatePoints']),
    );
  }

  Future<List<Map<String, dynamic>>> _safeGetList(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final items = await getList(path, query: query);
      return items
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<LeaderboardResult> leaderboard(int courseId) async {
    final items = await getList(ApiEndpoints.courseLeaderboard(courseId));
    return LeaderboardResult([
      for (final item in items.whereType<Map>())
        _leaderboardEntry(Map<String, dynamic>.from(item)),
    ]);
  }

  StudentLeaderboardEntry _leaderboardEntry(Map<String, dynamic> item) {
    final student = asMap(item['student']);
    return StudentLeaderboardEntry(
      rank: asInt(item['rank']),
      student: StudentBrief(
        id: asInt(student['id']),
        name: asString(student['name']),
        yearOfBirth: student['yearOfBirth'] == null
            ? null
            : asInt(student['yearOfBirth']),
      ),
      points: asInt(item['points']),
    );
  }

  @override
  Future<PagedResult<AdminCourseStudentRow>> courseStudents(
    int courseId, {
    bool includeStats = true,
    String? sort,
    String? order,
    CourseStudentFilter? filters,
    int page = 1,
    int pageSize = 200,
  }) async {
    try {
      // Filters are IGNORED by the backend without `include=stats`, so the
      // stats include is always sent (the report's contract caveat #2).
      final json = await getMap(
        ApiEndpoints.courseStudents(courseId),
        query: {
          'include': 'stats',
          'page': page,
          'page_size': pageSize,
          if (sort != null && sort.isNotEmpty) 'sort': sort,
          if (order != null && order.isNotEmpty) 'order': order,
          ...?filters?.toQuery(),
        },
      );
      final rows = [
        for (final item in asMapList(json['results'])) _courseStudentFrom(item),
      ];
      return PagedResult(
        items: rows,
        page: page,
        hasMore: json['next'] != null,
        total: asInt(json['count']),
      );
    } on ApiException catch (error) {
      if (error.statusCode == 403 ||
          error.statusCode == 404 ||
          error.statusCode == 405 ||
          error.statusCode == 422) {
        return _courseStudentsFromLeaderboard(
          courseId,
          sort: sort,
          filters: filters,
          page: page,
          pageSize: pageSize,
        );
      }
      rethrow;
    }
  }

  AdminCourseStudentRow _courseStudentFrom(Map<String, dynamic> item) {
    final student = asMap(item['student']);
    int? optionalInt(String key) => item[key] == null ? null : asInt(item[key]);
    return AdminCourseStudentRow(
      student: _studentRowFrom(student),
      rank: asInt(item['rank']),
      points: asInt(item['points']),
      attendedSessions: optionalInt('attendedSessions'),
      sessionsCount: optionalInt('sessionsCount'),
      attendancePercent: item['attendancePercent'] == null
          ? null
          : asDouble(item['attendancePercent']),
      memorizedPages: optionalInt('memorizedPages'),
      testedJuz: optionalInt('testedJuz'),
    );
  }

  /// Old server / missing stats permission: reuse the existing leaderboard
  /// read (rank + points only) instead of failing the course tab.
  Future<PagedResult<AdminCourseStudentRow>> _courseStudentsFromLeaderboard(
    int courseId, {
    String? sort,
    CourseStudentFilter? filters,
    required int page,
    required int pageSize,
  }) async {
    final leaderboard = await this.leaderboard(courseId);
    var rows = <AdminCourseStudentRow>[
      for (final entry in leaderboard.entries)
        AdminCourseStudentRow(
          student: AdminStudentRow(
            id: entry.student.id,
            name: entry.student.name,
            teamNames: '',
            yearOfBirth: entry.student.yearOfBirth,
          ),
          rank: entry.rank,
          points: entry.points,
        ),
    ];
    final query = filters?.query.trim() ?? '';
    if (query.isNotEmpty) {
      rows = rows
          .where((row) => studentMatchesQuery(row.student, query))
          .toList();
    }
    if (sort == 'name') {
      rows.sort((a, b) => a.name.compareTo(b.name));
    } else {
      rows.sort((a, b) => b.points.compareTo(a.points));
    }
    final start = (page - 1) * pageSize;
    final end = (start + pageSize).clamp(0, rows.length);
    final items = start >= rows.length
        ? const <AdminCourseStudentRow>[]
        : rows.sublist(start, end);
    return PagedResult(
      items: items,
      page: page,
      hasMore: end < rows.length,
      total: rows.length,
    );
  }

  @override
  Future<AdminSessionRow?> lastSession() async {
    try {
      final json = await getMap(ApiEndpoints.sessionsLast);
      return _sessionRowFrom(json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<AdminSessionRow>> courseSessions(int courseId) async {
    final loaded = await _courseSessionRows(courseId);
    final items = loaded.items;
    if (items.isEmpty) return const [];
    // Inline `present` means the summary call is unnecessary. If the deploy
    // rejects/predates `include=summary`, every row lacks it and we fall back
    // once to the legacy per-session summaries.
    final hasInline = items.any((item) => item['present'] != null);
    if (!hasInline) return _sessionRows(items);
    return [for (final item in items) _sessionRowFrom(item)];
  }

  /// Reads the course sessions with inline summaries.
  ///
  /// A genuine empty list is returned as-is. When the caller's backend rejects
  /// `include=summary` (old deployment, 422/404), the same list is retried
  /// without the query and [usedLegacy] is set so the summaries are rebuilt
  /// from `/sessions/{id}/summary` instead of silently rendering no sessions.
  Future<({List<Map<String, dynamic>> items, bool usedLegacy})>
  _courseSessionRows(int courseId) async {
    try {
      final raw = await getList(
        ApiEndpoints.courseSessions(courseId),
        query: {'include': 'summary'},
      );
      return (items: asMapList(raw), usedLegacy: false);
    } catch (_) {
      final items = await _safeGetList(ApiEndpoints.courseSessions(courseId));
      return (items: items, usedLegacy: true);
    }
  }

  @override
  Future<AdminSessionRow> sessionRow(int sessionId) async {
    final json = await getMap(ApiEndpoints.sessionDetail(sessionId));
    return _sessionRowFrom(json);
  }

  /// Series points from sessions that already carry `include=summary`:
  /// held sessions with a non-null `attendancePercent` only (oldest first).
  /// Future sessions and sessions with `expected == 0` (percent null) are
  /// skipped, never stored as 0.
  ///
  /// An older server may send inline `present`/`total` without the
  /// `attendancePercent` key at all; only then the percentage is derived from
  /// those counts (`total > 0`). An explicit `attendancePercent: null` stays a
  /// skipped gap.
  List<double?> _inlineAttendanceSeries(List<Map<String, dynamic>> sessions) {
    final series = <double?>[];
    for (final session in sessions) {
      if (session['held'] == false) continue;
      if (session['present'] == null) continue;
      final percent = session['attendancePercent'];
      if (percent != null) {
        series.add(asDouble(percent));
        continue;
      }
      if (session.containsKey('attendancePercent')) continue;
      final total = asInt(session['total']);
      if (total > 0) {
        series.add(asInt(session['present']) / total * 100);
      }
    }
    return series;
  }

  /// Legacy fallback for [AdminCourseSummary.series]: reads `/summary` for
  /// each session and keeps held sessions that actually have a roster.
  ///
  /// A failed `/summary` request resolves to `{}` (no total, no percent) and
  /// is skipped. A summary with `total == 0` has no roster to divide by and
  /// is skipped too (old servers reported `0` there; that is "no data", not a
  /// real attendance zero). A summary with `total > 0` keeps its
  /// `attendancePercent`, or derives `present / total * 100` when only counts
  /// are present.
  Future<({List<AdminSessionRow> rows, List<double?> series})>
  _legacyRowsAndSeries(
    List<Map<String, dynamic>> items, {
    required bool withSeries,
  }) async {
    final summaries = await _sessionSummaries(items);
    final rows = <AdminSessionRow>[];
    final series = <double?>[];
    for (final item in items) {
      final summary = summaries[asInt(item['id'])] ?? const {};
      rows.add(_sessionRowFrom(item, summary: summary));
      if (!withSeries) continue;
      if (summary['held'] == false) continue;
      final total = asInt(summary['total']);
      if (total <= 0) continue;
      final percent = summary['attendancePercent'];
      if (percent != null) {
        series.add(asDouble(percent));
      } else if (summary['present'] != null) {
        series.add(asInt(summary['present']) / total * 100);
      }
    }
    return (rows: rows, series: series);
  }

  /// Reads `/sessions/{id}/summary` for [items]; a failed read maps to `{}`.
  Future<Map<int, Map<String, dynamic>>> _sessionSummaries(
    List<Map<String, dynamic>> items,
  ) async {
    final summaries = <int, Map<String, dynamic>>{};
    // Summaries are independent. Six at a time keeps a 30-session course to a
    // handful of short waves instead of 30 sequential round-trips.
    const batch = 6;
    for (var start = 0; start < items.length; start += batch) {
      final end = (start + batch).clamp(0, items.length);
      final slice = items.sublist(start, end);
      final loaded = await Future.wait([
        for (final item in slice)
          _safeGetMap(ApiEndpoints.sessionSummary(asInt(item['id']))),
      ]);
      for (var i = 0; i < slice.length; i++) {
        summaries[asInt(slice[i]['id'])] = loaded[i];
      }
    }
    return summaries;
  }

  Future<List<AdminSessionRow>> _sessionRows(
    List<Map<String, dynamic>> items,
  ) async {
    final summaries = await _sessionSummaries(items);
    return [
      for (final item in items)
        _sessionRowFrom(
          item,
          summary: summaries[asInt(item['id'])] ?? const {},
        ),
    ];
  }

  AdminSessionRow _sessionRowFrom(
    Map<String, dynamic> json, {
    Map<String, dynamic>? summary,
  }) {
    // When no summary map is supplied, `present/total/attendancePercent` are
    // read from the row itself (`include=summary` on the course sessions list).
    final map = summary ?? json;
    final course = asMap(json['course']);
    return AdminSessionRow(
      id: asInt(json['id']),
      index: asInt(json['orderInCourse'] ?? json['index']),
      date: asDate(json['date']),
      present: asInt(map['present']),
      total: asInt(map['total']),
      earlyPoints: asInt(json['earlyPoints']),
      midPoints: asInt(json['midPoints']),
      latePoints: asInt(json['latePoints']),
      earlyUntil: hhmm(json['earlyUntil']),
      lateFrom: hhmm(json['lateFrom']),
      courseId: asInt(json['courseId'] ?? course['id']),
      courseName: asString(course['name'] ?? json['courseName']),
      attendancePercent: map['attendancePercent'] == null
          ? null
          : asDouble(map['attendancePercent']),
    );
  }

  @override
  Future<StudentCourseBundle> studentCourseBundle(
    int courseId,
    int studentId,
  ) async {
    final json = await getMap(
      ApiEndpoints.studentCourseBundle(studentId, courseId),
    );
    final domainMatns = (await _allMatns()).map(mapMatn).toList();
    return mapBundle(json, matns: domainMatns);
  }

  // ── Students / reference data ───────────────────────────────────────────

  AdminStudentRow _studentRowFrom(
    Map<String, dynamic> item, {
    String fallbackTeamName = '',
  }) {
    final teams = asMapList(item['teams']);
    final names = teams
        .map((t) => asString(t['name']))
        .where((n) => n.isNotEmpty)
        .toList();
    final teamIds = [
      for (final team in teams)
        if (asInt(team['id']) > 0) asInt(team['id']),
    ];
    final fallback = fallbackTeamName.trim();
    return AdminStudentRow(
      id: asInt(item['id']),
      name: asString(item['name']),
      teamNames: names.isNotEmpty ? names.join(' · ') : fallbackTeamName,
      barcode: asString(item['barcode']),
      yearOfBirth: item['yearOfBirth'] == null
          ? null
          : asInt(item['yearOfBirth']),
      active: item['active'] != false,
      teamList: names.isNotEmpty
          ? names
          : (fallback.isEmpty ? const <String>[] : [fallback]),
      teamIds: teamIds,
      counters: item['counters'] is Map
          ? StudentCounters.fromJson(asMap(item['counters']))
          : null,
    );
  }

  List<String> _teamNamesFromPayload(dynamic raw) {
    if (raw is! List) return const [];
    final names = <String>[];
    for (final entry in raw) {
      final name = entry is Map ? asString(entry['name']) : asString(entry);
      final trimmed = name.trim();
      if (trimmed.isNotEmpty) names.add(trimmed);
    }
    return names;
  }

  @override
  Future<PagedResult<AdminStudentRow>> studentsPage({
    String? query,
    int? teamId,
    bool? active,
    StudentFilter? filter,
    bool includeCounters = false,
    int page = 1,
    int pageSize = 30,
  }) async {
    final q = (filter?.query ?? query)?.trim() ?? '';
    if (filter != null) {
      // Phase-3 server path: every expressible facet goes to `/students`.
      // Non-expressible facets (noTeam, team/status sort) still need the
      // full-read path in the screen; this method never silently drops them.
      final params = <String, dynamic>{
        'page': page,
        'page_size': pageSize,
        ...filter.toQuery(),
        if (includeCounters || filter.needsCounters) 'counters': 1,
      };
      final json = await getMap(ApiEndpoints.students, query: params);
      final rows = asMapList(
        json['results'],
      ).map((item) => _studentRowFrom(item)).toList();
      return PagedResult(
        items: rows,
        page: page,
        hasMore: json['next'] != null,
        total: asInt(json['count']),
      );
    }
    if (teamId != null) {
      final items = await _safeGetList(ApiEndpoints.teamStudents(teamId));
      final teams = await _allTeams();
      final team = teams.where((t) => asInt(t['id']) == teamId).firstOrNull;
      final teamName = team == null ? '' : asString(team['name']);
      var rows = items
          .map((item) => _studentRowFrom(item, fallbackTeamName: teamName))
          .toList();
      if (q.isNotEmpty) {
        rows = rows.where((row) => studentMatchesQuery(row, q)).toList();
      }
      if (active != null) {
        rows = rows.where((row) => row.active == active).toList();
      }
      return PagedResult(
        items: rows,
        page: 1,
        hasMore: false,
        total: rows.length,
      );
    }

    final queryParams = <String, dynamic>{
      'page': page,
      'page_size': pageSize,
      if (q.isNotEmpty) 'search': q,
      if (active != null) 'active': active ? 'true' : 'false',
      if (includeCounters) 'counters': 1,
    };
    final json = await getMap(ApiEndpoints.students, query: queryParams);
    var rows = asMapList(
      json['results'],
    ).map((item) => _studentRowFrom(item)).toList();
    var total = asInt(json['count']);
    var hasMore = json['next'] != null;
    if (rows.isEmpty && q.isNotEmpty && RegExp(r'^[0-9+]{5,}$').hasMatch(q)) {
      try {
        final raw = await postDynamic(
          ApiEndpoints.searchStudents,
          data: {
            'queries': [q],
          },
        );
        final results = raw is List ? raw : [raw];
        rows = [
          for (final item in results.whereType<Map>())
            if (asString(item['status']) == 'found')
              () {
                final teamNames = _teamNamesFromPayload(item['teams']);
                return AdminStudentRow(
                  id: asInt(item['id']),
                  name: asString(item['name']),
                  teamNames: teamNames.join(' · '),
                  teamList: teamNames,
                  barcode: '',
                  yearOfBirth: item['yearOfBirth'] == null
                      ? null
                      : asInt(item['yearOfBirth']),
                  active: true,
                );
              }(),
        ];
        total = rows.length;
        hasMore = false;
      } catch (_) {
        // Phone lookup needs the phoneSearch ability.
      }
    }
    final result = PagedResult(
      items: rows,
      page: page,
      hasMore: hasMore,
      total: total,
    );
    _studentPages[_pageKey('students', {
          'page': page,
          'page_size': pageSize,
          if (q.isNotEmpty) 'search': q,
          'team': ?teamId,
          'active': ?active,
        })] =
        result;
    return result;
  }

  @override
  Future<PagedResult<AdminStudentRow>?> studentsPageCached({
    String? query,
    int? teamId,
    bool? active,
    int page = 1,
    int pageSize = 30,
  }) async {
    final q = query?.trim() ?? '';
    final key = _pageKey('students', {
      'page': page,
      'page_size': pageSize,
      if (q.isNotEmpty) 'search': q,
      'team': ?teamId,
      'active': ?active,
    });
    final memory = _studentPages[key];
    if (memory != null) return memory;
    if (teamId != null) return null;
    final cached = await cachedMap(
      ApiEndpoints.students,
      query: {
        'page': page,
        'page_size': pageSize,
        if (q.isNotEmpty) 'search': q,
        if (active != null) 'active': active ? 'true' : 'false',
      },
    );
    if (cached == null) return null;
    final rows = asMapList(
      cached['results'],
    ).map((item) => _studentRowFrom(item)).toList();
    return PagedResult(
      items: rows,
      page: page,
      hasMore: cached['next'] != null,
      total: asInt(cached['count']),
    );
  }

  @override
  Future<List<AdminStudentRow>> studentsByIds(List<int> ids) async {
    final unique = <int>{
      for (final id in ids)
        if (id > 0) id,
    }.toList();
    if (unique.isEmpty) return const [];
    final rows = <AdminStudentRow>[];
    for (var start = 0; start < unique.length; start += _batchCap) {
      final end = (start + _batchCap).clamp(0, unique.length);
      final chunk = unique.sublist(start, end);
      final json = await getMap(
        ApiEndpoints.students,
        query: {'ids': chunk.join(','), 'page_size': chunk.length},
      );
      rows.addAll(
        asMapList(json['results']).map((item) => _studentRowFrom(item)),
      );
    }
    return rows;
  }

  @override
  Future<List<AdminStudentRow>> studentsByTeamIds(
    List<int> teamIds, {
    int pageSize = 200,
  }) async {
    final unique = <int>{
      for (final id in teamIds)
        if (id > 0) id,
    }.toList();
    if (unique.isEmpty) return const [];
    final rows = <AdminStudentRow>[];
    final seen = <int>{};
    // `/students?teamIds=` caps the list at 50 ids.
    const teamChunk = 50;
    for (var start = 0; start < unique.length; start += teamChunk) {
      final end = (start + teamChunk).clamp(0, unique.length);
      final chunk = unique.sublist(start, end);
      final items = await getAllPages(
        ApiEndpoints.students,
        query: {'teamIds': chunk.join(',')},
        pageSize: pageSize,
      );
      for (final item in items) {
        final row = _studentRowFrom(item);
        if (seen.add(row.id)) rows.add(row);
      }
    }
    rows.sort((a, b) => a.name.compareTo(b.name));
    return rows;
  }

  @override
  Future<List<AdminPhoneRow>> phonesForStudents(
    List<int> ids, {
    List<String>? types,
  }) async {
    final unique = <int>{
      for (final id in ids)
        if (id > 0) id,
    }.toList();
    if (unique.isEmpty) return const [];
    final typeParam = [
      for (final type in (types ?? const <String>[]))
        if (type.trim().isNotEmpty) type.trim(),
    ].join(',');
    final rows = <AdminPhoneRow>[];
    for (var start = 0; start < unique.length; start += _batchCap) {
      final end = (start + _batchCap).clamp(0, unique.length);
      final chunk = unique.sublist(start, end);
      try {
        // `GET /phones` is a BARE ARRAY — never unwrap `results`.
        final items = await getList(
          ApiEndpoints.phones,
          query: {
            'studentIds': chunk.join(','),
            if (typeParam.isNotEmpty) 'types': typeParam,
          },
        );
        rows.addAll([
          for (final item in items.whereType<Map>())
            AdminPhoneRow.fromJson(Map<String, dynamic>.from(item)),
        ]);
      } on ApiException catch (error) {
        // Old deployments / missing permission: callers fall back to the
        // per-student profile read instead of failing the whole sheet.
        if (error.statusCode == 403 ||
            error.statusCode == 404 ||
            error.statusCode == 405) {
          return const [];
        }
        rethrow;
      }
    }
    return rows;
  }

  @override
  Future<List<AdminStudentRow>> students({
    String? query,
    int? teamId,
    StudentFilter? filter,
    bool includeCounters = false,
  }) async {
    final filtered =
        filter != null || teamId != null || (query?.trim().isNotEmpty ?? false);
    if (filtered) {
      return _fetchStudents(
        query: query,
        teamId: teamId,
        filter: filter,
        includeCounters: includeCounters,
      );
    }
    final cached = _studentRowsCache;
    if (cached != null &&
        _studentRowsAt != null &&
        DateTime.now().difference(_studentRowsAt!) < _studentReadTtl) {
      return List<AdminStudentRow>.of(cached);
    }
    final epoch = _studentCacheEpoch;
    final rows = await _fetchStudents(
      query: query,
      teamId: teamId,
      filter: filter,
      includeCounters: includeCounters,
    );
    if (epoch == _studentCacheEpoch) {
      _studentRowsCache = List<AdminStudentRow>.unmodifiable(rows);
      _studentRowsAt = DateTime.now();
    }
    return rows;
  }

  @override
  Future<Map<int, String>> barcodesFor(List<int> ids) async {
    if (ids.isEmpty) return const {};
    final data = await getMap(
      ApiEndpoints.studentsBarcodes,
      query: {'ids': ids.join(','), 'format': 'json'},
    );
    final rows = data['barcodes'];
    final out = <int, String>{};
    if (rows is List) {
      for (final row in rows) {
        if (row is! Map) continue;
        final code = asString(row['barcode']);
        if (code.isEmpty) continue;
        out[asInt(row['id'])] = code;
      }
    }
    return out;
  }

  Future<List<AdminStudentRow>> _fetchStudents({
    String? query,
    int? teamId,
    StudentFilter? filter,
    bool includeCounters = false,
  }) async {
    final effectiveQuery = (filter?.query ?? query)?.trim() ?? '';
    final effectiveTeamIds = filter != null
        ? filter.effectiveTeamIds
        : (teamId == null ? const <int>[] : <int>[teamId]);
    final wantsCounters = includeCounters || (filter?.needsCounters ?? false);
    var fallbackTeamName = '';
    List<Map<String, dynamic>> items;
    if (filter != null) {
      // Send every expressible facet server-side; the local
      // [StudentFilter.matches] keeps additivity and covers `noTeam` plus the
      // team/status sorts the server cannot express.
      items = await getAllPages(
        ApiEndpoints.students,
        query: {
          ...filter.toQuery(includeText: false),
          if (wantsCounters) 'counters': 1,
        },
      );
    } else if (teamId != null) {
      items = await _safeGetList(ApiEndpoints.teamStudents(teamId));
      final teams = await _allTeams();
      final team = teams.where((t) => asInt(t['id']) == teamId).firstOrNull;
      if (team != null) fallbackTeamName = asString(team['name']);
    } else {
      items = wantsCounters
          ? await getAllPages(ApiEndpoints.students, query: {'counters': 1})
          : await _allStudents();
    }
    var mapped = items
        .map(
          (item) => _studentRowFrom(item, fallbackTeamName: fallbackTeamName),
        )
        .toList();

    if (effectiveQuery.isNotEmpty) {
      final local = filter != null
          ? mapped.where(filter.matches).toList()
          : mapped
                .where((row) => studentMatchesQuery(row, effectiveQuery))
                .toList();
      final ids = local.map((row) => row.id).toSet();
      // Phone numbers are not part of the student list resource; use the
      // dedicated lookup when the query looks like a phone/id.
      if (RegExp(r'^[0-9+]{5,}$').hasMatch(effectiveQuery) &&
          effectiveTeamIds.isEmpty) {
        try {
          final raw = await postDynamic(
            ApiEndpoints.searchStudents,
            data: {
              'queries': [effectiveQuery],
            },
          );
          final results = raw is List ? raw : [raw];
          for (final item in results) {
            if (item is! Map) continue;
            final map = Map<String, dynamic>.from(item);
            if (asString(map['status']) != 'found') continue;
            final id = asInt(map['id']);
            if (id == 0 || ids.contains(id)) continue;
            final teamNames = _teamNamesFromPayload(map['teams']);
            final row = AdminStudentRow(
              id: id,
              name: asString(map['name']),
              teamNames: teamNames.join(' · '),
              teamList: teamNames,
              barcode: '',
              yearOfBirth: map['yearOfBirth'] == null
                  ? null
                  : asInt(map['yearOfBirth']),
              active: true,
            );
            if (filter != null && !filter.matches(row)) continue;
            local.add(row);
            ids.add(id);
          }
        } catch (_) {
          // The phone lookup needs the `phoneSearch` ability; the local
          // name/barcode filter still works without it.
        }
      }
      mapped = local;
    } else if (filter != null) {
      mapped = mapped.where(filter.matches).toList();
    }
    mapped.sort(
      filter?.compare ??
          (AdminStudentRow a, AdminStudentRow b) => a.name.compareTo(b.name),
    );
    return mapped;
  }

  @override
  Future<AdminStudentProfile> studentProfile(int id) async {
    final cached = _profileCache[id];
    if (cached != null &&
        DateTime.now().difference(cached.at) < _studentReadTtl) {
      return cached.profile;
    }
    final epoch = _studentCacheEpoch;
    final profile = await _fetchStudentProfile(id);
    if (epoch == _studentCacheEpoch) {
      _profileCache[id] = (profile: profile, at: DateTime.now());
    }
    return profile;
  }

  Future<AdminStudentProfile> _fetchStudentProfile(int id) async {
    final json = await getMap(ApiEndpoints.studentOverview(id));
    final profile = mapStudentProfile(asMap(json['profile']));
    final stats = asMap(json['stats']);
    final teams = asMapList(json['teams']).map(mapTeam).toList();
    final subjects = [
      for (final item in asMapList(json['subjects']))
        (
          subject: asString(item['name']),
          result: item['bestFinalPercent'] == null
              ? null
              : asInt(item['bestFinalPercent']),
        ),
    ];
    final certificates = [
      for (final item in asMapList(json['certificates']))
        AdminCertificateRow(
          id: asInt(item['id']),
          studentId: asInt(item['studentId'], id),
          studentName: profile.name,
          courseId: asInt(item['courseId']),
          startJuz: asInt(item['startJuz']),
          endJuz: asInt(item['endJuz']),
          mark: asInt(item['mark']),
          byHeart: item['byHeart'] == true,
          date: asDate(item['date']),
        ),
    ];
    final matnProgress = [
      for (final item in asMapList(json['matnProgress']))
        AdminMatnProgress(
          name: asString(item['name']),
          lastVerse: asInt(item['lastVerse']),
          totalVerses: asInt(item['totalVerses']),
        ),
    ];
    final examResults = [
      for (final item in asMapList(json['examResults']))
        AdminExamResult(
          subject: asString(item['subject']),
          typeLabel: _examTypeLabel(asString(item['type'])),
          mark: asDouble(item['mark']),
          maxMark: asInt(item['maxMark']),
          passed: item['passed'] == true,
          date: asDate(item['date']),
        ),
    ];
    final memorizations = [
      for (final item in asMapList(json['memorizations']))
        mapMemorization(item),
    ];
    final matnRecitationLog = [
      for (final item in asMapList(json['matnRecitationLog']))
        AdminMatnRecitation(
          matnName: asString(item['matnName']),
          lastVerse: asInt(item['lastVerse']),
          teacherName: optionalName(item['teacher']),
          date: asDateOrNull(item['date']),
        ),
    ];

    return AdminStudentProfile(
      profile: profile,
      teams: teams,
      pagesMemorized: asInt(stats['pagesMemorized']),
      certificatesCount: asInt(stats['certificatesCount']),
      subjects: subjects,
      certificates: certificates,
      testedJuz: asInt(stats['testedJuz']),
      matnProgress: matnProgress,
      examResults: examResults,
      memorizations: memorizations,
      matnRecitationLog: matnRecitationLog,
    );
  }

  @override
  Future<List<AdminTeamRow>> teams() async {
    final inFlight = _teamRowsInFlight;
    if (inFlight != null) return inFlight;
    final future = _loadTeamRows();
    _teamRowsInFlight = future;
    try {
      return await future;
    } finally {
      _teamRowsInFlight = null;
    }
  }

  Future<List<AdminTeamRow>> _loadTeamRows() async {
    // The teams payload already carries studentsCount and the teacher name
    // (TeamResource); never fetch every roster or the teacher list just to
    // render the cards.
    final results = await Future.wait([_allTeams(), _allTeamTypes()]);
    final teams = results[0];
    final types = results[1];
    final typeById = {
      for (final t in types) asInt(t['id']): Map<String, dynamic>.from(t),
    };
    final teacherNames = <int, String>{};
    for (final team in teams) {
      final teacher = asMap(team['teacher']);
      final id = asInt(teacher['id'] ?? team['teacherId']);
      if (id == 0) continue;
      teacherNames.putIfAbsent(id, () => asString(teacher['name']));
    }
    final result = <AdminTeamRow>[
      for (final team in teams)
        _teamRow(
          team,
          typeById: typeById,
          teacherNames: teacherNames,
          studentsCount: asInt(team['studentsCount']),
        ),
    ];
    result.sort((a, b) => a.name.compareTo(b.name));
    return result;
  }

  AdminTeamRow _teamRow(
    Map<String, dynamic> team, {
    required Map<int, Map<String, dynamic>> typeById,
    required Map<int, String> teacherNames,
    required int studentsCount,
  }) {
    final rawType = team['type'];
    final type = rawType is Map
        ? Map<String, dynamic>.from(rawType)
        : typeById[asInt(team['teamTypeId'] ?? team['typeId'])] ??
              const <String, dynamic>{};
    final rawPermissions = type['permissions'];
    final teacherIdRaw = asInt(team['teacherId']);
    final rawTeacher = asMap(team['teacher']);
    final teacherName =
        teacherNames[teacherIdRaw] ?? asString(rawTeacher['name']);
    return AdminTeamRow(
      id: asInt(team['id']),
      name: asString(team['name']),
      typeId: asInt(type['id'] ?? team['teamTypeId'] ?? team['typeId']) == 0
          ? null
          : asInt(type['id'] ?? team['teamTypeId'] ?? team['typeId']),
      typeName: asString(type['name']).isEmpty
          ? 'حلقة'
          : asString(type['name']),
      typeKind: asString(type['kind']).isEmpty
          ? 'custom'
          : asString(type['kind']),
      typeIsSystem: type['isSystem'] == true,
      typePermissions: TeamTypePermissions.fromJson(
        rawPermissions is Map || rawPermissions is List ? rawPermissions : type,
      ),
      teacherName: teacherName,
      teacherId: teacherIdRaw == 0 ? null : teacherIdRaw,
      studentsCount: studentsCount,
    );
  }

  @override
  Future<AdminTeamRow?> team(int teamId) async {
    try {
      final json = await getMap(ApiEndpoints.teamDetail(teamId));
      if (json.isEmpty) return null;
      final rawType = asMap(json['type']);
      final typeById = <int, Map<String, dynamic>>{
        if (rawType.isNotEmpty) asInt(rawType['id']): rawType,
      };
      final teacher = asMap(json['teacher']);
      final teacherNames = <int, String>{
        if (asInt(teacher['id']) != 0)
          asInt(teacher['id']): asString(teacher['name']),
      };
      return _teamRow(
        json,
        typeById: typeById,
        teacherNames: teacherNames,
        studentsCount: asInt(json['studentsCount']),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<AdminTeacherRow>> teachers() async {
    final teachers = await _allTeachers();
    final teams = await _allTeams();
    final counts = <int, int>{};
    for (final team in teams) {
      final id = asInt(team['teacherId']);
      if (id == 0) continue;
      counts[id] = (counts[id] ?? 0) + 1;
    }
    return [
      for (final teacher in teachers)
        AdminTeacherRow(
          id: asInt(teacher['id']),
          name: asString(teacher['name']),
          userId: teacher['userId'] == null ? null : asInt(teacher['userId']),
          teamsCount: counts[asInt(teacher['id'])] ?? 0,
        ),
    ]..sort((a, b) => b.teamsCount.compareTo(a.teamsCount));
  }

  @override
  Future<List<TeacherCandidate>> teacherCandidates() async {
    final items = await _allCandidates();
    return [
      for (final item in items)
        TeacherCandidate(
          userId: asInt(item['userId']),
          name: asString(item['name']),
          username: asString(item['username']),
          role: switch (asString(item['role'])) {
            'admin' => 'إدارة',
            'teacher' => 'معلم',
            'student' => 'طالب',
            final role => role,
          },
          teacherId: item['teacherId'] == null
              ? null
              : asInt(item['teacherId']),
        ),
    ];
  }

  @override
  Future<AdminTeacherDetail?> teacherDetail(int teacherId) async {
    try {
      final json = await getMap(ApiEndpoints.teacherDetail(teacherId));
      if (json.isEmpty) return null;
      return AdminTeacherDetail(
        id: asInt(json['id'], teacherId),
        name: asString(json['name']),
        userId: json['userId'] == null ? null : asInt(json['userId']),
        teams: [
          for (final item in asMapList(json['teams']))
            AdminTeamRef(id: asInt(item['id']), name: asString(item['name'])),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int> createTeacher(String name) async {
    final json = await postMap(
      ApiEndpoints.teacherCreate,
      data: {'name': name.trim()},
    );
    _teachersRaw = null;
    _teacherNames.clear();
    _candidatesRaw = null;
    return asInt(json['id']);
  }

  @override
  Future<void> linkTeacherToUser(int userId, int teacherId) async {
    await patchMap(
      ApiEndpoints.adminUser(userId),
      data: {'teacherId': teacherId},
    );
    _userPages.clear();
    _teachersRaw = null;
    _teacherNames.clear();
    _candidatesRaw = null;
  }

  @override
  Future<void> deleteTeacher(int teacherId) async {
    await deleteVoid(ApiEndpoints.teacherDetail(teacherId));
    _teacherNames.clear();
    _teachersRaw = null;
    _candidatesRaw = null;
    _teamsRaw = null;
    _userPages.clear();
    _touchCache();
  }

  @override
  Future<PagedResult<AdminUserRow>> usersPage({
    String? query,
    String filter = 'all',
    int page = 1,
    int pageSize = 30,
  }) async {
    final q = query?.trim() ?? '';
    final key = _pageKey('users', {
      'page': page,
      'page_size': pageSize,
      if (q.isNotEmpty) 'search': q,
      if (filter != 'all') 'filter': filter,
    });
    final json = await getMap(
      ApiEndpoints.adminUsers,
      query: {
        'page': page,
        'page_size': pageSize,
        if (q.isNotEmpty) 'search': q,
        if (filter != 'all') 'filter': filter,
      },
    );
    final items = await Future.wait(
      asMapList(json['results']).map(_adminUserRowFrom),
    );
    final result = PagedResult(
      items: items,
      page: page,
      hasMore: json['next'] != null,
      total: asInt(json['count']),
    );
    _userPages[key] = result;
    return result;
  }

  @override
  Future<PagedResult<AdminUserRow>?> usersPageCached({
    String? query,
    String filter = 'all',
    int page = 1,
    int pageSize = 30,
  }) async {
    final q = query?.trim() ?? '';
    final key = _pageKey('users', {
      'page': page,
      'page_size': pageSize,
      if (q.isNotEmpty) 'search': q,
      if (filter != 'all') 'filter': filter,
    });
    return _userPages[key];
  }

  Future<AdminUserRow> _adminUserRowFrom(Map<String, dynamic> item) async {
    final studentId = item['studentId'] == null
        ? null
        : asInt(item['studentId']);
    final teacherId = item['teacherId'] == null
        ? null
        : asInt(item['teacherId']);
    var name = asString(item['name']).trim();
    if (name.isEmpty && studentId != null) {
      name = await _studentNameOrNull(studentId) ?? '';
    }
    if (name.isEmpty && teacherId != null) {
      name = await _teacherNameOrNull(teacherId) ?? '';
    }
    return AdminUserRow(
      id: asInt(item['id']),
      name: name,
      username: asString(item['username']),
      active: item['isActive'] == true,
      isAdmin: item['isAdmin'] == true,
      isSupervisor: item['isSupervisor'] == true,
      isTeacher: item['isTeacher'] == true,
      isStudent: item['isStudent'] == true,
      studentId: studentId,
      teacherId: teacherId,
      teamNames: [
        for (final team in asMapList(item['teams'])) asString(team['name']),
      ].where((e) => e.isNotEmpty).toList(),
    );
  }

  @override
  Future<AdminUserRow?> user(int userId) async {
    try {
      final json = await getMap(ApiEndpoints.adminUser(userId));
      if (json.isEmpty) return null;
      return _adminUserRowFrom(json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AdminUserRow> createUser({
    required String name,
    String? username,
    String? password,
    String? email,
    bool isAdmin = false,
    int? studentId,
    int? teacherId,
  }) async {
    final json = await postMap(
      ApiEndpoints.adminUsers,
      data: {
        'name': name.trim(),
        if (username != null && username.trim().isNotEmpty)
          'username': username.trim(),
        if (password != null && password.isNotEmpty) 'password': password,
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        'studentId': ?studentId,
        'teacherId': ?teacherId,
        'isAdmin': isAdmin,
      },
    );
    _userPages.clear();
    return _adminUserRowFrom(json);
  }

  @override
  Future<void> resetUserPassword(int userId, {String? newPassword}) async {
    await postMap(
      ApiEndpoints.adminUserResetPassword(userId),
      data: {
        if (newPassword != null && newPassword.isNotEmpty)
          'newPassword': newPassword,
      },
    );
  }

  @override
  Future<AdminUserPermissions> userPermissions(int userId) async {
    final json = await getMap(ApiEndpoints.adminUserPermissions(userId));
    return AdminUserPermissions.fromJson(json);
  }

  @override
  Future<void> updateUserPermissions(
    int userId,
    AdminUserPermissions permissions,
  ) async {
    await putMap(
      ApiEndpoints.adminUserPermissions(userId),
      data: {
        // The permissions endpoint only promotes; demotion goes through the
        // account endpoint (`setUserAdmin`) because the server ignores
        // `isAdmin: false` here.
        if (permissions.isAdmin) 'isAdmin': true,
        'modules': {
          for (final entry in permissions.modules.entries)
            entry.key: entry.value.toJson(),
        },
        'specialAbilities': permissions.abilities.toList(),
      },
    );
    _userPages.clear();
  }

  @override
  Future<void> setUserAdmin(int userId, bool isAdmin) async {
    // Verified against the live API (2026-10-31): any admin may demote another
    // admin; precedence/creation order is not checked by the server.
    await patchMap(ApiEndpoints.adminUser(userId), data: {'isAdmin': isAdmin});
    _userPages.clear();
  }

  @override
  Future<List<AdminContentItem>> teamTypes() async {
    final items = await _allTeamTypes();
    return [
      for (final item in items)
        AdminContentItem(
          id: asInt(item['id']),
          name: asString(item['name']),
          subtitle: item['note'] == null ? null : asString(item['note']),
          teamTypeKind: asString(item['kind']).isEmpty
              ? 'custom'
              : asString(item['kind']),
          teamTypeIsSystem: item['isSystem'] == true,
          teamTypeTeamsCount: asInt(item['teamsCount']),
          teamTypePermissions: TeamTypePermissions.fromJson(
            item['permissions'],
          ),
        ),
    ];
  }

  @override
  Future<List<AdminContentItem>> subjects() async {
    final items = await _allSubjects();
    return [for (final item in items) _subjectContentItem(item)];
  }

  AdminContentItem _subjectContentItem(Map<String, dynamic> item) {
    final rawLevel = item['level'];
    final rawLevelId = item['levelId'];
    final levelId = rawLevelId == null ? null : asInt(rawLevelId);
    final levelName = rawLevel is Map && rawLevel['name'] != null
        ? asString(rawLevel['name'])
        : null;
    return AdminContentItem(
      id: asInt(item['id']),
      name: asString(item['name']),
      subtitle: item['book'] == null ? null : asString(item['book']),
      levelId: levelId,
      levelName: levelName,
    );
  }

  // ── Levels (module `exams`) ─────────────────────────────────────────────

  @override
  Future<List<AdminLevel>> levels() async {
    final items = await getAllPages(ApiEndpoints.levels);
    return [
      for (final item in items)
        AdminLevel(
          id: asInt(item['id']),
          name: asString(item['name']),
          order: asInt(item['order']),
          note: item['note'] == null ? null : asString(item['note']),
          subjectsCount: asInt(item['subjectsCount']),
        ),
    ];
  }

  @override
  Future<void> addLevel(String name, {int? order, String? note}) async {
    await postMap(
      ApiEndpoints.levels,
      data: {'name': name, 'order': ?order, 'note': ?note},
    );
  }

  @override
  Future<void> updateLevel(
    int id,
    String name, {
    int? order,
    String? note,
  }) async {
    await patchMap(
      ApiEndpoints.levelDetail(id),
      data: {
        'name': name,
        'order': ?order,
        'note': note,
      },
    );
    _invalidateLevelCaches();
  }

  @override
  Future<void> deleteLevel(int id) async {
    await deleteVoid(ApiEndpoints.levelDetail(id));
    _invalidateLevelCaches();
  }

  void _invalidateLevelCaches() {
    _subjectsRaw = null;
  }

  @override
  Future<List<AdminContentItem>> distributables() async {
    final items = await getAllPages(ApiEndpoints.distributables);
    return [
      for (final item in items)
        AdminContentItem(
          id: asInt(item['id']),
          name: asString(item['name']),
          subtitle: item['note'] == null ? null : asString(item['note']),
        ),
    ];
  }

  @override
  Future<List<AdminContentItem>> matns() async {
    final items = await _allMatns();
    return [
      for (final item in items)
        AdminContentItem(
          id: asInt(item['id']),
          name: asString(item['name']),
          subtitle:
              '${asInt(item['pointsPerVerse'])} نقطة/بيت · '
              '${asInt(item['totalVerses'])} بيت',
        ),
    ];
  }

  // ── Change requests / audit / notifications ─────────────────────────────

  @override
  Future<List<AdminChangeRequest>> changeRequests() async {
    final items = await getAllPages(ApiEndpoints.changeRequests);
    final result = <AdminChangeRequest>[];
    for (final item in items) {
      final studentId = asInt(item['studentId']);
      result.add(
        AdminChangeRequest(
          id: asInt(item['id']),
          studentId: studentId,
          studentName: await _studentName(studentId),
          fieldLabel: _fieldLabel(asString(item['field'])),
          requestedValue: asString(item['requestedValue']),
          currentValue: item['currentValue'] == null
              ? null
              : asString(item['currentValue']),
          status: asString(item['status'], 'pending'),
          createdAt: asDate(item['createdAt']),
        ),
      );
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  @override
  Future<
    List<
      ({
        String model,
        String action,
        String description,
        DateTime when,
        int recordId,
      })
    >
  >
  recentWrites({int limit = 40}) async {
    final json = await getMap(
      ApiEndpoints.adminAudit,
      query: {'page_size': limit},
    );
    return [
      for (final item in asMapList(json['results']))
        (
          model: asString(item['model']),
          action: asString(item['action']),
          description: _auditDescription(item),
          when: asDate(item['timestamp']),
          recordId: asInt(item['object_id']),
        ),
    ]..sort((a, b) => b.when.compareTo(a.when));
  }

  String _auditDescription(Map<String, dynamic> item) {
    final action = switch (asString(item['action'])) {
      'create' => 'إضافة',
      'update' => 'تعديل',
      'delete' => 'حذف',
      'restore' => 'استرجاع',
      _ => 'تغيير',
    };
    final model = switch (asString(item['model'])) {
      'Attendance' => 'حضور',
      'QuranMemorization' || 'Memorization' => 'حفظ',
      'Transaction' => 'معاملة',
      'QuranCertificate' || 'Certificate' => 'شهادة',
      'Student' => 'طالب',
      'Team' || 'TeamMember' => 'حلقة',
      'Course' || 'CourseStudent' => 'دورة',
      'Session' => 'جلسة',
      'Subject' => 'مادة',
      'Level' => 'مستوى',
      'Matn' => 'متن',
      'MatnRecitation' => 'تسميع متن',
      'Recitation' => 'تلاوة',
      'TajweedRating' => 'تقييم تجويد',
      'RecitationTest' => 'اختبار تلاوة',
      'Exam' || 'ExamSubmission' => 'امتحان',
      'Distribution' => 'توزيع',
      _ => 'سجل',
    };
    return '$action $model';
  }

  @override
  Future<List<AdminNotification>> notifications({int limit = 200}) async {
    final json = await getMap(
      ApiEndpoints.adminNotifications,
      query: {'page_size': limit},
    );
    return [
      for (final item in asMapList(json['results']))
        AdminNotification(
          id: asString(item['id']),
          kind: asString(item['kind']),
          day: asDate(item['day']),
          when: asDate(item['when']),
          firstName: asString(item['firstName']),
          extraCount: asInt(item['extraCount']),
          recordId: item['recordId'] == null ? null : asInt(item['recordId']),
          recordTypeLabelAr: item['recordTypeLabelAr'] == null
              ? null
              : asString(item['recordTypeLabelAr']),
          transactionType: item['transactionType'] == null
              ? null
              : TransactionType.fromValue(asString(item['transactionType'])),
          pointsValue: item['pointsValue'] == null
              ? null
              : asInt(item['pointsValue']),
        ),
    ];
  }

  @override
  Future<void> markAdminNotifRead() async {
    await postMap(ApiEndpoints.adminNotificationsRead, data: const <dynamic>[]);
  }

  @override
  Future<int> unreadAdminNotifications() async {
    final json = await getMap(ApiEndpoints.adminNotificationsUnread);
    return asInt(json['count']);
  }

  @override
  Future<void> resolveChangeRequest(int id, {required bool approve}) async {
    await patchMap(
      ApiEndpoints.changeRequest(id),
      data: {'status': approve ? 'approved' : 'rejected'},
    );
    _invalidateStudentCache();
  }

  @override
  Future<bool> undoRecord(String model, int recordId) async {
    await postMap(
      ApiEndpoints.adminNotificationsUndo,
      data: {'model': model, 'recordId': recordId},
    );
    _invalidateStudentCache();
    return true;
  }

  // ── Sessions / attendance ───────────────────────────────────────────────

  @override
  Future<List<AdminAttendanceRow>> sessionAttendance(int sessionId) async {
    final json = await getMap(ApiEndpoints.sessionAttendance(sessionId));
    return [
      for (final item in asMapList(json['results']))
        AdminAttendanceRow(
          studentId: asInt(item['studentId']),
          name: await _studentName(asInt(item['studentId'])),
          arrivalTime: asDateOrNull(item['arrivalTime']),
          category: parseCategory(item['category']),
        ),
    ]..sort((a, b) {
      final at = a.arrivalTime;
      final bt = b.arrivalTime;
      if (at == null || bt == null) return 0;
      return at.compareTo(bt);
    });
  }

  @override
  Future<List<AdminSessionMember>> sessionMembers(int sessionId) async {
    final items = await _safeGetList(ApiEndpoints.sessionRoster(sessionId));
    return [for (final item in items) _sessionMemberFrom(item)];
  }

  AdminSessionMember _sessionMemberFrom(
    Map<String, dynamic> item, {
    ({int pages, int recitations, int tests})? fallbackStats,
  }) {
    return AdminSessionMember(
      studentId: asInt(item['studentId']),
      name: asString(item['name']),
      barcode: asString(item['barcode']),
      arrivalTime: asDateOrNull(item['arrivalTime']),
      category: item['category'] == null
          ? null
          : parseCategory(item['category']),
      points: asInt(item['points']),
      pages: item['pages'] == null
          ? fallbackStats?.pages
          : asInt(item['pages']),
      recitations: item['recitations'] == null
          ? fallbackStats?.recitations
          : asInt(item['recitations']),
      tests: item['tests'] == null
          ? fallbackStats?.tests
          : asInt(item['tests']),
    );
  }

  @override
  Future<SessionBundle> sessionBundle(
    int sessionId, {
    String include = 'course',
  }) async {
    try {
      // `include` here means the ROSTER SOURCE (`course|all`). Sending
      // `include=summary` is rejected with 422 E26.
      final json = await getMap(
        ApiEndpoints.sessionBundle(sessionId),
        query: {'include': include},
      );
      final bundle = _bundleFrom(json);
      // A 200 with an empty/mismatched body is not a usable bundle: falling
      // through to the legacy reads avoids rendering «جلسة #0».
      if (_bundleMatches(bundle, sessionId)) return bundle;
    } on ApiException catch (error) {
      if (error.statusCode != 403 &&
          error.statusCode != 404 &&
          error.statusCode != 405 &&
          error.statusCode != 422) {
        rethrow;
      }
    }
    return _legacyBundle(sessionId);
  }

  bool _bundleMatches(SessionBundle bundle, int sessionId) {
    final id = bundle.session.id;
    return id > 0 && id == sessionId;
  }

  /// Older deployment / record-only supervisor: the session row stays
  /// mandatory, the three lists are best-effort.
  Future<SessionBundle> _legacyBundle(int sessionId) async {
    final session = await sessionRow(sessionId);
    if (session.id < 1 || session.id != sessionId) {
      // The bundle body was empty and the mandatory session read is empty or
      // about another session; surface an error instead of «جلسة #0».
      throw const ApiException.server(statusCode: 404);
    }
    final rosterItems = await _safeGetList(
      ApiEndpoints.sessionRoster(sessionId),
    );
    final attendanceItems = await _safeGetList(
      ApiEndpoints.sessionAttendance(sessionId),
    );
    final recordItems = await _safeGetList(
      ApiEndpoints.sessionRecords(sessionId),
    );
    final records = [for (final item in recordItems) _sessionRecordFrom(item)];
    final derivedStats = _rosterStatsFromRecords(records);
    return SessionBundle(
      session: session,
      summary: null,
      roster: [
        for (final item in rosterItems)
          _sessionMemberFrom(
            item,
            fallbackStats: derivedStats[asInt(item['studentId'])],
          ),
      ],
      attendance: [
        for (final item in attendanceItems)
          AdminAttendanceRow(
            studentId: asInt(item['studentId']),
            name: asString(item['name']),
            arrivalTime: asDateOrNull(item['arrivalTime']),
            category: parseCategory(item['category']),
          ),
      ],
      records: records,
    );
  }

  SessionBundle _bundleFrom(Map<String, dynamic> json) {
    final summaryJson = json['summary'] is Map ? asMap(json['summary']) : null;
    final records = [
      for (final item in asMapList(json['records'])) _sessionRecordFrom(item),
    ]..sort((a, b) => b.when.compareTo(a.when));
    final derivedStats = _rosterStatsFromRecords(records);
    return SessionBundle(
      session: _sessionRowFrom(asMap(json['session'])),
      summary: summaryJson == null ? null : _summaryFrom(summaryJson),
      roster: [
        for (final item in asMapList(json['roster']))
          _sessionMemberFrom(
            item,
            fallbackStats: derivedStats[asInt(item['studentId'])],
          ),
      ],
      attendance: [
        for (final item in asMapList(json['attendance']))
          AdminAttendanceRow(
            studentId: asInt(item['studentId']),
            name: asString(item['name']),
            arrivalTime: asDateOrNull(item['arrivalTime']),
            category: parseCategory(item['category']),
          ),
      ],
      records: records,
      permissions: json['permissions'] is Map
          ? SessionPermissions.fromJson(asMap(json['permissions']))
          : null,
    );
  }

  /// Per-student fallback for the roster stats when the roster row omits them
  /// (old server). Mirrors the backend definition: `pages` counts
  /// memorization *records*, `recitations`/`tests` count those kinds.
  Map<int, ({int pages, int recitations, int tests})> _rosterStatsFromRecords(
    List<AdminSessionRecord> records,
  ) {
    final stats = <int, ({int pages, int recitations, int tests})>{};
    for (final record in records) {
      final current =
          stats[record.studentId] ?? (pages: 0, recitations: 0, tests: 0);
      stats[record.studentId] = switch (record.kind) {
        'memorization' => (
          pages: current.pages + 1,
          recitations: current.recitations,
          tests: current.tests,
        ),
        'recitation' => (
          pages: current.pages,
          recitations: current.recitations + 1,
          tests: current.tests,
        ),
        'test' => (
          pages: current.pages,
          recitations: current.recitations,
          tests: current.tests + 1,
        ),
        _ => current,
      };
    }
    return stats;
  }

  SessionSummary _summaryFrom(Map<String, dynamic> json) {
    final counts = json['records'];
    return SessionSummary(
      sessionId: asInt(json['sessionId']),
      present: asInt(json['present']),
      absent: asInt(json['absent']),
      total: asInt(json['total']),
      rosterSize: asInt(json['rosterSize']),
      absenteeIds: [
        for (final id
            in (json['absenteeIds'] is List
                ? json['absenteeIds'] as List
                : const []))
          if (id is num) id.toInt(),
      ],
      early: asInt(asMap(json['attendance'])['early']),
      onTime: asInt(asMap(json['attendance'])['onTime']),
      late: asInt(asMap(json['attendance'])['late']),
      attendancePercent: json['attendancePercent'] == null
          ? null
          : asDouble(json['attendancePercent']),
      records: counts is Map
          ? SessionRecordCounts.fromJson(asMap(counts))
          : null,
      earlyPoints: json['earlyPoints'] == null
          ? null
          : asInt(json['earlyPoints']),
      midPoints: json['midPoints'] == null ? null : asInt(json['midPoints']),
      latePoints: json['latePoints'] == null ? null : asInt(json['latePoints']),
      earlyUntil: json['earlyUntil'] == null
          ? null
          : asString(json['earlyUntil']),
      lateFrom: json['lateFrom'] == null ? null : asString(json['lateFrom']),
    );
  }

  AdminSessionRecord _sessionRecordFrom(Map<String, dynamic> item) {
    return AdminSessionRecord(
      id: asInt(item['id']),
      kind: asString(item['kind']),
      studentId: asInt(item['studentId']),
      studentName: asString(item['studentName']),
      title: asString(item['title']),
      subtitle: asString(item['subtitle']),
      // The bundle may omit `when`; a stable fallback keeps sorting safe and
      // the UI tolerates it.
      when: asDateOrNull(item['when']) ?? DateTime.now(),
      pages: item['pages'] == null ? null : asInt(item['pages']),
      transactionType: item['transactionType'] == null
          ? null
          : TransactionType.fromValue(asString(item['transactionType'])),
      pointsValue: item['pointsValue'] == null
          ? null
          : asInt(item['pointsValue']),
      editable: item['editable'] is Map
          ? AdminRecordEditable.fromJson(asMap(item['editable']))
          : null,
    );
  }

  @override
  Future<AttendanceScanResult?> addAttendanceByBarcode(
    int sessionId,
    String barcode,
  ) async {
    final json = await postMap(
      ApiEndpoints.sessionAttendanceScan(sessionId),
      data: {'barcode': barcode.trim()},
    );
    final student = asMap(json['student']);
    final studentId = asInt(student['id']);
    if (studentId == 0) return null;
    return AttendanceScanResult(
      studentId: studentId,
      name: asString(student['name']),
      created: asString(json['status']) != 'ignored',
    );
  }

  @override
  Future<void> addManualAttendance(
    int sessionId,
    int studentId, {
    DateTime? time,
  }) async {
    await postMap(
      ApiEndpoints.sessionAttendance(sessionId),
      data: {
        'studentId': studentId,
        'arrivalTime': (time ?? DateTime.now()).toIso8601String(),
      },
    );
  }

  Future<int?> _attendanceId(int sessionId, int studentId) async {
    final json = await getMap(ApiEndpoints.sessionAttendance(sessionId));
    for (final item in asMapList(json['results'])) {
      if (asInt(item['studentId']) == studentId) return asInt(item['id']);
    }
    return null;
  }

  @override
  Future<void> removeAttendance(int sessionId, int studentId) async {
    final id = await _attendanceId(sessionId, studentId);
    if (id == null) return;
    await deleteVoid(ApiEndpoints.attendanceDetail(id));
  }

  @override
  Future<void> updateAttendanceTime(
    int sessionId,
    int studentId,
    DateTime time,
  ) async {
    final id = await _attendanceId(sessionId, studentId);
    if (id == null) return;
    await patchMap(
      ApiEndpoints.attendanceDetail(id),
      data: {'arrivalTime': time.toIso8601String()},
    );
  }

  @override
  Future<List<AdminSessionRecord>> sessionRecords(int sessionId) async {
    final items = await _safeGetList(ApiEndpoints.sessionRecords(sessionId));
    return [for (final item in items) _sessionRecordFrom(item)]
      ..sort((a, b) => b.when.compareTo(a.when));
  }

  @override
  Future<int> sendAbsenceNotices({
    required int sessionId,
    required List<int> studentIds,
  }) async {
    final json = await postMap(
      ApiEndpoints.sessionAbsenceNotices(sessionId),
      data: {'studentIds': studentIds},
    );
    return asInt(json['sent'], studentIds.length);
  }

  // ── Messages ────────────────────────────────────────────────────────────

  @override
  Future<List<AdminMessageRow>> sessionMessages(int sessionId) async {
    final items = await _safeGetList(ApiEndpoints.messageSession(sessionId));
    return _messageRows(items);
  }

  @override
  Future<List<AdminMessageRow>> courseMessages(
    int courseId, {
    int minRecords = 0,
  }) async {
    // `_safeGetList` has no query support, so keep the same best-effort
    // behaviour with an explicit guard and send `minRecords` to the server.
    try {
      final items = await getList(
        ApiEndpoints.messageCourse(courseId),
        query: {'minRecords': minRecords},
      );
      return _messageRows(asMapList(items));
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<Map<String, dynamic>?> messagePreview(
    Map<String, dynamic> payload,
  ) async {
    try {
      return await postMap(ApiEndpoints.messagePreview, data: payload);
    } on ApiException catch (error) {
      // Older deployments do not expose the aggregate preview; anything else
      // is a real error and must reach the caller.
      if (error.statusCode == 404 ||
          error.statusCode == 405 ||
          error.statusCode == 501) {
        return null;
      }
      rethrow;
    }
  }

  List<AdminMessageRow> _messageRows(List<Map<String, dynamic>> items) {
    return [
      for (final item in items)
        AdminMessageRow(
          phone: asString(item['phone']),
          message: asString(item['message']),
          studentId: asInt(item['studentId']) > 0
              ? asInt(item['studentId'])
              : null,
          studentName: asString(item['studentName']).isEmpty
              ? null
              : asString(item['studentName']),
          linkUrl: _messageLink(item),
        ),
    ];
  }

  /// Accepts `linkUrl`, `link.url` or a plain string `link`.
  String? _messageLink(Map<String, dynamic> item) {
    final direct = asString(item['linkUrl']).trim();
    if (direct.isNotEmpty) return direct;
    final link = item['link'];
    if (link is String) {
      final text = link.trim();
      return text.isEmpty ? null : text;
    }
    if (link is Map) {
      final url = asString(link['url']).trim();
      return url.isEmpty ? null : url;
    }
    return null;
  }

  @override
  Future<Object> deleteSessionsWithRecords(List<int> sessionIds) async {
    if (sessionIds.isEmpty) return '';
    final json = await postMap(
      ApiEndpoints.sessionsBulkDelete,
      data: {'ids': sessionIds},
    );
    _invalidateStudentCache();
    return asString(json['undoToken']);
  }

  @override
  Future<void> restoreSessions(Object snapshot) async {
    if (snapshot is! String || snapshot.isEmpty) return;
    await postMap(ApiEndpoints.sessionsRestore, data: {'undoToken': snapshot});
    _invalidateStudentCache();
  }

  @override
  Future<int> addSession(int courseId, DateTime date) async {
    final json = await postMap(
      ApiEndpoints.courseSessions(courseId),
      data: {
        'date': _dateOnly(date),
        'earlyPoints': 0,
        'midPoints': 0,
        'latePoints': 0,
        'earlyUntil': '00:00',
        'lateFrom': '23:59',
      },
    );
    return asInt(json['id']);
  }

  @override
  Future<void> updateSession(
    int sessionId, {
    required int earlyPoints,
    required int midPoints,
    required int latePoints,
    required String earlyUntil,
    required String lateFrom,
    DateTime? date,
  }) async {
    await patchMap(
      ApiEndpoints.sessionDetail(sessionId),
      data: {
        'earlyPoints': earlyPoints,
        'midPoints': midPoints,
        'latePoints': latePoints,
        'earlyUntil': hhmm(earlyUntil),
        'lateFrom': hhmm(lateFrom),
        if (date != null) 'date': _dateOnly(date),
      },
    );
  }

  // ── Records entry ───────────────────────────────────────────────────────

  @override
  Future<void> addMemorization({
    required int studentId,
    required int sessionId,
    required List<QuranUnit> units,
    required int rating,
    required int reciterId,
  }) async {
    await postMap(
      ApiEndpoints.studentMemorizations(studentId),
      data: {
        'sessionId': sessionId,
        'units': [
          for (final unit in units)
            {'page': unit.page, 'partIndex': unit.partIndex},
        ],
        'rating': rating,
        'reciterId': reciterId,
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> addTransaction({
    required int studentId,
    required int sessionId,
    required String type,
    required int value,
    String? description,
  }) async {
    await postMap(
      ApiEndpoints.studentTransactions(studentId),
      data: {
        'sessionId': sessionId,
        'type': type,
        'pointsValue': value,
        if (description != null && description.trim().isNotEmpty)
          'textDescription': description.trim(),
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> addMatnRecitation({
    required int studentId,
    required int matnId,
    required int sessionId,
    required int lastVerse,
    required int teacherId,
  }) async {
    await postMap(
      ApiEndpoints.studentMatnRecitations(studentId),
      data: {
        'matnId': matnId,
        'lastVerse': lastVerse,
        'sessionId': sessionId,
        'teacherId': teacherId,
      },
    );
    _invalidateStudentCache();
  }

  // ── Session record edit / delete ────────────────────────────────────────

  @override
  Future<void> updateMemorization(
    int id, {
    int? rating,
    int? reciterId,
    String? note,
    DateTime? date,
  }) async {
    await patchMap(
      ApiEndpoints.memorization(id),
      data: {
        'rating': ?rating,
        'reciterId': ?reciterId,
        'note': ?note,
        if (date != null) 'date': _dateOnly(date),
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> deleteMemorization(int id) async {
    await deleteVoid(ApiEndpoints.memorization(id));
    _invalidateStudentCache();
  }

  @override
  Future<void> updateRecitation(
    int id, {
    int? reciterId,
    String? note,
    DateTime? date,
  }) async {
    await patchMap(
      ApiEndpoints.recitation(id),
      data: {
        'reciterId': ?reciterId,
        'note': ?note,
        if (date != null) 'date': _dateOnly(date),
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> deleteRecitation(int id) async {
    await deleteVoid(ApiEndpoints.recitation(id));
    _invalidateStudentCache();
  }

  @override
  Future<void> updateMatnRecitation(
    int id, {
    int? lastVerse,
    int? teacherId,
  }) async {
    await patchMap(
      ApiEndpoints.matnRecitationDetail(id),
      data: {'lastVerse': ?lastVerse, 'teacherId': ?teacherId},
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> deleteMatnRecitation(int id) async {
    await deleteVoid(ApiEndpoints.matnRecitationDetail(id));
    _invalidateStudentCache();
  }

  @override
  Future<void> updateTransaction(
    int id, {
    String? type,
    int? pointsValue,
    String? description,
    DateTime? date,
  }) async {
    await patchMap(
      ApiEndpoints.transaction(id),
      data: {
        'type': ?type,
        'pointsValue': ?pointsValue,
        'description': ?description,
        if (date != null) 'date': _dateOnly(date),
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> deleteTransaction(int id) async {
    await deleteVoid(ApiEndpoints.transaction(id));
    _invalidateStudentCache();
  }

  // ── Courses ─────────────────────────────────────────────────────────────

  @override
  Future<int> addCourse(
    String name,
    DateTime start,
    DateTime end, {
    int goodPoints = 5,
    int veryGoodPoints = 10,
    int excellentPoints = 15,
    int certificatePoints = 100,
  }) async {
    final json = await postMap(
      ApiEndpoints.courses,
      data: {
        'name': name,
        'startDate': _dateOnly(start),
        'endDate': _dateOnly(end),
        'goodMemorizationPoints': goodPoints,
        'veryGoodMemorizationPoints': veryGoodPoints,
        'excellentMemorizationPoints': excellentPoints,
        'quranCertificatePoints': certificatePoints,
      },
    );
    final id = asInt(json['id']);
    await courseSummary(id);
    _invalidateStudentCache();
    return id;
  }

  @override
  Future<void> updateCourse(
    int id, {
    required String name,
    required DateTime startDate,
    required DateTime endDate,
    required int goodPoints,
    required int veryGoodPoints,
    required int excellentPoints,
    required int certificatePoints,
  }) async {
    await patchMap(
      ApiEndpoints.courseDetail(id),
      data: {
        'name': name,
        'startDate': _dateOnly(startDate),
        'endDate': _dateOnly(endDate),
        'goodMemorizationPoints': goodPoints,
        'veryGoodMemorizationPoints': veryGoodPoints,
        'excellentMemorizationPoints': excellentPoints,
        'quranCertificatePoints': certificatePoints,
      },
    );
    await courseSummary(id);
    _invalidateStudentCache();
  }

  @override
  Future<void> deleteCourse(int courseId) async {
    await deleteVoid(ApiEndpoints.courseDetail(courseId));
    _coursesCache = _coursesCache
        ?.where((course) => course.id != courseId)
        .toList();
    _coursesAt = DateTime.now();
    _invalidateStudentCache();
  }

  // ── Students writes ─────────────────────────────────────────────────────

  @override
  Future<int> addStudent({
    required String name,
    String? fatherName,
    int? yearOfBirth,
    int? teamId,
    String? phone,
  }) async {
    final json = await postMap(
      ApiEndpoints.students,
      data: {
        'name': name,
        if (fatherName != null && fatherName.trim().isNotEmpty)
          'fatherName': fatherName.trim(),
        'yearOfBirth': ?yearOfBirth,
        if (teamId != null) 'teamIds': [teamId],
        if (phone != null && phone.trim().isNotEmpty)
          'phones': [
            {'phone': phone.trim(), 'type': 'parent', 'isPrimary': true},
          ],
      },
    );
    _invalidateStudentCache();
    return asInt(json['id']);
  }

  @override
  Future<void> updateStudent(
    int studentId, {
    required String name,
    String? fatherName,
    int? yearOfBirth,
  }) async {
    await patchMap(
      ApiEndpoints.studentDetail(studentId),
      data: {
        'name': name,
        'fatherName': ?fatherName,
        'yearOfBirth': ?yearOfBirth,
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> addPhone(int studentId, String phone, String type) async {
    await postMap(
      ApiEndpoints.studentPhones(studentId),
      data: {'phone': phone, 'type': type},
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> updatePhone(
    int phoneId, {
    required String phone,
    required String type,
  }) async {
    await patchMap(
      ApiEndpoints.phoneDetail(phoneId),
      data: {'phone': phone, 'type': type},
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> removePhone(int phoneId) async {
    await deleteVoid(ApiEndpoints.phoneDetail(phoneId));
    _invalidateStudentCache();
  }

  @override
  Future<void> deleteStudent(int studentId) async {
    // The endpoint deactivates the student; records are kept.
    await deleteVoid(ApiEndpoints.studentDetail(studentId));
    _invalidateStudentCache();
  }

  @override
  Future<void> activateStudent(int studentId) async {
    await postMap(ApiEndpoints.studentActivate(studentId));
    _invalidateStudentCache();
  }

  @override
  Future<AdminBulkStudentResult> bulkSetStudentsActive(
    List<int> studentIds,
    bool active,
  ) async {
    if (studentIds.isEmpty) {
      return const AdminBulkStudentResult(updated: 0);
    }
    final json = await patchMap(
      ApiEndpoints.studentsBulk,
      data: {'studentIds': studentIds, 'active': active},
    );
    _invalidateStudentCache();
    return AdminBulkStudentResult.fromJson(json);
  }

  @override
  Future<AdminBulkStudentResult> bulkAddStudentsToTeam(
    int teamId,
    List<int> studentIds,
  ) => _bulkTeamMembership(teamId, studentIds, 'add');

  @override
  Future<AdminBulkStudentResult> bulkRemoveStudentsFromTeam(
    int teamId,
    List<int> studentIds,
  ) => _bulkTeamMembership(teamId, studentIds, 'remove');

  Future<AdminBulkStudentResult> _bulkTeamMembership(
    int teamId,
    List<int> studentIds,
    String action,
  ) async {
    if (studentIds.isEmpty) {
      return const AdminBulkStudentResult(updated: 0);
    }
    final json = await postMap(
      ApiEndpoints.studentsBulkTeams,
      data: {
        'studentIds': studentIds,
        'teamIds': [teamId],
        'action': action,
      },
    );
    _invalidateStudentCache();
    _teamsRaw = null;
    _touchCache();
    return AdminBulkStudentResult.fromJson(json);
  }

  // ── Teams / teachers ────────────────────────────────────────────────────

  @override
  Future<List<AdminStudentRow>> teamStudents(int teamId) async {
    final items = await _safeGetList(ApiEndpoints.teamStudents(teamId));
    final teams = await _allTeams();
    final team = teams.where((t) => asInt(t['id']) == teamId).firstOrNull;
    final teamName = team == null ? '' : asString(team['name']);
    return [
      for (final item in items)
        _studentRowFrom(item, fallbackTeamName: teamName),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<List<int>> teamStudentIds(int teamId) async {
    try {
      // `{count, studentIds}` (not the paged envelope). 500 is the server cap.
      final json = await getMap(
        ApiEndpoints.teamStudents(teamId),
        query: {'idsOnly': 1, 'page_size': 500},
      );
      final raw = json['studentIds'];
      if (raw is List) {
        return [
          for (final id in raw)
            if (id is num) id.toInt(),
        ];
      }
      final results = asMapList(json['results']);
      if (results.isNotEmpty) {
        return [
          for (final item in results) asInt(item['studentId'] ?? item['id']),
        ];
      }
      return const [];
    } on ApiException catch (error) {
      if (error.statusCode == 403 ||
          error.statusCode == 404 ||
          error.statusCode == 405 ||
          error.statusCode == 422) {
        return [for (final row in await teamStudents(teamId)) row.id];
      }
      rethrow;
    }
  }

  @override
  Future<void> addStudentsToTeam(int teamId, List<int> studentIds) async {
    await postMap(
      ApiEndpoints.teamStudents(teamId),
      data: {'studentIds': studentIds},
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> removeStudentsFromTeam(int teamId, List<int> studentIds) async {
    await deleteVoid(
      ApiEndpoints.teamStudents(teamId),
      data: {'studentIds': studentIds},
    );
    _invalidateStudentCache();
  }

  @override
  Future<int> addTeam({
    required String name,
    int? teamTypeId,
    String typeName = '',
    String teacherName = '',
  }) async {
    final typeId =
        teamTypeId ??
        (typeName.trim().isEmpty ? null : await _teamTypeIdByName(typeName));
    if (typeId == null) {
      throw const ApiException(
        code: 'TEAM_TYPE_REQUIRED',
        messageAr: 'نوع الحلقة مطلوب',
        messageEn: 'Team type is required',
      );
    }
    final teacherId = teacherName.trim().isEmpty
        ? null
        : await _teacherIdByName(teacherName);
    final json = await postMap(
      ApiEndpoints.teams,
      data: {'name': name, 'teamTypeId': typeId, 'teacherId': ?teacherId},
    );
    _teamsRaw = null;
    return asInt(json['id']);
  }

  @override
  Future<void> updateTeam(int teamId, {String? name, int? teamTypeId}) async {
    await patchMap(
      ApiEndpoints.teamDetail(teamId),
      data: {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        'teamTypeId': ?teamTypeId,
      },
    );
    _teamsRaw = null;
  }

  @override
  Future<void> deleteTeam(int teamId) async {
    await deleteVoid(ApiEndpoints.teamDetail(teamId));
    _teamsRaw = null;
    _invalidateStudentCache();
  }

  @override
  Future<void> addTeamType(
    String name, {
    TeamTypePermissions permissions = const TeamTypePermissions.none(),
  }) async {
    await postMap(
      ApiEndpoints.teamTypes,
      data: {'name': name, 'permissions': permissions.toJson()},
    );
    _teamTypesRaw = null;
  }

  @override
  Future<void> updateTeamType(
    int id, {
    String? name,
    TeamTypePermissions? permissions,
  }) async {
    await patchMap(
      ApiEndpoints.teamType(id),
      data: {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (permissions != null) 'permissions': permissions.toJson(),
      },
    );
    _teamTypesRaw = null;
    _teamsRaw = null;
  }

  @override
  Future<void> deleteTeamType(int id) async {
    await deleteVoid(ApiEndpoints.teamType(id));
    _teamTypesRaw = null;
  }

  @override
  Future<List<AdminTeamRow>> teacherTeams(String teacherName) async {
    final teacherId = await _teacherIdByName(teacherName);
    final teams = await _allTeams();
    final types = await _allTeamTypes();
    final typeById = {
      for (final t in types) asInt(t['id']): Map<String, dynamic>.from(t),
    };
    final mine = teams
        .where((team) => asInt(team['teacherId']) == teacherId)
        .toList();
    final counts = <int>[];
    for (final team in mine) {
      final members = await _safeGetList(
        ApiEndpoints.teamStudents(asInt(team['id'])),
      );
      counts.add(members.length);
    }
    final teacherNames = teacherId == null
        ? <int, String>{}
        : <int, String>{teacherId: teacherName};
    final result = <AdminTeamRow>[
      for (var index = 0; index < mine.length; index++)
        _teamRow(
          mine[index],
          typeById: typeById,
          teacherNames: teacherNames,
          studentsCount: counts[index],
        ),
    ];
    return result..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<void> setTeamTeacher(int teamId, String teacherName) async {
    final userId = await _teacherUserIdByName(teacherName);
    if (userId == null) {
      throw const ApiException(
        code: 'TEACHER_NOT_FOUND',
        messageAr: 'تعذّر العثور على حساب هذا المعلم',
        messageEn: 'Could not find the teacher account',
      );
    }
    await setTeamTeacherById(teamId, userId);
  }

  @override
  Future<void> setTeamTeacherById(int teamId, int userId) async {
    await putMap(
      ApiEndpoints.teamTeacher(teamId),
      data: {'userId': userId, 'replace': true},
    );
    _teamsRaw = null;
    // Assigning may create a teacher row; never resolve names from stale lists.
    _teachersRaw = null;
    _teacherNames.clear();
    _candidatesRaw = null;
    _userPages.clear();
    _touchCache();
  }

  @override
  Future<void> removeTeamTeacher(int teamId) async {
    await deleteVoid(ApiEndpoints.teamTeacher(teamId));
    _teamsRaw = null;
    _teachersRaw = null;
    _teacherNames.clear();
    _candidatesRaw = null;
    _userPages.clear();
    _touchCache();
  }

  // ── Content writes ──────────────────────────────────────────────────────

  @override
  Future<void> addSubject(String name, String? book, {int? levelId}) async {
    await postMap(
      ApiEndpoints.subjects,
      data: {'name': name, 'book': ?book, 'levelId': levelId},
    );
    _subjectsRaw = null;
  }

  @override
  Future<void> addDistributable(String name, String? note) async {
    await postMap(
      ApiEndpoints.distributables,
      data: {'name': name, 'note': note, 'active': true},
    );
  }

  @override
  Future<void> updateMatn(
    int id,
    String name,
    int pointsPerVerse,
    int totalVerses,
  ) async {
    await patchMap(
      ApiEndpoints.matnDetail(id),
      data: {
        'name': name,
        'pointsPerVerse': pointsPerVerse,
        'totalVerses': totalVerses,
      },
    );
    _matnsRaw = null;
  }

  @override
  Future<void> deleteMatn(int id) async {
    await deleteVoid(ApiEndpoints.matnDetail(id));
    _matnsRaw = null;
  }

  @override
  Future<void> updateSubject(
    int id,
    String name,
    String? book, {
    int? levelId,
  }) async {
    await patchMap(
      ApiEndpoints.subjectDetail(id),
      data: {'name': name, 'book': book, 'levelId': levelId},
    );
    _subjectsRaw = null;
  }

  @override
  Future<void> deleteSubject(int id) async {
    await deleteVoid(ApiEndpoints.subjectDetail(id));
    _subjectsRaw = null;
  }

  @override
  Future<void> updateDistributable(int id, String name, String? note) async {
    await patchMap(
      ApiEndpoints.distributableDetail(id),
      data: {'name': name, 'note': note},
    );
  }

  @override
  Future<void> deleteDistributable(int id) async {
    await deleteVoid(ApiEndpoints.distributableDetail(id));
  }

  @override
  Future<void> addMatn(String name, int pointsPerVerse, int totalVerses) async {
    await postMap(
      ApiEndpoints.matn,
      data: {
        'name': name,
        'pointsPerVerse': pointsPerVerse,
        'totalVerses': totalVerses,
      },
    );
    _matnsRaw = null;
  }

  // ── Student course records / certificates ───────────────────────────────

  @override
  Future<List<({int courseId, String course, int points})>>
  studentCourseRecords(int studentId) async {
    final items = await _safeGetList(ApiEndpoints.studentCourses(studentId));
    return [
      for (final item in items)
        (
          courseId: asInt(item['courseId']),
          course: asString(item['courseName']),
          points: asInt(item['points']),
        ),
    ];
  }

  @override
  Future<List<AdminContentItem>> courseExams(int courseId) async {
    final items = await _safeGetList(ApiEndpoints.courseExams(courseId));
    final subjects = await _allSubjects();
    final names = {
      for (final s in subjects) asInt(s['id']): asString(s['name']),
    };
    return [
      for (final item in items)
        AdminContentItem(
          id: asInt(item['id']),
          name: names[asInt(item['subjectId'])] ?? 'مادة',
          subtitle:
              '${formatDate(asDate(item['date']))} · '
              '${_examTypeLabel(asString(item['type']))} · '
              '${asInt(item['maxMark'])} درجة · '
              '${asInt(item['points'])} نقطة',
        ),
    ];
  }

  @override
  Future<List<AdminCertificateRow>> courseCertificates(int courseId) async {
    final items = await _safeGetList(ApiEndpoints.courseCertificates(courseId));
    final result = <AdminCertificateRow>[];
    for (final item in items) {
      final studentId = asInt(item['studentId']);
      result.add(
        AdminCertificateRow(
          id: asInt(item['id']),
          studentId: studentId,
          studentName: await _studentName(studentId),
          courseId: asInt(item['courseId'], courseId),
          startJuz: asInt(item['startJuz']),
          endJuz: asInt(item['endJuz']),
          mark: asInt(item['mark']),
          byHeart: item['byHeart'] == true,
          date: asDate(item['date']),
        ),
      );
    }
    return result..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<void> addCertificate({
    required int studentId,
    required int courseId,
    required int startJuz,
    required int endJuz,
    required int mark,
    required bool byHeart,
    required DateTime date,
  }) async {
    await postMap(
      ApiEndpoints.studentCertificates(studentId),
      data: {
        'courseId': courseId,
        'startJuz': startJuz,
        'endJuz': endJuz,
        'mark': mark,
        'byHeart': byHeart,
        'date': _dateOnly(date),
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> updateCertificate(
    int id, {
    required int studentId,
    required int courseId,
    required int startJuz,
    required int endJuz,
    required int mark,
    required bool byHeart,
    required DateTime date,
  }) async {
    await patchMap(
      ApiEndpoints.certificate(id),
      data: {
        'courseId': courseId,
        'startJuz': startJuz,
        'endJuz': endJuz,
        'mark': mark,
        'byHeart': byHeart,
        'date': _dateOnly(date),
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> deleteCertificate(int id) async {
    await deleteVoid(ApiEndpoints.certificate(id));
    _invalidateStudentCache();
  }

  // ── Exams ───────────────────────────────────────────────────────────────

  @override
  Future<void> addExam({
    required int courseId,
    required String subjectName,
    required String type,
    required int maxMark,
    required int minSuccessMark,
    required int points,
  }) async {
    final subjectId = await _subjectIdByName(subjectName);
    await postMap(
      ApiEndpoints.courseExams(courseId),
      data: {
        'subjectId': ?subjectId,
        'type': type,
        'date': _dateOnly(DateTime.now()),
        'maxMark': maxMark,
        'minSuccessMark': minSuccessMark,
        'points': points,
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<AdminExamDetail?> examDetail(int examId) async {
    try {
      final json = await getMap(ApiEndpoints.examDetail(examId));
      final subjects = await _allSubjects();
      final subjectName = subjects
          .where((s) => asInt(s['id']) == asInt(json['subjectId']))
          .map((s) => asString(s['name']))
          .firstOrNull;
      return AdminExamDetail(
        id: asInt(json['id']),
        courseId: asInt(json['courseId']),
        subjectName: subjectName ?? 'مادة',
        type: asString(json['type']),
        maxMark: asInt(json['maxMark']),
        minSuccessMark: asInt(json['minSuccessMark']),
        points: asInt(json['points']),
        date: asDate(json['date']),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> updateExam(
    int examId, {
    required String subjectName,
    required String type,
    required int maxMark,
    required int minSuccessMark,
    required int points,
  }) async {
    final subjectId = await _subjectIdByName(subjectName);
    await patchMap(
      ApiEndpoints.examDetail(examId),
      data: {
        'subjectId': ?subjectId,
        'type': type,
        'maxMark': maxMark,
        'minSuccessMark': minSuccessMark,
        'points': points,
      },
    );
    _invalidateStudentCache();
  }

  @override
  Future<void> deleteExam(int examId) async {
    await deleteVoid(ApiEndpoints.examDetail(examId));
    _invalidateStudentCache();
  }

  @override
  Future<List<AdminSubmissionRow>> examSubmissions(int examId) async {
    final items = await _safeGetList(ApiEndpoints.examSubmissionsOf(examId));
    final result = <AdminSubmissionRow>[];
    for (final item in items) {
      final studentId = asInt(item['studentId']);
      result.add(
        AdminSubmissionRow(
          id: asInt(item['id']),
          studentId: studentId,
          studentName: await _studentName(studentId),
          mark: asDouble(item['mark']),
          date: asDateOrNull(item['date']),
        ),
      );
    }
    return result..sort((a, b) => b.mark.compareTo(a.mark));
  }

  @override
  Future<void> updateExamSubmission(int id, double mark) async {
    await patchMap(ApiEndpoints.examSubmissionDetail(id), data: {'mark': mark});
    _invalidateStudentCache();
  }

  @override
  Future<void> deleteExamSubmission(int id) async {
    await deleteVoid(ApiEndpoints.examSubmissionDetail(id));
    _invalidateStudentCache();
  }

  @override
  Future<void> addExamSubmission(int examId, int studentId, double mark) async {
    await putMap(
      ApiEndpoints.examSubmissionOf(examId, studentId),
      data: {'mark': mark},
    );
    _invalidateStudentCache();
  }

  // ── Mosque identity / lifecycle (E17) ───────────────────────────────────

  @override
  Future<MosqueInfo> mosque() async {
    final json = await getMap(ApiEndpoints.mosque);
    return MosqueInfo(
      id: asInt(json['id']),
      name: asString(json['name']),
      code: asString(json['code']),
      logoUrl: json['logoUrl'] == null ? null : asString(json['logoUrl']),
      primaryColor: json['primaryColor'] == null
          ? null
          : asString(json['primaryColor']),
      status: json['status'] == null ? null : asString(json['status']),
      deletionMessage: json['deletionMessage'] == null
          ? null
          : asString(json['deletionMessage']),
      contactEmail: json['contactEmail'] == null
          ? null
          : asString(json['contactEmail']),
      contactPhone: json['contactPhone'] == null
          ? null
          : asString(json['contactPhone']),
      city: json['city'] == null ? null : asString(json['city']),
    );
  }

  @override
  Future<void> updateMosque({
    String? name,
    String? contactEmail,
    String? contactPhone,
    String? city,
  }) async {
    await patchMap(
      ApiEndpoints.mosque,
      data: {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        'contactEmail': ?contactEmail,
        'contactPhone': ?contactPhone,
        'city': ?city,
      },
    );
  }

  @override
  Future<MosqueDeletionState> mosqueDeletionState() async {
    final json = await getMap(ApiEndpoints.mosqueDeletionState);
    return MosqueDeletionState(
      status: asString(json['status'], 'active'),
      deletionScheduledAt: asDateOrNull(json['deletionScheduledAt']),
      deletionMessage: json['deletionMessage'] == null
          ? null
          : asString(json['deletionMessage']),
      exportDownloadToken: json['exportDownloadToken'] == null
          ? null
          : asString(json['exportDownloadToken']),
    );
  }

  @override
  Future<void> requestMosqueDeletion({String? message}) async {
    await postMap(
      ApiEndpoints.mosqueDeletion,
      data: {
        if (message != null && message.trim().isNotEmpty)
          'message': message.trim(),
      },
    );
  }

  @override
  Future<void> cancelMosqueDeletion() async {
    await deleteVoid(ApiEndpoints.mosqueDeletion);
  }

  @override
  Future<void> updateMosqueDeletionMessage(String message) async {
    await patchMap(
      ApiEndpoints.mosqueDeletionMessage,
      data: {'message': message},
    );
  }

  @override
  Future<int?> requestFullExport() async {
    final json = await postMap(ApiEndpoints.exportsFull);
    // The backend returns `exportId` (legacy `id` kept as a fallback).
    final rawId = json['exportId'] ?? json['id'];
    return rawId == null ? null : asInt(rawId);
  }

  @override
  Future<void> warmCache() async {
    Future<void> guard(Future<Object?> Function() action) async {
      try {
        await action();
      } catch (_) {
        // Best-effort; a failed warmer never affects the UI.
      }
    }

    await Future.wait([
      guard(() => generalStats()),
      guard(() => courseBriefs()),
      guard(() => lastSession()),
      guard(() => studentsPage(pageSize: 30)),
      guard(() => teachers()),
    ]);
  }
}
