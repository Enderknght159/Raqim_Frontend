import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/student/domain/student_stats.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_preview_adapter.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_recipient_resolver.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_data.dart';

class WhatsAppCourseMessageBuilder {
  WhatsAppCourseMessageBuilder(this.repository, {WhatsAppPhoneBook? phoneBook})
    : phoneBook = phoneBook ?? WhatsAppPhoneBook(repository);

  final AdminRepository repository;
  final WhatsAppPhoneBook phoneBook;

  Future<List<WhatsAppGroupMessageData>> build({
    required int courseId,
    required String courseName,
    required String dateLabel,
    required List<int> studentIds,
    Map<int, String?>? linksByStudent,
    bool includeLinks = true,
    bool allPhones = true,
    bool applyAbsenceThreshold = false,
  }) async {
    final preview = await _preview(
      courseId: courseId,
      courseName: courseName,
      dateLabel: dateLabel,
      studentIds: studentIds,
      includeLinks: includeLinks,
      allPhones: allPhones,
      applyAbsenceThreshold: applyAbsenceThreshold,
    );
    if (preview != null) return preview;

    // The legacy path is self-sufficient: an empty selection means "every
    // candidate in the course", exactly like the preview route.
    var ids = <int>{...studentIds}.toList(growable: false);
    if (ids.isEmpty) {
      try {
        final board = await repository.leaderboard(courseId);
        ids = [for (final entry in board.entries) entry.student.id];
      } catch (_) {
        ids = const [];
      }
    }
    final links = includeLinks
        ? linksByStudent ?? await _fetchLinks(courseId)
        : const <int, String?>{};

    final names = await _studentNames();
    final loads = await _inBatches(
      ids,
      (id) => _loadStudent(
        courseId: courseId,
        id: id,
        name: names[id] ?? 'طالب $id',
        linkUrl: _clean(links[id]),
      ),
    );

    final groups = <String, _Group>{};
    for (final load in loads) {
      if (load == null) continue;
      for (final phone in load.phones) {
        groups.putIfAbsent(phone.e164, () => _Group(phone)).add(load.student);
      }
    }

    return [
      for (final group in groups.values)
        WhatsAppGroupMessageData(
          phoneE164: group.phone.e164,
          guardianName: _guardianName(group),
          students: group.students,
          courseName: courseName,
          dateLabel: dateLabel,
          linkUrl: group.linkUrl,
        ),
    ];
  }

  /// Links for the legacy path when the screen no longer prefetches them.
  /// A failure is silent: messages are still built without a link.
  Future<Map<int, String?>> _fetchLinks(int courseId) async {
    final links = <int, String?>{};
    try {
      for (final row in await repository.courseMessages(courseId)) {
        final id = row.studentId;
        if (id == null) continue;
        links.putIfAbsent(id, () => row.linkUrl);
      }
    } catch (_) {
      // Best-effort only.
    }
    return links;
  }

  /// One aggregate call per page. `null` means the server has no preview
  /// route (or it failed), so the caller keeps the legacy per-student path.
  Future<List<WhatsAppGroupMessageData>?> _preview({
    required int courseId,
    required String courseName,
    required String dateLabel,
    required List<int> studentIds,
    required bool includeLinks,
    required bool allPhones,
    required bool applyAbsenceThreshold,
  }) async {
    try {
      final groups = await WhatsAppPreviewAdapter(repository).buildCourse(
        courseId: courseId,
        courseName: courseName,
        dateLabel: dateLabel,
        studentIds: studentIds.isEmpty ? null : studentIds.toSet(),
        includeLinks: includeLinks,
        allPhones: allPhones,
        applyAbsenceThreshold: applyAbsenceThreshold,
      );
      if (groups == null) return null;
      return [for (final group in groups) group.group];
    } catch (_) {
      return null;
    }
  }

