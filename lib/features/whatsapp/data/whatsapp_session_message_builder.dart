import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_preview_adapter.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_recipient_resolver.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_data.dart';

class WhatsAppSessionMessageBuilder {
  WhatsAppSessionMessageBuilder(this.repository, {WhatsAppPhoneBook? phoneBook})
    : _phoneBook = phoneBook ?? WhatsAppPhoneBook(repository);

  final AdminRepository repository;
  final WhatsAppPhoneBook _phoneBook;

  Future<List<WhatsAppGroupMessageData>> build({
    required int sessionId,
    required String courseName,
    required String dateLabel,
    required List<AdminSessionMember> members,
    required List<AdminAttendanceRow> attendance,
    required List<AdminSessionRecord> records,
    Set<int>? studentIds,
    Map<int, String?>? linksByStudent,
    bool includeLinks = true,
    bool allPhones = true,
    bool applyAbsenceThreshold = false,
  }) async {
    final preview = await _preview(
      sessionId: sessionId,
      courseName: courseName,
      dateLabel: dateLabel,
      studentIds: studentIds,
      includeLinks: includeLinks,
      allPhones: allPhones,
      applyAbsenceThreshold: applyAbsenceThreshold,
    );
    if (preview != null) return preview;

    // Backfill what the screens used to pass in, so the legacy path still
    // produces a complete message without any extra request on preview success.
    var fallbackAttendance = attendance;
    if (fallbackAttendance.isEmpty) {
      try {
        fallbackAttendance = await repository.sessionAttendance(sessionId);
      } catch (_) {
        // Best-effort only.
      }
    }
    var fallbackRecords = records;
    if (fallbackRecords.isEmpty) {
      try {
        fallbackRecords = await repository.sessionRecords(sessionId);
      } catch (_) {
        // Best-effort only.
      }
    }
    final links = includeLinks
        ? linksByStudent ?? await _fetchLinks(sessionId)
        : const <int, String?>{};

    final roster = [
      for (final member in members)
        if (studentIds == null || studentIds.contains(member.studentId)) member,
    ];
    if (roster.isEmpty) return const [];

    final attendanceById = {
      for (final row in fallbackAttendance) row.studentId: row,
    };
    final recordsById = <int, List<AdminSessionRecord>>{};
    for (final record in fallbackRecords) {
      if (studentIds != null && !studentIds.contains(record.studentId)) {
        continue;
      }
      recordsById.putIfAbsent(record.studentId, () => []).add(record);
    }

    final ids = roster.map((member) => member.studentId).toList();
    final phonesById = await _phonesFor(ids);
    final profilesById = await _profilesFor(ids);

    final groups = <String, _PendingGroup>{};
    for (final member in roster) {
      final phones = phonesById[member.studentId];
      if (phones == null || phones.isEmpty) continue;

      final profile = profilesById[member.studentId];
      final data = _studentData(
        member: member,
        attendance: attendanceById[member.studentId],
        records: recordsById[member.studentId] ?? const [],
        linkUrl: links[member.studentId],
      );

      for (final phone in phones) {
        final group = groups.putIfAbsent(
          phone.e164,
          () => _PendingGroup(
            phoneE164: phone.e164,
            guardianName: _guardianName(
              profile,
              member.name.isEmpty ? data.name : member.name,
              phone.label,
            ),
          ),
        );
        if (!group.studentIds.add(member.studentId)) continue;
        group.students.add(data);
        group.linkUrl ??= data.linkUrl;
      }
    }

    return [
      for (final group in groups.values)
        WhatsAppGroupMessageData(
          phoneE164: group.phoneE164,
          guardianName: group.guardianName,
          students: group.students,
          courseName: courseName,
          dateLabel: dateLabel,
          linkUrl: group.linkUrl,
        ),
    ];
  }

  /// Links for the legacy path when the screen no longer prefetches them.
  /// A failure is silent: the session messages are still built.
  Future<Map<int, String?>> _fetchLinks(int sessionId) async {
    final links = <int, String?>{};
    try {
      for (final row in await repository.sessionMessages(sessionId)) {
        final id = row.studentId;
        if (id == null) continue;
        links.putIfAbsent(id, () => row.linkUrl);
      }
    } catch (_) {
      // Best-effort only.
    }
    return links;
  }

