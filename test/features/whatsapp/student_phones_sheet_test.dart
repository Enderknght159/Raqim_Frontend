import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_recipient_resolver.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/custom_message_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Fixture {
  _Fixture(this.db) : repo = AdminLocalRepository(db);

  final StudentDatabase db;
  final AdminLocalRepository repo;
  var _phoneId = 9000;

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

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: child),
);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _composerHost({
  required AdminLocalRepository repo,
  required List<AdminStudentRow> students,
  Future<bool> Function(Uri)? launcher,
  void Function(List<WhatsAppRecipient>)? onQueue,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showCustomMessageSheet(
              context,
              repository: repo,
              students: students,
              launcher: launcher,
              onQueue: onQueue,
            ),
            child: const Text('فتح المخصصة'),
          ),
        ),
      ),
    ),
  );
}

class _CountingRepository extends AdminLocalRepository {
  _CountingRepository(super._database);

  int phoneBatchCalls = 0;
  int nameBatchCalls = 0;
  int profileCalls = 0;
  int inFlight = 0;
  int maxInFlight = 0;
  bool failBatches = false;

  @override
  Future<List<AdminPhoneRow>> phonesForStudents(
    List<int> ids, {
    List<String>? types,
  }) async {
    phoneBatchCalls++;
    if (failBatches) throw const ApiException(statusCode: 403);
    return super.phonesForStudents(ids, types: types);
  }

  @override
  Future<List<AdminStudentRow>> studentsByIds(List<int> ids) async {
    nameBatchCalls++;
    if (failBatches) throw const ApiException(statusCode: 403);
    return super.studentsByIds(ids);
  }

  @override
  Future<AdminStudentProfile> studentProfile(int id) async {
    profileCalls++;
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    try {
      return await super.studentProfile(id);
    } finally {
      inFlight--;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WhatsAppPhoneBook batch resolution', () {
    test(
      'uses phonesForStudents identity, not profiles or name batches',
      () async {
        final fixture = await _fixture();
        final repo = _CountingRepository(fixture.db);
        final resolver = WhatsAppRecipientResolver(repo);

        final recipients = await resolver.forStudents([1, 3, 4]);

        expect(repo.phoneBatchCalls, 1);
        expect(repo.nameBatchCalls, 0);
        expect(repo.profileCalls, 0);
        expect(
          recipients.map((recipient) => recipient.phoneE164),
          contains('+201001112233'),
        );
        expect(recipients.first.name, 'عبد الرحمن محمود');
      },
    );

    test('normalises local numbers and drops landline only', () async {
      final fixture = await _fixture();
      await fixture.addPhone(5, '0955123456', 'parent');
      await fixture.addPhone(2, '0112345678', 'landline');
      final book = WhatsAppPhoneBook(fixture.repo);

      final numbers = await book.numbersForStudents([5, 2]);

      expect(numbers[5]!.map((phone) => phone.e164), contains('+963955123456'));
      expect(numbers[2], isEmpty);
    });

    test(
      'falls back to bounded profile reads when batches are unavailable',
      () async {
        final fixture = await _fixture();
        final repo = _CountingRepository(fixture.db)..failBatches = true;
        final ids = [for (var id = 1; id <= 12; id++) id];

        final numbers = await WhatsAppPhoneBook(repo).numbersForStudents(ids);
        expect(repo.phoneBatchCalls, 1);
        expect(numbers.keys, containsAll(ids));
        expect(repo.profileCalls, 12);
        expect(repo.maxInFlight, lessThanOrEqualTo(4));

        final recipients = await WhatsAppRecipientResolver(
          repo,
        ).forStudents(ids);
        // The profile fallback already carried the identity, so no extra
        // `/students?ids=` name batch is needed either.
        expect(repo.nameBatchCalls, 0);
        expect(recipients, isNotEmpty);
        expect(repo.maxInFlight, lessThanOrEqualTo(4));
      },
    );
  });

