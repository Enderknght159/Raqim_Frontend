import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/module_permission.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/links/data/public_app_api.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/data/credentials_api.dart';
import 'package:raqim/features/whatsapp/data/credentials_message_builder.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/screens/whatsapp_queue_screen.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/credentials_send_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/custom_message_sheet.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(int status, Object body) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json; charset=utf-8'],
  },
);

Dio _dio(_FakeAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://test.local'))
      ..httpClientAdapter = adapter;

Map<String, dynamic> _previewJson() => {
  'groups': [
    {
      'phoneE164': '+963991234567',
      'phoneLabel': '0991234567',
      'students': [
        {
          'studentId': 1,
          'name': 'أحمد',
          'username': 'frq-1',
          'passwordStatus': 'default',
          'password': '0991234567',
          'phone': '0991234567',
        },
        {
          'studentId': 2,
          'name': 'مريم',
          'username': 'frq-2',
          'passwordStatus': 'default',
          'password': '0991234567',
          'phone': '0991234567',
        },
      ],
    },
    {
      'phoneE164': '+963998887777',
      'phoneLabel': '0998887777',
      'students': [
        {
          'studentId': 3,
          'name': 'خالد',
          'username': 'frq-3',
          'passwordStatus': 'changed',
          'password': 'leaked-secret',
          'phone': '0998887777',
        },
      ],
    },
  ],
  'excluded': [
    {'studentId': 4, 'name': 'سالم', 'reasonCode': 'noParentPhone'},
    {'studentId': 5, 'name': 'ليلى', 'reasonCode': 'noAccount'},
    {'studentId': 6, 'name': 'يوسف', 'reasonCode': 'noUsername'},
  ],
};

CredentialsPreview _defaultPreview() => const CredentialsPreview(
  groups: [
    CredentialGroup(
      phoneE164: '+963991234567',
      phoneLabel: '0991234567',
      students: [
        CredentialStudent(
          studentId: 1,
          name: 'أحمد',
          username: 'frq-1',
          passwordStatus: CredentialPasswordStatus.defaultPassword,
          password: '0991234567',
          phone: '0991234567',
        ),
        CredentialStudent(
          studentId: 2,
          name: 'مريم',
          username: 'frq-2',
          passwordStatus: CredentialPasswordStatus.defaultPassword,
          password: '0991234567',
          phone: '0991234567',
        ),
      ],
    ),
  ],
  excluded: [
    CredentialExcluded(
      studentId: 4,
      name: 'سالم',
      reasonCode: 'noParentPhone',
    ),
  ],
);

CredentialsPreview _changedPreview() => const CredentialsPreview(
  groups: [
    CredentialGroup(
      phoneE164: '+963998887777',
      phoneLabel: '0998887777',
      students: [
        CredentialStudent(
          studentId: 3,
          name: 'خالد',
          username: 'frq-3',
          passwordStatus: CredentialPasswordStatus.changed,
          password: 'leaked-secret',
          phone: '0998887777',
        ),
      ],
    ),
  ],
);

CredentialsPreview _resetPreview() => const CredentialsPreview(
  groups: [
    CredentialGroup(
      phoneE164: '+963998887777',
      phoneLabel: '0998887777',
      students: [
        CredentialStudent(
          studentId: 3,
          name: 'خالد',
          username: 'frq-3',
          passwordStatus: CredentialPasswordStatus.defaultPassword,
          password: '0998887777',
          phone: '0998887777',
        ),
      ],
    ),
  ],
);

class _FakeCredentialsRepo implements CredentialsRepository {
  _FakeCredentialsRepo(this._preview, {this.resetResult, this.gate});

  CredentialsPreview _preview;
  CredentialsPreview? resetResult;
  Completer<void>? gate;
  int previewCalls = 0;
  List<int>? resetIds;
  int failures = 0;
  Object error = const ApiException(statusCode: 403);

  @override
  Future<CredentialsPreview> preview(List<int> studentIds) async {
    previewCalls++;
    if (gate != null) await gate!.future;
    if (failures > 0) {
      failures--;
      throw error;
    }
    return _preview;
  }

  @override
  Future<CredentialsPreview> reset(List<int> studentIds) async {
    resetIds = List<int>.of(studentIds);
    if (resetResult != null) _preview = resetResult!;
    return _preview;
  }
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: child),
);

