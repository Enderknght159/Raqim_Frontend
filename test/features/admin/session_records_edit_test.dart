import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_session_screen.dart';
import 'package:raqim/features/admin/presentation/sheets/session_record_edit_sheet.dart';
import 'package:raqim/features/admin/presentation/widgets/session_records_section.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/module_permission.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/student/domain/models/student_models.dart';

void main() {
  setUp(() => ScreenCache.instance.clear());
  tearDown(() => ScreenCache.instance.clear());

  group('AdminRecordEditable parsing', () {
    test('parses memorization editable values', () {
      final e = AdminRecordEditable.fromJson({
        'rating': 2,
        'reciterId': 4,
        'note': 'مراجعة',
        'page': 12,
        'date': '2026-01-05',
      });
      expect(e.rating, 2);
      expect(e.reciterId, 4);
      expect(e.note, 'مراجعة');
      expect(e.page, 12);
      expect(e.date, DateTime(2026, 1, 5));
      expect(e.transactionType, isNull);
    });

    test('parses transaction editable values and tolerates null', () {
      final e = AdminRecordEditable.fromJson({
        'transactionType': 'penalty',
        'pointsValue': 7,
        'description': null,
        'date': null,
      });
      expect(e.transactionType, TransactionType.penalty);
      expect(e.pointsValue, 7);
      expect(e.description, isNull);
      expect(e.date, isNull);

      final empty = AdminRecordEditable.fromJson(null);
      expect(empty.rating, isNull);
      expect(empty.transactionType, isNull);
      expect(empty.date, isNull);
    });

    test('legacy AdminSessionRecord without id/editable still builds', () {
      final r = AdminSessionRecord(
        kind: 'memorization',
        studentId: 1,
        studentName: 'بدر',
        title: 'حفظ',
        subtitle: '',
        when: DateTime(2026, 1, 1),
      );
      expect(r.id, isNull);
      expect(r.editable, isNull);
    });
  });

  group('AdminApiRepository record edit payloads', () {
    late _RecordingAdapter adapter;
    late AdminApiRepository repo;

    setUp(() {
      adapter = _RecordingAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      repo = AdminApiRepository(dio, ApiSession());
    });

    test('updateMemorization patches rating/note/date without page', () async {
      await repo.updateMemorization(
        21,
        rating: 3,
        note: 'متقن',
        date: DateTime(2026, 1, 5),
      );
      expect(adapter.requests, hasLength(1));
      final req = adapter.requests.single;
      expect(req.method, 'PATCH');
      expect(req.path, '/memorizations/21');
      expect(req.data, {
        'rating': 3,
        'note': 'متقن',
        'date': '2026-01-05',
      });
    });

    test('updateTransaction sends raw type, large int, description, date',
        () async {
      await repo.updateTransaction(
        11,
        type: 'penalty',
        pointsValue: 123456,
        description: 'خصم',
        date: DateTime(2026, 2, 3),
      );
      final req = adapter.requests.single;
      expect(req.method, 'PATCH');
      expect(req.path, '/transactions/11');
      expect(req.data, {
        'type': 'penalty',
        'pointsValue': 123456,
        'description': 'خصم',
        'date': '2026-02-03',
      });
    });

    test('updateRecitation and updateMatnRecitation map right fields',
        () async {
      await repo.updateRecitation(
        5,
        note: 'جيد',
        date: DateTime(2026, 3, 4),
      );
      await repo.updateMatnRecitation(31, lastVerse: 7, teacherId: 4);
      expect(adapter.requests[0].method, 'PATCH');
      expect(adapter.requests[0].path, '/recitations/5');
      expect(adapter.requests[0].data, {
        'note': 'جيد',
        'date': '2026-03-04',
      });
      expect(adapter.requests[1].method, 'PATCH');
      expect(adapter.requests[1].path, '/matn-recitations/31');
      expect(adapter.requests[1].data, {'lastVerse': 7, 'teacherId': 4});
    });

    test('deletes call the matching record detail endpoints', () async {
      await repo.deleteMemorization(21);
      await repo.deleteRecitation(5);
      await repo.deleteMatnRecitation(31);
      await repo.deleteTransaction(11);
      expect(
        [for (final r in adapter.requests) '${r.method} ${r.path}'],
        [
          'DELETE /memorizations/21',
          'DELETE /recitations/5',
          'DELETE /matn-recitations/31',
          'DELETE /transactions/11',
        ],
      );
    });
  });

  group('SessionRecordsSection actions & structured display', () {
    testWidgets('shows structured rating label and matn verse', (tester) async {
      final records = [
        _mem(rating: 2, page: 12),
        _matn(id: 41, matnId: 3, lastVerse: 9, matnName: 'تحفة الأطفال'),
      ];
      await tester.pumpWidget(_sectionWrap(records));
      await tester.pumpAndSettle();

      expect(find.text('جيد جدًا'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('تحفة الأطفال'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides menus without edit/delete permission and shows them '
        'per module', (tester) async {
      final records = [_mem(id: 21), _tx(id: 11)];
      // No AuthCubit: permissive profile, callbacks provided -> both menus.
      await tester.pumpWidget(_sectionWrap(records));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('record-menu-memorization-21')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('record-menu-transaction-11')),
        findsOneWidget,
      );

      final profile = _profile({
        'memorization': const ModulePermission(
          module: 'memorization',
          canView: true,
        ),
        'points': const ModulePermission(
          module: 'points',
          canView: true,
          canEdit: true,
        ),
      });
      final cubit = await _authCubit(profile);
      addTearDown(cubit.close);
      await tester.pumpWidget(_sectionWrap(records, auth: cubit));
      await tester.pumpAndSettle();

      // Memorization is view-only: no menu at all.
      expect(
        find.byKey(const ValueKey('record-menu-memorization-21')),
        findsNothing,
      );
      // Points may edit but not delete: menu shows تعديل only.
      final txMenu = find.byKey(
        const ValueKey('record-menu-transaction-11'),
      );
      expect(txMenu, findsOneWidget);
      await tester.tap(txMenu);
      await tester.pumpAndSettle();
      expect(find.text('تعديل'), findsOneWidget);
      expect(find.text('حذف'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      final deleteCubit = await _authCubit(
        _profile({
          'points': const ModulePermission(
            module: 'points',
            canView: true,
            canEdit: true,
            canDelete: true,
          ),
        }),
      );
      addTearDown(deleteCubit.close);
      await tester.pumpWidget(_sectionWrap(records, auth: deleteCubit));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('record-menu-transaction-11')));
      await tester.pumpAndSettle();
      expect(find.text('تعديل'), findsOneWidget);
      expect(find.text('حذف'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides every menu when callbacks are not provided', (
      tester,
    ) async {
      await tester.pumpWidget(
        _sectionWrap([_mem(id: 21), _tx(id: 11)], withCallbacks: false),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuButton<dynamic>), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
    });
  });

  group('Session record edit sheet', () {
    testWidgets('is prefilled from editable and saves memorization edits', (
      tester,
    ) async {
      final fake = _FakeAdminRepository(
        records: [_mem(rating: 2, note: 'مراجعة', reciterId: 4)],
      );
      final record = fake.records.first;
      await tester.pumpWidget(
        AdminRepositoryScope(
          repository: fake,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () => showSessionRecordEditSheet(
                      context,
                      record: record,
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('تعديل سجل حفظ'), findsOneWidget);
      expect(find.text('جيد جدًا'), findsOneWidget);
      expect(find.text('2026-01-02'), findsOneWidget);
      final noteField = tester.widget<TextField>(
        find.byKey(const ValueKey('record-note-field')),
      );
      expect(noteField.controller!.text, 'مراجعة');

      await tester.tap(find.byIcon(Icons.emoji_events_outlined));
      await tester.pumpAndSettle();
      expect(find.text('ممتاز'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('record-note-field')),
        'حفظ متقن',
      );
      await tester.tap(find.byKey(const ValueKey('record-edit-save')));
      await tester.pumpAndSettle();

      expect(fake.lastMemId, 21);
      expect(fake.lastMemRating, 3);
      expect(fake.lastMemNote, 'حفظ متقن');
      expect(fake.lastMemDate, DateTime(2026, 1, 2));
      expect(fake.lastMemReciterId, isNull);
      expect(find.text('تعديل سجل حفظ'), findsNothing);
    });

    testWidgets('validates matn last verse and transaction points in Arabic', (
      tester,
    ) async {
      final fake = _FakeAdminRepository(
        records: [_matn(id: 41, matnId: 3, lastVerse: 9)],
      );
      final matn = fake.records.first;
      await tester.pumpWidget(_sheetHost(fake, matn));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final verseField = tester.widget<TextField>(
        find.byKey(const ValueKey('record-lastverse-field')),
      );
      expect(verseField.controller!.text, '9');
      await tester.enterText(
        find.byKey(const ValueKey('record-lastverse-field')),
        '0',
      );
      await tester.tap(find.byKey(const ValueKey('record-edit-save')));
      await tester.pumpAndSettle();
      expect(find.text('رقم البيت يجب أن يكون 1 أو أكثر'), findsOneWidget);
      expect(fake.lastMatnId, isNull);

      await tester.enterText(
        find.byKey(const ValueKey('record-lastverse-field')),
        '15',
      );
      await tester.tap(find.byKey(const ValueKey('record-edit-save')));
      await tester.pumpAndSettle();
      expect(fake.lastMatnId, 41);
      expect(fake.lastMatnLastVerse, 15);
      expect(fake.lastMatnTeacherId, isNull);
    });

    testWidgets('transaction edit rejects non-integer points in Arabic', (
      tester,
    ) async {
      final fake = _FakeAdminRepository(records: [_tx(id: 11, points: 5)]);
      final tx = fake.records.first;
      await tester.pumpWidget(_sheetHost(fake, tx));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final pointsField = tester.widget<TextField>(
        find.byKey(const ValueKey('record-tx-points-field')),
      );
      expect(pointsField.controller!.text, '5');
      await tester.enterText(
        find.byKey(const ValueKey('record-tx-points-field')),
        'abc',
      );
      await tester.tap(find.byKey(const ValueKey('record-edit-save')));
      await tester.pumpAndSettle();
      expect(
        find.text('قيمة النقاط يجب أن تكون عددًا صحيحًا'),
        findsOneWidget,
      );
      expect(fake.lastTxId, isNull);
    });
  });

  group('AdminSessionScreen record edit / delete', () {
    testWidgets('transaction edit calls repo and updates displayed value', (
      tester,
    ) async {
      _useTallView(tester);
      final fake = _FakeAdminRepository(
        records: [_tx(id: 11, type: TransactionType.reward, points: 5)],
      );
      await tester.pumpWidget(_wrapScreen(fake));
      await tester.pumpAndSettle();

      expect(find.text('+5'), findsOneWidget);
      expect(fake.bundleLoads, 1);

      await tester.tap(
        find.byKey(const ValueKey('record-menu-transaction-11')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('تعديل'));
      await tester.pumpAndSettle();

      expect(find.text('تعديل سجل معاملة'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('record-tx-points-field')),
        '25',
      );
      await tester.enterText(
        find.byKey(const ValueKey('record-tx-desc-field')),
        'مكافأة كبيرة',
      );
      await tester.tap(find.byKey(const ValueKey('record-edit-save')));
      await tester.pumpAndSettle();

      expect(fake.lastTxId, 11);
      expect(fake.lastTxType, 'reward');
      expect(fake.lastTxPoints, 25);
      expect(fake.lastTxDescription, 'مكافأة كبيرة');
      expect(fake.lastTxDate, DateTime(2026, 1, 2));
      expect(find.text('+25'), findsOneWidget);
      expect(find.text('+5'), findsNothing);
      expect(find.text('تم تعديل السجل'), findsOneWidget);
      expect(fake.bundleLoads, greaterThan(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('delete asks confirmation, cancels, then deletes to empty '
        'state', (tester) async {
      _useTallView(tester);
      final fake = _FakeAdminRepository(records: [_tx(id: 11, points: 5)]);
      await tester.pumpWidget(_wrapScreen(fake));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('record-menu-transaction-11')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('حذف'));
      await tester.pumpAndSettle();

      expect(
        find.text('حذف سجل معاملة الطالب بدر؟ لا يمكن التراجع.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('record-delete-cancel')));
      await tester.pumpAndSettle();
      expect(fake.deletes, isEmpty);
      expect(find.text('+5'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('record-menu-transaction-11')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('حذف'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('record-delete-confirm')));
      await tester.pumpAndSettle();

      expect(fake.deletes, ['transaction:11']);
      expect(find.text('لا سجلات في هذه الجلسة'), findsOneWidget);
      expect(find.text('+5'), findsNothing);
      expect(find.text('تم حذف السجل'), findsOneWidget);
      expect(fake.bundleLoads, greaterThan(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('delete is hidden when profile cannot delete the module', (
      tester,
    ) async {
      _useTallView(tester);
      final fake = _FakeAdminRepository(records: [_tx(id: 11, points: 5)]);
      final cubit = await _authCubit(
        _profile({
          'points': const ModulePermission(
            module: 'points',
            canView: true,
            canEdit: true,
            canDelete: false,
          ),
        }),
      );
      addTearDown(cubit.close);
      await tester.pumpWidget(_wrapScreen(fake, auth: cubit));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('record-menu-transaction-11')),
      );
      await tester.pumpAndSettle();
      expect(find.text('تعديل'), findsOneWidget);
      expect(find.text('حذف'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Student session records sheet', () {
    testWidgets('roster tap opens that student records and edits/deletes '
        'there', (tester) async {
      _useTallView(tester);
      final fake = _FakeAdminRepository(
        records: [
          _tx(id: 11, studentId: 1, studentName: 'بدر', points: 5),
          _mem(id: 31, studentId: 2, studentName: 'أحمد'),
        ],
      );
      await tester.pumpWidget(_wrapScreen(fake));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('session-member-1')));
      await tester.pumpAndSettle();

      // Only بدر's records are listed inside the student sheet.
      final sheet = find.byType(DraggableScrollableSheet);
      Finder sheetMenu() => find.descendant(
        of: sheet,
        matching: find.byKey(const ValueKey('record-menu-transaction-11')),
      );
      expect(find.text('سجلات بدر'), findsOneWidget);
      expect(sheetMenu(), findsOneWidget);
      expect(
        find.descendant(
          of: sheet,
          matching: find.byKey(const ValueKey('record-menu-memorization-31')),
        ),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('student-records-add')), findsOneWidget);

      // Edit inside the student sheet.
      await tester.tap(sheetMenu());
      await tester.pumpAndSettle();
      await tester.tap(find.text('تعديل'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('record-tx-points-field')),
        '20',
      );
      await tester.tap(find.byKey(const ValueKey('record-edit-save')));
      await tester.pumpAndSettle();
      expect(fake.lastTxPoints, 20);
      expect(
        find.descendant(of: sheet, matching: find.text('+20')),
        findsOneWidget,
      );
      expect(find.text('سجلات بدر'), findsOneWidget);
      expect(fake.bundleLoads, greaterThan(1));

      // Delete inside the student sheet.
      await tester.tap(sheetMenu());
      await tester.pumpAndSettle();
      await tester.tap(find.text('حذف'));
      await tester.pumpAndSettle();
      expect(
        find.text('حذف سجل معاملة الطالب بدر؟ لا يمكن التراجع.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('record-delete-confirm')));
      await tester.pumpAndSettle();
      expect(fake.deletes, ['transaction:11']);
      expect(find.text('لا سجلات لهذا الطالب في هذه الجلسة'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Dismiss the sheet: the main records section is refreshed too.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('سجلات بدر'), findsNothing);
      // The main section refreshed: بدر's deleted transaction is gone while
      // أحمد's memorization record remains.
      expect(
        find.byKey(const ValueKey('record-menu-transaction-11')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('record-menu-memorization-31')),
        findsOneWidget,
      );
      expect(find.text('+20'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

// ── Helpers ────────────────────────────────────────────────────────────────

AdminSessionRecord _tx({
  required int id,
  int studentId = 1,
  String studentName = 'بدر',
  TransactionType type = TransactionType.reward,
  int points = 5,
  String? description,
}) => AdminSessionRecord(
  id: id,
  kind: 'transaction',
  studentId: studentId,
  studentName: studentName,
  title: '${type.arabic} · $points نقطة',
  subtitle: (description == null || description.isEmpty)
      ? 'بدون وصف'
      : description,
  when: DateTime(2026, 1, 2, 16),
  transactionType: type,
  pointsValue: points,
  editable: AdminRecordEditable(
    transactionType: type,
    pointsValue: points,
    description: description,
    date: DateTime(2026, 1, 2),
  ),
);

AdminSessionRecord _mem({
  int id = 21,
  int studentId = 1,
  String studentName = 'بدر',
  int rating = 3,
  int page = 5,
  int? reciterId = 4,
  String? note,
}) => AdminSessionRecord(
  id: id,
  kind: 'memorization',
  studentId: studentId,
  studentName: studentName,
  title: 'حفظ صفحة $page — البقرة',
  subtitle: 'تقييم $rating · المسمِّع: معلم $reciterId',
  when: DateTime(2026, 1, 2, 16, 5),
  editable: AdminRecordEditable(
    rating: rating,
    reciterId: reciterId,
    note: note,
    page: page,
    date: DateTime(2026, 1, 2),
  ),
);

AdminSessionRecord _matn({
  required int id,
  required int matnId,
  required int lastVerse,
  String matnName = 'متن',
}) => AdminSessionRecord(
  id: id,
  kind: 'matn',
  studentId: 1,
  studentName: 'بدر',
  title: '$matnName — البيت الأخير $lastVerse',
  subtitle: 'المعلم: معلم 4',
  when: DateTime(2026, 1, 2, 16, 10),
  editable: AdminRecordEditable(
    lastVerse: lastVerse,
    matnId: matnId,
    teacherId: 4,
  ),
);

Widget _sectionWrap(
  List<AdminSessionRecord> records, {
  bool withCallbacks = true,
  AuthCubit? auth,
}) {
  final section = SessionRecordsSection(
    records: records,
    onEdit: withCallbacks ? (_) {} : null,
    onDelete: withCallbacks ? (_) {} : null,
  );
  final app = MaterialApp(
    theme: AppTheme.light(),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: SingleChildScrollView(child: section)),
    ),
  );
  if (auth == null) return app;
  return BlocProvider<AuthCubit>.value(value: auth, child: app);
}

Widget _sheetHost(AdminRepository repo, AdminSessionRecord record) =>
    AdminRepositoryScope(
      repository: repo,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () =>
                    showSessionRecordEditSheet(context, record: record),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

void _useTallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wrapScreen(AdminRepository repo, {AuthCubit? auth}) {
  final app = AdminRepositoryScope(
    repository: repo,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const AdminSessionScreen(sessionId: 7),
    ),
  );
  if (auth == null) return app;
  return BlocProvider<AuthCubit>.value(value: auth, child: app);
}

UserProfile _profile(Map<String, ModulePermission> permissions) => UserProfile(
  id: 9,
  name: 'مشرف',
  role: AppRole.supervisor,
  sections: const [AppSection.admin],
  permissions: permissions,
);

Future<AuthCubit> _authCubit(UserProfile profile) async {
  final cubit = AuthCubit(_FakeAuthRepository(profile));
  await cubit.restoreSession();
  return cubit;
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.profile)
    : super(
        remote: AuthRemoteDataSource(dio: Dio()),
        storage: SecureStorage(),
        session: ApiSession(),
      );

  final UserProfile profile;

  @override
  Future<UserProfile?> cachedProfile() async => profile;

  @override
  Future<UserProfile> restoreSession() async => profile;

  @override
  Future<bool> isLoggedIn() async => true;
}

class _RecordingAdapter implements HttpClientAdapter {
  final List<({String method, String path, Object? data})> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final raw = options.data;
    final decoded = raw is String && raw.isNotEmpty ? jsonDecode(raw) : raw;
    requests.add((
      method: options.method,
      path: options.uri.path,
      data: decoded,
    ));
    final status = options.method == 'DELETE' ? 204 : 200;
    return ResponseBody.fromString(
      status == 204 ? '' : '{}',
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeAdminRepository implements AdminRepository {
  _FakeAdminRepository({required List<AdminSessionRecord> records})
    : _records = [...records];

  final List<AdminSessionRecord> _records;

  List<AdminSessionRecord> get records => List.unmodifiable(_records);
  int bundleLoads = 0;
  final List<String> deletes = [];

  int? lastMemId;
  int? lastMemRating;
  int? lastMemReciterId;
  String? lastMemNote;
  DateTime? lastMemDate;

  int? lastMatnId;
  int? lastMatnLastVerse;
  int? lastMatnTeacherId;

  int? lastTxId;
  String? lastTxType;
  int? lastTxPoints;
  String? lastTxDescription;
  DateTime? lastTxDate;

  SessionBundle _bundle(int sessionId) {
    final sorted = [..._records]..sort((a, b) => b.when.compareTo(a.when));
    final counts = SessionRecordCounts(
      memorization: sorted.where((r) => r.kind == 'memorization').length,
      matn: sorted.where((r) => r.kind == 'matn').length,
      transactions: sorted.where((r) => r.kind == 'transaction').length,
      memorizations: sorted.where((r) => r.kind == 'memorization').length,
      recitations: sorted.where((r) => r.kind == 'recitation').length,
      tajweed: sorted.where((r) => r.kind == 'tajweed').length,
      tests: sorted.where((r) => r.kind == 'test').length,
    );
    return SessionBundle(
      session: AdminSessionRow(
        id: sessionId,
        index: 3,
        date: DateTime(2026, 1, 2),
        present: 1,
        total: 2,
        courseId: 1,
        courseName: 'دورة',
      ),
      summary: SessionSummary(
        sessionId: sessionId,
        present: 1,
        absent: 1,
        total: 2,
        rosterSize: 2,
        absenteeIds: const [2],
        late: 1,
        attendancePercent: 50,
        records: counts,
      ),
      roster: [
        AdminSessionMember(
          studentId: 1,
          name: 'بدر',
          barcode: 'm-1',
          arrivalTime: DateTime(2026, 1, 2, 16, 5),
          category: AttendanceCategory.onTime,
        ),
        const AdminSessionMember(
          studentId: 2,
          name: 'أحمد',
          barcode: 'm-2',
          category: AttendanceCategory.absent,
        ),
      ],
      attendance: [
        AdminAttendanceRow(
          studentId: 1,
          name: 'بدر',
          arrivalTime: DateTime(2026, 1, 2, 16, 5),
          category: AttendanceCategory.onTime,
        ),
      ],
      records: sorted,
      permissions: const SessionPermissions(attendance: true, records: true),
    );
  }

  @override
  Future<SessionBundle> sessionBundle(
    int sessionId, {
    String include = 'course',
  }) async {
    bundleLoads++;
    return _bundle(sessionId);
  }

  @override
  Future<List<AdminSessionRecord>> sessionRecords(int sessionId) async {
    return [..._records]..sort((a, b) => b.when.compareTo(a.when));
  }

  @override
  Future<void> updateMemorization(
    int id, {
    int? rating,
    int? reciterId,
    String? note,
    DateTime? date,
  }) async {
    lastMemId = id;
    lastMemRating = rating;
    lastMemReciterId = reciterId;
    lastMemNote = note;
    lastMemDate = date;
    final i = _records.indexWhere(
      (r) => r.kind == 'memorization' && r.id == id,
    );
    if (i < 0) return;
    final old = _records[i];
    final e = old.editable;
    _records[i] = AdminSessionRecord(
      id: old.id,
      kind: old.kind,
      studentId: old.studentId,
      studentName: old.studentName,
      title: old.title,
      subtitle: old.subtitle,
      when: date ?? old.when,
      editable: AdminRecordEditable(
        rating: rating ?? e?.rating,
        reciterId: reciterId ?? e?.reciterId,
        note: note ?? e?.note,
        page: e?.page,
        date: date ?? e?.date,
      ),
    );
  }

  @override
  Future<void> deleteMemorization(int id) async {
    deletes.add('memorization:$id');
    _records.removeWhere((r) => r.kind == 'memorization' && r.id == id);
  }

  @override
  Future<void> updateMatnRecitation(
    int id, {
    int? lastVerse,
    int? teacherId,
  }) async {
    lastMatnId = id;
    lastMatnLastVerse = lastVerse;
    lastMatnTeacherId = teacherId;
    final i = _records.indexWhere((r) => r.kind == 'matn' && r.id == id);
    if (i < 0) return;
    final old = _records[i];
    final e = old.editable;
    _records[i] = AdminSessionRecord(
      id: old.id,
      kind: old.kind,
      studentId: old.studentId,
      studentName: old.studentName,
      title: old.title,
      subtitle: old.subtitle,
      when: old.when,
      editable: AdminRecordEditable(
        lastVerse: lastVerse ?? e?.lastVerse,
        teacherId: teacherId ?? e?.teacherId,
        matnId: e?.matnId,
      ),
    );
  }

  @override
  Future<void> deleteMatnRecitation(int id) async {
    deletes.add('matn:$id');
    _records.removeWhere((r) => r.kind == 'matn' && r.id == id);
  }

  @override
  Future<void> updateTransaction(
    int id, {
    String? type,
    int? pointsValue,
    String? description,
    DateTime? date,
  }) async {
    lastTxId = id;
    lastTxType = type;
    lastTxPoints = pointsValue;
    lastTxDescription = description;
    lastTxDate = date;
    final i = _records.indexWhere((r) => r.kind == 'transaction' && r.id == id);
    if (i < 0) return;
    final old = _records[i];
    final e = old.editable;
    final newType = type == null
        ? (old.transactionType ?? TransactionType.reward)
        : TransactionType.fromValue(type);
    final newPoints = pointsValue ?? old.pointsValue ?? 0;
    final newDesc = description ?? e?.description;
    _records[i] = AdminSessionRecord(
      id: old.id,
      kind: old.kind,
      studentId: old.studentId,
      studentName: old.studentName,
      title: '${newType.arabic} · $newPoints نقطة',
      subtitle: (newDesc == null || newDesc.isEmpty)
          ? 'بدون وصف'
          : newDesc,
      when: date ?? old.when,
      transactionType: newType,
      pointsValue: newPoints,
      editable: AdminRecordEditable(
        transactionType: newType,
        pointsValue: newPoints,
        description: newDesc,
        date: date ?? e?.date,
      ),
    );
  }

  @override
  Future<void> deleteTransaction(int id) async {
    deletes.add('transaction:$id');
    _records.removeWhere((r) => r.kind == 'transaction' && r.id == id);
  }

  @override
  Future<void> updateRecitation(
    int id, {
    int? reciterId,
    String? note,
    DateTime? date,
  }) async {}

  @override
  Future<void> deleteRecitation(int id) async {
    deletes.add('recitation:$id');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
