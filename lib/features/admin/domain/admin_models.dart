import '../../student/domain/models/student_models.dart';

/// Aggregate stats across the mosque (E1 home).
class GeneralStats {
  const GeneralStats({
    required this.students,
    required this.teams,
    required this.teachers,
    required this.courses,
    required this.pendingRequests,
    required this.memorizedPages,
  });

  final int students;
  final int teams;
  final int teachers;
  final int courses;
  final int pendingRequests;
  final int memorizedPages;
}

/// Admin landing data (stats + courses + last session).
class AdminHomeData {
  const AdminHomeData({required this.stats, required this.courses, this.last});

  final GeneralStats stats;
  final List<AdminCourseSummary> courses;
  final AdminSessionRow? last;
}

/// A course summary for the admin home (E1) and list.
class AdminCourseSummary {
  const AdminCourseSummary({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.isActive,
    required this.sessionsCount,
    required this.studentsCount,
    required this.lastSessionPresent,
    required this.lastSessionTotal,
    required this.attendancePercent,
    required this.series,
    this.goodPoints = 1,
    this.veryGoodPoints = 2,
    this.excellentPoints = 3,
    this.certificatePoints = 10,
  });

  final int id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final bool isActive;
  final int sessionsCount;
  final int studentsCount;

  /// Attendance of the **last** session (not today's).
  final int lastSessionPresent;
  final int lastSessionTotal;
  final int attendancePercent;

  /// Attendance per held session (0..100), oldest → newest.
  ///
  /// `null` means "no data" (not held yet, or no roster to divide by). It is
  /// never collapsed to 0 so charts and cards show a gap instead of a dive.
  final List<double?> series;

  /// Course criteria (BR-304): memorization rating points + certificate points.
  final int goodPoints;
  final int veryGoodPoints;
  final int excellentPoints;
  final int certificatePoints;

  /// `courseCards` may carry null dates; the parser falls back to 1970 and the
  /// card hides the date range when this is false.
  bool get hasDates => startDate.year > 1970;
}

/// Optional per-student counters (G1). Missing keys stay null — never 0 — so
/// the UI can hide the field instead of rendering a fake value.
class StudentCounters {
  const StudentCounters({
    this.memorizedPages,
    this.attendedSessions,
    this.testedJuz,
    this.sessionsHeld,
  });

  factory StudentCounters.fromJson(Map<String, dynamic> json) {
    int? value(String key) => json[key] == null ? null : _adminInt(json[key]);
    return StudentCounters(
      memorizedPages: value('memorizedPages'),
      attendedSessions: value('attendedSessions'),
      testedJuz: value('testedJuz'),
      sessionsHeld: value('sessionsHeld'),
    );
  }

  final int? memorizedPages;
  final int? attendedSessions;
  final int? testedJuz;

  /// Backend `sessionsHeld` means *past sessions the student attended*
  /// (`StudentController::joinCounters`), not “past sessions held by the
  /// student's courses”. Label it «جلسات حضرها» — never «جلسات معقودة».
  final int? sessionsHeld;

  bool get hasAny =>
      memorizedPages != null ||
      attendedSessions != null ||
      testedJuz != null ||
      sessionsHeld != null;
}

int _adminInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

class AdminStudentRow {
  const AdminStudentRow({
    required this.id,
    required this.name,
    required this.teamNames,
    this.barcode = '',
    this.yearOfBirth,
    this.active = true,
    this.teamList = const [],
    this.teamIds = const [],
    this.counters,
  });

  final int id;
  final String name;
  final String teamNames;
  final String barcode;
  final int? yearOfBirth;
  final bool active;

  /// Ordered team names (additive; [teamNames] stays the display/search string).
  final List<String> teamList;

  /// Team ids in the same order as [teamList] (additive; the server `teams[]`
  /// entries carry `id`). Empty on legacy payloads that only send names.
  final List<int> teamIds;

  /// Null until the backend exposes counters (capability `studentCounters`).
  final StudentCounters? counters;

  /// `''` | `'أ'` | `'أ +2'` for the student tile badge.
  String get teamBadge {
    if (teamList.isEmpty) return '';
    final first = teamList.first.trim();
    if (first.isEmpty) return '';
    final initial = first.substring(0, 1);
    return teamList.length > 1 ? '$initial +${teamList.length - 1}' : initial;
  }

  bool get hasBarcode => barcode.trim().isNotEmpty;
}