Future<PublicAppInfo> _okAppInfo() async => const PublicAppInfo(
  apkUrl: 'https://raqim.app/app.apk',
  downloadPageUrl: 'https://raqim.app/download',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CredentialsPreview parsing', () {
    test('parses groups, students and excluded', () {
      final preview = CredentialsPreview.fromJson(_previewJson());
      expect(preview.groups, hasLength(2));
      final first = preview.groups.first;
      expect(first.phoneE164, '+963991234567');
      expect(first.phoneLabel, '0991234567');
      expect(first.students.map((s) => s.username), ['frq-1', 'frq-2']);
      expect(first.students.first.visiblePassword, '0991234567');
      expect(preview.hasChangedPassword, isTrue);
      expect(preview.excluded.map((e) => e.reasonAr), [
        'لا يوجد هاتف لولي الأمر'.replaceAll('هاتف', 'رقم هاتف'),
        'لا يوجد حساب للطالب',
        'لا يوجد اسم مستخدم',
      ]);
    });

    test('never exposes a password with a changed status', () {
      final preview = CredentialsPreview.fromJson(_previewJson());
      final changed = preview.groups[1].students.single;
      expect(changed.isChanged, isTrue);
      expect(changed.password, isNull);
      expect(changed.visiblePassword, isNull);
    });

    test('tolerates malformed payloads and unknown reasons', () {
      final preview = CredentialsPreview.fromJson({
        'groups': [
          {'phoneE164': 7, 'students': 'x'},
          {
            'phoneE164': '+963900000000',
            'students': [
              null,
              'bad',
              {'studentId': '9', 'name': 12, 'passwordStatus': 'weird'},
            ],
          },
        ],
        'excluded': [
          {'studentId': 1, 'name': 'نور', 'reasonCode': 'somethingNew'},
        ],
      });
      expect(preview.groups, hasLength(2));
      expect(preview.groups.first.students, isEmpty);
      expect(preview.groups[1].students.single.studentId, 9);
      expect(preview.groups[1].students.single.isChanged, isTrue);
      expect(preview.excluded.single.reasonAr, 'غير مؤهل لإرسال بيانات الدخول');
      expect(CredentialsPreview.fromJson(const {}).isEmpty, isTrue);
    });
  });

  group('CredentialsApiRepository', () {
    test('posts ids to preview and reset paths', () async {
      final adapter = _FakeAdapter((options) => _jsonBody(200, _previewJson()));
      final repo = CredentialsApiRepository(dio: _dio(adapter));

      final preview = await repo.preview([1, 2]);
      expect(preview.groups, hasLength(2));
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.path, '/students/credentials/preview');
      expect(adapter.requests.single.data, {
        'studentIds': [1, 2],
      });

      await repo.reset([3]);
      expect(adapter.requests.last.path, '/students/credentials/reset');
      expect(adapter.requests.last.data, {
        'studentIds': [3],
      });
    });

    test('maps HTTP errors to Arabic messages', () async {
      final adapter = _FakeAdapter(
        (options) => _jsonBody(403, {
          'code': 'E16',
          'message': {'ar': 'غير مصرح', 'en': 'Forbidden'},
        }),
      );
      final repo = CredentialsApiRepository(dio: _dio(adapter));
      try {
        await repo.preview([1]);
        fail('expected error');
      } catch (error) {
        expect(credentialsErrorMessage(error), 'ليس لديك صلاحية إرسال بيانات الدخول');
      }
      expect(
        credentialsErrorMessage(const ApiException.network()),
        contains('تعذر الاتصال بالخادم'),
      );
      expect(credentialsErrorMessage(StateError('x')), 'تعذر جلب بيانات الدخول، حاول مجددًا');
    });
  });

  group('CredentialsMessageBuilder', () {
    test('builds one message per guardian with all children', () {
      final preview = CredentialsPreview.fromJson(_previewJson());
      final recipients = CredentialsMessageBuilder.buildRecipients(
        preview: preview,
        mosqueName: 'جامع الفرقان',
        appLink: 'https://raqim.app/download',
      );
      expect(recipients, hasLength(2));
      final first = recipients.first;
      expect(first.phoneE164, '+963991234567');
      expect(first.sensitive, isTrue);
      expect(first.childrenNames, ['أحمد', 'مريم']);
      expect(first.message, contains('أحمد'));
      expect(first.message, contains('مريم'));
      expect(first.message, contains('frq-1'));
      expect(first.message, contains('frq-2'));
      expect(first.message, contains('0991234567'));
      expect(first.message, contains('جامع الفرقان'));
      expect(first.message, contains('https://raqim.app/download'));
      // Excluded students never become recipients.
      expect(
        recipients.map((r) => r.studentIds).expand((ids) => ids),
        isNot(contains(anyOf(4, 5, 6))),
      );
      // Changed child never leaks a password.
      final changedMessage = recipients.last.message!;
      expect(changedMessage, isNot(contains('leaked-secret')));
      expect(
        changedMessage,
        contains(CredentialsMessageBuilder.changedPasswordPlaceholder),
      );
    });

    test('blocks sending while any child has a changed password', () {
      expect(
        CredentialsMessageBuilder.blockReason(
          CredentialsPreview.fromJson(_previewJson()),
        ),
        CredentialsMessageBuilder.changedBlockedNotice,
      );
      expect(
        CredentialsMessageBuilder.blockReason(_defaultPreview()),
        isNull,
      );
      expect(
        CredentialsMessageBuilder.blockReason(
          const CredentialsPreview(
            excluded: [
              CredentialExcluded(
                studentId: 4,
                name: 'سالم',
                reasonCode: 'noParentPhone',
              ),
            ],
          ),
        ),
        CredentialsMessageBuilder.noRecipientsNotice,
      );
    });

    test('resolves app link with fallback on failure or null urls', () async {
      expect(
        await CredentialsMessageBuilder.resolveAppLink(_okAppInfo),
        'https://raqim.app/download',
      );
      expect(
        await CredentialsMessageBuilder.resolveAppLink(
          () async => const PublicAppInfo(apkUrl: 'https://raqim.app/app.apk'),
        ),
        'https://raqim.app/app.apk',
      );
      expect(
        await CredentialsMessageBuilder.resolveAppLink(
          () async => const PublicAppInfo(),
        ),
        CredentialsMessageBuilder.appLinkFallback,
      );
      expect(
        await CredentialsMessageBuilder.resolveAppLink(
          () async => throw const ApiException.network(),
        ),
        CredentialsMessageBuilder.appLinkFallback,
      );
    });
  });

  group('CredentialsSendSheet', () {
    testWidgets('shows loading then default group with password', (
      tester,
    ) async {
      _tall(tester);
      final gate = Completer<void>();
      final repo = _FakeCredentialsRepo(_defaultPreview(), gate: gate);
      await tester.pumpWidget(
        _host(
          CredentialsSendSheet(
            studentIds: const [1, 2],
            mosqueName: 'جامع الفرقان',
            repository: repo,
            fetchAppInfo: _okAppInfo,
          ),
        ),
      );

      expect(find.byKey(const Key('credentials-loading')), findsOneWidget);
      expect(find.text('بيانات الدخول'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('credentials-loading')), findsNothing);
      expect(
        find.byKey(const ValueKey('credentials-group-+963991234567')),
        findsOneWidget,
      );
      expect(find.text('0991234567'), findsOneWidget);
      expect(find.textContaining('frq-1'), findsOneWidget);
      expect(find.textContaining('frq-2'), findsOneWidget);
      expect(find.textContaining('كلمة المرور: 0991234567'), findsNWidgets(2));
      expect(find.text('https://raqim.app/download'), findsOneWidget);
      // Mosque name is shown in the header.
      expect(find.text('جامع الفرقان'), findsOneWidget);
      // Excluded row with Arabic reason, not sendable.
      expect(
        find.byKey(const ValueKey('credentials-excluded-4')),
        findsOneWidget,
      );
      expect(find.text('لا يوجد رقم هاتف لولي الأمر'), findsOneWidget);
      final send = tester.widget<AppButton>(
        find.byKey(const Key('credentials-send')),
      );
      expect(send.onPressed, isNotNull);
    });

    testWidgets('error state retries and recovers', (tester) async {
      _tall(tester);
      final repo = _FakeCredentialsRepo(_defaultPreview())..failures = 1;
      await tester.pumpWidget(
        _host(
          CredentialsSendSheet(
            studentIds: const [1],
            repository: repo,
            fetchAppInfo: _okAppInfo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('credentials-error')), findsOneWidget);
      expect(find.text('ليس لديك صلاحية إرسال بيانات الدخول'), findsOneWidget);

      await tester.tap(find.byKey(const Key('credentials-retry')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('credentials-error')), findsNothing);
      expect(find.byKey(const Key('credentials-content')), findsOneWidget);
      expect(repo.previewCalls, 2);
    });

    testWidgets('empty state when there is nothing to send', (tester) async {
      _tall(tester);
      final repo = _FakeCredentialsRepo(const CredentialsPreview());
      await tester.pumpWidget(
        _host(
          CredentialsSendSheet(
            studentIds: const [1],
            repository: repo,
            fetchAppInfo: _okAppInfo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('credentials-empty')), findsOneWidget);
      expect(find.text(CredentialsMessageBuilder.noRecipientsNotice), findsOneWidget);
      expect(find.byKey(const Key('credentials-send')), findsNothing);
    });

    testWidgets('changed password shows badge, blocks send, resets on confirm', (
      tester,
    ) async {
      _tall(tester);
      final repo = _FakeCredentialsRepo(
        _changedPreview(),
        resetResult: _resetPreview(),
      );
      await tester.pumpWidget(
        _host(
          CredentialsSendSheet(
            studentIds: const [3],
            mosqueName: 'جامع الفرقان',
            repository: repo,
            fetchAppInfo: _okAppInfo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('كلمة المرور مغيّرة'), findsOneWidget);
      expect(find.textContaining('leaked-secret'), findsNothing);
      expect(find.byKey(const Key('credentials-blocked')), findsOneWidget);
      expect(find.text(CredentialsMessageBuilder.changedBlockedNotice), findsOneWidget);
      expect(
        tester
            .widget<AppButton>(find.byKey(const Key('credentials-send')))
            .onPressed,
        isNull,
      );

      final resetKey = const ValueKey('credentials-reset-3');
      await tester.ensureVisible(find.byKey(resetKey));
      await tester.tap(find.byKey(resetKey));
      await tester.pumpAndSettle();
      expect(find.text('إعادة تعيين كلمة المرور'), findsOneWidget);
      expect(find.textContaining('سيتم إنهاء جلسات الطلاب الحالية'), findsOneWidget);

      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(repo.resetIds, isNull);

      await tester.ensureVisible(find.byKey(resetKey));
      await tester.tap(find.byKey(resetKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('credentials-reset-confirm')));
      await tester.pumpAndSettle();

      expect(repo.resetIds, [3]);
      expect(find.text('كلمة المرور مغيّرة'), findsNothing);
      expect(find.textContaining('كلمة المرور: 0998887777'), findsOneWidget);
      expect(
        tester
            .widget<AppButton>(find.byKey(const Key('credentials-send')))
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('lists all excluded reasons and can never send them', (
      tester,
    ) async {
      _tall(tester);
      final preview = CredentialsPreview.fromJson({
        'groups': <dynamic>[],
        'excluded': [
          {'studentId': 4, 'name': 'سالم', 'reasonCode': 'noParentPhone'},
          {'studentId': 5, 'name': 'ليلى', 'reasonCode': 'noAccount'},
          {'studentId': 6, 'name': 'يوسف', 'reasonCode': 'noUsername'},
        ],
      });
      final repo = _FakeCredentialsRepo(preview);
      await tester.pumpWidget(
        _host(
          CredentialsSendSheet(
            studentIds: const [4, 5, 6],
            repository: repo,
            fetchAppInfo: _okAppInfo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('لا يوجد رقم هاتف لولي الأمر'), findsOneWidget);
      expect(find.text('لا يوجد حساب للطالب'), findsOneWidget);
      expect(find.text('لا يوجد اسم مستخدم'), findsOneWidget);
      expect(find.text('سالم'), findsOneWidget);
      expect(find.text('ليلى'), findsOneWidget);
      expect(find.text('يوسف'), findsOneWidget);
      expect(find.byKey(const Key('credentials-send')), findsNothing);
      expect(
        CredentialsMessageBuilder.buildRecipients(
          preview: preview,
          mosqueName: '',
          appLink: 'x',
        ),
        isEmpty,
      );
    });

    testWidgets('falls back to Arabic link text when app info fails', (
      tester,
    ) async {
      _tall(tester);
      final repo = _FakeCredentialsRepo(_defaultPreview());
      await tester.pumpWidget(
        _host(
          CredentialsSendSheet(
            studentIds: const [1],
            mosqueName: 'جامع الفرقان',
            repository: repo,
            fetchAppInfo: () async => throw const ApiException.network(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(CredentialsMessageBuilder.appLinkFallback), findsOneWidget);
    });

    testWidgets('send emits one recipient per guardian with all children', (
      tester,
    ) async {
      _tall(tester);
      final preview = _defaultPreview();
      // A second guardian group so the sheet builds two messages.
      final twoGroups = CredentialsPreview(
        groups: [
          ...preview.groups,
          const CredentialGroup(
            phoneE164: '+963998887777',
            phoneLabel: '0998887777',
            students: [
              CredentialStudent(
                studentId: 3,
                name: 'خالد',
                username: 'frq-3',
                passwordStatus: CredentialPasswordStatus.defaultPassword,
                password: '0998887777',
                phone: '0998887777',
              ),
            ],
          ),
        ],
        excluded: preview.excluded,
      );
      final repo = _FakeCredentialsRepo(twoGroups);
      List<WhatsAppRecipient>? sent;
      await tester.pumpWidget(
        _host(
          CredentialsSendSheet(
            studentIds: const [1, 2, 3, 4],
            mosqueName: 'جامع الفرقان',
            repository: repo,
            fetchAppInfo: _okAppInfo,
            onSend: (recipients) => sent = recipients,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sendKey = find.byKey(const Key('credentials-send'));
      await tester.ensureVisible(sendKey);
      await tester.tap(sendKey);
      await tester.pumpAndSettle();

      expect(sent, isNotNull);
      expect(sent, hasLength(2));
      expect(sent!.map((r) => r.phoneE164), [
        '+963991234567',
        '+963998887777',
      ]);
      expect(sent!.first.studentIds, [1, 2]);
      expect(sent!.first.message, contains('أحمد'));
      expect(sent!.first.message, contains('مريم'));
      expect(sent!.first.message, contains('فرق-1'.replaceAll('فرق', 'frq')));
      expect(sent!.first.message, contains('0991234567'));
      expect(sent!.first.message, contains('جامع الفرقان'));
      expect(sent!.first.message, contains('https://raqim.app/download'));
      expect(sent!.every((r) => r.sensitive), isTrue);
      expect(sent!.every((r) => !r.studentIds.contains(4)), isTrue);
    });
  });

  group('Sensitive queue persistence', () {
    testWidgets('messages are kept in memory and log only the title', (
      tester,
    ) async {
      _tall(tester);
      const secret = 'secret-pass-999';
      final recipient = WhatsAppRecipient(
        studentIds: const [1],
        name: 'أحمد',
        phoneE164: '+963991234567',
        message: 'كلمة المرور: $secret',
        sensitive: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const WhatsAppQueueScreen(recipients: [
            WhatsAppRecipient(
              studentIds: [1],
              name: 'أحمد',
              phoneE164: '+963991234567',
              message: 'كلمة المرور: secret-pass-999',
              sensitive: true,
            ),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      expect(recipient.toJson()['message'], isNull);
      expect(find.text('إرسال بيانات الدخول'), findsOneWidget);
      expect(await WhatsAppStore.instance.loadQueue(), isNull);

      final sentButton = find.text('تم الإرسال');
      await tester.ensureVisible(sentButton);
      await tester.tap(sentButton);
      await tester.pumpAndSettle();

      expect(await WhatsAppStore.instance.loadQueue(), isNull);
      final log = await WhatsAppStore.instance.loadLog();
      expect(log, hasLength(1));
      expect(log.single.template, 'بيانات الدخول');
      expect(log.single.name, 'أحمد');

      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys()) {
        final value = prefs.get(key)?.toString() ?? '';
        expect(value, isNot(contains(secret)), reason: 'leaked in $key');
      }
    });
  });

  group('Custom message entry', () {
    Future<AdminLocalRepository> repo() async {
      final db = StudentDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await seedDemoDataIfNeeded(db);
      return AdminLocalRepository(db);
    }

    testWidgets('credentials chip opens with the picker selection', (
      tester,
    ) async {
      _tall(tester);
      final adminRepo = await repo();
      final students = await adminRepo.studentsByIds([1, 2]);
      List<AdminStudentRow>? picked;
      await tester.pumpWidget(
        _host(
          CustomMessageSheet(
            repository: adminRepo,
            students: students,
            onCredentials: (selected) => picked = selected,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final firstKey = const ValueKey('custom-message-student-1');
      await tester.tap(find.byKey(firstKey));
      await tester.pumpAndSettle();
      final chip = find.byKey(const Key('custom-message-credentials'));
      expect(chip, findsOneWidget);
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();

      expect(picked, isNotNull);
      expect(picked!.map((s) => s.id), [2]);
    });

    testWidgets('credentials chip hidden without messagesExport', (
      tester,
    ) async {
      _tall(tester);
      final adminRepo = await repo();
      final students = await adminRepo.studentsByIds([1]);
      final auth = AuthCubit(
        _FakeAuthRepository(
          const UserProfile(
            id: 5,
            name: 'مشرف بلا رسائل',
            role: AppRole.supervisor,
            permissions: {
              'students': ModulePermission(module: 'students', canView: true),
            },
          ),
        ),
      );
      addTearDown(auth.close);
      await auth.restoreSession();

      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: auth,
          child: _host(
            CustomMessageSheet(
              repository: adminRepo,
              students: students,
              onCredentials: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('custom-message-credentials')), findsNothing);
    });
  });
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
