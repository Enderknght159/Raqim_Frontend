import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_data.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_formatter.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';

const _course = 'حلقة القرآن';
const _date = 'السبت 29 تشرين الثاني';
const _link = 'https://raqim.app/s/abc123';

WhatsAppStudentMessageData _student({
  int studentId = 1,
  String name = 'أحمد',
  String? attendanceStatus = 'حاضر',
  String? attendanceTime = '4:05 م',
  int? consecutiveAbsences = 2,
  num? attendancePercent = 85.5,
  int? presentCount = 17,
  int? totalSessions = 20,
  int? pagesHeard = 3,
  int? pagesMemorized = 4,
  List<String> quranLines = const ['البقرة 1-5'],
  List<String> matnLines = const ['تحفة الأطفال'],
  List<String> examLines = const ['اختبار التجويد: 18/20'],
  List<String> certificateLines = const ['شهادة الحفظ'],
  List<String> transactionLines = const ['دفع 50,000'],
  int? pointsTotal = 120,
  WhatsAppPointsBreakdown? pointsBreakdown = const WhatsAppPointsBreakdown(
    attendance: 10,
    memorization: 40,
    matn: 20,
    exams: 20,
    certificates: 10,
    reward: 20,
    total: 120,
  ),
  String? linkUrl = 'https://raqim.app/s/student1',
}) {
  return WhatsAppStudentMessageData(
    studentId: studentId,
    name: name,
    attendanceStatus: attendanceStatus,
    attendanceTime: attendanceTime,
    consecutiveAbsences: consecutiveAbsences,
    attendancePercent: attendancePercent,
    presentCount: presentCount,
    totalSessions: totalSessions,
    pagesHeard: pagesHeard,
    pagesMemorized: pagesMemorized,
    quranLines: quranLines,
    matnLines: matnLines,
    examLines: examLines,
    certificateLines: certificateLines,
    transactionLines: transactionLines,
    pointsTotal: pointsTotal,
    pointsBreakdown: pointsBreakdown,
    linkUrl: linkUrl,
  );
}

WhatsAppGroupMessageData _group({
  List<WhatsAppStudentMessageData>? students,
  String? linkUrl = _link,
}) {
  return WhatsAppGroupMessageData(
    phoneE164: '+963944111222',
    guardianName: 'أبو أحمد',
    students: students ?? [_student()],
    courseName: _course,
    dateLabel: _date,
    linkUrl: linkUrl,
  );
}

String _format(
  WhatsAppGroupMessageData group,
  WhatsAppMessageScope scope, [
  WhatsAppMessageOptions? options,
]) {
  return WhatsAppMessageFormatter.format(
    group,
    scope: scope,
    options: options ?? WhatsAppMessageOptions.defaultsFor(scope),
  );
}