  /// One aggregate call per page covering the whole session. `null` means the
  /// server has no preview route (or it failed), so the caller keeps the
  /// legacy roster/profile path.
  Future<List<WhatsAppGroupMessageData>?> _preview({
    required int sessionId,
    required String courseName,
    required String dateLabel,
    required Set<int>? studentIds,
    required bool includeLinks,
    required bool allPhones,
    required bool applyAbsenceThreshold,
  }) async {
    try {
      final groups = await WhatsAppPreviewAdapter(repository).buildSession(
        sessionId: sessionId,
        courseName: courseName,
        dateLabel: dateLabel,
        studentIds: studentIds,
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

  WhatsAppStudentMessageData _studentData({
    required AdminSessionMember member,
    required AdminAttendanceRow? attendance,
    required List<AdminSessionRecord> records,
    required String? linkUrl,
  }) {
    final arrival = attendance?.arrivalTime ?? member.arrivalTime;

    final quranLines = <String>[];
    final matnLines = <String>[];
    final transactionLines = <String>[];
    for (final record in records) {
      final line = _recordLine(record);
      if (line == null) continue;
      switch (record.kind) {
        case 'memorization':
          quranLines.add(line);
        case 'matn':
          matnLines.add(line);
        case 'transaction':
          transactionLines.add(line);
      }
    }

    final status = _attendanceStatus(attendance?.category, arrival);

    return WhatsAppStudentMessageData(
      studentId: member.studentId,
      name: member.name.trim().isEmpty ? 'طالب' : member.name.trim(),
      attendanceStatus: status,
      attendanceTime: status == 'غائب' ? null : _timeLabel(arrival!),
      quranLines: quranLines,
      matnLines: matnLines,
      transactionLines: transactionLines,
      linkUrl: linkUrl,
    );
  }

  Future<Map<int, List<WhatsAppPhone>>> _phonesFor(List<int> ids) async {
    final results = await _inBatches(ids, (id) async {
      try {
        final phones = await _phoneBook.numbersFor(id);
        return phones.isEmpty ? null : phones;
      } on Object {
        return null;
      }
    });
    return {
      for (var i = 0; i < ids.length; i++)
        if (results[i] != null) ids[i]: results[i]!,
    };
  }

  Future<Map<int, AdminStudentProfile>> _profilesFor(List<int> ids) async {
    final results = await _inBatches(ids, (id) async {
      try {
        return await repository.studentProfile(id);
      } on Object {
        return null;
      }
    });
    return {
      for (var i = 0; i < ids.length; i++)
        if (results[i] != null) ids[i]: results[i]!,
    };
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

  static String _guardianName(
    AdminStudentProfile? profile,
    String studentName,
    String phoneLabel,
  ) {
    if (phoneLabel != WhatsAppPhoneBook.parentLabel) return studentName;
    final father = profile?.profile.fatherName?.trim() ?? '';
    return father.isEmpty ? studentName : father;
  }

  static String? _recordLine(AdminSessionRecord record) {
    final converted = switch (record.kind) {
      'memorization' => _memorizationLine(record),
      'matn' => _matnLine(record),
      'transaction' => _transactionLine(record),
      _ => null,
    };
    if (converted != null) return converted;

    final title = record.title.trim();
    final subtitle = record.subtitle.trim();
    if (title.isEmpty) return subtitle.isEmpty ? null : subtitle;
    return subtitle.isEmpty ? title : '$title | $subtitle';
  }

  /// Session records reach us as display strings. Convert the known shapes and
  /// fall back to the generic `title | subtitle` when the payload differs.
  static String? _memorizationLine(AdminSessionRecord record) {
    final text = '${record.title} ${record.subtitle}';
    final pageMatch = RegExp(r'(?:صفحة|ص)\s*(\d+)').firstMatch(text);
    final page = int.tryParse(pageMatch?.group(1) ?? '');
    if (page == null || page <= 0) return null;

    final surahMatch = RegExp(r'سورة\s+([^—–]+)').firstMatch(record.title);
    final afterDash = RegExp(
      r'[—–-]\s*([^—–]+)',
    ).firstMatch(record.title)?.group(1);
    final surah = _stripSurahPrefix(surahMatch?.group(1) ?? afterDash ?? '');
    final ratingMatch = RegExp(r'تقييم\s*(\d+)').firstMatch(text);
    final rating = int.tryParse(ratingMatch?.group(1) ?? '') ?? 0;

    final base = surah.isEmpty ? 'ص $page' : 'سورة $surah — ص $page';
    return rating > 0 ? '$base · تقييم $rating' : base;
  }

  static String? _matnLine(AdminSessionRecord record) {
    final title = record.title.trim();
    if (title.isEmpty) return null;

    final name = _stripMatnPrefix(title.split(RegExp(r'\s*[—–]\s*')).first);
    if (name.isEmpty) return null;

    final ratio = RegExp(r'(\d+)\s*/\s*(\d+)').firstMatch(title);
    if (ratio != null) {
      final lastVerse = int.tryParse(ratio.group(1) ?? '');
      final totalVerses = int.tryParse(ratio.group(2) ?? '');
      if (lastVerse != null && totalVerses != null && totalVerses > 0) {
        return '$name — $lastVerse/$totalVerses';
      }
    }

    final verseMatch = RegExp(r'البيت(?:\s*الأخير)?\s*(\d+)').firstMatch(title);
    final lastVerse = int.tryParse(verseMatch?.group(1) ?? '');
    if (lastVerse == null) return null;
    return '$name — البيت $lastVerse';
  }

  static String? _transactionLine(AdminSessionRecord record) {
    final title = record.title.trim();
    final subtitle = record.subtitle.trim();
    final valueMatch = RegExp(r'([+-]?)\s*(\d+)').firstMatch(title);
    final value = int.tryParse(valueMatch?.group(2) ?? '');
    if (value == null) return null;

    final typeLabel = title.split(RegExp(r'\s*[·•]\s*')).first.trim();
    final description = subtitle == 'بدون وصف' ? '' : subtitle;
    final label = description.isNotEmpty ? description : typeLabel;
    if (label.isEmpty) return null;

    final sign = valueMatch?.group(1) ?? '';
    final deduction = typeLabel.contains('عقوبة') || typeLabel.contains('شراء');
    final signed = sign.isNotEmpty
        ? '$sign$value'
        : deduction
        ? '-$value'
        : value > 0
        ? '+$value'
        : '$value';
    return '$label: $signed';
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

  static String? _attendanceStatus(
    AttendanceCategory? category,
    DateTime? arrival,
  ) {
    if (category == AttendanceCategory.absent || arrival == null) return 'غائب';
    if (category == AttendanceCategory.late) return 'متأخر';
    return 'حاضر';
  }

  static String _timeLabel(DateTime time) =>
      WhatsAppPreviewAdapter.timeLabel(time);
}

class _PendingGroup {
  _PendingGroup({required this.phoneE164, required this.guardianName});

  final String phoneE164;
  final String guardianName;
  final Set<int> studentIds = {};
  final List<WhatsAppStudentMessageData> students = [];
  String? linkUrl;
}
