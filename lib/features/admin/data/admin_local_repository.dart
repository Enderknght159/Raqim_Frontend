import 'package:drift/drift.dart';

import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/identity_code.dart';
import '../../student/data/local/student_database.dart' as db;
import '../../student/data/student_local_repository.dart';
import '../../student/domain/models/student_models.dart';
import '../../student/domain/quran_units.dart';
import '../../student/domain/student_stats.dart';
import '../domain/admin_models.dart';
import '../domain/student_filters.dart';
import 'admin_repository.dart';

/// Admin/supervisor repository over the shared local database. Provides the
/// mosque-wide aggregates + management operations used by the admin shell.
class AdminLocalRepository implements AdminRepository {
  AdminLocalRepository(this._database)
    : _student = StudentLocalRepository(_database);

  final db.StudentDatabase _database;
  final StudentLocalRepository _student;

  /// Demo-only account overlay: the local database has no user table, so new
  /// accounts created from the UI live here for the session.
  final List<AdminUserRow> _createdAccounts = [];
  final Map<int, int> _accountTeacherLinks = {};
  int _nextAccountId = 900000;
  int _nextTeacherId = 9000;

  /// Demo-only levels overlay: the drift schema has no levels table yet, so
  /// levels and the subject→level link live in memory for the session.
  final List<AdminLevel> _levels = [];
  final Map<int, int?> _subjectLevel = {};
  int _nextLevelId = 1;

  /// Demo-only record edits for fields the drift schema does not store
  /// (memorization note / reciter, recitation rows, matn teacher), keyed by
  /// `'<kind>:<id>'`.
  final Map<String, ({String? note, int? reciterId, int? teacherId})>
  _recordOverrides = {};

  // ── Aggregates ──────────────────────────────────────────────────────────

  @override
  Future<GeneralStats> generalStats() async {
    final students = await _database.select(_database.students).get();
    final teams = await _database.select(_database.teams).get();
    final courses = await _database.select(_database.courses).get();
    final teachers = teams
        .map((t) => t.teacherName)
        .where((n) => n.isNotEmpty)
        .toSet();
    final requests = await (_database.select(
      _database.changeRequests,
    )..where((t) => t.status.equals('pending'))).get();
    final mems = await _database.select(_database.memorizations).get();
    final pages = mems.map((m) => m.page).toSet().length;

    return GeneralStats(
      students: students.length,
      teams: teams.length,
      teachers: teachers.length,
      courses: courses.length,
      pendingRequests: requests.length,
      memorizedPages: pages,
    );
  }

  @override
  Future<AdminHomeData?> homeCached() async => null;

  @override
  Future<AdminHomeData?> home() async => null;

