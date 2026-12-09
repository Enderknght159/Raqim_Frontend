import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_course_message_builder.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_recipient_resolver.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_formatter.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StudentDatabase database;
  late AdminLocalRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    database = StudentDatabase.forTesting(NativeDatabase.memory());
    await seedDemoDataIfNeeded(database);
    repository = AdminLocalRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('fills course data from the student bundle', () async {
    const courseId = 1;
    final bundle = await repository.studentCourseBundle(courseId, 1);
    final groups = await WhatsAppCourseMessageBuilder(repository).build(
      courseId: courseId,
      courseName: bundle.course.name,
      dateLabel: 'اليوم',
      studentIds: const [1],
    );

    final phones = await WhatsAppPhoneBook(repository).numbersFor(1);
    expect(phones, hasLength(2));
    expect(groups, hasLength(2));

    final group = groups.firstWhere((g) => g.phoneE164 == phones.first.e164);
    expect(group.guardianName, WhatsAppPhoneBook.parentLabel);
    final student = group.students.single;
    expect(student.name, 'عبد الرحمن محمود');

    final attendance = bundle.attendanceSummary;
    expect(student.attendancePercent, attendance.percentage);
    expect(student.presentCount, attendance.attended);
    expect(student.totalSessions, attendance.totalSessions);

    var expectedPagesHeard = 0;
    for (final m in bundle.memorizations) {
      expectedPagesHeard += m.parts <= 0 ? 1 : m.parts;
    }
    expect(student.pagesHeard, expectedPagesHeard);
    expect(
      student.pagesMemorized,
      bundle.memorizations.map((m) => m.page).toSet().length,
    );

    final points = bundle.breakdown;
    expect(student.pointsTotal, points.total);
    expect(student.pointsBreakdown?.total, points.total);
    expect(student.pointsBreakdown?.memorization, points.memorization);
    expect(student.pointsBreakdown?.attendance, points.attendance);
    expect(student.pointsBreakdown?.matn, points.matn);
    expect(student.pointsBreakdown?.exams, points.exams);
    expect(student.pointsBreakdown?.certificates, points.certificates);
    expect(student.pointsBreakdown?.reward, points.reward);
    expect(student.pointsBreakdown?.penalty, points.penalty);

    expect(student.quranLines, isNotEmpty);
    expect(student.quranLines.length, lessThanOrEqualTo(3));
    expect(student.quranLines.first, startsWith('سورة '));
    expect(student.quranLines.first, contains(' — ص '));
    expect(student.matnLines, isNotEmpty);
    expect(student.matnLines.length, lessThanOrEqualTo(3));
    expect(student.matnLines.first, contains(' — '));
    expect(student.matnLines.first, isNot(contains(' | ')));
    expect(student.matnLines.first, isNot(startsWith('متن متن')));
    expect(student.examLines, hasLength(3));
    expect(student.examLines, everyElement(startsWith('اختبار ')));
    expect(student.examLines, everyElement(contains(': ')));
    expect(student.certificateLines, isNotEmpty);
    expect(student.certificateLines, everyElement(startsWith('شهادة الجزء ')));
    expect(student.transactionLines, hasLength(3));
    expect(
      student.transactionLines,
      everyElement(matches(RegExp(r': [+-]?\d+$'))),
    );
  });

  test('merges siblings on one number and skips failing students', () async {
    final groups = await WhatsAppCourseMessageBuilder(repository).build(
      courseId: 1,
      courseName: 'دورة الحفظ الصيفية',
      dateLabel: 'اليوم',
      studentIds: const [1, 3, 2, 9999],
    );

    expect(groups, hasLength(3));
    expect(groups.map((g) => g.phoneE164).toSet(), hasLength(3));
    expect(groups.every((g) => g.students.isNotEmpty), isTrue);
    expect(groups.expand((g) => g.students).map((s) => s.studentId).toSet(), {
      1,
      3,
    });
  });

  test('empty studentIds falls back to the course leaderboard', () async {
    final board = await repository.leaderboard(1);
    expect(board.entries, isNotEmpty);

    final groups = await WhatsAppCourseMessageBuilder(repository).build(
      courseId: 1,
      courseName: 'دورة الحفظ الصيفية',
      dateLabel: 'اليوم',
      studentIds: const [],
    );

    expect(groups, isNotEmpty);
    final builtIds = groups
        .expand((group) => group.students)
        .map((student) => student.studentId)
        .toSet();
    expect(builtIds, contains(1));
    expect(
      board.entries.map((entry) => entry.student.id).toSet(),
      containsAll(builtIds),
    );
  });

  test('formatted course messages stay within 1600 characters', () async {
    final groups = await WhatsAppCourseMessageBuilder(repository).build(
      courseId: 1,
      courseName: 'دورة الحفظ الصيفية',
      dateLabel: 'الأحد 29 نوفمبر',
      studentIds: List.generate(40, (i) => i + 1),
      linksByStudent: {1: 'https://links.raqim.app/g/abc123'},
    );

    expect(groups, isNotEmpty);
    final options = WhatsAppMessageOptions.defaultsFor(
      WhatsAppMessageScope.course,
    );
    for (final group in groups) {
      final message = WhatsAppMessageFormatter.format(
        group,
        scope: WhatsAppMessageScope.course,
        options: options,
      );
      expect(message.length, lessThanOrEqualTo(1600));
      expect(message, isNot(contains('\n\n')));
      expect(message, contains('— رقيم'));
    }
    final linked = groups.firstWhere((g) => g.phoneE164 == '+201001112233');
    expect(
      WhatsAppMessageFormatter.format(
        linked,
        scope: WhatsAppMessageScope.course,
        options: options,
      ),
      contains('https://links.raqim.app/g/abc123'),
    );
  });
}