  group('StudentPhonesSheet', () {
    testWidgets('shows one WhatsApp button per eligible number', (
      tester,
    ) async {
      final fixture = await _fixture();
      final rows = await fixture.repo.studentsByIds([1, 3]);
      final students = [
        rows.firstWhere((student) => student.id == 1),
        rows.firstWhere((student) => student.id == 3),
      ];
      Uri? opened;

      await tester.pumpWidget(
        _host(
          StudentPhonesSheet(
            repository: fixture.repo,
            students: students,
            message: 'مرحبا',
            launcher: (uri) async {
              opened = uri;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WhatsAppAction), findsNWidgets(3));
      expect(
        tester
            .widgetList<WhatsAppAction>(find.byType(WhatsAppAction))
            .map((action) => action.phone),
        ['+201001112233', '+201009998877', '+201010000274'],
      );
      expect(find.text('+201001112233'), findsOneWidget);
      expect(find.text('ولي الأمر · أساسي'), findsNWidgets(2));
      expect(find.textContaining('إعدادات'), findsNothing);
      expect(find.textContaining('مستلم'), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.byType(AppButton), findsNothing);

      await tester.tap(find.byType(WhatsAppAction).first);
      await tester.pumpAndSettle();

      expect(opened, isNotNull);
      expect(opened.toString(), contains('wa.me/201001112233'));
      expect(opened!.queryParameters['text'], 'مرحبا');
    });

    testWidgets('empty and landline-only students show the empty state', (
      tester,
    ) async {
      final fixture = await _fixture();
      await fixture.addPhone(2, '0112345678', 'landline');
      final student = (await fixture.repo.studentsByIds([2])).single;

      await tester.pumpWidget(
        _host(
          StudentPhonesSheet(repository: fixture.repo, students: [student]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WhatsAppAction), findsNothing);
      expect(find.text('لا يوجد رقم'), findsOneWidget);
    });

    testWidgets('handles an empty recipient list', (tester) async {
      final fixture = await _fixture();
      await tester.pumpWidget(
        _host(StudentPhonesSheet(repository: fixture.repo, students: const [])),
      );
      await tester.pumpAndSettle();

      expect(find.text('لا يوجد طلاب'), findsOneWidget);
      expect(find.byType(WhatsAppAction), findsNothing);
    });

    testWidgets('falls back to the phone identity name and team', (
      tester,
    ) async {
      final fixture = await _fixture();
      await tester.pumpWidget(
        _host(
          StudentPhonesSheet(
            repository: fixture.repo,
            students: const [
              AdminStudentRow(id: 1, name: '', teamNames: ''),
              AdminStudentRow(id: 3, name: 'خالد إبراهيم', teamNames: ''),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // `/phones` carried the name for the nameless row, without a new read.
      expect(find.text('عبد الرحمن محمود'), findsOneWidget);
      expect(find.textContaining('حلقة القرآن - أ'), findsOneWidget);
      expect(find.text('خالد إبراهيم'), findsOneWidget);
      expect(find.text('حلقة القرآن - ب'), findsOneWidget);
    });

    testWidgets('fits 320px with a long E.164 number', (tester) async {
      final fixture = await _fixture();
      await fixture.addPhone(1, '0944123456789', 'parent');
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final student = (await fixture.repo.studentsByIds([1])).single;

      await tester.pumpWidget(
        _host(
          StudentPhonesSheet(repository: fixture.repo, students: [student]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('+963944123456789'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('CustomMessageSheet', () {
    testWidgets('search filters recipients without losing the selection', (
      tester,
    ) async {
      _tall(tester);
      final fixture = await _fixture();
      final students = await fixture.repo.studentsByIds([1, 2, 3]);

      await tester.pumpWidget(
        _host(CustomMessageSheet(repository: fixture.repo, students: students)),
      );
      await tester.pumpAndSettle();

      final firstKey = const ValueKey('custom-message-student-1');
      expect(tester.widget<CheckboxListTile>(find.byKey(firstKey)).value, true);

      await tester.tap(find.byKey(firstKey));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CheckboxListTile>(find.byKey(firstKey)).value,
        false,
      );

      await tester.enterText(
        find.byKey(const Key('custom-message-search')),
        'يوسف',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(firstKey), findsNothing);
      expect(
        find.byKey(const ValueKey('custom-message-student-2')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('custom-message-search')),
        '',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<CheckboxListTile>(find.byKey(firstKey)).value,
        false,
      );
      expect(find.text('2 محدد'), findsOneWidget);
    });

    testWidgets(
      'token chips insert at the cursor and preview the first student',
      (tester) async {
        _tall(tester);
        final fixture = await _fixture();
        final rows = await fixture.repo.studentsByIds([1, 2]);
        final students = [
          rows.firstWhere((student) => student.id == 1),
          rows.firstWhere((student) => student.id == 2),
        ];

        await tester.pumpWidget(
          _host(
            CustomMessageSheet(repository: fixture.repo, students: students),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('custom-message-body')),
          'أهلًا ',
        );
        await tester.tap(find.text('الاسم'));
        await tester.pumpAndSettle();

        expect(find.text('أهلًا عبد الرحمن محمود'), findsOneWidget);
        expect(find.text('متابعة إلى الأرقام (2)'), findsOneWidget);
      },
    );

    testWidgets('search matches a phone number', (tester) async {
      _tall(tester);
      final fixture = await _fixture();
      final students = await fixture.repo.studentsByIds([1, 3]);

      await tester.pumpWidget(
        _host(CustomMessageSheet(repository: fixture.repo, students: students)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('custom-message-search')),
        '9998877',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('custom-message-student-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('custom-message-student-3')),
        findsNothing,
      );
    });
  });

  group('CustomMessageSheet routing', () {
    testWidgets('one recipient launches directly without a queue', (
      tester,
    ) async {
      _tall(tester);
      final fixture = await _fixture();
      final student = (await fixture.repo.studentsByIds([1])).single;
      Uri? opened;
      var queued = 0;

      await tester.pumpWidget(
        _composerHost(
          repo: fixture.repo,
          students: [student],
          launcher: (uri) async {
            opened = uri;
            return true;
          },
          onQueue: (recipients) => queued++,
        ),
      );
      await tester.tap(find.text('فتح المخصصة'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('custom-message-body')),
        'مرحبا {{name}}',
      );
      await tester.pump();
      final button = find.byType(AppButton);
      expect(tester.widget<AppButton>(button).onPressed, isNotNull);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(queued, 0);
      expect(opened, isNotNull);
      expect(opened.toString(), contains('wa.me/201001112233'));
      expect(opened!.queryParameters['text'], 'مرحبا عبد الرحمن محمود');
      expect(find.byType(StudentPhonesSheet), findsNothing);
    });

    testWidgets('multiple recipients create one queue batch with tokens', (
      tester,
    ) async {
      _tall(tester);
      final fixture = await _fixture();
      final rows = await fixture.repo.studentsByIds([1, 3]);
      final students = [
        rows.firstWhere((student) => student.id == 1),
        rows.firstWhere((student) => student.id == 3),
      ];
      Uri? opened;
      List<WhatsAppRecipient>? queued;

      await tester.pumpWidget(
        _composerHost(
          repo: fixture.repo,
          students: students,
          launcher: (uri) async {
            opened = uri;
            return true;
          },
          onQueue: (recipients) => queued = recipients,
        ),
      );
      await tester.tap(find.text('فتح المخصصة'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('custom-message-body')),
        'مرحبا {{name}}',
      );
      await tester.pump();
      final button = find.byType(AppButton);
      expect(tester.widget<AppButton>(button).onPressed, isNotNull);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(opened, isNull);
      expect(queued, isNotNull);
      expect(queued, hasLength(2));
      expect(queued!.map((recipient) => recipient.phoneE164), [
        '+201001112233',
        '+201010000274',
      ]);
      expect(queued!.map((recipient) => recipient.message), [
        'مرحبا عبد الرحمن محمود',
        'مرحبا خالد إبراهيم',
      ]);
    });

    testWidgets('plain phone list never writes a queue', (tester) async {
      final fixture = await _fixture();
      final student = (await fixture.repo.studentsByIds([1])).single;
      var launched = 0;

      await tester.pumpWidget(
        _host(
          StudentPhonesSheet(
            repository: fixture.repo,
            students: [student],
            message: 'مرحبا',
            launcher: (uri) async {
              launched++;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WhatsAppAction), findsNWidgets(2));
      expect(await WhatsAppStore.instance.loadQueue(), isNull);

      await tester.tap(find.byType(WhatsAppAction).first);
      await tester.pumpAndSettle();

      expect(launched, 1);
      expect(await WhatsAppStore.instance.loadQueue(), isNull);
    });
  });
}
