import 'package:raqim/core/network/api_mappers.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_recipient_resolver.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_data.dart';

/// Parses `POST /messages/preview` (api-contract §9.3) and turns the structured
/// payload into the same [WhatsAppGroupMessageData] the message formatter
/// consumes.
///
/// The request is paged server-side; [buildCourse] / [buildSession] walk every
/// page (`pageSize = 500`) and merge students, recipients and excluded rows.
/// They return `null` only when the server does not expose the endpoint, so
/// the builders can fall back to the legacy per-student reads.
class WhatsAppPreviewAdapter {
  WhatsAppPreviewAdapter(this.repository);

  static const int _pageSize = 500;
  static const int _maxPages = 200;
  static const int _maxLines = 3;

  final AdminRepository repository;

  Future<List<WhatsAppPreviewGroup>?> buildCourse({
    required int courseId,
    required String courseName,
    required String dateLabel,
    Set<int>? studentIds,
    bool includeLinks = true,
    bool allPhones = true,
    bool applyAbsenceThreshold = false,
  }) async {
    final snapshot = await _load(
      scope: 'course',
      scopeRef: {'courseId': courseId},
      template: 'courseSummary',
      includeLinks: includeLinks,
      allPhones: allPhones,
      applyAbsenceThreshold: applyAbsenceThreshold,
    );
    if (snapshot == null) return null;
    return courseGroups(
      snapshot,
      courseName: courseName,
      dateLabel: dateLabel,
      studentIds: studentIds == null || studentIds.isEmpty ? null : studentIds,
      includeLinks: includeLinks,
    );
  }

  Future<List<WhatsAppPreviewGroup>?> buildSession({
    required int sessionId,
    required String courseName,
    required String dateLabel,
    Set<int>? studentIds,
    bool includeLinks = true,
    bool allPhones = true,
    bool applyAbsenceThreshold = false,
  }) async {
    final snapshot = await _load(
      scope: 'session',
      scopeRef: {'sessionId': sessionId},
      template: 'sessionSummary',
      includeLinks: includeLinks,
      allPhones: allPhones,
      applyAbsenceThreshold: applyAbsenceThreshold,
    );
    if (snapshot == null) return null;
    return sessionGroups(
      snapshot,
      courseName: courseName,
      dateLabel: dateLabel,
      studentIds: studentIds,
      includeLinks: includeLinks,
    );
  }

  Future<WhatsAppPreviewSnapshot?> _load({
    required String scope,
    required Map<String, dynamic> scopeRef,
    required String template,
    required bool includeLinks,
    required bool allPhones,
    required bool applyAbsenceThreshold,
  }) async {
    final pages = <Map<String, dynamic>>[];
    var page = 1;
    while (page <= _maxPages) {
      final json = await repository.messagePreview({
        'scope': scope,
        'scopeRef': scopeRef,
        'template': template,
        'options': {
          'includeExcluded': true,
          'includeLinks': includeLinks,
          'allPhones': allPhones,
          'groupByGuardian': true,
          'applyAbsenceThreshold': applyAbsenceThreshold,
          'page': page,
          'pageSize': _pageSize,
        },
      });
      if (json == null) return null;
      // A well-formed preview always carries both arrays, even when empty.
      // Anything else means we hit a different route and must fall back.
      if (json['students'] is! List && json['results'] is! List) return null;
      pages.add(json);
      if (json['hasMore'] != true) break;
      final echoed = asInt(json['page'], page);
      page = echoed >= page ? echoed + 1 : page + 1;
    }
    return WhatsAppPreviewSnapshot.fromPages(pages);
  }

  /// Course groups from an already parsed snapshot (used by tests too).
  static List<WhatsAppPreviewGroup> courseGroups(
    WhatsAppPreviewSnapshot snapshot, {
    required String courseName,
    required String dateLabel,
    Set<int>? studentIds,
    bool includeLinks = true,
  }) {
    return _groups(
      snapshot,
      courseName: courseName,
      dateLabel: dateLabel,
      // An empty selection on the course screen means "every candidate".
      studentIds: studentIds == null || studentIds.isEmpty ? null : studentIds,
      includeLinks: includeLinks,
      studentData: _courseStudent,
    );
  }