/// One row of `GET /courses/{id}/students?include=stats`.
///
/// [rank] is computed over the full course set (ties share the lower rank).
/// The stats are **nullable**: the repository fills them from the stats
/// payload, and leaves them null on the leaderboard fallback (old server /
/// 403/404/405/422) so the UI can hide them instead of faking zeros.
class AdminCourseStudentRow {
  const AdminCourseStudentRow({
    required this.student,
    required this.rank,
    required this.points,
    this.attendedSessions,
    this.sessionsCount,
    this.attendancePercent,
    this.memorizedPages,
    this.testedJuz,
  });

  final AdminStudentRow student;
  final int rank;
  final int points;
  final int? attendedSessions;
  final int? sessionsCount;

  /// `round(attended/sessionsCount*100, 2)`; `0.0` when the course has no
  /// past sessions (backend behaviour), null on the fallback.
  final double? attendancePercent;

  /// Scoped to the course's memorizations; null on the fallback.
  final int? memorizedPages;

  /// Tests attached to the course's sessions; null on the fallback.
  final int? testedJuz;

  int get id => student.id;
  String get name => student.name;

  bool get hasStats =>
      attendancePercent != null || memorizedPages != null || testedJuz != null;
}

/// One per-id skip of a bulk student action.
///
/// `reason` is `forbidden` (scope/permission) or `typeConflict` (BR-604: one
/// team per team type).
class AdminBulkSkip {
  const AdminBulkSkip({required this.id, required this.reason});

  factory AdminBulkSkip.fromJson(Map<String, dynamic> json) => AdminBulkSkip(
    id: _adminInt(json['id']),
    reason: _adminString(json['reason']),
  );

  final int id;
  final String reason;

  bool get forbidden => reason == 'forbidden';
  bool get typeConflict => reason == 'typeConflict';
}

/// Result of `PATCH /students/bulk` / `POST /students/bulk/teams`.
class AdminBulkStudentResult {
  const AdminBulkStudentResult({
    required this.updated,
    this.skipped = const [],
  });