  @override
  Future<List<AdminCourseSummary>> courses() async {
    final courseRows = await _database.select(_database.courses).get();
    final result = <AdminCourseSummary>[];
    for (final c in courseRows) {
      final sessions =
          await (_database.select(
              _database.sessions,
            )..where((t) => t.courseId.equals(c.id))).get()
            ..sort((a, b) => a.orderInCourse.compareTo(b.orderInCourse));
      final sessionIds = sessions.map((s) => s.id).toList();
      final attendance = sessionIds.isEmpty
          ? const <db.Attendance>[]
          : await (_database.select(
              _database.attendances,
            )..where((t) => t.sessionId.isIn(sessionIds))).get();
      final studentIds = attendance.map((a) => a.studentId).toSet();
      // Attendance of the last session (the product shows the most recent
      // session, not today specifically).
      db.Session? lastSession;
      for (final s in sessions) {
        if (lastSession == null || s.date.isAfter(lastSession.date)) {
          lastSession = s;
        }
      }
      final lastPresent = lastSession == null
          ? 0
          : attendance
                .where(
                  (a) =>
                      a.sessionId == lastSession!.id && a.arrivalTime != null,
                )
                .length;

      // Same rule as the API: only held sessions (date not after today) that
      // actually have attendance rows are points, as a percentage. Future
      // sessions and sessions without data are gaps, never 0; a held session
      // with rows and nobody marked present is a real 0.
      final today = DateTime.now();
      final series = <double?>[];
      var expected = 0;
      var attended = 0;
      for (final s in sessions) {
        if (s.date.isAfter(today)) continue;
        final sessionAtt = attendance
            .where((a) => a.sessionId == s.id)
            .toList();
        if (sessionAtt.isEmpty) continue;
        final present = sessionAtt.where((a) => a.arrivalTime != null).length;
        series.add(present / sessionAtt.length * 100);
        attended += present;
        expected += sessionAtt.length;
      }

      result.add(
        AdminCourseSummary(
          id: c.id,
          name: c.name,
          startDate: c.startDate,
          endDate: c.endDate,
          isActive: !DateTime.now().isAfter(c.endDate),
          sessionsCount: sessions.length,
          studentsCount: studentIds.length,
          lastSessionPresent: lastPresent,
          lastSessionTotal: studentIds.length,
          attendancePercent: expected == 0
              ? 0
              : ((attended / expected) * 100).round(),
          series: series,
          goodPoints: c.goodPoints,
          veryGoodPoints: c.veryGoodPoints,
          excellentPoints: c.excellentPoints,
          certificatePoints: c.certificatePoints,
        ),
      );
    }
    result.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return b.startDate.compareTo(a.startDate);
    });
    return result;
  }

  @override
  Future<List<AdminCourseSummary>> courseBriefs() async {
    final courseRows = await _database.select(_database.courses).get();
    final result = [
      for (final c in courseRows)
        AdminCourseSummary(
          id: c.id,
          name: c.name,
          startDate: c.startDate,
          endDate: c.endDate,
          isActive: !DateTime.now().isAfter(c.endDate),
          sessionsCount: 0,
          studentsCount: 0,
          lastSessionPresent: 0,
          lastSessionTotal: 0,
          attendancePercent: 0,
          series: const [],
          goodPoints: c.goodPoints,
          veryGoodPoints: c.veryGoodPoints,
          excellentPoints: c.excellentPoints,
          certificatePoints: c.certificatePoints,
        ),
    ];
    result.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return b.startDate.compareTo(a.startDate);
    });
    return result;
  }

  @override
  Future<List<AdminCourseSummary>?> coursesCached() async => null;

  @override
  Future<AdminCourseSummary?> courseSummary(
    int courseId, {
    bool withSeries = true,
    AdminCourseSummary? base,
  }) async {
    final all = await courses();
    return all.where((c) => c.id == courseId).firstOrNull;
  }

  /// Full course bundle (records/points) reused from the student repository.
  Future<StudentCourseBundle> courseBundle(int courseId) =>
      _student.courseBundle(courseId);

  /// Full course bundle for one specific student (E7 → course achievement).
  @override
  Future<StudentCourseBundle> studentCourseBundle(
    int courseId,
    int studentId,
  ) => _student.courseBundle(courseId, studentId: studentId);

  /// Mosque-wide leaderboard for a course: every student with any record in
  /// the course (attendance/memorization/transactions), ranked by points.
  @override
  Future<LeaderboardResult> leaderboard(int courseId) async {
    final course = await (_database.select(
      _database.courses,
    )..where((t) => t.id.equals(courseId))).getSingle();
    final sessions = await (_database.select(
      _database.sessions,
    )..where((t) => t.courseId.equals(courseId))).get();
    final sessionIds = sessions.map((s) => s.id).toList();
    if (sessionIds.isEmpty) return const LeaderboardResult([]);

    final attendance = await (_database.select(
      _database.attendances,
    )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final mems = await (_database.select(
      _database.memorizations,
    )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final txs = await (_database.select(
      _database.transactions,
    )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final ids = {
      ...attendance.map((a) => a.studentId),
      ...mems.map((m) => m.studentId),
      ...txs.map((t) => t.studentId),
    }.toList()..sort();
    final students = ids.isEmpty
        ? const <db.Student>[]
        : await (_database.select(
            _database.students,
          )..where((t) => t.id.isIn(ids))).get();
    final byId = {for (final s in students) s.id: s};

    final entries = <StudentLeaderboardEntry>[];
    for (final id in ids) {
      final row = byId[id];
      if (row == null) continue;
      final points = await _studentPoints(
        id,
        course: _mapCourse(course),
        sessionIds: sessionIds,
      );
      entries.add(
        StudentLeaderboardEntry(
          rank: 0,
          student: StudentBrief(
            id: row.id,
            name: row.name,
            yearOfBirth: row.yearOfBirth,
          ),
          points: points,
        ),
      );
    }
    entries.sort((a, b) => b.points.compareTo(a.points));
    return LeaderboardResult([
      for (var i = 0; i < entries.length; i++)
        StudentLeaderboardEntry(
          rank: i + 1,
          student: entries[i].student,
          points: entries[i].points,
        ),
    ]);
  }

  /// Course students tab over the local demo data.
  ///
  /// Mirrors the API contract: rank over the full course set (competition
  /// ranking), stats scoped to the course sessions, nullable stats only when a
  /// fallback cannot compute them (never here).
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
    final course = await (_database.select(
      _database.courses,
    )..where((t) => t.id.equals(courseId))).getSingleOrNull();
    final sessions = await (_database.select(
      _database.sessions,
    )..where((t) => t.courseId.equals(courseId))).get();
    final sessionIds = sessions.map((s) => s.id).toList();
    final now = DateTime.now();
    final pastSessionIds = [
      for (final session in sessions)
        if (!session.date.isAfter(now)) session.id,
    ];
    final attendance = sessionIds.isEmpty
        ? const <db.Attendance>[]
        : await (_database.select(
            _database.attendances,
          )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final pastAttendance = [
      for (final row in attendance)
        if (pastSessionIds.contains(row.sessionId)) row,
    ];
    final memorizations = sessionIds.isEmpty
        ? const <db.Memorization>[]
        : await (_database.select(
            _database.memorizations,
          )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final transactions = sessionIds.isEmpty
        ? const <db.Transaction>[]
        : await (_database.select(
            _database.transactions,
          )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final certificates = await (_database.select(
      _database.certificates,
    )..where((t) => t.courseId.equals(courseId))).get();

    final ids = {
      ...attendance.map((a) => a.studentId),
      ...memorizations.map((m) => m.studentId),
      ...transactions.map((t) => t.studentId),
    }.toList();
    final studentRows = ids.isEmpty
        ? const <db.Student>[]
        : await (_database.select(
            _database.students,
          )..where((t) => t.id.isIn(ids))).get();
    final byId = {for (final s in studentRows) s.id: s};
    final teamNames = await _teamNamesByStudent();
    final teamIds = await _teamIdsByStudent();
    final links = await _database.select(_database.studentTeams).get();
    final teamsByStudent = <int, Set<int>>{};
    for (final link in links) {
      teamsByStudent.putIfAbsent(link.studentId, () => {}).add(link.teamId);
    }

    final rows = <AdminCourseStudentRow>[];
    for (final id in ids) {
      final student = byId[id];
      if (student == null) continue;
      final attended = pastAttendance
          .where((row) => row.studentId == id)
          .map((row) => row.sessionId)
          .toSet()
          .length;
      final sessionsCount = pastSessionIds.length;
      final percent = sessionsCount == 0
          ? 0.0
          : (attended / sessionsCount) * 100;
      final pages = memorizations
          .where((row) => row.studentId == id)
          .map((row) => row.page)
          .toSet()
          .length;
      final tested = <int>{};
      for (final certificate in certificates) {
        if (certificate.studentId != id) continue;
        for (var juz = certificate.startJuz; juz <= certificate.endJuz; juz++) {
          tested.add(juz);
        }
      }
      final points = course == null
          ? 0
          : await _studentPoints(
              id,
              course: _mapCourse(course),
              sessionIds: sessionIds,
            );
      rows.add(
        AdminCourseStudentRow(
          student: AdminStudentRow(
            id: student.id,
            name: student.name,
            teamNames: (teamNames[student.id] ?? const <String>[]).join(' · '),
            barcode: student.barcode,
            yearOfBirth: student.yearOfBirth,
            active: student.active,
            teamList: teamNames[student.id] ?? const [],
            teamIds: teamIds[student.id] ?? const [],
          ),
          rank: 0,
          points: points,
          attendedSessions: attended,
          sessionsCount: sessionsCount,
          attendancePercent: double.parse(percent.toStringAsFixed(2)),
          memorizedPages: pages,
          testedJuz: tested.length,
        ),
      );
    }
    rows.sort((a, b) => b.points.compareTo(a.points));
    // Competition ranking over the full set before filters/pagination.
    var rank = 0;
    for (var index = 0; index < rows.length; index++) {
      if (index == 0 || rows[index].points != rows[index - 1].points) {
        rank = index + 1;
      }
      rows[index] = AdminCourseStudentRow(
        student: rows[index].student,
        rank: rank,
        points: rows[index].points,
        attendedSessions: rows[index].attendedSessions,
        sessionsCount: rows[index].sessionsCount,
        attendancePercent: rows[index].attendancePercent,
        memorizedPages: rows[index].memorizedPages,
        testedJuz: rows[index].testedJuz,
      );
    }

    var filtered = rows;
    if (filters != null) {
      final query = filters.query.trim().toLowerCase();
      final teamFilter = filters.teamIds.where((id) => id > 0).toSet();
      filtered = [
        for (final row in rows)
          if ((query.isEmpty || row.name.toLowerCase().contains(query)) &&
              (teamFilter.isEmpty ||
                  (teamsByStudent[row.id] ?? const <int>{}).any(
                    teamFilter.contains,
                  )) &&
              (filters.minPoints == null || row.points >= filters.minPoints!) &&
              (filters.minAttendance == null ||
                  (row.attendancePercent ?? 0) >= filters.minAttendance!) &&
              (filters.minPages == null ||
                  (row.memorizedPages ?? 0) >= filters.minPages!) &&
              (filters.minJuz == null ||
                  (row.testedJuz ?? 0) >= filters.minJuz!) &&
              (filters.hasPoints == null ||
                  (row.points > 0) == filters.hasPoints))
            row,
      ];
    }
    final descending = (order ?? 'desc') != 'asc';
    int compareNullable(int? a, int? b) {
      if (a == null && b == null) return 0;
      if (a == null) return 1;
      if (b == null) return -1;
      return descending ? b.compareTo(a) : a.compareTo(b);
    }

    filtered.sort((a, b) {
      final value = switch (sort) {
        'attendance' => compareNullable(
          a.attendancePercent?.round(),
          b.attendancePercent?.round(),
        ),
        'pages' => compareNullable(a.memorizedPages, b.memorizedPages),
        'juz' => compareNullable(a.testedJuz, b.testedJuz),
        'name' => a.name.compareTo(b.name),
        _ => compareNullable(a.points, b.points),
      };
      return value == 0 ? a.name.compareTo(b.name) : value;
    });

    final start = (page - 1) * pageSize;
    final end = (start + pageSize).clamp(0, filtered.length);
    final items = start >= filtered.length
        ? const <AdminCourseStudentRow>[]
        : filtered.sublist(start, end);
    return PagedResult(
      items: items,
      page: page,
      hasMore: end < filtered.length,
      total: filtered.length,
    );
  }

  /// Most recent session across all courses (E1 quick shortcut).
  @override
  Future<AdminSessionRow?> lastSession() async {
    final sessions = await (_database.select(_database.sessions).get());
    if (sessions.isEmpty) return null;
    sessions.sort((a, b) => b.date.compareTo(a.date));
    return _sessionRow(sessions.first);
  }

  @override
  Future<List<AdminSessionRow>> courseSessions(int courseId) async {
    final sessions =
        await (_database.select(
            _database.sessions,
          )..where((t) => t.courseId.equals(courseId))).get()
          ..sort((a, b) => a.orderInCourse.compareTo(b.orderInCourse));
    final rows = <AdminSessionRow>[];
    for (final s in sessions) {
      rows.add(await _sessionRow(s));
    }
    return rows;
  }

  @override
  Future<AdminSessionRow> sessionRow(int sessionId) async {
    final s = await (_database.select(
      _database.sessions,
    )..where((t) => t.id.equals(sessionId))).getSingle();
    return _sessionRow(s);
  }

  Future<AdminSessionRow> _sessionRow(db.Session s) async {
    final att = await (_database.select(
      _database.attendances,
    )..where((t) => t.sessionId.equals(s.id))).get();
    final present = att.where((a) => a.arrivalTime != null).length;
    // Total = students who have any attendance in the course (member estimate).
    final sessionIds =
        await (_database.select(_database.sessions)
              ..where((t) => t.courseId.equals(s.courseId)))
            .get()
            .then((rows) => rows.map((r) => r.id).toList());
    final courseAtt = sessionIds.isEmpty
        ? const <db.Attendance>[]
        : await (_database.select(
            _database.attendances,
          )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final total = courseAtt.map((a) => a.studentId).toSet().length;
    return AdminSessionRow(
      id: s.id,
      index: s.orderInCourse,
      date: s.date,
      present: present,
      total: total,
      earlyPoints: s.earlyPoints,
      midPoints: s.midPoints,
      latePoints: s.latePoints,
      earlyUntil: s.earlyUntil,
      lateFrom: s.lateFrom,
      courseId: s.courseId,
    );
  }

  // ── Students ────────────────────────────────────────────────────────────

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
    var all = await students(
      query: query,
      teamId: teamId,
      filter: filter,
      includeCounters: includeCounters,
    );
    if (filter == null && active != null) {
      all = all.where((row) => row.active == active).toList();
    }
    final start = (page - 1) * pageSize;
    final end = start + pageSize > all.length ? all.length : start + pageSize;
    final items = start >= all.length
        ? <AdminStudentRow>[]
        : all.sublist(start, end);
    return PagedResult(
      items: items,
      page: page,
      hasMore: end < all.length,
      total: all.length,
    );
  }

  @override
  Future<PagedResult<AdminStudentRow>?> studentsPageCached({
    String? query,
    int? teamId,
    bool? active,
    int page = 1,
    int pageSize = 30,
  }) async {
    return null;
  }

  @override
  Future<List<AdminStudentRow>> students({
    String? query,
    int? teamId,
    StudentFilter? filter,
    bool includeCounters = false,
  }) async {
    final rows = await _database.select(_database.students).get();
    final teamNames = await _teamNamesByStudent();
    final teamIds = await _teamIdsByStudent();

    var mapped = rows.map((s) {
      final names = teamNames[s.id] ?? const <String>[];
      return AdminStudentRow(
        id: s.id,
        name: s.name,
        teamNames: names.join(' · '),
        barcode: s.barcode,
        yearOfBirth: s.yearOfBirth,
        active: s.active,
        teamList: names,
        teamIds: teamIds[s.id] ?? const [],
      );
    }).toList();

    if (filter != null) {
      return mapped.where(filter.matches).toList()..sort(filter.compare);
    }
    if (query != null && query.trim().isNotEmpty) {
      mapped = mapped.where((r) => studentMatchesQuery(r, query)).toList();
    }
    if (teamId != null) {
      final ids =
          (await (_database.select(
                _database.studentTeams,
              )..where((t) => t.teamId.equals(teamId))).get())
              .map((l) => l.studentId)
              .toSet();
      mapped = mapped.where((r) => ids.contains(r.id)).toList();
    }
    mapped.sort((a, b) => a.name.compareTo(b.name));
    return mapped;
  }

  @override
  Future<Map<int, String>> barcodesFor(List<int> ids) async {
    if (ids.isEmpty) return const {};
    final rows = await (_database.select(
      _database.students,
    )..where((t) => t.id.isIn(ids))).get();
    return {for (final row in rows) row.id: row.barcode};
  }

  @override
  Future<List<AdminStudentRow>> studentsByIds(List<int> ids) async {
    final unique = <int>{
      for (final id in ids)
        if (id > 0) id,
    };
    if (unique.isEmpty) return const [];
    final rows = await students();
    return [
      for (final row in rows)
        if (unique.contains(row.id)) row,
    ];
  }

  @override
  Future<List<AdminPhoneRow>> phonesForStudents(
    List<int> ids, {
    List<String>? types,
  }) async {
    final unique = <int>{
      for (final id in ids)
        if (id > 0) id,
    };
    if (unique.isEmpty) return const [];
    final wantedTypes = {
      for (final type in (types ?? const <String>[]))
        if (type.trim().isNotEmpty) type.trim(),
    };
    final rows =
        await (_database.select(
            _database.phones,
          )..where((t) => t.studentId.isIn(unique))).get()
          ..sort((a, b) => a.id.compareTo(b.id));
    final students = await (_database.select(
      _database.students,
    )..where((t) => t.id.isIn(unique))).get();
    final studentById = {for (final s in students) s.id: s};
    final links = await (_database.select(
      _database.studentTeams,
    )..where((t) => t.studentId.isIn(unique))).get();
    final teamIds = links.map((l) => l.teamId).toSet().toList();
    final teams = teamIds.isEmpty
        ? const <db.Team>[]
        : await (_database.select(
            _database.teams,
          )..where((t) => t.id.isIn(teamIds))).get();
    final teamById = {for (final t in teams) t.id: t};
    final teamsByStudent = <int, List<AdminTeamRef>>{};
    for (final link in links) {
      final team = teamById[link.teamId];
      if (team == null) continue;
      teamsByStudent
          .putIfAbsent(link.studentId, () => [])
          .add(AdminTeamRef(id: team.id, name: team.name));
    }
    final primaryParentSeen = <int>{};
    return [
      for (final row in rows)
        if (wantedTypes.isEmpty || wantedTypes.contains(row.type))
          AdminPhoneRow(
            studentId: row.studentId,
            number: row.phone,
            type: row.type,
            // `isPrimary` = the first parent phone of that student.
            isPrimary:
                row.type == 'parent' && primaryParentSeen.add(row.studentId),
            name: studentById[row.studentId]?.name ?? '',
            yearOfBirth: studentById[row.studentId]?.yearOfBirth,
            teams: teamsByStudent[row.studentId] ?? const [],
          ),
    ];
  }

  Future<Map<int, List<String>>> _teamNamesByStudent() async {
    final links = await _database.select(_database.studentTeams).get();
    final teams = await _database.select(_database.teams).get();
    final nameById = {for (final t in teams) t.id: t.name};
    final result = <int, List<String>>{};
    for (final l in links) {
      final name = nameById[l.teamId];
      if (name == null) continue;
      result.putIfAbsent(l.studentId, () => []).add(name);
    }
    return result;
  }

  Future<Map<int, List<int>>> _teamIdsByStudent() async {
    final links = await _database.select(_database.studentTeams).get();
    final result = <int, List<int>>{};
    for (final l in links) {
      result.putIfAbsent(l.studentId, () => []).add(l.teamId);
    }
    return result;
  }

  @override
  Future<AdminStudentProfile> studentProfile(int id) async {
    final s = await (_database.select(
      _database.students,
    )..where((t) => t.id.equals(id))).getSingle();
    final phones = await (_database.select(
      _database.phones,
    )..where((t) => t.studentId.equals(id))).get();
    final teamLinks = await (_database.select(
      _database.studentTeams,
    )..where((t) => t.studentId.equals(id))).get();
    final teamIds = teamLinks.map((l) => l.teamId).toList();
    final teamRows = teamIds.isEmpty
        ? const <db.Team>[]
        : await (_database.select(
            _database.teams,
          )..where((t) => t.id.isIn(teamIds))).get();

    final mems = await (_database.select(
      _database.memorizations,
    )..where((t) => t.studentId.equals(id))).get();
    final pages = mems.map((m) => m.page).toSet().length;

    final certs = await (_database.select(
      _database.certificates,
    )..where((t) => t.studentId.equals(id))).get();

    final submissions = await (_database.select(
      _database.examSubmissions,
    )..where((t) => t.studentId.equals(id))).get();
    final examIds = submissions.map((s) => s.examId).toSet().toList();
    final exams = examIds.isEmpty
        ? const <db.Exam>[]
        : await (_database.select(
            _database.exams,
          )..where((t) => t.id.isIn(examIds))).get();
    final examById = {for (final e in exams) e.id: e};
    final subjectBest = <String, int>{};
    for (final sub in submissions) {
      final exam = examById[sub.examId];
      if (exam == null) continue;
      if (exam.type == 'final') {
        // Subject final mark = the best **final exam** as a percentage.
        final percent = exam.maxMark <= 0
            ? 0
            : ((sub.mark / exam.maxMark) * 100).round();
        final current = subjectBest[exam.subjectName];
        if (current == null || percent > current) {
          subjectBest[exam.subjectName] = percent;
        }
      }
    }

    final certificateRows = ([
      for (final c in certs)
        AdminCertificateRow(
          id: c.id,
          studentId: c.studentId,
          studentName: s.name,
          courseId: c.courseId,
          startJuz: c.startJuz,
          endJuz: c.endJuz,
          mark: c.mark,
          byHeart: c.byHeart,
          date: c.date,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date)));
    final tested = <int>{};
    for (final c in certs) {
      for (var j = c.startJuz; j <= c.endJuz; j++) {
        tested.add(j);
      }
    }

    final matnRecs = await (_database.select(
      _database.matnRecitations,
    )..where((t) => t.studentId.equals(id))).get();
    final matnRows = await _database.select(_database.matns).get();
    final matnById = {for (final m in matnRows) m.id: m};
    final latestByMatn = <int, db.MatnRecitation>{};
    for (final r in matnRecs) {
      final existing = latestByMatn[r.matnId];
      if (existing == null || r.id > existing.id) latestByMatn[r.matnId] = r;
    }
    final matnProgress = [
      for (final r in latestByMatn.values)
        if (matnById[r.matnId] != null)
          AdminMatnProgress(
            name: matnById[r.matnId]!.name,
            lastVerse: r.lastVerse,
            totalVerses: matnById[r.matnId]!.totalVerses,
          ),
    ];

    // Full matn recitation log (سجلات المتون) with the session date.
    final recSessionIds = matnRecs.map((r) => r.sessionId).toSet().toList();
    final recSessions = recSessionIds.isEmpty
        ? const <db.Session>[]
        : await (_database.select(
            _database.sessions,
          )..where((t) => t.id.isIn(recSessionIds))).get();
    final recSessionById = {for (final s in recSessions) s.id: s};
    final matnRecitationLog =
        ([
          for (final r in matnRecs)
            if (matnById[r.matnId] != null)
              AdminMatnRecitation(
                matnName: matnById[r.matnId]!.name,
                lastVerse: r.lastVerse,
                teacherName: r.teacherName,
                date: recSessionById[r.sessionId]?.date,
              ),
        ]..sort((a, b) {
          final ad = a.date ?? DateTime(2000);
          final bd = b.date ?? DateTime(2000);
          return bd.compareTo(ad);
        }));

    final memorizations = ([
      for (final m in mems)
        Memorization(
          sessionId: m.sessionId,
          page: m.page,
          partIndex: m.partIndex,
          parts: m.parts,
          surah: m.surah,
          rating: m.rating,
          reciterName: m.reciterName,
          date: m.date,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date)));

    final examResults = ([
      for (final sub in submissions)
        if (examById[sub.examId] != null)
          AdminExamResult(
            subject: examById[sub.examId]!.subjectName,
            typeLabel: _examTypeLabel(examById[sub.examId]!.type),
            mark: sub.mark,
            maxMark: examById[sub.examId]!.maxMark,
            passed: sub.mark >= examById[sub.examId]!.minSuccessMark,
            date: sub.date,
          ),
    ]..sort((a, b) => b.date.compareTo(a.date)));

    return AdminStudentProfile(
      profile: StudentProfileModel(
        id: s.id,
        name: s.name,
        fatherName: s.fatherName,
        yearOfBirth: s.yearOfBirth,
        barcode: s.barcode,
        lastSeenAt: s.lastSeenAt,
        phones: [
          for (final p in phones) Phone(id: p.id, phone: p.phone, type: p.type),
        ],
      ),
      teams: [
        for (final t in teamRows)
          Team(
            id: t.id,
            name: t.name,
            typeName: t.typeName,
            teacherName: t.teacherName,
          ),
      ],
      pagesMemorized: pages,
      certificatesCount: certs.length,
      subjects: [
        for (final e in subjectBest.entries) (subject: e.key, result: e.value),
      ],
      certificates: certificateRows,
      testedJuz: tested.length,
      matnProgress: matnProgress,
      examResults: examResults,
      memorizations: memorizations,
      matnRecitationLog: matnRecitationLog,
    );
  }

  // ── Teams / teachers / content ─────────────────────────────────────────

  @override
  Future<List<AdminTeamRow>> teams() async {
    final rows = await _database.select(_database.teams).get();
    final links = await _database.select(_database.studentTeams).get();
    final counts = <int, int>{};
    for (final l in links) {
      counts[l.teamId] = (counts[l.teamId] ?? 0) + 1;
    }
    return [
      for (final t in rows)
        AdminTeamRow(
          id: t.id,
          name: t.name,
          typeName: t.typeName,
          teacherName: t.teacherName,
          studentsCount: counts[t.id] ?? 0,
        ),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<AdminTeamRow?> team(int teamId) async {
    return (await teams()).where((row) => row.id == teamId).firstOrNull;
  }

  @override
  Future<List<AdminTeacherRow>> teachers() async {
    final rows = await _database.select(_database.teams).get();
    final counts = <String, int>{};
    for (final t in rows) {
      if (t.teacherName.isEmpty) continue;
      counts[t.teacherName] = (counts[t.teacherName] ?? 0) + 1;
    }
    return [
      for (final e in counts.entries)
        AdminTeacherRow(name: e.key, teamsCount: e.value),
    ]..sort((a, b) => b.teamsCount.compareTo(a.teamsCount));
  }

  /// Every account that can be picked as a team teacher («أي حساب يصلح أن
  /// يكون معلمًا»): administration + teacher accounts + student accounts.
  /// Names are the local identity key (the trial has no separate account ids).
  @override
  Future<List<TeacherCandidate>> teacherCandidates() async {
    final out = <TeacherCandidate>[];
    final seen = <String>{};
    var nextUserId = 1;
    void add(String name, String role) {
      final n = name.trim();
      if (n.isEmpty || !seen.add(n)) return;
      final id = nextUserId++;
      out.add(
        TeacherCandidate(
          userId: id,
          name: n,
          // Keep the display name separate from the mosque-scoped username.
          username: mosqueScopedCode('frq', id),
          role: role,
        ),
      );
    }

    add('مدير المسجد', 'إدارة');
    final teamRows = await _database.select(_database.teams).get();
    for (final t in teamRows) {
      add(t.teacherName, 'معلم');
    }
    final students = await _database.select(_database.students).get();
    students.sort((a, b) => a.name.compareTo(b.name));
    for (final s in students) {
      add(s.name, 'طالب');
    }
    for (final account in _createdAccounts) {
      final isTeacher =
          account.isTeacher || _accountTeacherLinks.containsKey(account.id);
      if (!isTeacher) continue;
      final name = account.name.trim().isEmpty
          ? account.username.trim()
          : account.name.trim();
      if (name.isEmpty || !seen.add(name)) continue;
      out.add(
        TeacherCandidate(
          userId: account.id,
          name: name,
          username: account.username,
          role: 'معلم',
          teacherId: _accountTeacherLinks[account.id] ?? account.teacherId,
        ),
      );
    }
    return out;
  }

  @override
  Future<PagedResult<AdminUserRow>> usersPage({
    String? query,
    String filter = 'all',
    int page = 1,
    int pageSize = 30,
  }) async {
    final q = query?.trim() ?? '';
    final candidates = await teacherCandidates();
    final studentRows = await students();
    final rows = <AdminUserRow>[
      const AdminUserRow(
        id: 0,
        name: 'مدير المسجد',
        username: 'frq-admin',
        active: true,
        isAdmin: true,
        isSupervisor: true,
        isTeacher: false,
        isStudent: false,
      ),
      for (final c in candidates)
        if (c.role == 'معلم')
          AdminUserRow(
            id: c.userId,
            name: c.name,
            username: c.username,
            active: true,
            isAdmin: c.role == 'مدير',
            isSupervisor: c.role == 'مدير',
            isTeacher: c.role == 'معلم',
            isStudent: false,
            teacherId: c.teacherId,
          ),
      for (final s in studentRows)
        AdminUserRow(
          id: 100000 + s.id,
          name: s.name,
          username: s.barcode,
          active: s.active,
          isAdmin: false,
          isSupervisor: false,
          isTeacher: false,
          isStudent: true,
          studentId: s.id,
          teamNames: s.teamNames.isEmpty ? const [] : [s.teamNames],
        ),
      for (final account in _createdAccounts)
        AdminUserRow(
          id: account.id,
          name: account.name,
          username: account.username,
          active: account.active,
          isAdmin: account.isAdmin,
          isSupervisor:
              account.isSupervisor &&
              !_accountTeacherLinks.containsKey(account.id),
          isTeacher:
              account.isTeacher || _accountTeacherLinks.containsKey(account.id),
          isStudent: account.isStudent,
          studentId: account.studentId,
          teacherId: _accountTeacherLinks[account.id] ?? account.teacherId,
        ),
    ];
    var filtered = rows;
    if (filter == 'student') {
      filtered = rows.where((r) => r.isStudent).toList();
    } else if (filter == 'teacher') {
      filtered = rows.where((r) => r.isTeacher).toList();
    } else if (filter == 'supervisor') {
      filtered = rows.where((r) => r.isSupervisor).toList();
    }
    if (q.isNotEmpty) {
      final lower = q.toLowerCase();
      filtered = filtered
          .where(
            (r) =>
                r.name.toLowerCase().contains(lower) ||
                r.username.toLowerCase().contains(lower),
          )
          .toList();
    }
    final start = (page - 1) * pageSize;
    final end = start + pageSize > filtered.length
        ? filtered.length
        : start + pageSize;
    final items = start >= filtered.length
        ? <AdminUserRow>[]
        : filtered.sublist(start, end);
    return PagedResult(
      items: items,
      page: page,
      hasMore: end < filtered.length,
      total: filtered.length,
    );
  }

  @override
  Future<PagedResult<AdminUserRow>?> usersPageCached({
    String? query,
    String filter = 'all',
    int page = 1,
    int pageSize = 30,
  }) async {
    return null;
  }

  @override
  Future<AdminUserRow?> user(int userId) async {
    final page = await usersPage(pageSize: 1000);
    return page.items.where((row) => row.id == userId).firstOrNull;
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
    final row = AdminUserRow(
      id: ++_nextAccountId,
      name: name.trim(),
      username: username?.trim() ?? '',
      active: true,
      isAdmin: isAdmin,
      isSupervisor: !isAdmin && teacherId == null,
      isTeacher: teacherId != null,
      isStudent: studentId != null,
      studentId: studentId,
      teacherId: teacherId,
    );
    _createdAccounts.add(row);
    return row;
  }

  @override
  Future<void> resetUserPassword(int userId, {String? newPassword}) async {
    // Demo-only: the local fallback has no credentials to update.
  }

  @override
  Future<AdminUserPermissions> userPermissions(int userId) async {
    return const AdminUserPermissions(
      isAdmin: false,
      modules: {},
      abilities: {},
    );
  }

  @override
  Future<void> updateUserPermissions(
    int userId,
    AdminUserPermissions permissions,
  ) async {}

  @override
  Future<void> setUserAdmin(int userId, bool isAdmin) async {}

  @override
  Future<AdminTeacherDetail?> teacherDetail(int teacherId) async => null;

  @override
  Future<int> createTeacher(String name) async => ++_nextTeacherId;

  @override
  Future<void> linkTeacherToUser(int userId, int teacherId) async {
    _accountTeacherLinks[userId] = teacherId;
  }

  @override
  Future<void> deleteTeacher(int teacherId) async {
    // Demo data has no standalone teacher table; clearing the team names is
    // enough for the local fallback.
    await _database
        .update(_database.teams)
        .write(const db.TeamsCompanion(teacherName: Value('')));
  }

  @override
  Future<List<AdminContentItem>> teamTypes() async {
    final rows = await _database.select(_database.teamTypes).get();
    final teams = await _database.select(_database.teams).get();
    return [
      for (final r in rows)
        AdminContentItem(
          id: r.id,
          name: r.name,
          subtitle: r.note,
          teamTypeKind: 'custom',
          teamTypeTeamsCount: teams
              .where((team) => team.typeName == r.name)
              .length,
        ),
    ];
  }

  @override
  Future<List<AdminContentItem>> subjects() async {
    final rows = await _database.select(_database.subjects).get();
    final levelNames = {for (final l in _levels) l.id: l.name};
    return [
      for (final r in rows)
        () {
          final linked = _subjectLevel[r.id];
          final name = linked == null ? null : levelNames[linked];
          return AdminContentItem(
            id: r.id,
            name: r.name,
            subtitle: r.book,
            levelId: name == null ? null : linked,
            levelName: name,
          );
        }(),
    ];
  }

  // ── Levels (module `exams`) ─────────────────────────────────────────────

  @override
  Future<List<AdminLevel>> levels() async {
    final items = [
      for (final l in _levels)
        AdminLevel(
          id: l.id,
          name: l.name,
          order: l.order,
          note: l.note,
          subjectsCount: _subjectLevel.values.where((v) => v == l.id).length,
        ),
    ];
    items.sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });
    return items;
  }

  @override
  Future<void> addLevel(String name, {int? order, String? note}) async {
    final id = _nextLevelId++;
    for (final l in _levels) {
      if (l.id >= id) _nextLevelId = l.id + 1;
    }
    _levels.add(
      AdminLevel(id: id, name: name, order: order ?? 0, note: note),
    );
  }

  @override
  Future<void> updateLevel(
    int id,
    String name, {
    int? order,
    String? note,
  }) async {
    final index = _levels.indexWhere((l) => l.id == id);
    if (index == -1) return;
    final old = _levels[index];
    _levels[index] = AdminLevel(
      id: id,
      name: name,
      order: order ?? old.order,
      note: note,
      subjectsCount: old.subjectsCount,
    );
  }

  @override
  Future<void> deleteLevel(int id) async {
    _levels.removeWhere((l) => l.id == id);
    for (final key in _subjectLevel.keys.toList()) {
      if (_subjectLevel[key] == id) _subjectLevel[key] = null;
    }
  }

  @override
  Future<List<AdminContentItem>> distributables() async {
    final rows = await _database.select(_database.distributables).get();
    return [
      for (final r in rows)
        AdminContentItem(id: r.id, name: r.name, subtitle: r.note),
    ];
  }

  @override
  Future<List<AdminContentItem>> matns() async {
    final rows = await _database.select(_database.matns).get();
    return [
      for (final r in rows)
        AdminContentItem(
          id: r.id,
          name: r.name,
          subtitle: '${r.pointsPerVerse} نقطة/بيت · ${r.totalVerses} بيت',
        ),
    ];
  }

  // ── Change requests ─────────────────────────────────────────────────────

  @override
  Future<List<AdminChangeRequest>> changeRequests() async {
    final rows = await _database.select(_database.changeRequests).get();
    final students = await _database.select(_database.students).get();
    final nameById = {for (final s in students) s.id: s.name};
    final list = [
      for (final r in rows)
        AdminChangeRequest(
          id: r.id,
          studentId: r.studentId,
          studentName: nameById[r.studentId] ?? '#${r.studentId}',
          fieldLabel: _fieldLabel(r.field),
          requestedValue: r.requestedValue,
          currentValue: r.currentValue,
          status: r.status,
          createdAt: r.createdAt,
        ),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// Derived "audit" list of recent writes across record types (E13, trial).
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
    final out =
        <
          ({
            String model,
            String action,
            String description,
            DateTime when,
            int recordId,
          })
        >[];
    final students = await _database.select(_database.students).get();
    final nameById = {for (final s in students) s.id: s.name};

    for (final a in await _database.select(_database.attendances).get()) {
      if (a.arrivalTime == null) continue;
      out.add((
        model: 'Attendance',
        action: 'create',
        description: 'حضور ${nameById[a.studentId] ?? a.studentId}',
        when: a.arrivalTime!,
        recordId: a.id,
      ));
    }
    for (final m in await _database.select(_database.memorizations).get()) {
      out.add((
        model: 'Memorization',
        action: 'create',
        description:
            'حفظ ${nameById[m.studentId] ?? m.studentId} — صفحة ${m.page}',
        when: m.date,
        recordId: m.id,
      ));
    }
    for (final t in await _database.select(_database.transactions).get()) {
      out.add((
        model: 'Transaction',
        action: 'create',
        description:
            'معاملة ${nameById[t.studentId] ?? t.studentId} · ${t.pointsValue}',
        when: t.date,
        recordId: t.id,
      ));
    }
    out.sort((a, b) => b.when.compareTo(a.when));
    return out.take(limit).toList();
  }

  /// Reverts a record from the admin notifications feed (E19 undo).
  @override
  Future<bool> undoRecord(String model, int recordId) async {
    switch (model) {
      case 'Attendance':
        await (_database.delete(
          _database.attendances,
        )..where((t) => t.id.equals(recordId))).go();
      case 'Memorization':
        await (_database.delete(
          _database.memorizations,
        )..where((t) => t.id.equals(recordId))).go();
      case 'Transaction':
        await (_database.delete(
          _database.transactions,
        )..where((t) => t.id.equals(recordId))).go();
      default:
        return false;
    }
    return true;
  }

  /// Aggregated admin notifications: consecutive same-kind writes on the
  /// same day are collapsed into one entry (e.g. «تسجيل حضور لفلان و54 آخرين»).
  @override
  Future<List<AdminNotification>> notifications({int limit = 200}) async {
    final writes = await recentWrites(limit: limit);
    final aggregated = <AdminNotification>[];
    AdminNotification? current;
    for (final w in writes) {
      final day = _dateOnly(w.when);
      if (current == null || current.kind != w.model || current.day != day) {
        current = AdminNotification(
          id: '${w.model}-${day.millisecondsSinceEpoch}',
          kind: w.model,
          day: day,
          when: w.when,
          firstName: w.description,
          extraCount: 0,
          recordId: w.recordId,
        );
        aggregated.add(current);
      } else {
        current = AdminNotification(
          id: current.id,
          kind: current.kind,
          day: current.day,
          when: current.when,
          firstName: current.firstName,
          extraCount: current.extraCount + 1,
          recordId: current.recordId,
        );
        aggregated[aggregated.length - 1] = current;
      }
    }
    return aggregated;
  }

  Future<DateTime?> lastAdminNotifRead() async {
    final row = await (_database.select(
      _database.appMeta,
    )..where((t) => t.key.equals('notif_admin_last_read'))).getSingleOrNull();
    final raw = row?.value;
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  @override
  Future<void> markAdminNotifRead() async {
    final now = DateTime.now();
    final existing = await (_database.select(
      _database.appMeta,
    )..where((t) => t.key.equals('notif_admin_last_read'))).getSingleOrNull();
    if (existing == null) {
      await _database
          .into(_database.appMeta)
          .insert(
            db.AppMetaCompanion.insert(
              key: 'notif_admin_last_read',
              value: now.toIso8601String(),
            ),
          );
    } else {
      await (_database.update(_database.appMeta)
            ..where((t) => t.key.equals('notif_admin_last_read')))
          .write(db.AppMetaCompanion(value: Value(now.toIso8601String())));
    }
  }

  @override
  Future<int> unreadAdminNotifications() async {
    final items = await notifications();
    final lastRead = await lastAdminNotifRead();
    if (lastRead == null) return items.length;
    return items.where((n) => n.when.isAfter(lastRead)).length;
  }

  @override
  Future<void> resolveChangeRequest(int id, {required bool approve}) async {
    await (_database.update(
      _database.changeRequests,
    )..where((t) => t.id.equals(id))).write(
      db.ChangeRequestsCompanion(
        status: Value(approve ? 'approved' : 'rejected'),
        reviewedAt: Value(DateTime.now()),
      ),
    );
  }

  // ── Session attendance + recording ──────────────────────────────────────

  @override
  Future<List<AdminAttendanceRow>> sessionAttendance(int sessionId) async {
    final students = await _database.select(_database.students).get();
    final nameById = {for (final s in students) s.id: s.name};
    final att = await (_database.select(
      _database.attendances,
    )..where((t) => t.sessionId.equals(sessionId))).get();
    final session = await (_database.select(
      _database.sessions,
    )..where((t) => t.id.equals(sessionId))).getSingle();
    final s = Session(
      id: session.id,
      courseId: session.courseId,
      date: session.date,
      earlyPoints: session.earlyPoints,
      midPoints: session.midPoints,
      latePoints: session.latePoints,
      earlyUntil: session.earlyUntil,
      lateFrom: session.lateFrom,
      orderInCourse: session.orderInCourse,
    );
    final rows = [
      for (final a in att)
        if (a.arrivalTime != null)
          AdminAttendanceRow(
            studentId: a.studentId,
            name: nameById[a.studentId] ?? '#${a.studentId}',
            arrivalTime: a.arrivalTime,
            category: s.categoryFor(a.arrivalTime!),
          ),
    ]..sort((a, b) => (a.arrivalTime!).compareTo(b.arrivalTime!));
    return rows;
  }

  /// Full roster of a session (all students of its course), each with their
  /// status for this session (present with arrival time / absent).
  @override
  Future<List<AdminSessionMember>> sessionMembers(int sessionId) async {
    final session = await (_database.select(
      _database.sessions,
    )..where((t) => t.id.equals(sessionId))).getSingle();
    final courseSessions = await (_database.select(
      _database.sessions,
    )..where((t) => t.courseId.equals(session.courseId))).get();
    final courseSessionIds = courseSessions.map((s) => s.id).toList();
    final courseAtt = courseSessionIds.isEmpty
        ? const <db.Attendance>[]
        : await (_database.select(
            _database.attendances,
          )..where((t) => t.sessionId.isIn(courseSessionIds))).get();
    final rosterIds = courseAtt.map((a) => a.studentId).toSet().toList();
    final thisSession = await (_database.select(
      _database.attendances,
    )..where((t) => t.sessionId.equals(sessionId))).get();
    final arrivalById = {
      for (final a in thisSession) a.studentId: a.arrivalTime,
    };
    final students = rosterIds.isEmpty
        ? const <db.Student>[]
        : await (_database.select(
            _database.students,
          )..where((t) => t.id.isIn(rosterIds))).get();
    final domainSession = Session(
      id: session.id,
      courseId: session.courseId,
      date: session.date,
      earlyPoints: session.earlyPoints,
      midPoints: session.midPoints,
      latePoints: session.latePoints,
      earlyUntil: session.earlyUntil,
      lateFrom: session.lateFrom,
      orderInCourse: session.orderInCourse,
    );
    return [
      for (final s in students)
        AdminSessionMember(
          studentId: s.id,
          name: s.name,
          barcode: s.barcode,
          arrivalTime: arrivalById[s.id],
          category: arrivalById[s.id] == null
              ? AttendanceCategory.absent
              : domainSession.categoryFor(arrivalById[s.id]!),
        ),
    ]..sort((a, b) {
      if (a.present != b.present) return a.present ? -1 : 1;
      return a.name.compareTo(b.name);
    });
  }

  /// Composes the same payload shape as the API bundle from the local reads.
  @override
  Future<SessionBundle> sessionBundle(
    int sessionId, {
    String include = 'course',
  }) async {
    final session = await sessionRow(sessionId);
    final roster = await sessionMembers(sessionId);
    final attendance = await sessionAttendance(sessionId);
    final records = await sessionRecords(sessionId);
    final present = roster.where((member) => member.present).length;
    final derived = <int, ({int pages, int recitations, int tests})>{};
    for (final record in records) {
      final current =
          derived[record.studentId] ?? (pages: 0, recitations: 0, tests: 0);
      derived[record.studentId] = switch (record.kind) {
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
    final rosterWithStats = [
      for (final member in roster)
        AdminSessionMember(
          studentId: member.studentId,
          name: member.name,
          barcode: member.barcode,
          arrivalTime: member.arrivalTime,
          category: member.category,
          points: member.points,
          pages: member.pages ?? derived[member.studentId]?.pages,
          recitations:
              member.recitations ?? derived[member.studentId]?.recitations,
          tests: member.tests ?? derived[member.studentId]?.tests,
        ),
    ];
    final counts = SessionRecordCounts(
      memorization: records.where((r) => r.kind == 'memorization').length,
      matn: records.where((r) => r.kind == 'matn').length,
      transactions: records.where((r) => r.kind == 'transaction').length,
      memorizations: records.where((r) => r.kind == 'memorization').length,
      recitations: records.where((r) => r.kind == 'recitation').length,
      tajweed: records.where((r) => r.kind == 'tajweed').length,
      tests: records.where((r) => r.kind == 'test').length,
    );
    final summary = SessionSummary(
      sessionId: sessionId,
      present: present,
      absent: roster.length - present,
      total: roster.length,
      rosterSize: roster.length,
      absenteeIds: [
        for (final member in roster)
          if (!member.present) member.studentId,
      ],
      early: roster
          .where((member) => member.category == AttendanceCategory.early)
          .length,
      onTime: roster
          .where((member) => member.category == AttendanceCategory.onTime)
          .length,
      late: roster
          .where((member) => member.category == AttendanceCategory.late)
          .length,
      attendancePercent: roster.isEmpty
          ? null
          : (present / roster.length) * 100,
      records: counts,
      earlyPoints: session.earlyPoints,
      midPoints: session.midPoints,
      latePoints: session.latePoints,
      earlyUntil: session.earlyUntil,
      lateFrom: session.lateFrom,
    );
    return SessionBundle(
      session: session,
      summary: summary,
      roster: rosterWithStats,
      attendance: attendance,
      records: records,
      permissions: const SessionPermissions(attendance: true, records: true),
    );
  }

  /// Scans a barcode into a session.
  @override
  Future<AttendanceScanResult?> addAttendanceByBarcode(
    int sessionId,
    String barcode,
  ) async {
    final student = await (_database.select(
      _database.students,
    )..where((t) => t.barcode.equals(barcode.trim()))).getSingleOrNull();
    if (student == null) return null;
    final existing =
        await (_database.select(_database.attendances)..where(
              (t) =>
                  t.sessionId.equals(sessionId) &
                  t.studentId.equals(student.id),
            ))
            .getSingleOrNull();
    if (existing != null) {
      // Replace arrival time (default behavior on re-scan).
      await (_database.update(_database.attendances)
            ..where((t) => t.id.equals(existing.id)))
          .write(db.AttendancesCompanion(arrivalTime: Value(DateTime.now())));
    } else {
      await _database
          .into(_database.attendances)
          .insert(
            db.AttendancesCompanion.insert(
              id: Value(await _nextAttendanceId()),
              studentId: student.id,
              sessionId: sessionId,
              arrivalTime: Value(DateTime.now()),
            ),
          );
    }
    return AttendanceScanResult(
      studentId: student.id,
      name: student.name,
      created: existing == null,
    );
  }

  @override
  Future<void> addManualAttendance(
    int sessionId,
    int studentId, {
    DateTime? time,
  }) async {
    await _database
        .into(_database.attendances)
        .insert(
          db.AttendancesCompanion.insert(
            id: Value(await _nextAttendanceId()),
            studentId: studentId,
            sessionId: sessionId,
            arrivalTime: Value(time ?? DateTime.now()),
          ),
        );
  }

  /// Removes a student's attendance from a session (BR-701 undo path).
  @override
  Future<void> removeAttendance(int sessionId, int studentId) async {
    await (_database.delete(_database.attendances)..where(
          (t) => t.sessionId.equals(sessionId) & t.studentId.equals(studentId),
        ))
        .go();
  }

  /// Adjusts the recorded arrival time of an existing attendance row.
  @override
  Future<void> updateAttendanceTime(
    int sessionId,
    int studentId,
    DateTime time,
  ) async {
    final existing =
        await (_database.select(_database.attendances)..where(
              (t) =>
                  t.sessionId.equals(sessionId) & t.studentId.equals(studentId),
            ))
            .getSingleOrNull();
    if (existing == null) return;
    await (_database.update(_database.attendances)
          ..where((t) => t.id.equals(existing.id)))
        .write(db.AttendancesCompanion(arrivalTime: Value(time)));
  }

  /// Every record attached to one session (memorization · matn · transaction)
  /// for the E3 «سجلات الجلسة» section, newest first.
  @override
  Future<List<AdminSessionRecord>> sessionRecords(int sessionId) async {
    final session = await (_database.select(
      _database.sessions,
    )..where((t) => t.id.equals(sessionId))).getSingle();
    final students = await _database.select(_database.students).get();
    final nameById = {for (final s in students) s.id: s.name};

    final rows = <AdminSessionRecord>[];

    final mems = await (_database.select(
      _database.memorizations,
    )..where((t) => t.sessionId.equals(sessionId))).get();
    for (final m in mems) {
      final override = _recordOverrides['memorization:${m.id}'];
      rows.add(
        AdminSessionRecord(
          id: m.id,
          kind: 'memorization',
          studentId: m.studentId,
          studentName: nameById[m.studentId] ?? '#${m.studentId}',
          title: 'حفظ صفحة ${m.page} — ${quranSurahOf(m.page, m.partIndex)}',
          subtitle: 'تقييم ${m.rating} · المسمِّع: ${m.reciterName}',
          when: m.date,
          editable: AdminRecordEditable(
            rating: m.rating,
            reciterId: override?.reciterId,
            note: override?.note,
            page: m.page,
            date: m.date,
          ),
        ),
      );
    }

    final matnRecs = await (_database.select(
      _database.matnRecitations,
    )..where((t) => t.sessionId.equals(sessionId))).get();
    final matns = await _database.select(_database.matns).get();
    final matnById = {for (final m in matns) m.id: m.name};
    for (final r in matnRecs) {
      final override = _recordOverrides['matn:${r.id}'];
      rows.add(
        AdminSessionRecord(
          id: r.id,
          kind: 'matn',
          studentId: r.studentId,
          studentName: nameById[r.studentId] ?? '#${r.studentId}',
          title: '${matnById[r.matnId] ?? 'متن'} — البيت الأخير ${r.lastVerse}',
          subtitle: 'المعلم: ${r.teacherName}',
          when: session.date,
          editable: AdminRecordEditable(
            lastVerse: r.lastVerse,
            teacherId: override?.teacherId,
            matnId: r.matnId,
          ),
        ),
      );
    }

    final txs = await (_database.select(
      _database.transactions,
    )..where((t) => t.sessionId.equals(sessionId))).get();
    for (final t in txs) {
      final type = TransactionType.fromValue(t.type);
      rows.add(
        AdminSessionRecord(
          id: t.id,
          kind: 'transaction',
          studentId: t.studentId,
          studentName: nameById[t.studentId] ?? '#${t.studentId}',
          title: '${type.arabic} · ${t.pointsValue.abs()} نقطة',
          subtitle: (t.description == null || t.description!.isEmpty)
              ? 'بدون وصف'
              : t.description!,
          when: t.date,
          transactionType: type,
          pointsValue: t.pointsValue,
          editable: AdminRecordEditable(
            transactionType: type,
            pointsValue: t.pointsValue,
            description: t.description,
            date: t.date,
          ),
        ),
      );
    }

    rows.sort((a, b) => b.when.compareTo(a.when));
    return rows;
  }

  /// Sends an in-app absence notice to each selected student (E3).
  /// Returns the number of notices inserted.
  @override
  Future<int> sendAbsenceNotices({
    required int sessionId,
    required List<int> studentIds,
  }) async {
    if (studentIds.isEmpty) return 0;
    final session = await (_database.select(
      _database.sessions,
    )..where((t) => t.id.equals(sessionId))).getSingle();
    final course = await (_database.select(
      _database.courses,
    )..where((t) => t.id.equals(session.courseId))).getSingle();
    final existing = await _database.select(_database.studentNotices).get();
    var id = existing.isEmpty
        ? 1
        : existing.map((r) => r.id).reduce((a, b) => a > b ? a : b) + 1;
    final now = DateTime.now();
    final dateLabel = '${now.day}/${now.month}/${now.year}';
    await _database.batch((b) {
      for (final studentId in studentIds) {
        b.insert(
          _database.studentNotices,
          db.StudentNoticesCompanion.insert(
            id: Value(id++),
            studentId: studentId,
            kind: 'absence',
            title: 'غياب عن الجلسة',
            body:
                'لم يُسجَّل حضورك في جلسة #${session.orderInCourse} '
                '— ${course.name} ($dateLabel)',
            date: now,
          ),
        );
      }
    });
    return studentIds.length;
  }

  // ── Messages ────────────────────────────────────────────────────────────

  /// The local fallback has no message generator; ready-to-send rows come from
  /// the backend (`GET /messages/...`), so the local mode returns none.
  @override
  Future<List<AdminMessageRow>> sessionMessages(int sessionId) async =>
      const [];

  @override
  Future<List<AdminMessageRow>> courseMessages(
    int courseId, {
    int minRecords = 0,
  }) async => const [];

  /// The local demo has no aggregate preview endpoint, so builders fall back
  /// to reading the local database student by student.
  @override
  Future<Map<String, dynamic>?> messagePreview(
    Map<String, dynamic> payload,
  ) async => null;

  /// Deletes sessions together with every record attached to them and keeps
  /// an opaque snapshot so the UI can offer a full undo (E2/E3).
  @override
  Future<Object> deleteSessionsWithRecords(List<int> sessionIds) async {
    if (sessionIds.isEmpty) return const _DeletedSessions.empty();
    final sessions = await (_database.select(
      _database.sessions,
    )..where((t) => t.id.isIn(sessionIds))).get();
    final attendances = await (_database.select(
      _database.attendances,
    )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final memorizations = await (_database.select(
      _database.memorizations,
    )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final transactions = await (_database.select(
      _database.transactions,
    )..where((t) => t.sessionId.isIn(sessionIds))).get();
    final matnRecitations = await (_database.select(
      _database.matnRecitations,
    )..where((t) => t.sessionId.isIn(sessionIds))).get();

    await (_database.delete(
      _database.attendances,
    )..where((t) => t.sessionId.isIn(sessionIds))).go();
    await (_database.delete(
      _database.memorizations,
    )..where((t) => t.sessionId.isIn(sessionIds))).go();
    await (_database.delete(
      _database.transactions,
    )..where((t) => t.sessionId.isIn(sessionIds))).go();
    await (_database.delete(
      _database.matnRecitations,
    )..where((t) => t.sessionId.isIn(sessionIds))).go();
    await (_database.delete(
      _database.sessions,
    )..where((t) => t.id.isIn(sessionIds))).go();

    return _DeletedSessions(
      sessions: sessions,
      attendances: attendances,
      memorizations: memorizations,
      transactions: transactions,
      matnRecitations: matnRecitations,
    );
  }

  /// Restores everything captured by [deleteSessionsWithRecords].
  @override
  Future<void> restoreSessions(Object snapshot) async {
    if (snapshot is! _DeletedSessions) return;
    await _database.batch((b) {
      for (final s in snapshot.sessions) {
        b.insert(
          _database.sessions,
          s.toCompanion(true),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final r in snapshot.attendances) {
        b.insert(
          _database.attendances,
          r.toCompanion(true),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final r in snapshot.memorizations) {
        b.insert(
          _database.memorizations,
          r.toCompanion(true),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final r in snapshot.transactions) {
        b.insert(
          _database.transactions,
          r.toCompanion(true),
          mode: InsertMode.insertOrReplace,
        );
      }
      for (final r in snapshot.matnRecitations) {
        b.insert(
          _database.matnRecitations,
          r.toCompanion(true),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  @override
  Future<void> addMemorization({
    required int studentId,
    required int sessionId,
    required List<QuranUnit> units,
    required int rating,
    required int reciterId,
  }) async {
    final reciterName = 'معلم #$reciterId';
    for (final unit in units) {
      await _database
          .into(_database.memorizations)
          .insert(
            db.MemorizationsCompanion.insert(
              id: Value(await _nextId(await _countMems())),
              studentId: studentId,
              sessionId: sessionId,
              page: unit.page,
              partIndex: Value(unit.partIndex),
              parts: Value(quranPageParts(unit.page)),
              surah: Value(unit.surah),
              rating: rating,
              reciterName: Value(reciterName),
              date: DateTime.now(),
            ),
          );
    }
  }

  @override
  Future<void> addTransaction({
    required int studentId,
    required int sessionId,
    required String type,
    required int value,
    String? description,
  }) async {
    await _database
        .into(_database.transactions)
        .insert(
          db.TransactionsCompanion.insert(
            id: Value(await _nextId(await _countTx())),
            studentId: studentId,
            sessionId: sessionId,
            type: type,
            pointsValue: value,
            date: DateTime.now(),
            description: Value(description),
          ),
        );
  }

  @override
  Future<void> addMatnRecitation({
    required int studentId,
    required int matnId,
    required int sessionId,
    required int lastVerse,
    required int teacherId,
  }) async {
    await _database
        .into(_database.matnRecitations)
        .insert(
          db.MatnRecitationsCompanion.insert(
            id: Value(await _nextId(await _countMatnRecs())),
            studentId: studentId,
            matnId: matnId,
            lastVerse: lastVerse,
            teacherName: Value('معلم #$teacherId'),
            sessionId: sessionId,
          ),
        );
  }

  // ── Session record edit / delete ────────────────────────────────────────

  static String _overrideKey(String kind, int id) => '$kind:$id';

  void _mergeOverride(
    String kind,
    int id, {
    String? note,
    int? reciterId,
    int? teacherId,
  }) {
    final key = _overrideKey(kind, id);
    final prev = _recordOverrides[key];
    _recordOverrides[key] = (
      note: note ?? prev?.note,
      reciterId: reciterId ?? prev?.reciterId,
      teacherId: teacherId ?? prev?.teacherId,
    );
  }

  @override
  Future<void> updateMemorization(
    int id, {
    int? rating,
    int? reciterId,
    String? note,
    DateTime? date,
  }) async {
    final existing =
        await (_database.select(
          _database.memorizations,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (existing != null &&
        (rating != null || reciterId != null || date != null)) {
      await (_database.update(_database.memorizations)
            ..where((t) => t.id.equals(id)))
          .write(
            db.MemorizationsCompanion(
              rating: rating == null ? const Value.absent() : Value(rating),
              date: date == null ? const Value.absent() : Value(date),
              reciterName: reciterId == null
                  ? const Value.absent()
                  : Value('معلم #$reciterId'),
            ),
          );
    }
    _mergeOverride(
      'memorization',
      id,
      note: note,
      reciterId: reciterId,
    );
  }

  @override
  Future<void> deleteMemorization(int id) async {
    await (_database.delete(
      _database.memorizations,
    )..where((t) => t.id.equals(id))).go();
    _recordOverrides.remove(_overrideKey('memorization', id));
  }

  @override
  Future<void> updateRecitation(
    int id, {
    int? reciterId,
    String? note,
    DateTime? date,
  }) async {
    _mergeOverride('recitation', id, note: note, reciterId: reciterId);
  }

  @override
  Future<void> deleteRecitation(int id) async {
    _recordOverrides.remove(_overrideKey('recitation', id));
  }

  @override
  Future<void> updateMatnRecitation(
    int id, {
    int? lastVerse,
    int? teacherId,
  }) async {
    final existing =
        await (_database.select(
          _database.matnRecitations,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (existing != null && (lastVerse != null || teacherId != null)) {
      await (_database.update(_database.matnRecitations)
            ..where((t) => t.id.equals(id)))
          .write(
            db.MatnRecitationsCompanion(
              lastVerse: lastVerse == null
                  ? const Value.absent()
                  : Value(lastVerse),
              teacherName: teacherId == null
                  ? const Value.absent()
                  : Value('معلم #$teacherId'),
            ),
          );
    }
    _mergeOverride('matn', id, teacherId: teacherId);
  }

  @override
  Future<void> deleteMatnRecitation(int id) async {
    await (_database.delete(
      _database.matnRecitations,
    )..where((t) => t.id.equals(id))).go();
    _recordOverrides.remove(_overrideKey('matn', id));
  }

  @override
  Future<void> updateTransaction(
    int id, {
    String? type,
    int? pointsValue,
    String? description,
    DateTime? date,
  }) async {
    final existing =
        await (_database.select(
          _database.transactions,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (existing == null) return;
    await (_database.update(_database.transactions)
          ..where((t) => t.id.equals(id)))
        .write(
          db.TransactionsCompanion(
            type: type == null ? const Value.absent() : Value(type),
            pointsValue: pointsValue == null
                ? const Value.absent()
                : Value(pointsValue),
            description: description == null
                ? const Value.absent()
                : Value(description),
            date: date == null ? const Value.absent() : Value(date),
          ),
        );
  }

  @override
  Future<void> deleteTransaction(int id) async {
    await (_database.delete(
      _database.transactions,
    )..where((t) => t.id.equals(id))).go();
    _recordOverrides.remove(_overrideKey('transaction', id));
  }

  @override
  Future<int> addSession(int courseId, DateTime date) async {
    final existing = await (_database.select(
      _database.sessions,
    )..where((t) => t.courseId.equals(courseId))).get();
    final order = existing.isEmpty
        ? 1
        : existing.map((s) => s.orderInCourse).reduce((a, b) => a > b ? a : b) +
              1;
    // Id must be unique across the whole table (a new course may share the
    // same session count as another one, and deleted sessions leave gaps →
    // always use max(id) + 1).
    final all = await _database.select(_database.sessions).get();
    final id = all.isEmpty
        ? 100
        : all.map((r) => r.id).reduce((a, b) => a > b ? a : b) + 1;
    await _database
        .into(_database.sessions)
        .insert(
          db.SessionsCompanion.insert(
            id: Value(id),
            courseId: courseId,
            date: date,
            orderInCourse: Value(order),
          ),
        );
    return id;
  }

  /// Updates a session's thresholds/point values (BR-402: per session).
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
    await (_database.update(
      _database.sessions,
    )..where((t) => t.id.equals(sessionId))).write(
      db.SessionsCompanion(
        earlyPoints: Value(earlyPoints),
        midPoints: Value(midPoints),
        latePoints: Value(latePoints),
        earlyUntil: Value(earlyUntil),
        lateFrom: Value(lateFrom),
        date: date == null ? const Value.absent() : Value(date),
      ),
    );
  }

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
    final existing = await _database.select(_database.courses).get();
    final id = await _nextId(existing.length, base: 1);
    await _database
        .into(_database.courses)
        .insert(
          db.CoursesCompanion.insert(
            id: Value(id),
            name: name,
            startDate: start,
            endDate: end,
            goodPoints: Value(goodPoints),
            veryGoodPoints: Value(veryGoodPoints),
            excellentPoints: Value(excellentPoints),
            certificatePoints: Value(certificatePoints),
          ),
        );
    return id;
  }

  /// Updates a course's identity, dates and criteria (E2 edit).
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
    await (_database.update(
      _database.courses,
    )..where((t) => t.id.equals(id))).write(
      db.CoursesCompanion(
        name: Value(name),
        startDate: Value(startDate),
        endDate: Value(endDate),
        goodPoints: Value(goodPoints),
        veryGoodPoints: Value(veryGoodPoints),
        excellentPoints: Value(excellentPoints),
        certificatePoints: Value(certificatePoints),
      ),
    );
  }

  /// Deletes a course with everything attached to it (sessions + their
  /// records, exams + submissions, certificates). Teams are not course-bound.
  @override
  Future<void> deleteCourse(int courseId) async {
    final sessions = await (_database.select(
      _database.sessions,
    )..where((t) => t.courseId.equals(courseId))).get();
    final sessionIds = sessions.map((s) => s.id).toList();
    if (sessionIds.isNotEmpty) {
      await (_database.delete(
        _database.attendances,
      )..where((t) => t.sessionId.isIn(sessionIds))).go();
      await (_database.delete(
        _database.memorizations,
      )..where((t) => t.sessionId.isIn(sessionIds))).go();
      await (_database.delete(
        _database.transactions,
      )..where((t) => t.sessionId.isIn(sessionIds))).go();
      await (_database.delete(
        _database.matnRecitations,
      )..where((t) => t.sessionId.isIn(sessionIds))).go();
      await (_database.delete(
        _database.sessions,
      )..where((t) => t.id.isIn(sessionIds))).go();
    }
    final exams = await (_database.select(
      _database.exams,
    )..where((t) => t.courseId.equals(courseId))).get();
    final examIds = exams.map((e) => e.id).toList();
    if (examIds.isNotEmpty) {
      await (_database.delete(
        _database.examSubmissions,
      )..where((t) => t.examId.isIn(examIds))).go();
      await (_database.delete(
        _database.exams,
      )..where((t) => t.id.isIn(examIds))).go();
    }
    await (_database.delete(
      _database.certificates,
    )..where((t) => t.courseId.equals(courseId))).go();
    await (_database.delete(
      _database.courses,
    )..where((t) => t.id.equals(courseId))).go();
  }

  @override
  Future<int> addStudent({
    required String name,
    String? fatherName,
    int? yearOfBirth,
    int? teamId,
    String? phone,
  }) async {
    final existing = await _database.select(_database.students).get();
    final id = await _nextId(existing.length, base: 1000);
    final mosqueInfo = await mosque();
    await _database
        .into(_database.students)
        .insert(
          db.StudentsCompanion.insert(
            id: Value(id),
            name: name,
            fatherName: Value(fatherName),
            yearOfBirth: Value(yearOfBirth),
            // BR-624/625/707: both the account username and the barcode carry
            // the mosque code as their only prefix.
            barcode: mosqueScopedCode(mosqueInfo.code, id),
          ),
        );
    if (teamId != null) {
      await _linkStudentToTeam(id, teamId);
    }
    if (phone != null && phone.trim().isNotEmpty) {
      final phones = await _database.select(_database.phones).get();
      await _database
          .into(_database.phones)
          .insert(
            db.PhonesCompanion.insert(
              id: Value(10000 + phones.length),
              studentId: id,
              phone: phone.trim(),
              type: 'parent',
            ),
          );
    }
    return id;
  }

  Future<void> _linkStudentToTeam(int studentId, int teamId) async {
    final existing =
        await (_database.select(_database.studentTeams)..where(
              (t) => t.studentId.equals(studentId) & t.teamId.equals(teamId),
            ))
            .getSingleOrNull();
    if (existing != null) return;
    final links = await _database.select(_database.studentTeams).get();
    await _database
        .into(_database.studentTeams)
        .insert(
          db.StudentTeamsCompanion.insert(
            id: Value(20000 + links.length),
            studentId: studentId,
            teamId: teamId,
            date: Value(DateTime.now()),
          ),
        );
  }

  /// Direct admin edit (bypasses change requests).
  @override
  Future<void> updateStudent(
    int studentId, {
    required String name,
    String? fatherName,
    int? yearOfBirth,
  }) async {
    await (_database.update(
      _database.students,
    )..where((t) => t.id.equals(studentId))).write(
      db.StudentsCompanion(
        name: Value(name),
        fatherName: Value(fatherName),
        yearOfBirth: Value(yearOfBirth),
      ),
    );
  }

  @override
  Future<void> deleteStudent(int studentId) async {
    // Mirrors `DELETE /students/{id}`: deactivate, keep the records.
    await (_database.update(_database.students)
          ..where((t) => t.id.equals(studentId)))
        .write(const db.StudentsCompanion(active: Value(false)));
  }

  @override
  Future<void> activateStudent(int studentId) async {
    await (_database.update(_database.students)
          ..where((t) => t.id.equals(studentId)))
        .write(const db.StudentsCompanion(active: Value(true)));
  }

  @override
  Future<AdminBulkStudentResult> bulkSetStudentsActive(
    List<int> studentIds,
    bool active,
  ) async {
    final ids = {
      for (final id in studentIds)
        if (id > 0) id,
    };
    if (ids.isEmpty) return const AdminBulkStudentResult(updated: 0);
    final rows = await (_database.select(
      _database.students,
    )..where((t) => t.id.isIn(ids))).get();
    final found = {for (final row in rows) row.id};
    for (final id in found) {
      await (_database.update(_database.students)
            ..where((t) => t.id.equals(id)))
          .write(db.StudentsCompanion(active: Value(active)));
    }
    return AdminBulkStudentResult(
      updated: found.length,
      skipped: [
        for (final id in ids)
          if (!found.contains(id)) AdminBulkSkip(id: id, reason: 'forbidden'),
      ],
    );
  }

  @override
  Future<AdminBulkStudentResult> bulkAddStudentsToTeam(
    int teamId,
    List<int> studentIds,
  ) => _bulkTeamMembership(teamId, studentIds, add: true);

  @override
  Future<AdminBulkStudentResult> bulkRemoveStudentsFromTeam(
    int teamId,
    List<int> studentIds,
  ) => _bulkTeamMembership(teamId, studentIds, add: false);

  Future<AdminBulkStudentResult> _bulkTeamMembership(
    int teamId,
    List<int> studentIds, {
    required bool add,
  }) async {
    final ids = {
      for (final id in studentIds)
        if (id > 0) id,
    };
    if (ids.isEmpty) return const AdminBulkStudentResult(updated: 0);
    final team = await (_database.select(
      _database.teams,
    )..where((t) => t.id.equals(teamId))).getSingleOrNull();
    if (team == null) {
      return AdminBulkStudentResult(
        updated: 0,
        skipped: [
          for (final id in ids) AdminBulkSkip(id: id, reason: 'forbidden'),
        ],
      );
    }
    final rows = await (_database.select(
      _database.students,
    )..where((t) => t.id.isIn(ids))).get();
    final found = {for (final row in rows) row.id};
    if (add) {
      for (final id in found) {
        await _linkStudentToTeam(id, teamId);
      }
    } else {
      await (_database.delete(
        _database.studentTeams,
      )..where((t) => t.teamId.equals(teamId) & t.studentId.isIn(found))).go();
    }
    return AdminBulkStudentResult(
      updated: found.length,
      skipped: [
        for (final id in ids)
          if (!found.contains(id)) AdminBulkSkip(id: id, reason: 'forbidden'),
      ],
    );
  }

  @override
  Future<void> addPhone(int studentId, String phone, String type) async {
    final rows = await _database.select(_database.phones).get();
    await _database
        .into(_database.phones)
        .insert(
          db.PhonesCompanion.insert(
            id: Value(10000 + rows.length),
            studentId: studentId,
            phone: phone,
            type: type,
          ),
        );
  }

  @override
  Future<void> updatePhone(
    int phoneId, {
    required String phone,
    required String type,
  }) async {
    await (_database.update(_database.phones)
          ..where((t) => t.id.equals(phoneId)))
        .write(db.PhonesCompanion(phone: Value(phone), type: Value(type)));
  }

  @override
  Future<void> removePhone(int phoneId) async {
    await (_database.delete(
      _database.phones,
    )..where((t) => t.id.equals(phoneId))).go();
  }

  /// Members of a team (E8 preview + bulk management).
  @override
  Future<List<AdminStudentRow>> teamStudents(int teamId) async {
    final links = await (_database.select(
      _database.studentTeams,
    )..where((t) => t.teamId.equals(teamId))).get();
    if (links.isEmpty) return const [];
    final ids = links.map((l) => l.studentId).toList();
    final rows = await (_database.select(
      _database.students,
    )..where((t) => t.id.isIn(ids))).get();
    final teamNames = await _teamNamesByStudent();
    final teamIdMap = await _teamIdsByStudent();
    return [
      for (final s in rows)
        AdminStudentRow(
          id: s.id,
          name: s.name,
          teamNames: (teamNames[s.id] ?? const <String>[]).join(' · '),
          barcode: s.barcode,
          yearOfBirth: s.yearOfBirth,
          active: s.active,
          teamList: teamNames[s.id] ?? const [],
          teamIds: teamIdMap[s.id] ?? const [],
        ),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<List<int>> teamStudentIds(int teamId) async {
    final links = await (_database.select(
      _database.studentTeams,
    )..where((t) => t.teamId.equals(teamId))).get();
    return {for (final link in links) link.studentId}.toList();
  }

  @override
  Future<List<AdminStudentRow>> studentsByTeamIds(
    List<int> teamIds, {
    int pageSize = 200,
  }) async {
    final unique = {
      for (final id in teamIds)
        if (id > 0) id,
    };
    if (unique.isEmpty) return const [];
    final links = await (_database.select(
      _database.studentTeams,
    )..where((t) => t.teamId.isIn(unique))).get();
    final ids = links.map((link) => link.studentId).toSet();
    if (ids.isEmpty) return const [];
    final rows = await (_database.select(
      _database.students,
    )..where((t) => t.id.isIn(ids))).get();
    final teamNames = await _teamNamesByStudent();
    final teamIdMap = await _teamIdsByStudent();
    return [
      for (final s in rows)
        AdminStudentRow(
          id: s.id,
          name: s.name,
          teamNames: (teamNames[s.id] ?? const <String>[]).join(' · '),
          barcode: s.barcode,
          yearOfBirth: s.yearOfBirth,
          active: s.active,
          teamList: teamNames[s.id] ?? const [],
          teamIds: teamIdMap[s.id] ?? const [],
        ),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<void> addStudentsToTeam(int teamId, List<int> studentIds) async {
    for (final id in studentIds) {
      await _linkStudentToTeam(id, teamId);
    }
  }

  @override
  Future<void> removeStudentsFromTeam(int teamId, List<int> studentIds) async {
    await (_database.delete(
          _database.studentTeams,
        )..where((t) => t.teamId.equals(teamId) & t.studentId.isIn(studentIds)))
        .go();
  }

  @override
  Future<int> addTeam({
    required String name,
    int? teamTypeId,
    String typeName = '',
    String teacherName = '',
  }) async {
    final existing = await _database.select(_database.teams).get();
    var resolvedTypeName = typeName;
    if (resolvedTypeName.isEmpty && teamTypeId != null) {
      final types = await _database.select(_database.teamTypes).get();
      resolvedTypeName =
          types
              .where((t) => t.id == teamTypeId)
              .map((t) => t.name)
              .firstOrNull ??
          '';
    }
    final id = await _nextId(existing.length, base: 100);
    await _database
        .into(_database.teams)
        .insert(
          db.TeamsCompanion.insert(
            id: Value(id),
            name: name,
            typeName: resolvedTypeName,
            teacherName: Value(teacherName),
          ),
        );
    return id;
  }

  @override
  Future<void> updateTeam(int teamId, {String? name, int? teamTypeId}) async {
    String? resolvedTypeName;
    if (teamTypeId != null) {
      final types = await (_database.select(
        _database.teamTypes,
      )..where((t) => t.id.equals(teamTypeId))).get();
      resolvedTypeName = types.isEmpty ? null : types.first.name;
    }
    await (_database.update(
      _database.teams,
    )..where((t) => t.id.equals(teamId))).write(
      db.TeamsCompanion(
        name: name == null || name.trim().isEmpty
            ? const Value.absent()
            : Value(name.trim()),
        typeName: resolvedTypeName == null
            ? const Value.absent()
            : Value(resolvedTypeName),
      ),
    );
  }

  @override
  Future<void> deleteTeam(int teamId) async {
    await (_database.delete(
      _database.studentTeams,
    )..where((t) => t.teamId.equals(teamId))).go();
    await (_database.delete(
      _database.teams,
    )..where((t) => t.id.equals(teamId))).go();
  }

  @override
  Future<void> addTeamType(
    String name, {
    TeamTypePermissions permissions = const TeamTypePermissions.none(),
  }) async {
    final existing = await _database.select(_database.teamTypes).get();
    await _database
        .into(_database.teamTypes)
        .insert(
          db.TeamTypesCompanion.insert(
            id: Value(await _nextId(existing.length, base: 1)),
            name: name,
          ),
        );
  }

  @override
  Future<void> updateTeamType(
    int id, {
    String? name,
    TeamTypePermissions? permissions,
  }) async {
    if (name == null || name.trim().isEmpty) return;
    await (_database.update(_database.teamTypes)..where((t) => t.id.equals(id)))
        .write(db.TeamTypesCompanion(name: Value(name.trim())));
  }

  /// Deletes a team type (BR-601: admin-managed). Fails silently when the
  /// type is still used by teams.
  @override
  Future<void> deleteTeamType(int id) async {
    await (_database.delete(
      _database.teamTypes,
    )..where((t) => t.id.equals(id))).go();
  }

  /// Teams taught by a teacher (matched by teacher name on the team row).
  @override
  Future<List<AdminTeamRow>> teacherTeams(String teacherName) async {
    final rows = await (_database.select(
      _database.teams,
    )..where((t) => t.teacherName.equals(teacherName))).get();
    final links = await _database.select(_database.studentTeams).get();
    final counts = <int, int>{};
    for (final l in links) {
      counts[l.teamId] = (counts[l.teamId] ?? 0) + 1;
    }
    return [
      for (final t in rows)
        AdminTeamRow(
          id: t.id,
          name: t.name,
          typeName: t.typeName,
          teacherName: t.teacherName,
          studentsCount: counts[t.id] ?? 0,
        ),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Assigns (or replaces) the teacher of a team.
  @override
  Future<void> setTeamTeacher(int teamId, String teacherName) async {
    await (_database.update(_database.teams)..where((t) => t.id.equals(teamId)))
        .write(db.TeamsCompanion(teacherName: Value(teacherName)));
  }

  @override
  Future<void> setTeamTeacherById(int teamId, int userId) async {
    final candidates = await teacherCandidates();
    final candidate = candidates.where((c) => c.userId == userId).firstOrNull;
    if (candidate == null) {
      throw StateError('TEACHER_NOT_FOUND');
    }
    await setTeamTeacher(teamId, candidate.name);
  }

  /// Removes the teacher from a team (teacher left the team).
  @override
  Future<void> removeTeamTeacher(int teamId) async {
    await (_database.update(_database.teams)..where((t) => t.id.equals(teamId)))
        .write(const db.TeamsCompanion(teacherName: Value('')));
  }

  @override
  Future<void> addSubject(String name, String? book, {int? levelId}) async {
    final existing = await _database.select(_database.subjects).get();
    final id = await _nextId(existing.length, base: 1);
    await _database
        .into(_database.subjects)
        .insert(
          db.SubjectsCompanion.insert(
            id: Value(id),
            name: name,
            book: Value(book),
          ),
        );
    if (levelId != null) _subjectLevel[id] = levelId;
  }

  @override
  Future<void> addDistributable(String name, String? note) async {
    final existing = await _database.select(_database.distributables).get();
    await _database
        .into(_database.distributables)
        .insert(
          db.DistributablesCompanion.insert(
            id: Value(await _nextId(existing.length, base: 1)),
            name: name,
            note: Value(note),
          ),
        );
  }

  @override
  Future<void> updateMatn(
    int id,
    String name,
    int pointsPerVerse,
    int totalVerses,
  ) async {
    await (_database.update(
      _database.matns,
    )..where((t) => t.id.equals(id))).write(
      db.MatnsCompanion(
        name: Value(name),
        pointsPerVerse: Value(pointsPerVerse),
        totalVerses: Value(totalVerses),
      ),
    );
  }

  @override
  Future<void> deleteMatn(int id) async {
    await (_database.delete(
      _database.matns,
    )..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<void> updateSubject(
    int id,
    String name,
    String? book, {
    int? levelId,
  }) async {
    await (_database.update(_database.subjects)..where((t) => t.id.equals(id)))
        .write(db.SubjectsCompanion(name: Value(name), book: Value(book)));
    if (levelId == null) {
      _subjectLevel[id] = null;
    } else {
      _subjectLevel[id] = levelId;
    }
  }

  @override
  Future<void> deleteSubject(int id) async {
    await (_database.delete(
      _database.subjects,
    )..where((t) => t.id.equals(id))).go();
    _subjectLevel.remove(id);
  }

  @override
  Future<void> updateDistributable(int id, String name, String? note) async {
    await (_database.update(
      _database.distributables,
    )..where((t) => t.id.equals(id))).write(
      db.DistributablesCompanion(name: Value(name), note: Value(note)),
    );
  }

  @override
  Future<void> deleteDistributable(int id) async {
    await (_database.delete(
      _database.distributables,
    )..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<void> addMatn(String name, int pointsPerVerse, int totalVerses) async {
    final existing = await _database.select(_database.matns).get();
    await _database
        .into(_database.matns)
        .insert(
          db.MatnsCompanion.insert(
            id: Value(await _nextId(existing.length, base: 100)),
            name: name,
            pointsPerVerse: pointsPerVerse,
            totalVerses: totalVerses,
          ),
        );
  }

  /// Per-course records for a single student (E7 course switcher).
  @override
  Future<List<({int courseId, String course, int points})>>
  studentCourseRecords(int studentId) async {
    final courses = await _database.select(_database.courses).get();
    final result = <({int courseId, String course, int points})>[];
    for (final c in courses) {
      final sessions = await (_database.select(
        _database.sessions,
      )..where((t) => t.courseId.equals(c.id))).get();
      if (sessions.isEmpty) continue;
      final sessionIds = sessions.map((s) => s.id).toList();
      final attendance =
          await (_database.select(_database.attendances)..where(
                (t) =>
                    t.studentId.equals(studentId) &
                    t.sessionId.isIn(sessionIds),
              ))
              .get();
      final mems =
          await (_database.select(_database.memorizations)..where(
                (t) =>
                    t.studentId.equals(studentId) &
                    t.sessionId.isIn(sessionIds),
              ))
              .get();
      final txs =
          await (_database.select(_database.transactions)..where(
                (t) =>
                    t.studentId.equals(studentId) &
                    t.sessionId.isIn(sessionIds),
              ))
              .get();
      final hasRecords =
          attendance.isNotEmpty || mems.isNotEmpty || txs.isNotEmpty;
      if (!hasRecords) continue;
      final points = await _studentPoints(
        studentId,
        course: _mapCourse(c),
        sessionIds: sessionIds,
      );
      result.add((courseId: c.id, course: c.name, points: points));
    }
    return result;
  }

  @override
  Future<List<AdminContentItem>> courseExams(int courseId) async {
    final rows = await (_database.select(
      _database.exams,
    )..where((t) => t.courseId.equals(courseId))).get();
    return [
      for (final e in rows)
        AdminContentItem(
          id: e.id,
          name: e.subjectName,
          subtitle:
              '${formatDate(e.date)} · ${_examTypeLabel(e.type)} · ${e.maxMark} درجة · ${e.points} نقطة',
        ),
    ];
  }

  // ── Quran certificates (course page / E7) ───────────────────────────────

  /// Certificates granted within one course, newest first.
  @override
  Future<List<AdminCertificateRow>> courseCertificates(int courseId) async {
    final rows = await (_database.select(
      _database.certificates,
    )..where((t) => t.courseId.equals(courseId))).get();
    if (rows.isEmpty) return const [];
    final students = await _database.select(_database.students).get();
    final nameById = {for (final s in students) s.id: s.name};
    return [
      for (final c in rows)
        AdminCertificateRow(
          id: c.id,
          studentId: c.studentId,
          studentName: nameById[c.studentId] ?? '#${c.studentId}',
          courseId: c.courseId,
          startJuz: c.startJuz,
          endJuz: c.endJuz,
          mark: c.mark,
          byHeart: c.byHeart,
          date: c.date,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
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
    final rows = await _database.select(_database.certificates).get();
    final id = rows.isEmpty
        ? 1
        : rows.map((r) => r.id).reduce((a, b) => a > b ? a : b) + 1;
    await _database
        .into(_database.certificates)
        .insert(
          db.CertificatesCompanion.insert(
            id: Value(id),
            studentId: studentId,
            courseId: courseId,
            startJuz: startJuz,
            endJuz: endJuz,
            mark: mark,
            byHeart: Value(byHeart),
            date: date,
          ),
        );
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
    await (_database.update(
      _database.certificates,
    )..where((t) => t.id.equals(id))).write(
      db.CertificatesCompanion(
        studentId: Value(studentId),
        courseId: Value(courseId),
        startJuz: Value(startJuz),
        endJuz: Value(endJuz),
        mark: Value(mark),
        byHeart: Value(byHeart),
        date: Value(date),
      ),
    );
  }

  @override
  Future<void> deleteCertificate(int id) async {
    await (_database.delete(
      _database.certificates,
    )..where((t) => t.id.equals(id))).go();
  }

  Course _mapCourse(db.Course r) => Course(
    id: r.id,
    name: r.name,
    startDate: r.startDate,
    endDate: r.endDate,
    goodPoints: r.goodPoints,
    veryGoodPoints: r.veryGoodPoints,
    excellentPoints: r.excellentPoints,
    certificatePoints: r.certificatePoints,
  );

  @override
  Future<void> addExam({
    required int courseId,
    required String subjectName,
    required String type,
    required int maxMark,
    required int minSuccessMark,
    required int points,
  }) async {
    // Count across all courses; use max(id) + 1 so deletions leave no
    // collisions.
    final all = await _database.select(_database.exams).get();
    final id = all.isEmpty
        ? 500
        : all.map((r) => r.id).reduce((a, b) => a > b ? a : b) + 1;
    await _database
        .into(_database.exams)
        .insert(
          db.ExamsCompanion.insert(
            id: Value(id),
            courseId: courseId,
            subjectName: subjectName,
            date: DateTime.now(),
            type: type,
            maxMark: maxMark,
            minSuccessMark: minSuccessMark,
            points: Value(points),
          ),
        );
  }

  /// Full exam row for the detail/edit sheet (E2 exams tab).
  @override
  Future<AdminExamDetail?> examDetail(int examId) async {
    final e = await (_database.select(
      _database.exams,
    )..where((t) => t.id.equals(examId))).getSingleOrNull();
    if (e == null) return null;
    return AdminExamDetail(
      id: e.id,
      courseId: e.courseId,
      subjectName: e.subjectName,
      type: e.type,
      maxMark: e.maxMark,
      minSuccessMark: e.minSuccessMark,
      points: e.points,
      date: e.date,
    );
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
    await (_database.update(
      _database.exams,
    )..where((t) => t.id.equals(examId))).write(
      db.ExamsCompanion(
        subjectName: Value(subjectName),
        type: Value(type),
        maxMark: Value(maxMark),
        minSuccessMark: Value(minSuccessMark),
        points: Value(points),
      ),
    );
  }

  @override
  Future<void> deleteExam(int examId) async {
    // Remove the exam with its submissions (no orphans).
    await (_database.delete(
      _database.examSubmissions,
    )..where((t) => t.examId.equals(examId))).go();
    await (_database.delete(
      _database.exams,
    )..where((t) => t.id.equals(examId))).go();
  }

  /// Marks of an exam (E2 submissions entry, BR-803/804), highest first.
  @override
  Future<List<AdminSubmissionRow>> examSubmissions(int examId) async {
    final subs = await (_database.select(
      _database.examSubmissions,
    )..where((t) => t.examId.equals(examId))).get();
    if (subs.isEmpty) return const [];
    final ids = subs.map((s) => s.studentId).toList();
    final students = await (_database.select(
      _database.students,
    )..where((t) => t.id.isIn(ids))).get();
    final nameById = {for (final s in students) s.id: s.name};
    return [
      for (final s in subs)
        AdminSubmissionRow(
          id: s.id,
          studentId: s.studentId,
          studentName: nameById[s.studentId] ?? '#${s.studentId}',
          mark: s.mark,
          date: s.date,
        ),
    ]..sort((a, b) => b.mark.compareTo(a.mark));
  }

  @override
  Future<void> updateExamSubmission(int id, double mark) async {
    await (_database.update(_database.examSubmissions)
          ..where((t) => t.id.equals(id)))
        .write(db.ExamSubmissionsCompanion(mark: Value(mark)));
  }

  @override
  Future<void> deleteExamSubmission(int id) async {
    await (_database.delete(
      _database.examSubmissions,
    )..where((t) => t.id.equals(id))).go();
  }

  /// Adds or replaces a student's mark for an exam (one per student, BR-804).
  @override
  Future<void> addExamSubmission(int examId, int studentId, double mark) async {
    final existing =
        await (_database.select(_database.examSubmissions)..where(
              (t) => t.examId.equals(examId) & t.studentId.equals(studentId),
            ))
            .getSingleOrNull();
    if (existing != null) {
      await (_database.update(
        _database.examSubmissions,
      )..where((t) => t.id.equals(existing.id))).write(
        db.ExamSubmissionsCompanion(
          mark: Value(mark),
          date: Value(DateTime.now()),
        ),
      );
      return;
    }
    final all = await _database.select(_database.examSubmissions).get();
    final id = all.isEmpty
        ? 60
        : all.map((r) => r.id).reduce((a, b) => a > b ? a : b) + 1;
    await _database
        .into(_database.examSubmissions)
        .insert(
          db.ExamSubmissionsCompanion.insert(
            id: Value(id),
            studentId: studentId,
            examId: examId,
            mark: mark,
            date: DateTime.now(),
          ),
        );
  }

  String _examTypeLabel(String type) => switch (type) {
    'oral' => 'شفهي',
    'writtenProbe' => 'سبر كتابي',
    'final' => 'اختبار نهائي',
    _ => type,
  };

  // ── helpers ─────────────────────────────────────────────────────────────

  Future<int> _countMems() async =>
      (await _database.select(_database.memorizations).get()).length;
  Future<int> _countTx() async =>
      (await _database.select(_database.transactions).get()).length;
  Future<int> _countMatnRecs() async =>
      (await _database.select(_database.matnRecitations).get()).length;

  Future<int> _nextAttendanceId() async {
    final rows = await _database.select(_database.attendances).get();
    return 100000 + rows.length;
  }

  Future<int> _nextId(int count, {int base = 1}) async {
    // Avoid clashing with seeded ids by using a high offset.
    return base * 100000 + count + 1;
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Points within a course for a given student: attendance + memorization
  /// (per page units) + total-affecting transactions.
  Future<int> _studentPoints(
    int studentId, {
    required Course course,
    required List<int> sessionIds,
  }) async {
    if (sessionIds.isEmpty) return 0;
    var points = 0;
    final sessionRows = await (_database.select(
      _database.sessions,
    )..where((t) => t.id.isIn(sessionIds))).get();
    final att =
        await (_database.select(_database.attendances)..where(
              (t) =>
                  t.studentId.equals(studentId) & t.sessionId.isIn(sessionIds),
            ))
            .get();
    final attBySession = {for (final a in att) a.sessionId: a};
    for (final row in sessionRows) {
      final s = Session(
        id: row.id,
        courseId: row.courseId,
        date: row.date,
        earlyPoints: row.earlyPoints,
        midPoints: row.midPoints,
        latePoints: row.latePoints,
        earlyUntil: row.earlyUntil,
        lateFrom: row.lateFrom,
        orderInCourse: row.orderInCourse,
      );
      final a = attBySession[s.id];
      if (a?.arrivalTime != null) {
        points += s.pointsFor(s.categoryFor(a!.arrivalTime!));
      }
    }
    final mems =
        await (_database.select(_database.memorizations)..where(
              (t) =>
                  t.studentId.equals(studentId) & t.sessionId.isIn(sessionIds),
            ))
            .get();
    for (final m in mems) {
      final parts = m.parts <= 0 ? 1 : m.parts;
      points += (course.memorizationPointsForRating(m.rating) / parts).round();
    }
    final txs =
        await (_database.select(_database.transactions)..where(
              (t) =>
                  t.studentId.equals(studentId) & t.sessionId.isIn(sessionIds),
            ))
            .get();
    for (final t in txs) {
      final v = t.pointsValue.abs();
      switch (TransactionType.fromValue(t.type)) {
        case TransactionType.reward:
          points += v;
        case TransactionType.penalty:
          points -= v;
        case TransactionType.incomeExpense:
          points += v;
        default:
          break;
      }
    }
    return points;
  }

  String _fieldLabel(String field) => switch (field) {
    'name' => 'الاسم',
    'fatherName' => 'اسم الأب',
    'yearOfBirth' => 'سنة الميلاد',
    'phoneNumber' => 'رقم الهاتف',
    _ => field,
  };

  // Local fallback for the mosque identity screen (not used by the live app).
  @override
  Future<MosqueInfo> mosque() async => const MosqueInfo(
    id: 1,
    name: 'جامع الفرقان',
    code: 'frq',
    status: 'active',
  );

  @override
  Future<void> updateMosque({
    String? name,
    String? contactEmail,
    String? contactPhone,
    String? city,
  }) async {}

  @override
  Future<MosqueDeletionState> mosqueDeletionState() async =>
      const MosqueDeletionState(status: 'active');

  @override
  Future<void> requestMosqueDeletion({String? message}) async {}

  @override
  Future<void> cancelMosqueDeletion() async {}

  @override
  Future<void> updateMosqueDeletionMessage(String message) async {}

  @override
  Future<int?> requestFullExport() async => null;

  @override
  Future<void> warmCache() async {}
}

/// Snapshot of everything deleted with sessions — handed back to
/// [AdminLocalRepository.restoreSessions] for a full undo (E2/E3).
class _DeletedSessions {
  const _DeletedSessions({
    required this.sessions,
    required this.attendances,
    required this.memorizations,
    required this.transactions,
    required this.matnRecitations,
  });

  const _DeletedSessions.empty()
    : sessions = const [],
      attendances = const [],
      memorizations = const [],
      transactions = const [],
      matnRecitations = const [];

  final List<db.Session> sessions;
  final List<db.Attendance> attendances;
  final List<db.Memorization> memorizations;
  final List<db.Transaction> transactions;
  final List<db.MatnRecitation> matnRecitations;
}