  /// Session groups from an already parsed snapshot (used by tests too).
  static List<WhatsAppPreviewGroup> sessionGroups(
    WhatsAppPreviewSnapshot snapshot, {
    required String courseName,
    required String dateLabel,
    Set<int>? studentIds,
    bool includeLinks = true,
  }) {
    return _groups(
      snapshot,
      courseName: courseName,
      dateLabel: dateLabel,
      studentIds: studentIds,
      includeLinks: includeLinks,
      studentData: _sessionStudent,
    );
  }

  static List<WhatsAppPreviewGroup> _groups(
    WhatsAppPreviewSnapshot snapshot, {
    required String courseName,
    required String dateLabel,
    required Set<int>? studentIds,
    required bool includeLinks,
    required WhatsAppStudentMessageData Function(
      WhatsAppPreviewStudent student,
      String? linkUrl,
    )
    studentData,
  }) {
    final studentsById = {
      for (final student in snapshot.students) student.studentId: student,
    };
    final groups = <WhatsAppPreviewGroup>[];
    for (final result in snapshot.results) {
      final phone = result.phone.trim();
      if (phone.isEmpty) continue;
      final ids = <int>[
        for (final id in result.studentIds)
          if (studentIds == null || studentIds.contains(id)) id,
      ];
      if (ids.isEmpty) continue;
      final linkUrl = includeLinks ? result.linkUrl : null;
      final students = <WhatsAppStudentMessageData>[];
      for (final id in ids) {
        final student = studentsById[id];
        if (student == null) continue;
        students.add(studentData(student, linkUrl));
      }
      if (students.isEmpty) continue;
      final phoneLabel = _phoneLabel(result, studentsById);
      groups.add(
        WhatsAppPreviewGroup(
          phoneLabel: phoneLabel,
          group: WhatsAppGroupMessageData(
            phoneE164: phone,
            guardianName: _guardianName(result.studentNames, phoneLabel),
            students: students,
            courseName: courseName,
            dateLabel: dateLabel,
            linkUrl: linkUrl,
          ),
        ),
      );
    }
    return groups;
  }

  static WhatsAppStudentMessageData _courseStudent(
    WhatsAppPreviewStudent student,
    String? linkUrl,
  ) {
    return WhatsAppStudentMessageData(
      studentId: student.studentId,
      name: _studentName(student.name),
      attendancePercent: _compact(student.attendance.percent),
      presentCount: student.attendance.present,
      totalSessions: student.attendance.total,
      pagesHeard: student.quran.pagesHeard,
      pagesMemorized: student.quran.pagesMemorized,
      quranLines: _courseQuranLines(student.quran.lines),
      matnLines: _clip(student.matn.lines),
      examLines: _examLines(student.exams),
      certificateLines: _certificateLines(student.certificates),
      transactionLines: _transactionLines(student.transactions),
      pointsTotal: student.points.total.round(),
      pointsBreakdown: _breakdown(student.points),
      consecutiveAbsences: student.absence.consecutive > 0
          ? student.absence.consecutive
          : null,
      linkUrl: linkUrl,
    );
  }