  factory AdminBulkStudentResult.fromJson(Map<String, dynamic> json) {
    return AdminBulkStudentResult(
      updated: _adminInt(json['updated']),
      skipped: [
        for (final item
            in (json['skipped'] is List ? json['skipped'] as List : const []))
          if (item is Map)
            AdminBulkSkip.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }

  final int updated;
  final List<AdminBulkSkip> skipped;

  bool get hasSkipped => skipped.isNotEmpty;
  bool get isComplete => skipped.isEmpty;

  List<AdminBulkSkip> get forbidden => [
    for (final skip in skipped)
      if (skip.forbidden) skip,
  ];
  List<AdminBulkSkip> get typeConflicts => [
    for (final skip in skipped)
      if (skip.typeConflict) skip,
  ];
}

/// One phone number row of the batch `GET /phones?studentIds=` endpoint.
///
/// The endpoint returns a **bare array** (no envelope). Since phase 3 each row
/// also carries the student identity (`name`, `yearOfBirth`, `teams`) so the
/// WhatsApp sheet stops resolving names with one extra read per student.
class AdminPhoneRow {
  const AdminPhoneRow({
    required this.studentId,
    required this.number,
    required this.type,
    this.isPrimary = false,
    this.name = '',
    this.yearOfBirth,
    this.teams = const [],
  });

  factory AdminPhoneRow.fromJson(Map<String, dynamic> json) {
    final number = _adminString(json['number']).isNotEmpty
        ? _adminString(json['number'])
        : _adminString(json['phone']);
    return AdminPhoneRow(
      studentId: _adminInt(json['studentId']),
      number: number,
      type: _adminString(json['type'], 'parent'),
      isPrimary: json['isPrimary'] == true,
      name: _adminString(json['name']),
      yearOfBirth: json['yearOfBirth'] == null
          ? null
          : _adminInt(json['yearOfBirth']),
      teams: [
        for (final item
            in (json['teams'] is List ? json['teams'] as List : const []))
          if (item is Map)
            AdminTeamRef(
              id: _adminInt(item['id']),
              name: _adminString(item['name']),
            ),
      ],
    );
  }

  final int studentId;
  final String number;
  final String type;
  final bool isPrimary;

  /// Student identity sent alongside the phone (`''` on old servers).
  final String name;
  final int? yearOfBirth;

  /// Teams the student belongs to (`id`/`name`), empty on old servers.
  final List<AdminTeamRef> teams;

  bool get hasStudentIdentity => name.trim().isNotEmpty;
}

String _adminString(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value is String ? value : value.toString();
}

/// Tolerant (BR-627) match for the global student search: name, id, barcode
/// or team — normalized, trimmed and case-insensitive.
bool studentMatchesQuery(AdminStudentRow row, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return row.name.toLowerCase().contains(q) ||
      row.teamNames.toLowerCase().contains(q) ||
      row.barcode.toLowerCase().contains(q) ||
      row.id.toString() == q;
}

/// Four write switches that belong to a team type (BR-607 v0.2).
class TeamTypePermissions {
  const TeamTypePermissions({
    this.quranTasmi = false,
    this.matn = false,
    this.attendance = false,
    this.points = false,
  });

  const TeamTypePermissions.none() : this();

  final bool quranTasmi;
  final bool matn;
  final bool attendance;
  final bool points;

  bool get any => quranTasmi || matn || attendance || points;

  factory TeamTypePermissions.fromJson(dynamic json) {
    if (json == null) return const TeamTypePermissions.none();
    // The live server sends a boolean map
    // (`{quranTasmi,matn,attendance,points}`), never the string list from the
    // phase-2 prompt example. A list is still tolerated (old payloads /
    // hand-written fixtures) by reading `<key>.view`-style entries.
    if (json is List) {
      final flags = {for (final item in json) '$item'};
      bool listed(String key) =>
          flags.contains(key) ||
          flags.contains('$key.view') ||
          flags.contains('$key.create');
      return TeamTypePermissions(
        quranTasmi: listed('quranTasmi') || listed('memorization'),
        matn: listed('matn'),
        attendance: listed('attendance'),
        points: listed('points'),
      );
    }
    if (json is! Map) return const TeamTypePermissions.none();
    bool flag(String key) => json[key] == true;
    return TeamTypePermissions(
      quranTasmi: flag('quranTasmi'),
      matn: flag('matn'),
      attendance: flag('attendance'),
      points: flag('points'),
    );
  }

  Map<String, dynamic> toJson() => {
    'quranTasmi': quranTasmi,
    'matn': matn,
    'attendance': attendance,
    'points': points,
  };
}

class AdminTeamRow {
  const AdminTeamRow({
    required this.id,
    required this.name,
    required this.typeName,
    required this.teacherName,
    required this.studentsCount,
    this.teacherId,
    this.typeId,
    this.typeKind = 'custom',
    this.typeIsSystem = false,
    this.typePermissions = const TeamTypePermissions.none(),
  });

  final int id;
  final String name;
  final String typeName;
  final String teacherName;
  final int studentsCount;

  /// Linked teacher row id (`teacher.id`) when a teacher is assigned.
  final int? teacherId;

  /// Team type identity + write switches (BR-607 v0.2).
  final int? typeId;
  final String typeKind;
  final bool typeIsSystem;
  final TeamTypePermissions typePermissions;
}

class AdminTeacherRow {
  const AdminTeacherRow({
    this.id = 0,
    required this.name,
    this.userId,
    required this.teamsCount,
  });

  /// Teacher row id (`teacher.id`), used by the unified teacher page.
  final int id;
  final String name;
  final int? userId;
  final int teamsCount;
}

class AdminContentItem {
  const AdminContentItem({
    required this.id,
    required this.name,
    this.subtitle,
    this.teamTypeKind,
    this.teamTypeIsSystem = false,
    this.teamTypeTeamsCount = 0,
    this.teamTypePermissions = const TeamTypePermissions.none(),
    this.levelId,
    this.levelName,
  });

  final int id;
  final String name;
  final String? subtitle;

  /// Filled only when this item is a subject attached to a level.
  final int? levelId;
  final String? levelName;

  /// Filled only when this item is a team type.
  final String? teamTypeKind;
  final bool teamTypeIsSystem;

  /// Server `teamsCount` on `/team-types` (0 when the old server omits it).
  final int teamTypeTeamsCount;
  final TeamTypePermissions teamTypePermissions;
}

/// A level grouping subjects (`GET /levels`, module `exams`).
class AdminLevel {
  const AdminLevel({
    required this.id,
    required this.name,
    this.order = 0,
    this.note,
    this.subjectsCount = 0,
  });

  final int id;
  final String name;
  final int order;
  final String? note;
  final int subjectsCount;
}

/// Full exam row for the detail/edit sheet (E2 exams tab, BR-802).
class AdminExamDetail {
  const AdminExamDetail({
    required this.id,
    required this.courseId,
    required this.subjectName,
    required this.type,
    required this.maxMark,
    required this.minSuccessMark,
    required this.points,
    required this.date,
  });

  final int id;
  final int courseId;
  final String subjectName;
  final String type;
  final int maxMark;
  final int minSuccessMark;
  final int points;
  final DateTime date;
}

/// One student's mark on an exam (E2 submissions entry).
class AdminSubmissionRow {
  const AdminSubmissionRow({
    required this.studentId,
    required this.studentName,
    required this.mark,
    this.id = 0,
    this.date,
  });

  final int id;
  final int studentId;
  final String studentName;
  final double mark;
  final DateTime? date;
}

/// Editable values of one session record (`editable` on the record payload).
///
/// Every field is optional: the server sends only the keys relevant to the
/// record kind, and old servers omit `editable` entirely.
class AdminRecordEditable {
  const AdminRecordEditable({
    this.rating,
    this.reciterId,
    this.note,
    this.page,
    this.date,
    this.lastVerse,
    this.teacherId,
    this.matnId,
    this.description,
    this.transactionType,
    this.pointsValue,
    this.juz,
    this.mark,
  });

  factory AdminRecordEditable.fromJson(Map<String, dynamic>? json) {
    final map = json ?? const <String, dynamic>{};
    int? asIntOrNull(Object? value) => value is num
        ? value.toInt()
        : int.tryParse(value?.toString().trim() ?? '');
    String? asStringOrNull(Object? value) => value?.toString();
    final rawDate = asStringOrNull(map['date']);
    const knownTypes = {
      'reward',
      'penalty',
      'purchase',
      'collection',
      'incomeExpense',
    };
    final rawType = asStringOrNull(map['transactionType']);
    return AdminRecordEditable(
      rating: asIntOrNull(map['rating']),
      reciterId: asIntOrNull(map['reciterId']),
      note: asStringOrNull(map['note']),
      page: asIntOrNull(map['page']),
      date: DateTime.tryParse(rawDate ?? ''),
      lastVerse: asIntOrNull(map['lastVerse']),
      teacherId: asIntOrNull(map['teacherId']),
      matnId: asIntOrNull(map['matnId']),
      description: asStringOrNull(map['description']),
      transactionType: knownTypes.contains(rawType)
          ? TransactionType.fromValue(rawType)
          : null,
      pointsValue: asIntOrNull(map['pointsValue']),
      juz: asIntOrNull(map['juz']),
      mark: asIntOrNull(map['mark']),
    );
  }

  final int? rating;
  final int? reciterId;
  final String? note;
  final int? page;
  final DateTime? date;
  final int? lastVerse;
  final int? teacherId;
  final int? matnId;
  final String? description;
  final TransactionType? transactionType;
  final int? pointsValue;
  final int? juz;
  final int? mark;
}

/// A record attached to one session, grouped by kind (E3 «سجلات الجلسة»).
class AdminSessionRecord {
  const AdminSessionRecord({
    this.id,
    required this.kind,
    required this.studentId,
    required this.studentName,
    required this.title,
    required this.subtitle,
    required this.when,
    this.pages,
    this.transactionType,
    this.pointsValue,
    this.editable,
  });

  /// memorization | matn | transaction | recitation | tajweed | test
  final String kind;

  /// Record row id used by the update/delete endpoints; null for legacy rows.
  final int? id;
  final int studentId;
  final String studentName;
  final String title;
  final String subtitle;
  final DateTime when;

  /// Present only when the row exposes page units (capability
  /// `sessionRosterPages`); null means «N سجلات», never 0 pages.
  final int? pages;

  /// Structured transaction fields sent at the top level of record items.
  final TransactionType? transactionType;
  final int? pointsValue;

  /// Current editable values sent per kind under `editable`; null on old
  /// servers.
  final AdminRecordEditable? editable;
}

class AdminChangeRequest {
  const AdminChangeRequest({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.fieldLabel,
    required this.requestedValue,
    required this.status,
    required this.createdAt,
    this.currentValue,
  });

  final int id;
  final int studentId;
  final String studentName;
  final String fieldLabel;
  final String requestedValue;
  final String status;
  final DateTime createdAt;
  final String? currentValue;
}

class AdminSessionRow {
  const AdminSessionRow({
    required this.id,
    required this.index,
    required this.date,
    required this.present,
    required this.total,
    this.earlyPoints = 3,
    this.midPoints = 2,
    this.latePoints = 1,
    this.earlyUntil = '16:00',
    this.lateFrom = '16:30',
    this.courseId = 0,
    this.courseName = '',
    this.attendancePercent,
  });

  final int id;
  final int index;
  final DateTime date;
  final int present;
  final int total;
  final int earlyPoints;
  final int midPoints;
  final int latePoints;
  final String earlyUntil;
  final String lateFrom;
  final int courseId;

  /// Filled when the server (or a caller) knows the owning course name.
  final String courseName;

  /// Inline `attendancePercent` from `/courses/{id}/sessions?include=summary`.
  final double? attendancePercent;
}

class AdminAttendanceRow {
  const AdminAttendanceRow({
    required this.studentId,
    required this.name,
    this.arrivalTime,
    required this.category,
  });

  final int studentId;
  final String name;
  final DateTime? arrivalTime;
  final AttendanceCategory category;
}

/// Aggregate record counters of `summary.records` in the session bundle.
class SessionRecordCounts {
  const SessionRecordCounts({
    this.memorization = 0,
    this.matn = 0,
    this.transactions = 0,
    this.memorizations = 0,
    this.recitations = 0,
    this.tajweed = 0,
    this.tests = 0,
  });

  factory SessionRecordCounts.fromJson(Map<String, dynamic>? json) {
    final map = json ?? const <String, dynamic>{};
    int value(String key) => _adminInt(map[key]);
    return SessionRecordCounts(
      memorization: value('memorization'),
      matn: value('matn'),
      transactions: value('transactions'),
      memorizations: value('memorizations'),
      recitations: value('recitations'),
      tajweed: value('tajweed'),
      tests: value('tests'),
    );
  }

  final int memorization;
  final int matn;
  final int transactions;
  final int memorizations;
  final int recitations;
  final int tajweed;
  final int tests;
}

/// `summary` section of `GET /sessions/{id}/bundle` (tolerant of missing keys).
class SessionSummary {
  const SessionSummary({
    required this.sessionId,
    this.present = 0,
    this.absent = 0,
    this.total = 0,
    this.rosterSize = 0,
    this.absenteeIds = const [],
    this.early = 0,
    this.onTime = 0,
    this.late = 0,
    this.attendancePercent,
    this.records,
    this.earlyPoints,
    this.midPoints,
    this.latePoints,
    this.earlyUntil,
    this.lateFrom,
  });

  final int sessionId;
  final int present;
  final int absent;
  final int total;
  final int rosterSize;
  final List<int> absenteeIds;

  /// Parsed from `summary.attendance.{early,onTime,late}`.
  final int early;
  final int onTime;
  final int late;
  final double? attendancePercent;
  final SessionRecordCounts? records;

  /// Session attendance points (optional P2 on the bundle summary). Null on
  /// old deployments, never a fabricated 0.
  final int? earlyPoints;
  final int? midPoints;
  final int? latePoints;

  /// `earlyUntil` / `lateFrom` (`HH:mm[:ss]`) when the summary exposes them.
  final String? earlyUntil;
  final String? lateFrom;
}

/// Additive `permissions` map on the bundle: what the caller may read.
///
/// A record-only supervisor receives a 200 with
/// `{attendance:false, records:true}`, empty `roster`/`attendance` and the
/// `records` list. Null on old servers.
class SessionPermissions {
  const SessionPermissions({this.attendance = false, this.records = false});

  factory SessionPermissions.fromJson(Map<String, dynamic>? json) {
    final map = json ?? const <String, dynamic>{};
    return SessionPermissions(
      attendance: map['attendance'] == true,
      records: map['records'] == true,
    );
  }

  final bool attendance;
  final bool records;

  bool get any => attendance || records;
}

/// One request payload of `GET /sessions/{id}/bundle`.
class SessionBundle {
  const SessionBundle({
    required this.session,
    required this.summary,
    required this.roster,
    required this.attendance,
    required this.records,
    this.permissions,
  });

  final AdminSessionRow session;
  final SessionSummary? summary;
  final List<AdminSessionMember> roster;
  final List<AdminAttendanceRow> attendance;
  final List<AdminSessionRecord> records;

  /// Null when the server predates the additive `permissions` key.
  final SessionPermissions? permissions;
}

/// Result of scanning a barcode into a session.
class AttendanceScanResult {
  const AttendanceScanResult({
    required this.studentId,
    required this.name,
    required this.created,
  });

  final int studentId;
  final String name;

  /// False when the server ignored the scan because the student was already
  /// present (BR-102), true when a new attendance row was created.
  final bool created;
}

/// A roster entry of a session: every student of the session's course with
/// their attendance status for that session (absent → arrivalTime null).
class AdminSessionMember {
  const AdminSessionMember({
    required this.studentId,
    required this.name,
    this.barcode = '',
    this.arrivalTime,
    this.category,
    this.points = 0,
    this.pages,
    this.recitations,
    this.tests,
  });

  final int studentId;
  final String name;
  final String barcode;
  final DateTime? arrivalTime;

  /// Bundle roster category (`early|mid|late|absent`); null when the legacy
  /// roster endpoint did not send one.
  final AttendanceCategory? category;

  /// Points recorded for this student in the session bundle roster.
  final int points;

  /// Session-scoped aggregate stats from the phase-3 bundle roster.
  ///
  /// Null on old servers / the legacy roster read. Zeros are real here.
  /// [pages] counts memorization **records** in the session (not distinct
  /// page units); the repository derives it from `records` when the roster
  /// row omits it.
  final int? pages;
  final int? recitations;
  final int? tests;

  bool get present => arrivalTime != null;

  bool get hasStats => pages != null || recitations != null || tests != null;
}

/// One ready-to-send message row (`GET /messages/session|course/{id}`).
///
/// Matches the server `MessageRow` (BR-717): one row per eligible phone.
class AdminMessageRow {
  const AdminMessageRow({
    required this.phone,
    required this.message,
    this.studentId,
    this.studentName,
    this.linkUrl,
  });

  final String phone;
  final String message;
  final int? studentId;
  final String? studentName;

  /// Optional deep/portal link the message should point to.
  final String? linkUrl;
}

/// Aggregated admin notification: same-kind writes on one day collapsed
/// into «أول وصف + N آخرين» (E-notifications).
class AdminNotification {
  const AdminNotification({
    required this.id,
    required this.kind,
    required this.day,
    required this.when,
    required this.firstName,
    required this.extraCount,
    this.recordId,
    this.recordTypeLabelAr,
    this.transactionType,
    this.pointsValue,
  });

  final String id;
  final String kind;
  final DateTime day;
  final DateTime when;
  final String firstName;
  final int extraCount;

  /// Id of the first (most recent) underlying record — used to revert it.
  final int? recordId;

  /// Arabic record-type label from the backend; preferred over the generic
  /// kind label when present.
  final String? recordTypeLabelAr;

  /// Structured transaction data when the notification is a transaction.
  final TransactionType? transactionType;
  final int? pointsValue;

  AdminNotification copyWith({String? firstName, int? extraCount}) =>
      AdminNotification(
        id: id,
        kind: kind,
        day: day,
        when: when,
        firstName: firstName ?? this.firstName,
        extraCount: extraCount ?? this.extraCount,
        recordId: recordId,
        recordTypeLabelAr: recordTypeLabelAr,
        transactionType: transactionType,
        pointsValue: pointsValue,
      );
}

/// Kind label + icon for an aggregated admin notification.
String adminNotificationKindLabel(String model) => switch (model) {
  'Attendance' => 'تسجيل حضور',
  'Memorization' || 'QuranMemorization' => 'تسجيل حفظ',
  'Transaction' => 'معاملة نقاط',
  'Recitation' => 'تسجيل تلاوة',
  'MatnRecitation' || 'Matn' => 'تسجيل متن',
  'TajweedRating' => 'تقييم تجويد',
  'RecitationTest' => 'اختبار تلاوة',
  'ExamSubmission' || 'Exam' => 'تقديم امتحان',
  'Certificate' || 'QuranCertificate' => 'شهادة',
  'Level' => 'مستوى',
  'Subject' => 'مادة',
  _ => 'سجل',
};

/// One Quran certificate row (admin lists + student profile).
class AdminCertificateRow {
  const AdminCertificateRow({
    required this.startJuz,
    required this.endJuz,
    required this.mark,
    required this.byHeart,
    required this.date,
    this.id = 0,
    this.studentId = 0,
    this.studentName = '',
    this.courseId = 0,
  });

  final int id;
  final int studentId;
  final String studentName;
  final int courseId;
  final int startJuz;
  final int endJuz;
  final int mark;
  final bool byHeart;
  final DateTime date;

  int get juzCount => endJuz - startJuz + 1;
}

/// Matn progress row in the admin student profile (E7).
class AdminMatnProgress {
  const AdminMatnProgress({
    required this.name,
    required this.lastVerse,
    required this.totalVerses,
  });

  final String name;
  final int lastVerse;
  final int totalVerses;

  double get percent =>
      totalVerses == 0 ? 0 : (lastVerse / totalVerses).clamp(0.0, 1.0);
}

/// One matn recitation (تسميع متن) record in the admin student profile (E7).
class AdminMatnRecitation {
  const AdminMatnRecitation({
    required this.matnName,
    required this.lastVerse,
    required this.teacherName,
    this.date,
  });

  final String matnName;
  final int lastVerse;
  final String teacherName;
  final DateTime? date;
}

/// Exam result row in the admin student profile (E7).
class AdminExamResult {
  const AdminExamResult({
    required this.subject,
    required this.typeLabel,
    required this.mark,
    required this.maxMark,
    required this.passed,
    required this.date,
  });

  final String subject;
  final String typeLabel;
  final double mark;
  final int maxMark;
  final bool passed;
  final DateTime date;
}

/// Aggregated admin view of a student profile (E7).
class AdminStudentProfile {
  const AdminStudentProfile({
    required this.profile,
    required this.teams,
    required this.pagesMemorized,
    required this.certificatesCount,
    required this.subjects,
    this.certificates = const [],
    this.testedJuz = 0,
    this.matnProgress = const [],
    this.examResults = const [],
    this.memorizations = const [],
    this.matnRecitationLog = const [],
  });

  final StudentProfileModel profile;
  final List<Team> teams;
  final int pagesMemorized;
  final int certificatesCount;
  final List<({String subject, int? result})> subjects;

  /// Quran card data (reuses the student profile data).
  final List<AdminCertificateRow> certificates;
  final int testedJuz;

  /// Academic output: matn progress + exam results.
  final List<AdminMatnProgress> matnProgress;
  final List<AdminExamResult> examResults;

  /// Full Quran memorization records (طسميعات) — newest first.
  final List<Memorization> memorizations;

  /// Full matn recitation records — newest first.
  final List<AdminMatnRecitation> matnRecitationLog;
}

/// Mosque identity returned by `GET /mosque` (E17).
class MosqueInfo {
  const MosqueInfo({
    required this.id,
    required this.name,
    required this.code,
    this.logoUrl,
    this.primaryColor,
    this.status,
    this.deletionMessage,
    this.contactEmail,
    this.contactPhone,
    this.city,
  });

  final int id;
  final String name;
  final String code;
  final String? logoUrl;
  final String? primaryColor;
  final String? status;
  final String? deletionMessage;
  final String? contactEmail;
  final String? contactPhone;
  final String? city;
}

/// `GET /mosque/deletion-state` (E17).
class MosqueDeletionState {
  const MosqueDeletionState({
    required this.status,
    this.deletionScheduledAt,
    this.deletionMessage,
    this.exportDownloadToken,
  });

  final String status;
  final DateTime? deletionScheduledAt;
  final String? deletionMessage;
  final String? exportDownloadToken;

  bool get isDeleting => status == 'pendingDeletion' || status == 'pending';
}

/// One account row from `GET /admin/users` (E11).
class AdminUserRow {
  const AdminUserRow({
    required this.id,
    required this.name,
    required this.username,
    required this.active,
    required this.isAdmin,
    required this.isSupervisor,
    required this.isTeacher,
    required this.isStudent,
    this.studentId,
    this.teacherId,
    this.teamNames = const [],
  });

  /// Account id (used by the permissions endpoints), not the student id.
  final int id;
  final String name;
  final String username;
  final bool active;
  final bool isAdmin;
  final bool isSupervisor;
  final bool isTeacher;
  final bool isStudent;
  final int? studentId;
  final int? teacherId;
  final List<String> teamNames;

  String get displayName {
    final n = name.trim();
    if (n.isNotEmpty && n != username.trim()) return n;
    final u = username.trim();
    if (u.isNotEmpty) return u;
    return 'حساب بدون اسم';
  }

  String get usernameLabel {
    final u = username.trim();
    if (u.isEmpty) return '';
    return '@$u';
  }

  String get roleLabel {
    if (isAdmin) return 'مدير';
    if (isSupervisor) return 'مشرف';
    if (isTeacher) return 'معلم';
    if (isStudent) return 'طالب';
    return 'حساب';
  }
}

/// One module entry of `GET /admin/users/{id}/permissions`.
///
/// The server stores five independent action flags plus a scope (courses and
/// teams). A module is only effective when at least one action is granted.
class AdminModuleGrant {
  const AdminModuleGrant({
    this.view = false,
    this.create = false,
    this.update = false,
    this.delete = false,
    this.export = false,
    this.courseIds = const [],
    this.teamIds = const [],
  });

  factory AdminModuleGrant.fromJson(Map<String, dynamic> json) {
    final scope = _adminStringMap(json['scope']);
    return AdminModuleGrant(
      view: json['view'] == true,
      create: json['create'] == true,
      update: json['update'] == true,
      delete: json['delete'] == true,
      export: json['export'] == true,
      courseIds: _adminIntList(scope['courseIds']),
      teamIds: _adminIntList(scope['teamIds']),
    );
  }

  static const none = AdminModuleGrant();

  final bool view;
  final bool create;
  final bool update;
  final bool delete;
  final bool export;
  final List<int> courseIds;
  final List<int> teamIds;

  bool get hasAnyAction => view || create || update || delete || export;
  bool get hasAnyScope => courseIds.isNotEmpty || teamIds.isNotEmpty;

  /// All actions granted on every scope.
  bool get isFull => view && create && update && delete && export;

  AdminModuleGrant copyWith({
    bool? view,
    bool? create,
    bool? update,
    bool? delete,
    bool? export,
    List<int>? courseIds,
    List<int>? teamIds,
  }) {
    return AdminModuleGrant(
      view: view ?? this.view,
      create: create ?? this.create,
      update: update ?? this.update,
      delete: delete ?? this.delete,
      export: export ?? this.export,
      courseIds: courseIds ?? this.courseIds,
      teamIds: teamIds ?? this.teamIds,
    );
  }

  Map<String, dynamic> toJson() => {
    'view': view,
    'create': create,
    'update': update,
    'delete': delete,
    'export': export,
    'scope': {'courseIds': courseIds, 'teamIds': teamIds},
  };
}

/// Supervisor grants loaded from `GET /admin/users/{id}/permissions`.
///
/// Keeps the full module × action × scope payload so the editor can round-trip
/// permissions without losing actions or scopes.
class AdminUserPermissions {
  const AdminUserPermissions({
    required this.isAdmin,
    this.modules = const {},
    this.abilities = const {},
  });

  factory AdminUserPermissions.fromJson(Map<String, dynamic> json) {
    final modulesJson = _adminStringMap(json['modules']);
    final rawAbilities = json['specialAbilities'] ?? json['abilities'];
    return AdminUserPermissions(
      isAdmin: json['isAdmin'] == true,
      modules: {
        for (final entry in modulesJson.entries)
          if (entry.value is Map)
            entry.key: AdminModuleGrant.fromJson(_adminStringMap(entry.value)),
      },
      abilities: {
        for (final item in (rawAbilities is List ? rawAbilities : const []))
          '$item',
      },
    );
  }

  /// The twelve permission-matrix modules (plus Quran certificates).
  static const moduleKeys = [
    'students',
    'attendance',
    'memorization',
    'recitation',
    'matn',
    'points',
    'exams',
    'distributions',
    'teams',
    'courses',
    'reports',
    'imports',
    'quranCertificates',
  ];

  final bool isAdmin;
  final Map<String, AdminModuleGrant> modules;
  final Set<String> abilities;

  bool get isSupervisor =>
      isAdmin ||
      modules.values.any((grant) => grant.hasAnyAction) ||
      abilities.isNotEmpty;

  bool viewEnabled(String module) =>
      isAdmin || (modules[module]?.view ?? false);

  AdminModuleGrant actionsFor(String module) =>
      modules[module] ?? AdminModuleGrant.none;

  AdminUserPermissions copyWith({
    bool? isAdmin,
    Map<String, AdminModuleGrant>? modules,
    Set<String>? abilities,
  }) {
    return AdminUserPermissions(
      isAdmin: isAdmin ?? this.isAdmin,
      modules: modules ?? this.modules,
      abilities: abilities ?? this.abilities,
    );
  }
}

Map<String, dynamic> _adminStringMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<int> _adminIntList(dynamic value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is num) item.toInt(),
  ];
}

