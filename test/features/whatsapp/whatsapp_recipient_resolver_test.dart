import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_recipient_resolver.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Fixture {
  _Fixture(this.db) : admin = AdminLocalRepository(db);

  final StudentDatabase db;
  final AdminLocalRepository admin;
  var _phoneId = 9000;

  WhatsAppPhoneBook get phoneBook => WhatsAppPhoneBook(admin);
  WhatsAppRecipientResolver get resolver => WhatsAppRecipientResolver(admin);

  Future<void> addPhone(int studentId, String phone, String type) async {
    await db
        .into(db.phones)
        .insert(
          PhonesCompanion.insert(
            id: Value(_phoneId++),
            studentId: studentId,
            phone: phone,
            type: type,
          ),
        );
  }
}

Future<_Fixture> _fixture() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await seedDemoDataIfNeeded(db);
  return _Fixture(db);
}

void _mockSettings({
  bool allPhonesDefault = true,
  String countryCode = '+963',
}) {
  SharedPreferences.setMockInitialValues({
    WhatsAppStore.settingsKey: jsonEncode(
      WhatsAppSettings(
        defaultCountryCode: countryCode,
        allPhonesDefault: allPhonesDefault,
        primaryPhoneOnly: !allPhonesDefault,
      ).toJson(),
    ),
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WhatsAppPhoneBook', () {
    test('collects parent then student and drops landline', () async {
      _mockSettings();
      final fixture = await _fixture();
      await fixture.addPhone(3, '0112345678', 'landline');

      final numbers = await fixture.phoneBook.numbersFor(1);
      expect(numbers.map((number) => number.e164), [
        '+201001112233',
        '+201009998877',
      ]);
      expect(numbers.map((number) => number.label), ['ولي الأمر', 'الطالب']);
      expect(numbers.map((number) => number.isPrimary), [true, false]);

      final withLandline = await fixture.phoneBook.numbersFor(3);
      expect(withLandline.map((number) => number.e164), ['+201010000274']);
    });

    test('normalizes local numbers with the stored country code', () async {
      _mockSettings(countryCode: '+966');
      final fixture = await _fixture();
      await fixture.addPhone(5, '0544123456', 'parent');

      final numbers = await fixture.phoneBook.numbersFor(5);
      expect(numbers.map((number) => number.e164), contains('+966544123456'));
    });

    test('maps every requested id, empty when nothing is eligible', () async {
      _mockSettings();
      final fixture = await _fixture();

      final numbers = await fixture.phoneBook.numbersForStudents([1, 2]);
      expect(numbers[1], hasLength(2));
      expect(numbers[2], isEmpty);
    });
  });

  group('WhatsAppRecipientResolver', () {
    test('forStudent returns the primary number', () async {
      _mockSettings();
      final fixture = await _fixture();

      final recipient = await fixture.resolver.forStudent(1);
      expect(recipient, isNotNull);
      expect(recipient!.studentId, 1);
      expect(recipient.studentIds, [1]);
      expect(recipient.phoneE164, '+201001112233');
      expect(recipient.phoneLabel, 'ولي الأمر');
      expect(recipient.childrenNames, ['عبد الرحمن محمود']);
    });

    test('forStudent is null when only a landline exists', () async {
      _mockSettings();
      final fixture = await _fixture();
      await fixture.addPhone(2, '0112345678', 'landline');

      expect(await fixture.resolver.forStudent(2), isNull);
    });

    test('forStudentAll returns every eligible number', () async {
      _mockSettings();
      final fixture = await _fixture();
      await fixture.addPhone(1, '0112345678', 'landline');

      final recipients = await fixture.resolver.forStudentAll(1);
      expect(recipients.map((recipient) => recipient.phoneE164), [
        '+201001112233',
        '+201009998877',
      ]);
      expect(
        recipients.every(
          (recipient) => recipient.childrenNames.single == 'عبد الرحمن محمود',
        ),
        isTrue,
      );
    });

    test('allPhonesDefault sends every number of each student', () async {
      _mockSettings(allPhonesDefault: true);
      final fixture = await _fixture();

      final recipients = await fixture.resolver.forStudents([1]);
      expect(recipients.map((recipient) => recipient.phoneE164), [
        '+201001112233',
        '+201009998877',
      ]);
    });

    test('default settings send every number', () async {
      final fixture = await _fixture();

      final recipients = await fixture.resolver.forStudents([1]);
      expect(recipients, hasLength(2));
    });

    test('without allPhonesDefault one primary number per student', () async {
      _mockSettings(allPhonesDefault: false);
      final fixture = await _fixture();

      final recipients = await fixture.resolver.forStudents([1, 3]);
      expect(recipients.map((recipient) => recipient.phoneE164), [
        '+201001112233',
        '+201010000274',
      ]);
    });

    test('siblings sharing a number get one recipient', () async {
      _mockSettings(allPhonesDefault: true);
      final fixture = await _fixture();
      await fixture.addPhone(1, '0944123456', 'parent');
      await fixture.addPhone(3, '0944123456', 'parent');

      final recipients = await fixture.resolver.forStudents([1, 3]);
      expect(recipients, hasLength(4));
      final shared = recipients.singleWhere(
        (recipient) => recipient.phoneE164 == '+963944123456',
      );
      expect(shared.studentId, 1);
      expect(shared.studentIds, [1, 3]);
      expect(shared.phoneLabel, 'ولي الأمر');
      expect(shared.name, 'عبد الرحمن محمود');
      expect(shared.childrenNames, ['عبد الرحمن محمود', 'خالد إبراهيم']);
    });

    test('siblings merge on the primary number too', () async {
      _mockSettings(allPhonesDefault: false);
      final fixture = await _fixture();
      await fixture.addPhone(2, '0955111222', 'parent');
      await fixture.addPhone(4, '0955111222', 'parent');

      final recipients = await fixture.resolver.forStudents([2, 4]);
      final merged = recipients.single;
      expect(merged.phoneE164, '+963955111222');
      expect(merged.studentIds, [2, 4]);
      expect(merged.name, 'يوسف أحمد');
      expect(merged.childrenNames, ['يوسف أحمد', 'عمر مصطفى']);
    });

    test('repeated ids are handled once', () async {
      _mockSettings(allPhonesDefault: true);
      final fixture = await _fixture();

      final recipients = await fixture.resolver.forStudents([1, 1]);
      expect(recipients, hasLength(2));
    });
  });
}
