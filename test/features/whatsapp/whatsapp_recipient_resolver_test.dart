import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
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

  group('phase 3 /phones identity', () {
    test('one grouped call, names/teams used, zero profile reads', () async {
      _mockSettings(allPhonesDefault: true);
      final adapter = _PhoneRecordingAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      final repository = AdminApiRepository(dio, ApiSession());
      final book = WhatsAppPhoneBook(repository);
      final resolver = WhatsAppRecipientResolver(repository, phoneBook: book);

      final recipients = await resolver.forStudents([1, 3]);

      expect(adapter.phoneCalls, 1);
      expect(
        adapter.paths.where((path) => path.startsWith('/students')),
        isEmpty,
      );
      final query = adapter.phoneQuery!;
      expect(query['studentIds'], '1,3');
      expect(query['types'], 'parent,student');

      expect(book.identityFor(1)?.name, 'أحمد');
      expect(book.identityFor(1)?.teamNames, 'حلقة أ');
      expect(recipients.map((recipient) => recipient.name), ['أحمد', 'تامر']);
      expect(recipients.map((recipient) => recipient.phoneE164), [
        '+963944111111',
        '+963944333333',
      ]);
    });

    test(
      'old payload without identity keeps the bounded name fallback',
      () async {
        _mockSettings(allPhonesDefault: true);
        final adapter = _PhoneRecordingAdapter(includeIdentity: false);
        final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
          ..httpClientAdapter = adapter;
        final repository = AdminApiRepository(dio, ApiSession());
        final book = WhatsAppPhoneBook(repository);
        final resolver = WhatsAppRecipientResolver(repository, phoneBook: book);

        final recipients = await resolver.forStudents([1]);

        expect(adapter.phoneCalls, 1);
        // One batch `/students?ids=` read, still no per-student profile.
        expect(adapter.studentBatchCalls, 1);
        expect(adapter.profileCalls, 0);
        expect(book.identityFor(1), isNull);
        expect(recipients.single.name, 'أحمد');
      },
    );
  });
}

class _PhoneRecordingAdapter implements HttpClientAdapter {
  _PhoneRecordingAdapter({this.includeIdentity = true});

  final bool includeIdentity;
  final List<RequestOptions> requests = [];
  RequestOptions? _phoneRequest;
  int phoneCalls = 0;
  int studentBatchCalls = 0;
  int profileCalls = 0;

  Map<String, dynamic>? get phoneQuery => _phoneRequest?.queryParameters;
  List<String> get paths => [for (final request in requests) request.path];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final path = options.uri.path;
    final dynamic body;
    if (path == '/phones') {
      phoneCalls++;
      _phoneRequest = options;
      body = _phoneRows;
    } else if (path == '/students') {
      studentBatchCalls++;
      body = {
        'count': 2,
        'next': null,
        'previous': null,
        'results': [
          {'id': 1, 'name': 'أحمد', 'teams': <dynamic>[]},
          {'id': 3, 'name': 'تامر', 'teams': <dynamic>[]},
        ],
      };
    } else if (path.startsWith('/students/')) {
      profileCalls++;
      body = <String, dynamic>{};
    } else {
      body = <String, dynamic>{};
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  List<Map<String, dynamic>> get _phoneRows => [
    _row(1, 'أحمد', 'حلقة أ', '+963944111111', 'parent', true),
    _row(3, 'تامر', 'حلقة أ', '+963944333333', 'parent', true),
  ];

  Map<String, dynamic> _row(
    int id,
    String name,
    String team,
    String number,
    String type,
    bool primary,
  ) {
    return {
      'studentId': id,
      if (includeIdentity) ...{
        'name': name,
        'yearOfBirth': 2012,
        'teams': [
          {'id': 3, 'name': team},
        ],
      },
      'number': number,
      'phone': number,
      'type': type,
      'isPrimary': primary,
    };
  }
}
