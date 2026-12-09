enum WhatsAppMessageScope { session, course }

class WhatsAppMessageOptions {
  const WhatsAppMessageOptions({
    this.header = true,
    this.attendance = true,
    this.absenceStreak = true,
    this.quran = true,
    this.matn = true,
    this.points = true,
    this.pointsBreakdown = false,
    this.exams = false,
    this.certificates = false,
    this.transactions = false,
    this.link = true,
    this.footer = true,
    this.maxLength = 1600,
  });

  final bool header;
  final bool attendance;
  final bool absenceStreak;
  final bool quran;
  final bool matn;
  final bool points;
  final bool pointsBreakdown;
  final bool exams;
  final bool certificates;
  final bool transactions;
  final bool link;
  final bool footer;
  final int maxLength;

  static WhatsAppMessageOptions defaultsFor(WhatsAppMessageScope scope) {
    return switch (scope) {
      WhatsAppMessageScope.session => const WhatsAppMessageOptions(),
      WhatsAppMessageScope.course => const WhatsAppMessageOptions(
        absenceStreak: false,
        pointsBreakdown: true,
        exams: true,
        certificates: true,
      ),
    };
  }

  WhatsAppMessageOptions copyWith({
    bool? header,
    bool? attendance,
    bool? absenceStreak,
    bool? quran,
    bool? matn,
    bool? points,
    bool? pointsBreakdown,
    bool? exams,
    bool? certificates,
    bool? transactions,
    bool? link,
    bool? footer,
    int? maxLength,
  }) {
    return WhatsAppMessageOptions(
      header: header ?? this.header,
      attendance: attendance ?? this.attendance,
      absenceStreak: absenceStreak ?? this.absenceStreak,
      quran: quran ?? this.quran,
      matn: matn ?? this.matn,
      points: points ?? this.points,
      pointsBreakdown: pointsBreakdown ?? this.pointsBreakdown,
      exams: exams ?? this.exams,
      certificates: certificates ?? this.certificates,
      transactions: transactions ?? this.transactions,
      link: link ?? this.link,
      footer: footer ?? this.footer,
      maxLength: maxLength ?? this.maxLength,
    );
  }

  Map<String, dynamic> toJson() => {
    'header': header,
    'attendance': attendance,
    'absenceStreak': absenceStreak,
    'quran': quran,
    'matn': matn,
    'points': points,
    'pointsBreakdown': pointsBreakdown,
    'exams': exams,
    'certificates': certificates,
    'transactions': transactions,
    'link': link,
    'footer': footer,
    'maxLength': maxLength,
  };

  factory WhatsAppMessageOptions.fromJson(Map<String, dynamic> json) {
    const fallback = WhatsAppMessageOptions();
    final length = _readInt(json['maxLength'], fallback.maxLength);
    return WhatsAppMessageOptions(
      header: _readBool(json['header'], fallback.header),
      attendance: _readBool(json['attendance'], fallback.attendance),
      absenceStreak: _readBool(json['absenceStreak'], fallback.absenceStreak),
      quran: _readBool(json['quran'], fallback.quran),
      matn: _readBool(json['matn'], fallback.matn),
      points: _readBool(json['points'], fallback.points),
      pointsBreakdown: _readBool(
        json['pointsBreakdown'],
        fallback.pointsBreakdown,
      ),
      exams: _readBool(json['exams'], fallback.exams),
      certificates: _readBool(json['certificates'], fallback.certificates),
      transactions: _readBool(json['transactions'], fallback.transactions),
      link: _readBool(json['link'], fallback.link),
      footer: _readBool(json['footer'], fallback.footer),
      maxLength: length > 0 ? length : fallback.maxLength,
    );
  }
}

bool _readBool(Object? value, bool fallback) =>
    value is bool ? value : fallback;

int _readInt(Object? value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}