  static WhatsAppStudentMessageData _sessionStudent(
    WhatsAppPreviewStudent student,
    String? linkUrl,
  ) {
    final session = student.session;
    final status = session == null
        ? null
        : session.status == 'absent'
        ? 'غائب'
        : session.category == 'late'
        ? 'متأخر'
        : 'حاضر';
    return WhatsAppStudentMessageData(
      studentId: student.studentId,
      name: _studentName(student.name),
      attendanceStatus: status,
      attendanceTime: status == 'غائب'
          ? null
          : _arrivalLabel(session?.arrivalTime),
      consecutiveAbsences: student.absence.consecutive > 0
          ? student.absence.consecutive
          : null,
      attendancePercent: _compact(student.attendance.percent),
      presentCount: student.attendance.present,
      totalSessions: student.attendance.total,
      quranLines: _sessionQuranLines(session),
      matnLines: _sessionMatnLines(session),
      transactionLines: _transactionLines(
        session?.transactions ?? const <Map<String, dynamic>>[],
      ),
      pointsTotal: student.points.total.round(),
      pointsBreakdown: _breakdown(student.points),
      linkUrl: linkUrl,
    );
  }

  static WhatsAppPointsBreakdown _breakdown(WhatsAppPreviewPoints points) {
    return WhatsAppPointsBreakdown(
      attendance: points.attendance.round(),
      memorization: points.memorization.round(),
      matn: points.matn.round(),
      exams: points.exams.round(),
      certificates: points.certificates.round(),
      reward: points.reward.round(),
      penalty: points.penalty.round(),
      total: points.total.round(),
    );
  }

  static List<String> _examLines(List<Map<String, dynamic>> exams) {
    final lines = <String>[];
    for (final exam in exams) {
      final subject = asString(exam['subject']).trim();
      final maxMark = asInt(exam['maxMark']);
      if (subject.isEmpty || maxMark <= 0) continue;
      final mark = _compact(asDouble(exam['mark']));
      lines.add('اختبار $subject: $mark/$maxMark');
      if (lines.length == _maxLines) break;
    }
    return lines;
  }

  static List<String> _certificateLines(
    List<Map<String, dynamic>> certificates,
  ) {
    final lines = <String>[];
    for (final certificate in certificates) {
      final from = asInt(certificate['juzFrom']);
      final to = asInt(certificate['juzTo']);
      if (from <= 0 && to <= 0) continue;
      final mark = _compact(asDouble(certificate['mark']));
      lines.add('شهادة الجزء $from–$to: $mark%');
      if (lines.length == _maxLines) break;
    }
    return lines;
  }

  static List<String> _transactionLines(List<Map<String, dynamic>> items) {
    final lines = <String>[];
    for (final item in items) {
      final description = asString(item['description']).trim();
      final label = description.isNotEmpty
          ? description
          : _transactionTypeLabel(asString(item['type']).trim());
      final value = asInt(item['value']);
      lines.add('$label: ${value > 0 ? '+' : ''}$value');
      if (lines.length == _maxLines) break;
    }
    return lines;
  }

  /// Course memorization arrives as a free-form line, usually
  /// `ص12 — يوسف`. Turn that into `سورة يوسف — ص 12`; leave anything else
  /// untouched so an unexpected backend shape still reaches the parent.
  static List<String> _courseQuranLines(List<String> lines) {
    final out = <String>[];
    for (final line in lines) {
      final text = _courseQuranLine(line);
      if (text.isEmpty) continue;
      out.add(text);
      if (out.length == _maxLines) break;
    }
    return out;
  }

  static String _courseQuranLine(String raw) {
    final text = raw.trim();
    final match = RegExp(r'^ص\s*(\d+)\s*[—–-]\s*([^—–]+)$').firstMatch(text);
    if (match == null) return text;
    final page = int.tryParse(match.group(1) ?? '');
    final surah = _stripSurahPrefix(match.group(2) ?? '');
    if (page == null || page <= 0 || surah.isEmpty) return text;
    return 'سورة $surah — ص $page';
  }

  static String _stripSurahPrefix(String value) {
    final text = value.trim();
    return text.startsWith('سورة ')
        ? text.substring('سورة '.length).trim()
        : text;
  }

  static String _sessionQuranLine(
    int page,
    String surah, {
    required int rating,
  }) {
    final name = _stripSurahPrefix(surah);
    final base = name.isEmpty ? 'ص $page' : 'سورة $name — ص $page';
    return rating > 0 ? '$base · تقييم $rating' : base;
  }

