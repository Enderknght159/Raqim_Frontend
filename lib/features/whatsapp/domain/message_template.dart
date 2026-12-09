import '../../admin/domain/admin_models.dart';

class MessageTemplateToken {
  const MessageTemplateToken(this.key, this.label);

  final String key;
  final String label;

  String get placeholder => '{{$key}}';
}

class MessageTemplateData {
  const MessageTemplateData({
    this.name = '',
    this.firstTeam = '',
    this.teams = '',
    this.year = '',
    this.barcode = '',
    this.course = '',
    this.points = '',
    this.pages = '',
  });

  factory MessageTemplateData.fromStudent(
    AdminStudentRow student, {
    String course = '',
    int? points,
    int? pages,
  }) {
    final teams = student.teamList.isNotEmpty
        ? [for (final team in student.teamList) team.trim()]
        : [
            for (final team in student.teamNames.split('·'))
              if (team.trim().isNotEmpty) team.trim(),
          ];
    return MessageTemplateData(
      name: student.name.trim(),
      firstTeam: teams.isEmpty ? '' : teams.first,
      teams: teams.join(' · '),
      year: student.yearOfBirth?.toString() ?? '',
      barcode: student.barcode.trim(),
      course: course.trim(),
      points: points?.toString() ?? '',
      pages: pages?.toString() ?? '',
    );
  }

  final String name;
  final String firstTeam;
  final String teams;
  final String year;
  final String barcode;
  final String course;
  final String points;
  final String pages;

  String valueFor(String token) => switch (token) {
    'name' => name,
    'firstTeam' => firstTeam,
    'teams' => teams,
    'year' => year,
    'barcode' => barcode,
    'course' => course,
    'points' => points,
    'pages' => pages,
    _ => '',
  };
}

abstract final class MessageTemplate {
  static const tokens = <MessageTemplateToken>[
    MessageTemplateToken('name', 'الاسم'),
    MessageTemplateToken('firstTeam', 'الحلقة'),
    MessageTemplateToken('teams', 'الحلقات'),
    MessageTemplateToken('year', 'السنة'),
    MessageTemplateToken('barcode', 'الباركود'),
    MessageTemplateToken('course', 'الدورة'),
    MessageTemplateToken('points', 'النقاط'),
    MessageTemplateToken('pages', 'الصفحات'),
  ];

  static final RegExp _token = RegExp(r'\{\{\s*([A-Za-z][A-Za-z0-9_]*)\s*\}\}');

  static String render(String body, MessageTemplateData data) {
    return body.replaceAllMapped(
      _token,
      (match) => data.valueFor(match.group(1) ?? ''),
    );
  }
}
