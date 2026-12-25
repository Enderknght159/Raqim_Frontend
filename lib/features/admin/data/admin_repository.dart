import '../../student/domain/models/student_models.dart';
import '../../student/domain/quran_units.dart';
import '../../student/domain/student_stats.dart';
import '../domain/admin_models.dart';
import '../domain/student_filters.dart';

/// Read/write surface used by the admin/supervisor screens.
abstract class AdminRepository {
  // ── Dashboard / courses ─────────────────────────────────────────────────
  Future<GeneralStats> generalStats();

  /// Legacy cache-backed aggregate (stats + in-memory course cache).
  ///
  /// Kept for back-compat; **new screens should call [home]**, which is the
  /// single `/admin/overview?include=courses` request.
  Future<AdminHomeData?> homeCached();

  /// One-request admin landing aggregate (`/admin/overview?include=courses`).
  ///
  /// This is the method the home screen must call. Returns null when
  /// `courseCards` is missing/empty or the call fails, so the landing keeps its
  /// legacy 3+2N path. [homeCached] remains only for older callers.
  Future<AdminHomeData?> home();
  Future<List<AdminCourseSummary>> courses();
  Future<List<AdminCourseSummary>> courseBriefs();
  Future<List<AdminCourseSummary>?> coursesCached();
  Future<AdminCourseSummary?> courseSummary(
    int courseId, {
    bool withSeries = true,
    AdminCourseSummary? base,
  });
  Future<LeaderboardResult> leaderboard(int courseId);

  /// Course students tab (`GET /courses/{id}/students`).
  ///
  /// Always sends `include=stats` (filters are ignored without it). [sort] is
  /// `points|attendance|pages|juz|name`; [order] `asc|desc`. On
  /// 403/404/405/422 the repository returns the existing leaderboard mapping
  /// with nullable stats instead of failing the tab.
  Future<PagedResult<AdminCourseStudentRow>> courseStudents(
    int courseId, {
    bool includeStats = true,
    String? sort,
    String? order,
    CourseStudentFilter? filters,
    int page = 1,
    int pageSize = 200,
  });
  Future<AdminSessionRow?> lastSession();
  Future<List<AdminSessionRow>> courseSessions(int courseId);
  Future<AdminSessionRow> sessionRow(int sessionId);
  Future<StudentCourseBundle> studentCourseBundle(int courseId, int studentId);

  // ── Students / reference data ───────────────────────────────────────────
  /// Full student read. [filter] is sent to the server for the facets the
  /// backend supports and is also applied locally (additivity); the legacy
  /// [query]/[teamId] path is unchanged when [filter] is null.
  Future<List<AdminStudentRow>> students({
    String? query,
    int? teamId,
    StudentFilter? filter,
    bool includeCounters = false,
  });

  /// Barcode value per student id (`GET /students/barcodes?format=json`).
  Future<Map<int, String>> barcodesFor(List<int> ids);
  Future<PagedResult<AdminStudentRow>> studentsPage({
    String? query,
    int? teamId,
    bool? active,
    StudentFilter? filter,
    bool includeCounters = false,
    int page = 1,
    int pageSize = 30,
  });
  Future<PagedResult<AdminStudentRow>?> studentsPageCached({
    String? query,
    int? teamId,
    bool? active,
    int page = 1,
    int pageSize = 30,
  });

  /// Batch read (`GET /students?ids=`, chunks of 200, normal envelope).
  Future<List<AdminStudentRow>> studentsByIds(List<int> ids);

  /// Batch read by team (`GET /students?teamIds=`, chunks of 50 team ids,
  /// union scope, normal envelope). De-duped and name-sorted.
  Future<List<AdminStudentRow>> studentsByTeamIds(
    List<int> teamIds, {
    int pageSize = 200,
  });

  /// Batch phones (`GET /phones?studentIds=`, bare array, chunks of 200).
  ///
  /// [types] maps to `types=parent,student,landline`; omitted means all.
  Future<List<AdminPhoneRow>> phonesForStudents(
    List<int> ids, {
    List<String>? types,
  });
  Future<AdminStudentProfile> studentProfile(int id);
  Future<List<AdminTeamRow>> teams();
  Future<List<AdminTeacherRow>> teachers();
  Future<List<TeacherCandidate>> teacherCandidates();
  Future<PagedResult<AdminUserRow>> usersPage({
    String? query,
    String filter = 'all',
    int page = 1,
    int pageSize = 30,
  });
  Future<PagedResult<AdminUserRow>?> usersPageCached({
    String? query,
    String filter = 'all',
    int page = 1,
    int pageSize = 30,
  });
  Future<AdminUserRow?> user(int userId);