/// A team link of a teacher (`GET /teachers/{id}`).
class AdminTeamRef {
  const AdminTeamRef({required this.id, required this.name});

  final int id;
  final String name;
}

/// Teacher identity + linked teams (`GET /teachers/{id}`).
class AdminTeacherDetail {
  const AdminTeacherDetail({
    required this.id,
    required this.name,
    this.userId,
    this.teams = const [],
  });

  final int id;
  final String name;
  final int? userId;
  final List<AdminTeamRef> teams;
}

/// One page of a server-paginated list.
class PagedResult<T> {
  const PagedResult({
    required this.items,
    required this.page,
    required this.hasMore,
    required this.total,
  });

  final List<T> items;
  final int page;
  final bool hasMore;
  final int total;
}

/// An active account that can be assigned as a team teacher.
class TeacherCandidate {
  const TeacherCandidate({
    required this.userId,
    required this.name,
    required this.username,
    required this.role,
    this.teacherId,
  });

  final int userId;
  final String name;
  final String username;
  final String role;
  final int? teacherId;

  String get displayName {
    final n = name.trim();
    final u = username.trim();
    if (n.isNotEmpty && n != u) return n;
    if (u.isNotEmpty) return '@$u';
    if (n.isNotEmpty) return n;
    return 'حساب بدون اسم';
  }

  String get usernameLabel {
    final value = username.trim();
    if (value.isEmpty || value == name.trim()) return '';
    return '@$value';
  }
}