  static List<String> _sessionQuranLines(WhatsAppPreviewSession? session) {
    if (session == null) return const [];
    final lines = <String>[];
    for (final record in session.quranRecords) {
      final page = asInt(record['page']);
      if (page <= 0) continue;
      lines.add(
        _sessionQuranLine(
          page,
          asString(record['surah']).trim(),
          rating: asInt(record['rating']),
        ),
      );
      if (lines.length == _maxLines) break;
    }
    return lines;
  }

  static List<String> _sessionMatnLines(WhatsAppPreviewSession? session) {
    if (session == null) return const [];
    final lines = <String>[];
    for (final record in session.matnRecords) {
      final name = _stripMatnPrefix(asString(record['name']));
      if (name.isEmpty) continue;
      final lastVerse = asInt(record['lastVerse']);
      final totalVerses = asInt(record['totalVerses']);
      lines.add(
        totalVerses > 0
            ? '$name — $lastVerse/$totalVerses'
            : '$name — البيت $lastVerse',
      );
      if (lines.length == _maxLines) break;
    }
    return lines;
  }

  static String _stripMatnPrefix(String value) {
    var text = value.trim();
    while (true) {
      final next = text.replaceFirst(RegExp(r'^(?:متن\s*[:：]\s*|متن\s+)'), '');
      if (next == text) break;
      text = next.trim();
    }
    return text;
  }

  static String _transactionTypeLabel(String raw) {
    return switch (raw) {
      'reward' => 'مكافأة',
      'penalty' => 'عقوبة',
      'purchase' => 'شراء',
      'collection' => 'تحصيل',
      'incomeExpense' || 'income_expense' => 'دخل صرف',
      '' => 'معاملة',
      _ => raw,
    };
  }

  static String? _arrivalLabel(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return null;
    final match = RegExp(r'T(\d{1,2}):(\d{2})').firstMatch(text);
    if (match == null) return null;
    final hour = int.tryParse(match.group(1) ?? '');
    final minute = int.tryParse(match.group(2) ?? '');
    if (hour == null || minute == null) return null;
    return timeLabel(DateTime(2000, 1, 1, hour, minute));
  }

  /// Same `h:mm ص/م` label the fallback builder uses.
  static String timeLabel(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour < 12 ? 'ص' : 'م';
    return '$hour:$minute $period';
  }

  static String _phoneLabel(
    WhatsAppPreviewResult result,
    Map<int, WhatsAppPreviewStudent> studentsById,
  ) {
    for (final id in result.studentIds) {
      final student = studentsById[id];
      if (student == null) continue;
      for (final phone in student.phones) {
        final matches =
            phone.phoneE164 == result.phone ||
            (phone.phone.isNotEmpty && phone.phone == result.phone);
        if (!matches) continue;
        return phone.type == 'student'
            ? WhatsAppPhoneBook.studentLabel
            : WhatsAppPhoneBook.parentLabel;
      }
    }
    return WhatsAppPhoneBook.parentLabel;
  }

  static String _guardianName(List<String> names, String fallback) {
    for (final name in names) {
      final text = name.trim();
      if (text.isNotEmpty) return text;
    }
    return fallback;
  }

  static String _studentName(String name) {
    final text = name.trim();
    return text.isEmpty ? 'طالب' : text;
  }

  static List<String> _clip(List<String> lines) {
    final out = <String>[];
    for (final line in lines) {
      final text = line.trim();
      if (text.isEmpty) continue;
      out.add(text);
      if (out.length == _maxLines) break;
    }
    return out;
  }

  static num _compact(double value) {
    if (value == value.roundToDouble()) return value.round();
    return value;
  }
}

/// One group plus the label of the phone it belongs to.
class WhatsAppPreviewGroup {
  const WhatsAppPreviewGroup({required this.group, required this.phoneLabel});

  final WhatsAppGroupMessageData group;
  final String phoneLabel;
}

