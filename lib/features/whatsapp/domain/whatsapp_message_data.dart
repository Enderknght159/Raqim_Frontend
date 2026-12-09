class WhatsAppPointsBreakdown {
  const WhatsAppPointsBreakdown({
    this.attendance = 0,
    this.memorization = 0,
    this.matn = 0,
    this.exams = 0,
    this.certificates = 0,
    this.reward = 0,
    this.penalty = 0,
    this.total = 0,
  });

  final int attendance;
  final int memorization;
  final int matn;
  final int exams;
  final int certificates;
  final int reward;
  final int penalty;
  final int total;
}

class WhatsAppStudentMessageData {
  const WhatsAppStudentMessageData({
    required this.studentId,
    required this.name,
    this.attendanceStatus,
    this.attendanceTime,
    this.consecutiveAbsences,
    this.attendancePercent,
    this.presentCount,
    this.totalSessions,
    this.pagesHeard,
    this.pagesMemorized,
    this.quranLines = const [],
    this.matnLines = const [],
    this.examLines = const [],
    this.certificateLines = const [],
    this.transactionLines = const [],
    this.pointsTotal,
    this.pointsBreakdown,
    this.linkUrl,
  });

  final int studentId;
  final String name;
  final String? attendanceStatus;
  final String? attendanceTime;
  final int? consecutiveAbsences;
  final num? attendancePercent;
  final int? presentCount;
  final int? totalSessions;
  final int? pagesHeard;
  final int? pagesMemorized;
  final List<String> quranLines;
  final List<String> matnLines;
  final List<String> examLines;
  final List<String> certificateLines;
  final List<String> transactionLines;
  final int? pointsTotal;
  final WhatsAppPointsBreakdown? pointsBreakdown;
  final String? linkUrl;
}

class WhatsAppGroupMessageData {
  const WhatsAppGroupMessageData({
    required this.phoneE164,
    required this.guardianName,
    required this.students,
    required this.courseName,
    required this.dateLabel,
    this.linkUrl,
  });

  final String phoneE164;
  final String guardianName;
  final List<WhatsAppStudentMessageData> students;
  final String courseName;
  final String dateLabel;
  final String? linkUrl;
}