  /// Creates a mosque account that is not tied to a student (`POST /admin/users`).
  Future<AdminUserRow> createUser({
    required String name,
    String? username,
    String? password,
    String? email,
    bool isAdmin = false,
    int? studentId,
    int? teacherId,
  });

  /// Resets another account's password (`POST /admin/users/{id}/reset-password`).
  Future<void> resetUserPassword(int userId, {String? newPassword});

  Future<AdminUserPermissions> userPermissions(int userId);
  Future<void> updateUserPermissions(
    int userId,
    AdminUserPermissions permissions,
  );
  Future<void> setUserAdmin(int userId, bool isAdmin);
  Future<AdminTeacherDetail?> teacherDetail(int teacherId);
  Future<int> createTeacher(String name);
  Future<void> linkTeacherToUser(int userId, int teacherId);

  /// Soft-deletes a teacher record (`DELETE /teachers/{id}`); the server also
  /// unlinks the account and clears the teacher from every team.
  Future<void> deleteTeacher(int teacherId);
  Future<List<AdminContentItem>> teamTypes();
  Future<List<AdminContentItem>> subjects();
  Future<List<AdminContentItem>> distributables();
  Future<List<AdminContentItem>> matns();

  // ── Levels (module `exams`) ─────────────────────────────────────────────
  Future<List<AdminLevel>> levels() =>
      throw UnimplementedError('levels is not implemented');
  Future<void> addLevel(String name, {int? order, String? note}) =>
      throw UnimplementedError('addLevel is not implemented');
  Future<void> updateLevel(int id, String name, {int? order, String? note}) =>
      throw UnimplementedError('updateLevel is not implemented');
  Future<void> deleteLevel(int id) =>
      throw UnimplementedError('deleteLevel is not implemented');

  // ── Change requests / audit / notifications ─────────────────────────────
  Future<List<AdminChangeRequest>> changeRequests();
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
  recentWrites({int limit = 40});
  Future<List<AdminNotification>> notifications({int limit = 200});
  Future<void> markAdminNotifRead();
  Future<int> unreadAdminNotifications();
  Future<void> resolveChangeRequest(int id, {required bool approve});
  Future<bool> undoRecord(String model, int recordId);

  // ── Sessions / attendance ───────────────────────────────────────────────
  Future<List<AdminAttendanceRow>> sessionAttendance(int sessionId);
  Future<List<AdminSessionMember>> sessionMembers(int sessionId);

  /// One-request session payload (`GET /sessions/{id}/bundle`).
  ///
  /// [include] is the **roster source** (`course|all`) — never `summary`
  /// (the backend answers 422 E26 for that). Falls back to the legacy reads on
  /// 403/404/405/422 so every caller receives a non-null bundle.
  Future<SessionBundle> sessionBundle(
    int sessionId, {
    String include = 'course',
  });
  Future<AttendanceScanResult?> addAttendanceByBarcode(
    int sessionId,
    String barcode,
  );
  Future<void> addManualAttendance(
    int sessionId,
    int studentId, {
    DateTime? time,
  });
  Future<void> removeAttendance(int sessionId, int studentId);
  Future<void> updateAttendanceTime(
    int sessionId,
    int studentId,
    DateTime time,
  );
  Future<List<AdminSessionRecord>> sessionRecords(int sessionId);
  Future<int> sendAbsenceNotices({
    required int sessionId,
    required List<int> studentIds,
  });
  Future<Object> deleteSessionsWithRecords(List<int> sessionIds);
  Future<void> restoreSessions(Object snapshot);
  Future<int> addSession(int courseId, DateTime date);
  Future<void> updateSession(
    int sessionId, {
    required int earlyPoints,
    required int midPoints,
    required int latePoints,
    required String earlyUntil,
    required String lateFrom,
    DateTime? date,
  });

  // ── Messages ────────────────────────────────────────────────────────────

  /// Ready-to-send rows for one session (`GET /messages/session/{id}`).
  Future<List<AdminMessageRow>> sessionMessages(int sessionId);

  /// Ready-to-send rows for one course (`GET /messages/course/{id}`).
  ///
  /// `minRecords` is sent to the server (BR-717), never filtered locally.
  Future<List<AdminMessageRow>> courseMessages(
    int courseId, {
    int minRecords = 0,
  });