/// Merged pages of a preview response.
class WhatsAppPreviewSnapshot {
  const WhatsAppPreviewSnapshot({
    required this.students,
    required this.results,
    required this.excluded,
    required this.page,
    required this.pageSize,
    required this.hasMore,
  });

  factory WhatsAppPreviewSnapshot.fromPages(
    Iterable<Map<String, dynamic>> pages,
  ) {
    final students = <int, WhatsAppPreviewStudent>{};
    final results = <String, WhatsAppPreviewResult>{};
    final excluded = <Map<String, dynamic>>[];
    var page = 1;
    var pageSize = 500;
    var hasMore = false;

    for (final raw in pages) {
      page = asInt(raw['page'], page);
      pageSize = asInt(raw['pageSize'], pageSize);
      hasMore = raw['hasMore'] == true;

      for (final item in asMapList(raw['students'])) {
        final student = WhatsAppPreviewStudent.fromJson(item);
        if (student.studentId == 0) continue;
        students[student.studentId] = student;
      }

      for (final item in asMapList(raw['results'])) {
        final result = WhatsAppPreviewResult.fromJson(item);
        if (result.phone.isEmpty) continue;
        final key = result.recipientKey.isNotEmpty
            ? result.recipientKey
            : result.phone;
        final existing = results[key];
        results[key] = existing == null ? result : existing.mergeWith(result);
      }

      excluded.addAll(asMapList(raw['excluded']));
    }

    return WhatsAppPreviewSnapshot(
      students: students.values.toList(growable: false),
      results: results.values.toList(growable: false),
      excluded: List<Map<String, dynamic>>.unmodifiable(excluded),
      page: page,
      pageSize: pageSize,
      hasMore: hasMore,
    );
  }

  final List<WhatsAppPreviewStudent> students;
  final List<WhatsAppPreviewResult> results;
  final List<Map<String, dynamic>> excluded;
  final int page;
  final int pageSize;
  final bool hasMore;
}

class WhatsAppPreviewStudent {
  const WhatsAppPreviewStudent({
    required this.studentId,
    required this.name,
    required this.active,
    required this.primaryPhoneE164,
    required this.phones,
    required this.attendance,
    required this.absence,
    required this.points,
    required this.quran,
    required this.matn,
    required this.exams,
    required this.certificates,
    required this.transactions,
    required this.session,
  });

  factory WhatsAppPreviewStudent.fromJson(Map<String, dynamic> json) {
    final rawSession = json['session'];
    return WhatsAppPreviewStudent(
      studentId: asInt(json['studentId'] ?? json['id']),
      name: asString(json['name']),
      active: json['active'] != false,
      primaryPhoneE164: _optionalString(json['primaryPhoneE164']),
      phones: [
        for (final item in asMapList(json['phones']))
          WhatsAppPreviewPhone.fromJson(item),
      ],
      attendance: WhatsAppPreviewAttendance.fromJson(asMap(json['attendance'])),
      absence: WhatsAppPreviewAbsence.fromJson(asMap(json['absence'])),
      points: WhatsAppPreviewPoints.fromJson(asMap(json['points'])),
      quran: WhatsAppPreviewQuran.fromJson(asMap(json['quran'])),
      matn: WhatsAppPreviewMatn.fromJson(asMap(json['matn'])),
      exams: asMapList(json['exams']),
      certificates: asMapList(json['certificates']),
      transactions: asMapList(json['transactions']),
      session: rawSession is Map
          ? WhatsAppPreviewSession.fromJson(asMap(rawSession))
          : null,
    );
  }

  final int studentId;
  final String name;
  final bool active;
  final String? primaryPhoneE164;
  final List<WhatsAppPreviewPhone> phones;
  final WhatsAppPreviewAttendance attendance;
  final WhatsAppPreviewAbsence absence;
  final WhatsAppPreviewPoints points;
  final WhatsAppPreviewQuran quran;
  final WhatsAppPreviewMatn matn;
  final List<Map<String, dynamic>> exams;
  final List<Map<String, dynamic>> certificates;
  final List<Map<String, dynamic>> transactions;
  final WhatsAppPreviewSession? session;
}

