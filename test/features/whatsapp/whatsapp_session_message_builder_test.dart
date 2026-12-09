import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_session_message_builder.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late StudentDatabase db;
  late AdminLocalRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = StudentDatabase.forTesting(NativeDatabase.memory());
    await seedDemoDataIfNeeded(db);
    repository = AdminLocalRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<List<WhatsAppGroupMessageData>> buildSession({
    Set<int>? studentIds,
    Map<int, String?>? linksByStudent,
    List<AdminSessionMember>? members,
  }) {
    return WhatsAppSessionMessageBuilder(repository).build(
      sessionId: 110,
      courseName: 'دورة الحفظ الصيفية',
      dateLabel: '2026-11-29',
      members: members ?? const [],
      attendance: const [],
      records: const [],
      studentIds: studentIds,
      linksByStudent: linksByStudent,
    );
  }

  Future<List<WhatsAppGroupMessageData>> buildDemoSession({
    Set<int>? studentIds,
    Map<int, String?>? linksByStudent,
  }) async {
    return WhatsAppSessionMessageBuilder(repository).build(
      sessionId: 110,
      courseName: 'دورة الحفظ الصيفية',
      dateLabel: '2026-11-29',
      members: await repository.sessionMembers(110),
      attendance: await repository.sessionAttendance(110),
      records: await repository.sessionRecords(110),
      studentIds: studentIds,
      linksByStudent: linksByStudent,
    );
  }

  Iterable<WhatsAppStudentMessageData> studentsOf(
    List<WhatsAppGroupMessageData> groups,
  ) => groups.expand((group) => group.students);

  test('builds one group per phone without blank lines', () async {
    final groups = await buildDemoSession();

    expect(groups, isNotEmpty);
    expect(
      groups.map((group) => group.phoneE164).toSet(),
      hasLength(groups.length),
    );
    for (final group in groups) {
      expect(group.phoneE164, startsWith('+'));
      expect(group.guardianName.trim(), isNotEmpty);
      expect(group.courseName, 'دورة الحفظ الصيفية');
      expect(group.dateLabel, '2026-11-29');
      expect(group.students, isNotEmpty);
      for (final student in group.students) {
        expect(student.name.trim(), isNotEmpty);
        final lines = [
          ...student.quranLines,
          ...student.matnLines,
          ...student.examLines,
          ...student.certificateLines,
          ...student.transactionLines,
        ];
        expect(lines, everyElement(isNot(isEmpty)));
        expect(student.quranLines, everyElement(isNot(isEmpty)));
        expect(student.quranLines, everyElement(contains(' — ')));
        expect(student.quranLines, everyElement(contains(' — ص ')));
        expect(student.matnLines, everyElement(contains(' — ')));
        expect(student.transactionLines, everyElement(contains(': ')));
        expect(student.quranLines, everyElement(isNot(contains(' | '))));
        expect(student.matnLines, everyElement(isNot(contains(' | '))));
        expect(student.transactionLines, everyElement(isNot(contains(' | '))));
      }
    }
  });

  test('reads attendance, time and records from the session', () async {
    final groups = await buildDemoSession();
    final students = studentsOf(groups).toList();

    final present = students.where((s) => s.studentId == 11).toList();
    expect(present, isNotEmpty);
    for (final student in present) {
      expect(student.attendanceStatus, 'حاضر');
      expect(student.attendanceTime, '4:16 م');
      expect(student.quranLines, isNotEmpty);
      expect(
        student.quranLines.first,
        matches(RegExp(r'^سورة .+ — ص \d+(?: · تقييم \d+)?$')),
      );
      expect(student.pointsTotal, isNull);
      expect(student.attendancePercent, isNull);
      expect(student.consecutiveAbsences, isNull);
      expect(student.examLines, isEmpty);
      expect(student.certificateLines, isEmpty);
    }

    final withMatn = students.where((s) => s.studentId == 1).toList();
    expect(withMatn, isNotEmpty);
    for (final student in withMatn) {
      expect(student.matnLines, isNotEmpty);
      expect(student.matnLines.first, matches(RegExp(r'^.+ — البيت \d+$')));
    }

    final late = students.where((s) => s.studentId == 9).toList();
    expect(late, isNotEmpty);
    for (final student in late) {
      expect(student.attendanceStatus, 'متأخر');
      expect(student.attendanceTime, '4:40 م');
      expect(student.transactionLines, isNotEmpty);
      expect(student.transactionLines.first, 'عقوبة: -2');
    }

    final absent = students.where((s) => s.studentId == 3).toList();
    expect(absent, isNotEmpty);
    for (final student in absent) {
      expect(student.attendanceStatus, 'غائب');
      expect(student.attendanceTime, isNull);
    }

    final untrackedKinds = students.where(
      (s) => s.examLines.isNotEmpty || s.certificateLines.isNotEmpty,
    );
    expect(untrackedKinds, isEmpty);
  });

  test('filters by studentIds', () async {
    final groups = await buildDemoSession(studentIds: {1, 9});
    final students = studentsOf(groups).toList();

    expect(groups, hasLength(3));
    expect(students.map((s) => s.studentId).toSet(), {1, 9});
    expect(students.every((s) => s.name != 'خالد إبراهيم'), isTrue);

    final empty = await buildDemoSession(studentIds: {9999});
    expect(empty, isEmpty);
  });

  test('merges siblings that share one phone', () async {
    await db
        .into(db.phones)
        .insert(
          PhonesCompanion.insert(
            id: const Value(9999),
            studentId: 5,
            phone: '+201010000274',
            type: 'parent',
          ),
        );

    final groups = await buildDemoSession();
    final shared = groups
        .where((group) => group.phoneE164 == '+201010000274')
        .toList();

    expect(shared, hasLength(1));
    expect(
      shared.single.students.map((s) => s.studentId).toSet(),
      containsAll({3, 5}),
    );
    expect(
      shared.single.students.map((s) => s.studentId).toList(),
      hasLength(2),
    );
  });

  test('fills student and group links', () async {
    const link = 'https://raqim.app/s/1';
    final groups = await buildDemoSession(
      studentIds: {1, 9},
      linksByStudent: {1: link, 9: null},
    );

    final withLink = groups.where(
      (group) => group.students.any((s) => s.studentId == 1),
    );
    expect(withLink, hasLength(2));
    for (final group in withLink) {
      expect(group.linkUrl, link);
      expect(group.students.singleWhere((s) => s.studentId == 1).linkUrl, link);
    }

    final withoutLink = groups.where(
      (group) => group.students.any((s) => s.studentId == 9),
    );
    expect(withoutLink, hasLength(1));
    expect(withoutLink.single.linkUrl, isNull);
    expect(withoutLink.single.students.single.linkUrl, isNull);
  });

  test('backfills attendance and records from the repository', () async {
    final groups = await WhatsAppSessionMessageBuilder(repository).build(
      sessionId: 110,
      courseName: 'دورة الحفظ الصيفية',
      dateLabel: '2026-11-29',
      members: await repository.sessionMembers(110),
      attendance: const [],
      records: const [],
    );

    expect(groups, isNotEmpty);
    final students = studentsOf(groups).toList();

    final present = students.where((s) => s.studentId == 11).toList();
    expect(present, isNotEmpty);
    for (final student in present) {
      expect(student.attendanceStatus, 'حاضر');
      expect(student.attendanceTime, '4:16 م');
      expect(student.quranLines, isNotEmpty);
    }

    final withMatn = students.where((s) => s.studentId == 1).toList();
    expect(withMatn, isNotEmpty);
    expect(withMatn.first.matnLines, isNotEmpty);
  });

  test('a missing student does not fail the batch', () async {
    final members = await repository.sessionMembers(110);
    final groups = await buildSession(
      studentIds: {1, 999},
      members: [
        ...members,
        const AdminSessionMember(studentId: 999, name: 'طالب مفقود'),
      ],
    );

    expect(groups, isNotEmpty);
    expect(studentsOf(groups).map((s) => s.studentId).toSet(), {1});
  });
}