  /// Structured message preview (`POST /messages/preview`).
  ///
  /// Returns `null` when the server does not expose the endpoint
  /// (404/405/501), so callers can fall back to the per-student reads.
  Future<Map<String, dynamic>?> messagePreview(Map<String, dynamic> payload);

  // ── Records entry ───────────────────────────────────────────────────────
  Future<void> addMemorization({
    required int studentId,
    required int sessionId,
    required List<QuranUnit> units,
    required int rating,
    required int reciterId,
  });
  Future<void> addTransaction({
    required int studentId,
    required int sessionId,
    required String type,
    required int value,
    String? description,
  });
  Future<void> addMatnRecitation({
    required int studentId,
    required int matnId,
    required int sessionId,
    required int lastVerse,
    required int teacherId,
  });

  // ── Session record edit / delete ────────────────────────────────────────
  Future<void> updateMemorization(
    int id, {
    int? rating,
    int? reciterId,
    String? note,
    DateTime? date,
  }) => throw UnimplementedError('updateMemorization is not implemented');
  Future<void> deleteMemorization(int id) =>
      throw UnimplementedError('deleteMemorization is not implemented');
  Future<void> updateRecitation(
    int id, {
    int? reciterId,
    String? note,
    DateTime? date,
  }) => throw UnimplementedError('updateRecitation is not implemented');
  Future<void> deleteRecitation(int id) =>
      throw UnimplementedError('deleteRecitation is not implemented');
  Future<void> updateMatnRecitation(int id, {int? lastVerse, int? teacherId}) =>
      throw UnimplementedError('updateMatnRecitation is not implemented');
  Future<void> deleteMatnRecitation(int id) =>
      throw UnimplementedError('deleteMatnRecitation is not implemented');
  Future<void> updateTransaction(
    int id, {
    String? type,
    int? pointsValue,
    String? description,
    DateTime? date,
  }) => throw UnimplementedError('updateTransaction is not implemented');
  Future<void> deleteTransaction(int id) =>
      throw UnimplementedError('deleteTransaction is not implemented');

  // ── Courses ─────────────────────────────────────────────────────────────
  Future<int> addCourse(
    String name,
    DateTime start,
    DateTime end, {
    int goodPoints = 5,
    int veryGoodPoints = 10,
    int excellentPoints = 15,
    int certificatePoints = 100,
  });
  Future<void> updateCourse(
    int id, {
    required String name,
    required DateTime startDate,
    required DateTime endDate,
    required int goodPoints,
    required int veryGoodPoints,
    required int excellentPoints,
    required int certificatePoints,
  });
  Future<void> deleteCourse(int courseId);

  // ── Students writes ─────────────────────────────────────────────────────
  Future<int> addStudent({
    required String name,
    String? fatherName,
    int? yearOfBirth,
    int? teamId,
    String? phone,
  });
  Future<void> updateStudent(
    int studentId, {
    required String name,
    String? fatherName,
    int? yearOfBirth,
  });
  Future<void> addPhone(int studentId, String phone, String type);
  Future<void> updatePhone(
    int phoneId, {
    required String phone,
    required String type,
  });
  Future<void> removePhone(int phoneId);

  /// `DELETE /students/{id}` — the endpoint deactivates, it does not erase.
  Future<void> deleteStudent(int studentId);

  /// `POST /students/{id}/activate`.
  Future<void> activateStudent(int studentId);

  /// `PATCH /students/bulk` — activate/deactivate up to 200 students at once.
  ///
  /// `active:false` mirrors `DELETE /students/{id}`; `active:true` mirrors
  /// `/activate`. Partial skips are returned, never thrown.
  Future<AdminBulkStudentResult> bulkSetStudentsActive(
    List<int> studentIds,
    bool active,
  );

  /// `POST /students/bulk/teams` with `action=add` (idempotent server-side).
  ///
  /// Returns `{updated, skipped}`; `skipped[].reason` may be `forbidden` or
  /// `typeConflict` (BR-604: one team per team type).
  Future<AdminBulkStudentResult> bulkAddStudentsToTeam(
    int teamId,
    List<int> studentIds,
  );

  /// `POST /students/bulk/teams` with `action=remove`.
  Future<AdminBulkStudentResult> bulkRemoveStudentsFromTeam(
    int teamId,
    List<int> studentIds,
  );

  // ── Teams / teachers ────────────────────────────────────────────────────
  Future<AdminTeamRow?> team(int teamId);
  Future<List<AdminStudentRow>> teamStudents(int teamId);