void main() {
  group('WhatsAppMessageOptions', () {
    test('defaults differ between session and course', () {
      final session = WhatsAppMessageOptions.defaultsFor(
        WhatsAppMessageScope.session,
      );
      final course = WhatsAppMessageOptions.defaultsFor(
        WhatsAppMessageScope.course,
      );

      expect(session.absenceStreak, isTrue);
      expect(session.pointsBreakdown, isFalse);
      expect(session.exams, isFalse);
      expect(session.certificates, isFalse);
      expect(session.transactions, isFalse);

      expect(course.absenceStreak, isFalse);
      expect(course.pointsBreakdown, isTrue);
      expect(course.exams, isTrue);
      expect(course.certificates, isTrue);
      expect(course.transactions, isFalse);
      expect(course.maxLength, 1600);
    });

    test('copyWith keeps untargeted fields', () {
      final options = WhatsAppMessageOptions.defaultsFor(
        WhatsAppMessageScope.course,
      ).copyWith(header: false, maxLength: 500);

      expect(options.header, isFalse);
      expect(options.maxLength, 500);
      expect(options.quran, isTrue);
      expect(options.pointsBreakdown, isTrue);
      expect(options.exams, isTrue);
    });

    test('json round-trip and tolerant fallbacks', () {
      final options = WhatsAppMessageOptions.defaultsFor(
        WhatsAppMessageScope.course,
      ).copyWith(transactions: true, maxLength: 900);
      final decoded = WhatsAppMessageOptions.fromJson(
        jsonDecode(jsonEncode(options.toJson())) as Map<String, dynamic>,
      );

      expect(decoded.header, options.header);
      expect(decoded.attendance, options.attendance);
      expect(decoded.absenceStreak, options.absenceStreak);
      expect(decoded.quran, options.quran);
      expect(decoded.matn, options.matn);
      expect(decoded.points, options.points);
      expect(decoded.pointsBreakdown, options.pointsBreakdown);
      expect(decoded.exams, options.exams);
      expect(decoded.certificates, options.certificates);
      expect(decoded.transactions, isTrue);
      expect(decoded.link, options.link);
      expect(decoded.footer, options.footer);
      expect(decoded.maxLength, 900);

      final broken = WhatsAppMessageOptions.fromJson({
        'header': 'no',
        'maxLength': 0,
        'exams': null,
      });
      expect(broken.header, isTrue);
      expect(broken.exams, isFalse);
      expect(broken.maxLength, 1600);
    });
  });

  group('WhatsAppMessageFormatter session', () {
    test('renders header, attendance, streak, quran, matn and points', () {
      final message = _format(_group(), WhatsAppMessageScope.session);
      final lines = message.split('\n');

      expect(lines.first, '📋 $_course | $_date');
      expect(
        lines.any((line) => line.startsWith('👤 أحمد | ✅ حضر 4:05 م')),
        isTrue,
      );
      expect(message, contains('🔁 غياب متتالٍ مرتين'));
      expect(message, contains('📅 الحضور 85.5% (17 من 20)'));
      expect(message, contains('📖 سمّع 3 صفحات'));
      expect(message, contains('📖 البقرة 1-5'));
      expect(message, contains('📚 متن تحفة الأطفال'));
      expect(message, contains('⭐ رصيد النقاط 120'));
      expect(message, contains('🔗 التفاصيل: $_link'));
      expect(lines.last, '— رقيم');

      expect(message, isNot(contains('📊')));
      expect(message, isNot(contains('📝')));
      expect(message, isNot(contains('🏅')));
      expect(message, isNot(contains('💳')));
      expect(message, isNot(contains('\n\n')));
      expect(message.length, lessThanOrEqualTo(1600));
    });

    test('renders an absent student without attendance time', () {
      final message = _format(
        _group(
          students: [
            _student(attendanceStatus: 'غائب', attendanceTime: '4:05 م'),
          ],
        ),
        WhatsAppMessageScope.session,
      );

      expect(message, contains('❌ تم تسجيل غياب'));
      expect(message, isNot(contains('✅')));
      expect(message, isNot(contains('4:05 م')));
    });

    test('renders a late student with arrival time', () {
      final message = _format(
        _group(
          students: [
            _student(attendanceStatus: 'متأخر', attendanceTime: '4:20 م'),
          ],
        ),
        WhatsAppMessageScope.session,
      );

      expect(message, contains('⏰ حضر متأخرًا 4:20 م'));
      expect(message, isNot(contains('✅')));
      expect(message, isNot(contains('❌')));
    });

    test('counts absences and heard pages in correct Arabic', () {
      for (final (count, expected) in [
        (1, '🔁 غياب متتالٍ مرة واحدة'),
        (2, '🔁 غياب متتالٍ مرتين'),
        (3, '🔁 غياب متتالٍ 3 مرات'),
        (11, '🔁 غياب متتالٍ 11 مرة'),
      ]) {
        final message = _format(
          _group(students: [_student(consecutiveAbsences: count)]),
          WhatsAppMessageScope.session,
        );
        expect(message, contains(expected));
      }

      for (final (count, expected) in [
        (1, '📖 سمّع صفحة واحدة'),
        (2, '📖 سمّع صفحتين'),
        (3, '📖 سمّع 3 صفحات'),
        (11, '📖 سمّع 11 صفحة'),
      ]) {
        final message = _format(
          _group(students: [_student(pagesHeard: count)]),
          WhatsAppMessageScope.session,
        );
        expect(message, contains(expected));
      }
    });

    test('accepts the English absent status and omits unknown counts', () {
      final absent = _format(
        _group(students: [_student(attendanceStatus: 'absent')]),
        WhatsAppMessageScope.session,
      );
      expect(absent, contains('❌ تم تسجيل غياب'));

      final noCounts = _format(
        _group(students: [_student(presentCount: null, totalSessions: null)]),
        WhatsAppMessageScope.session,
      );
      expect(noCounts, contains('📅 الحضور 85.5%'));
      expect(noCounts, isNot(contains('(17 من 20)')));
    });

    test('renders a present student without a time', () {
      final message = _format(
        _group(students: [_student(attendanceTime: null)]),
        WhatsAppMessageScope.session,
      );

      expect(message, contains('👤 أحمد | ✅ حضر | 🔁'));
    });

    test('prints the matn label once even when the line carries it', () {
      final message = _format(
        _group(
          students: [
            _student(matnLines: const ['متن الأربعين النووية — 20/42']),
          ],
        ),
        WhatsAppMessageScope.session,
      );

      expect(message, contains('📚 متن الأربعين النووية — 20/42'));
      expect(RegExp('متن').allMatches(message), hasLength(1));
    });
  });

  group('WhatsAppMessageFormatter course', () {
    test('renders attendance percent, breakdown, exams and certificates', () {
      final message = _format(_group(), WhatsAppMessageScope.course);

      expect(message, contains('📅 الحضور 85.5% (17 من 20)'));
      expect(
        message,
        contains(
          '📊 الحضور 10 · التسميع 40 · المتون 20 · الاختبارات 20 · الشهادات 10',
        ),
      );
      expect(message, contains('📝 اختبار التجويد: 18/20'));
      expect(message, contains('🏅 شهادة الحفظ'));
      expect(message, isNot(contains('🔁')));
      expect(message, isNot(contains('💳')));
      expect(message.length, lessThanOrEqualTo(1600));
    });

    test('renders every option when all are enabled', () {
      const options = WhatsAppMessageOptions(
        pointsBreakdown: true,
        exams: true,
        certificates: true,
        transactions: true,
      );
      final message = _format(_group(), WhatsAppMessageScope.course, options);

      expect(message, contains('📋'));
      expect(message, contains('👤 أحمد'));
      expect(message, contains('✅ حضر 4:05 م'));
      expect(message, contains('🔁 غياب متتالٍ مرتين'));
      expect(message, contains('📅 الحضور 85.5% (17 من 20)'));
      expect(message, contains('📖 سمّع 3 صفحات'));
      expect(message, contains('📖 البقرة 1-5'));
      expect(message, contains('📚 متن تحفة الأطفال'));
      expect(message, contains('⭐ رصيد النقاط 120'));
      expect(message, contains('📊'));
      expect(message, contains('📝'));
      expect(message, contains('🏅'));
      expect(message, contains('💳 دفع 50,000'));
      expect(message, contains('🔗'));
      expect(message, contains('— رقيم'));
    });

    test('groups several children on one recipient', () {
      final message = _format(
        _group(
          students: [
            _student(studentId: 1, name: 'أحمد'),
            _student(
              studentId: 2,
              name: 'مريم',
              attendanceStatus: 'غائب',
              attendanceTime: null,
              consecutiveAbsences: 0,
              attendancePercent: 70,
              presentCount: 14,
              linkUrl: 'https://raqim.app/s/student2',
            ),
          ],
        ),
        WhatsAppMessageScope.course,
      );

      final studentLines = message
          .split('\n')
          .where((line) => line.startsWith('👤 '))
          .toList();

      expect(studentLines, hasLength(2));
      expect(studentLines[0], contains('أحمد'));
      expect(studentLines[1], contains('مريم'));
      expect(message, contains('❌ تم تسجيل غياب'));
      expect(RegExp('🔗').allMatches(message), hasLength(1));
      expect(message, isNot(contains('\n\n')));
    });
  });

  group('WhatsAppMessageFormatter length', () {
    test('drops optional sections but never cuts the link', () {
      final longUrl = 'https://raqim.app/s/${'a' * 1700}';
      final message = _format(
        _group(linkUrl: longUrl),
        WhatsAppMessageScope.course,
      );

      expect(message.length, lessThanOrEqualTo(1600));
      expect(message.contains(longUrl), isFalse);
      expect(message.contains(longUrl.substring(0, 60)), isFalse);
      expect(message.split('\n'), everyElement(isNot('')));
    });

    test('keeps twenty students inside maxLength without blank lines', () {
      final students = List.generate(
        20,
        (index) => _student(
          studentId: index + 1,
          name: 'طالب ${index + 1} ${'طويل ' * 25}',
        ),
      );
      final message = _format(
        _group(students: students),
        WhatsAppMessageScope.course,
      );

      expect(message.length, lessThanOrEqualTo(1600));
      expect(message, isNot(contains('\n\n')));
      expect(message.endsWith('…'), isTrue);
    });

    test('respects a custom maxLength', () {
      final message = _format(
        _group(),
        WhatsAppMessageScope.course,
        const WhatsAppMessageOptions(maxLength: 40),
      );

      expect(message.length, lessThanOrEqualTo(40));
      expect(message.endsWith('…'), isTrue);
      expect(message, isNot(contains('\n\n')));
    });

    test('removes every optional section when disabled', () {
      const options = WhatsAppMessageOptions(
        header: false,
        attendance: false,
        absenceStreak: false,
        quran: false,
        matn: false,
        points: false,
        pointsBreakdown: false,
        exams: false,
        certificates: false,
        transactions: false,
        link: false,
        footer: false,
      );
      final message = _format(_group(), WhatsAppMessageScope.course, options);

      expect(message, '👤 أحمد');
      expect(message, isNot(contains('📋')));
      expect(message, isNot(contains('✅')));
      expect(message, isNot(contains('🔁')));
      expect(message, isNot(contains('📅')));
      expect(message, isNot(contains('📖')));
      expect(message, isNot(contains('📚')));
      expect(message, isNot(contains('⭐')));
      expect(message, isNot(contains('📊')));
      expect(message, isNot(contains('📝')));
      expect(message, isNot(contains('🏅')));
      expect(message, isNot(contains('💳')));
      expect(message, isNot(contains('🔗')));
      expect(message, isNot(contains('— رقيم')));
    });
  });
}
