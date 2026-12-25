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
    this.username = '',
    this.password = '',
    this.appLink = '',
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
  final String username;
  final String password;
  final String appLink;

  String valueFor(String token) => switch (token) {
    'name' => name,
    'firstTeam' => firstTeam,
    'teams' => teams,
    'year' => year,
    'barcode' => barcode,
    'course' => course,
    'points' => points,
    'pages' => pages,
    'username' => username,
    'password' => password,
    'appLink' => appLink,
    _ => '',
  };
}

abstract final class MessageTemplate {
  static const String credentialsTitle = 'بيانات الدخول';

  /// Per-child block rendered once for every child of a guardian group.
  static const String credentialsChildBlock =
      'الطالب: {{name}}\n'
      'اسم المستخدم: {{username}}\n'
      'كلمة المرور: {{password}}';

  /// Default «بيانات الدخول» message; `{children}` is replaced with one
  /// [credentialsChildBlock] per child, and `{{appLink}}` goes through [render].
  static String credentialsTemplate({String mosqueName = ''}) {
    final name = mosqueName.trim();
    return 'أهلًا ولي الأمر،\n'
        'بيانات دخول أبنائكم${name.isEmpty ? '' : ' في تطبيق «$name»'}:\n\n'
        '{children}\n\n'
        'رابط تحميل التطبيق: {{appLink}}\n'
        'نرجو عدم مشاركة البيانات مع الآخرين.';
  }

  static const tokens = <MessageTemplateToken>[
    MessageTemplateToken('name', 'الاسم'),
    MessageTemplateToken('firstTeam', 'الحلقة'),
    MessageTemplateToken('teams', 'الحلقات'),
    MessageTemplateToken('year', 'السنة'),
    MessageTemplateToken('barcode', 'الباركود'),
    MessageTemplateToken('course', 'الدورة'),
    MessageTemplateToken('points', 'النقاط'),
    MessageTemplateToken('pages', 'الصفحات'),
    MessageTemplateToken('username', 'اسم المستخدم'),
    MessageTemplateToken('password', 'كلمة المرور'),
    MessageTemplateToken('appLink', 'رابط التطبيق'),
  ];

  static final RegExp _token = RegExp(r'\{\{\s*([A-Za-z][A-Za-z0-9_]*)\s*\}\}');

  static String render(String body, MessageTemplateData data) {
    return body.replaceAllMapped(
      _token,
      (match) => data.valueFor(match.group(1) ?? ''),
    );
  }
}