  /// Ids of a team's students (`GET /teams/{id}/students?idsOnly=1`).
  Future<List<int>> teamStudentIds(int teamId);
  Future<void> addStudentsToTeam(int teamId, List<int> studentIds);
  Future<void> removeStudentsFromTeam(int teamId, List<int> studentIds);

  /// Creates a team and returns its id (`POST /teams`). Zero when the server
  /// accepts the write without echoing an id.
  Future<int> addTeam({
    required String name,
    int? teamTypeId,
    String typeName = '',
    String teacherName = '',
  });

  /// Renames a team or changes its type (`PATCH /teams/{id}`).
  Future<void> updateTeam(int teamId, {String? name, int? teamTypeId});

  /// Deletes a team (`DELETE /teams/{id}`).
  Future<void> deleteTeam(int teamId);
  Future<void> addTeamType(
    String name, {
    TeamTypePermissions permissions = const TeamTypePermissions.none(),
  });
  Future<void> updateTeamType(
    int id, {
    String? name,
    TeamTypePermissions? permissions,
  });
  Future<void> deleteTeamType(int id);
  Future<List<AdminTeamRow>> teacherTeams(String teacherName);
  Future<void> setTeamTeacher(int teamId, String teacherName);
  Future<void> setTeamTeacherById(int teamId, int userId);
  Future<void> removeTeamTeacher(int teamId);

  // ── Content writes ──────────────────────────────────────────────────────
  Future<void> addSubject(String name, String? book, {int? levelId});
  Future<void> addDistributable(String name, String? note);
  Future<void> updateMatn(
    int id,
    String name,
    int pointsPerVerse,
    int totalVerses,
  );
  Future<void> deleteMatn(int id);
  Future<void> updateSubject(
    int id,
    String name,
    String? book, {
    int? levelId,
  });
  Future<void> deleteSubject(int id);
  Future<void> updateDistributable(int id, String name, String? note);
  Future<void> deleteDistributable(int id);
  Future<void> addMatn(String name, int pointsPerVerse, int totalVerses);

  // ── Student course records / certificates ───────────────────────────────
  Future<List<({int courseId, String course, int points})>>
  studentCourseRecords(int studentId);
  Future<List<AdminContentItem>> courseExams(int courseId);
  Future<List<AdminCertificateRow>> courseCertificates(int courseId);
  Future<void> addCertificate({
    required int studentId,
    required int courseId,
    required int startJuz,
    required int endJuz,
    required int mark,
    required bool byHeart,
    required DateTime date,
  });
  Future<void> updateCertificate(
    int id, {
    required int studentId,
    required int courseId,
    required int startJuz,
    required int endJuz,
    required int mark,
    required bool byHeart,
    required DateTime date,
  });
  Future<void> deleteCertificate(int id);

  // ── Exams ───────────────────────────────────────────────────────────────
  Future<void> addExam({
    required int courseId,
    required String subjectName,
    required String type,
    required int maxMark,
    required int minSuccessMark,
    required int points,
  });
  Future<AdminExamDetail?> examDetail(int examId);
  Future<void> updateExam(
    int examId, {
    required String subjectName,
    required String type,
    required int maxMark,
    required int minSuccessMark,
    required int points,
  });
  Future<void> deleteExam(int examId);
  Future<List<AdminSubmissionRow>> examSubmissions(int examId);
  Future<void> updateExamSubmission(int id, double mark);
  Future<void> deleteExamSubmission(int id);
  Future<void> addExamSubmission(int examId, int studentId, double mark);

  // ── Mosque identity / lifecycle (E17) ───────────────────────────────────
  Future<MosqueInfo> mosque();

  /// Mosque code is immutable (used by barcodes and usernames); it is never
  /// sent to the server.
  Future<void> updateMosque({
    String? name,
    String? contactEmail,
    String? contactPhone,
    String? city,
  });
  Future<MosqueDeletionState> mosqueDeletionState();
  Future<void> requestMosqueDeletion({String? message});
  Future<void> cancelMosqueDeletion();
  Future<void> updateMosqueDeletionMessage(String message);
  Future<int?> requestFullExport();

  /// Warms the read-only cache after a successful login (best-effort).
  Future<void> warmCache();
}

/// Wrapper so screens can pass the leaderboard list around.
class LeaderboardResult {
  const LeaderboardResult(this.entries);
  final List<StudentLeaderboardEntry> entries;
}