class WhatsAppPreviewPhone {
  const WhatsAppPreviewPhone({
    required this.id,
    required this.phone,
    required this.phoneE164,
    required this.type,
    required this.isPrimary,
    required this.eligible,
    required this.reasonCode,
  });

  factory WhatsAppPreviewPhone.fromJson(Map<String, dynamic> json) {
    return WhatsAppPreviewPhone(
      id: asInt(json['id']),
      phone: asString(json['phone']),
      phoneE164: asString(json['phoneE164']),
      type: asString(json['type']),
      isPrimary: json['isPrimary'] == true,
      eligible: json['eligible'] != false,
      reasonCode: _optionalString(json['reasonCode']),
    );
  }

  final int id;
  final String phone;
  final String phoneE164;
  final String type;
  final bool isPrimary;
  final bool eligible;
  final String? reasonCode;
}

class WhatsAppPreviewAttendance {
  const WhatsAppPreviewAttendance({
    required this.present,
    required this.absent,
    required this.late,
    required this.total,
    required this.percent,
  });

  factory WhatsAppPreviewAttendance.fromJson(Map<String, dynamic> json) {
    return WhatsAppPreviewAttendance(
      present: asInt(json['present']),
      absent: asInt(json['absent']),
      late: asInt(json['late']),
      total: asInt(json['total']),
      percent: asDouble(json['percent']),
    );
  }

  final int present;
  final int absent;
  final int late;
  final int total;
  final double percent;
}

class WhatsAppPreviewAbsence {
  const WhatsAppPreviewAbsence({
    required this.consecutive,
    required this.threshold,
    required this.exceeded,
    required this.neverAttended,
  });

  factory WhatsAppPreviewAbsence.fromJson(Map<String, dynamic> json) {
    return WhatsAppPreviewAbsence(
      consecutive: asInt(json['consecutive']),
      threshold: asInt(json['threshold']),
      exceeded: json['exceeded'] == true,
      neverAttended: json['neverAttended'] == true,
    );
  }

  final int consecutive;
  final int threshold;
  final bool exceeded;
  final bool neverAttended;
}

class WhatsAppPreviewPoints {
  const WhatsAppPreviewPoints({
    required this.attendance,
    required this.memorization,
    required this.matn,
    required this.exams,
    required this.certificates,
    required this.reward,
    required this.penalty,
    required this.purchase,
    required this.collection,
    required this.calculated,
    required this.total,
    required this.purchaseBalance,
  });

  factory WhatsAppPreviewPoints.fromJson(Map<String, dynamic> json) {
    return WhatsAppPreviewPoints(
      attendance: asDouble(json['attendance']),
      memorization: asDouble(json['memorization']),
      matn: asDouble(json['matn']),
      exams: asDouble(json['exams']),
      certificates: asDouble(json['certificates']),
      reward: asDouble(json['reward']),
      penalty: asDouble(json['penalty']),
      purchase: asDouble(json['purchase']),
      collection: asDouble(json['collection']),
      calculated: asDouble(json['calculated']),
      total: asDouble(json['total']),
      purchaseBalance: asDouble(json['purchaseBalance']),
    );
  }

  final double attendance;
  final double memorization;
  final double matn;
  final double exams;
  final double certificates;
  final double reward;
  final double penalty;
  final double purchase;
  final double collection;
  final double calculated;
  final double total;
  final double purchaseBalance;
}

class WhatsAppPreviewQuran {
  const WhatsAppPreviewQuran({
    required this.pagesHeard,
    required this.pagesMemorized,
    required this.lines,
  });