  Future<({List<WhatsAppPhone> phones, WhatsAppStudentMessageData student})?>
  _loadStudent({
    required int courseId,
    required int id,
    required String name,
    required String? linkUrl,
  }) async {
    try {
      final bundle = await repository.studentCourseBundle(courseId, id);
      final phones = await phoneBook.numbersFor(id);
      return (
        phones: phones,
        student: _studentData(
          id: id,
          name: name,
          bundle: bundle,
          linkUrl: linkUrl,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Runs at most 4 students at once and keeps results in input order.
  static Future<List<T?>> _inBatches<T>(
    List<int> ids,
    Future<T?> Function(int id) load,
  ) async {
    const size = 4;
    final results = List<T?>.filled(ids.length, null);
    for (var start = 0; start < ids.length; start += size) {
      final end = start + size < ids.length ? start + size : ids.length;
      await Future.wait([
        for (var i = start; i < end; i++)
          load(ids[i])
              .then<void>((value) {
                results[i] = value;
              })
              .catchError((Object _) {}),
      ]);
    }
    return results;
  }

  WhatsAppStudentMessageData _studentData({
    required int id,
    required String name,
    required StudentCourseBundle bundle,
    String? linkUrl,
  }) {
    final attendance = bundle.attendanceSummary;
    final points = bundle.breakdown;
    final memorizations = [...bundle.memorizations];

    var pagesHeard = 0;
    for (final m in memorizations) {
      pagesHeard += m.parts <= 0 ? 1 : m.parts;
    }
    final pagesMemorized = memorizations.map((m) => m.page).toSet().length;

    memorizations.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.page.compareTo(a.page);
    });

    return WhatsAppStudentMessageData(
      studentId: id,
      name: name,
      attendancePercent: attendance.percentage,
      presentCount: attendance.attended,
      totalSessions: attendance.totalSessions,
      pagesHeard: pagesHeard,
      pagesMemorized: pagesMemorized,
      quranLines: [
        for (final m in memorizations.take(3))
          _quranLine(page: m.page, surah: m.surah, rating: m.rating),
      ],
      matnLines: _matnLines(bundle),
      examLines: _examLines(bundle),
      certificateLines: _certificateLines(bundle),
      transactionLines: _transactionLines(bundle),
      pointsTotal: points.total,
      pointsBreakdown: WhatsAppPointsBreakdown(
        attendance: points.attendance,
        memorization: points.memorization,
        matn: points.matn,
        exams: points.exams,
        certificates: points.certificates,
        reward: points.reward,
        penalty: points.penalty,
        total: points.total,
      ),
      linkUrl: linkUrl,
    );
  }

  List<String> _matnLines(StudentCourseBundle bundle) {
    final matnById = {for (final m in bundle.matns) m.id: m};
    return [
      for (final r in bundle.matnRecitations.reversed.take(3))
        _matnLine(
          name: matnById[r.matnId]?.name,
          lastVerse: r.lastVerse,
          totalVerses: matnById[r.matnId]?.totalVerses,
        ),
    ];
  }

  static String _quranLine({
    required int page,
    required String surah,
    required int rating,
  }) {
    final name = _stripSurahPrefix(surah);
    final base = name.isEmpty ? 'ص $page' : 'سورة $name — ص $page';
    return rating > 0 ? '$base · تقييم $rating' : base;
  }

  static String _matnLine({
    String? name,
    required int lastVerse,
    int? totalVerses,
  }) {
    final label = _stripMatnPrefix(name ?? 'متن');
    final total = totalVerses ?? 0;
    return total > 0
        ? '$label — $lastVerse/$total'
        : '$label — البيت $lastVerse';
  }

  static String _stripSurahPrefix(String value) {
    final text = value.trim();
    return text.startsWith('سورة ')
        ? text.substring('سورة '.length).trim()
        : text;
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

  List<String> _examLines(StudentCourseBundle bundle) {
    final examById = {for (final e in bundle.exams) e.id: e};
    final submissions = [...bundle.examSubmissions]
      ..sort((a, b) => b.date.compareTo(a.date));
    final lines = <String>[];
    for (final sub in submissions) {
      final exam = examById[sub.examId];
      if (exam == null) continue;
      lines.add(
        'اختبار ${exam.subjectName}: ${_mark(sub.mark)}/${exam.maxMark}',
      );
      if (lines.length == 3) break;
    }
    return lines;
  }

  List<String> _certificateLines(StudentCourseBundle bundle) {
    final certificates = [...bundle.certificates]
      ..sort((a, b) => b.date.compareTo(a.date));
    return [
      for (final c in certificates.take(3))
        'شهادة الجزء ${c.startJuz}–${c.endJuz}: ${c.mark}%',
    ];
  }

  List<String> _transactionLines(StudentCourseBundle bundle) {
    final transactions = [...bundle.transactions]
      ..sort((a, b) => b.date.compareTo(a.date));
    final lines = <String>[];
    for (final t in transactions) {
      final description = t.description?.trim() ?? '';
      final label = description.isEmpty ? t.type.arabic : description;
      lines.add('$label: ${t.pointsValue > 0 ? '+' : ''}${t.pointsValue}');
      if (lines.length == 3) break;
    }
    return lines;
  }

  Future<Map<int, String>> _studentNames() async {
    final names = <int, String>{};
    try {
      for (final row in await repository.students()) {
        final name = row.name.trim();
        if (name.isNotEmpty) names[row.id] = name;
      }
    } catch (_) {}
    return names;
  }

  String _guardianName(_Group group) {
    final label = group.phone.label.trim();
    if (label.isNotEmpty) return label;
    final name = group.students.isEmpty ? '' : group.students.first.name.trim();
    return name.isEmpty ? 'ولي الأمر' : name;
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static String _mark(double value) {
    final text = value.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }
}

class _Group {
  _Group(this.phone);

  final WhatsAppPhone phone;
  final List<WhatsAppStudentMessageData> students = [];
  String? linkUrl;

  void add(WhatsAppStudentMessageData student) {
    students.add(student);
    linkUrl ??= student.linkUrl;
  }
}