  factory WhatsAppPreviewQuran.fromJson(Map<String, dynamic> json) {
    return WhatsAppPreviewQuran(
      pagesHeard: asInt(json['pagesHeard']),
      pagesMemorized: asInt(json['pagesMemorized']),
      lines: _strings(json['lines']),
    );
  }

  final int pagesHeard;
  final int pagesMemorized;
  final List<String> lines;
}

class WhatsAppPreviewMatn {
  const WhatsAppPreviewMatn({required this.lines});

  factory WhatsAppPreviewMatn.fromJson(Map<String, dynamic> json) {
    return WhatsAppPreviewMatn(lines: _strings(json['lines']));
  }

  final List<String> lines;
}

class WhatsAppPreviewSession {
  const WhatsAppPreviewSession({
    required this.status,
    required this.arrivalTime,
    required this.category,
    required this.points,
    required this.quranRecords,
    required this.matnRecords,
    required this.transactions,
  });

  factory WhatsAppPreviewSession.fromJson(Map<String, dynamic> json) {
    final records = asMap(json['records']);
    return WhatsAppPreviewSession(
      status: asString(json['status']),
      arrivalTime: _optionalString(json['arrivalTime']),
      category: _optionalString(json['category']),
      points: asInt(json['points']),
      quranRecords: asMapList(records['quran']),
      matnRecords: asMapList(records['matn']),
      transactions: asMapList(records['transactions']),
    );
  }

  final String status;
  final String? arrivalTime;
  final String? category;
  final int points;
  final List<Map<String, dynamic>> quranRecords;
  final List<Map<String, dynamic>> matnRecords;
  final List<Map<String, dynamic>> transactions;
}

class WhatsAppPreviewResult {
  const WhatsAppPreviewResult({
    required this.recipientKey,
    required this.phone,
    required this.isPrimary,
    required this.studentIds,
    required this.studentNames,
    required this.mergedCount,
    required this.eligibility,
    required this.linkUrl,
  });

  factory WhatsAppPreviewResult.fromJson(Map<String, dynamic> json) {
    final link = asMap(json['link']);
    return WhatsAppPreviewResult(
      recipientKey: asString(json['recipientKey']),
      phone: asString(json['phone']),
      isPrimary: json['isPrimary'] == true,
      studentIds: _ints(json['studentIds']),
      studentNames: _strings(json['studentNames']),
      mergedCount: asInt(json['mergedCount']),
      eligibility: asString(json['eligibility']),
      linkUrl: _optionalString(link['url']),
    );
  }

  final String recipientKey;
  final String phone;
  final bool isPrimary;
  final List<int> studentIds;
  final List<String> studentNames;
  final int mergedCount;
  final String eligibility;
  final String? linkUrl;

  /// Siblings sharing one guardian phone can land on two different pages; the
  /// merged snapshot keeps them in a single recipient.
  WhatsAppPreviewResult mergeWith(WhatsAppPreviewResult other) {
    final ids = [...studentIds];
    for (final id in other.studentIds) {
      if (!ids.contains(id)) ids.add(id);
    }
    final names = [...studentNames];
    for (final name in other.studentNames) {
      if (!names.contains(name)) names.add(name);
    }
    return WhatsAppPreviewResult(
      recipientKey: recipientKey,
      phone: phone,
      isPrimary: isPrimary || other.isPrimary,
      studentIds: ids,
      studentNames: names,
      mergedCount: ids.length,
      eligibility: other.eligibility.isNotEmpty
          ? other.eligibility
          : eligibility,
      linkUrl: linkUrl ?? other.linkUrl,
    );
  }
}

List<int> _ints(dynamic value) {
  if (value is! List) return const [];
  final out = <int>[];
  for (final item in value) {
    if (item is int) {
      out.add(item);
    } else if (item is num) {
      out.add(item.toInt());
    } else if (item is String) {
      final parsed = int.tryParse(item);
      if (parsed != null) out.add(parsed);
    }
  }
  return out;
}

List<String> _strings(dynamic value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is String) item,
  ];
}

String? _optionalString(dynamic value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}
