import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/config/api_endpoints.dart';
import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/domain/models/username_lookup.dart';

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _FakeRemote extends AuthRemoteDataSource {
  _FakeRemote() : super(dio: Dio());

  int lookupCalls = 0;
  String? lastUsername;

  @override
  Future<UsernameLookup> lookup(String username) async {
    lookupCalls++;
    lastUsername = username;
    return const UsernameLookup(
      displayName: 'أحمد محمد',
      role: 'student',
      mosqueName: 'جامع الفرقان',
      mosqueCode: 'frq',
    );
  }
}

void main() {
  group('F1 UsernameLookup parsing', () {
    test('parses account + mosque card from the contract payload', () {
      final lookup = UsernameLookup.fromJson({
        'account': {'displayName': 'أحمد محمد', 'role': 'student'},
        'mosque': {
          'name': 'جامع الفرقان',
          'code': 'frq',
          'city': 'دمشق',
          'logoUrl': 'https://raqim.test/logo.png',
        },
      });

      expect(lookup.displayName, 'أحمد محمد');
      expect(lookup.role, 'student');
      expect(lookup.roleLabelAr, 'طالب');
      expect(lookup.mosqueName, 'جامع الفرقان');
      expect(lookup.mosqueCode, 'frq');
      expect(lookup.mosqueCity, 'دمشق');
      expect(lookup.mosqueLogoUrl, 'https://raqim.test/logo.png');
      expect(lookup.hasLogo, isTrue);
      expect(lookup.hasCity, isTrue);
    });

    test('accepts nullable city and logoUrl', () {
      final lookup = UsernameLookup.fromJson({
        'account': {'displayName': 'مدير', 'role': 'admin'},
        'mosque': {
          'name': 'جامع النور',
          'code': 'nur',
          'city': null,
          'logoUrl': null,
        },
      });

      expect(lookup.mosqueCity, isNull);
      expect(lookup.mosqueLogoUrl, isNull);
      expect(lookup.hasLogo, isFalse);
      expect(lookup.hasCity, isFalse);
      expect(lookup.roleLabelAr, 'مدير المسجد');
    });

    test('maps every role to an Arabic label', () {
      expect(usernameLookupRoleLabel('admin'), 'مدير المسجد');
      expect(usernameLookupRoleLabel('supervisor'), 'مشرف');
      expect(usernameLookupRoleLabel('teacher'), 'معلم');
      expect(usernameLookupRoleLabel('student'), 'طالب');
      expect(usernameLookupRoleLabel('unknown'), 'عضو');
    });
  });

  group('F1 authLookup endpoint + remote lookup', () {
    test('endpoint constant matches the contract', () {
      expect(ApiEndpoints.authLookup, '/auth/lookup');
    });

    test('POSTs {username} with skipAuth and parses the response', () async {
      final adapter = _RecordingAdapter(
        (_) async => _json({
          'account': {'displayName': 'أحمد المدير', 'role': 'admin'},
          'mosque': {
            'name': 'جامع الفرقان',
            'code': 'frq',
            'city': 'دمشق',
            'logoUrl': null,
          },
        }),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      final remote = AuthRemoteDataSource(dio: dio);

      final lookup = await remote.lookup('frq-admin');

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/auth/lookup');
      expect(request.data, {'username': 'frq-admin'});
      expect(request.extra['skipAuth'], isTrue);
      expect(lookup.displayName, 'أحمد المدير');
      expect(lookup.role, 'admin');
      expect(lookup.mosqueName, 'جامع الفرقان');
      expect(lookup.mosqueCode, 'frq');
      expect(lookup.mosqueCity, 'دمشق');
      expect(lookup.mosqueLogoUrl, isNull);
    });

    test('maps 404 E27 to an ApiException with the code and field', () async {
      final adapter = _RecordingAdapter(
        (_) async => _json({
          'code': 'E27',
          'message': {'ar': 'اسم المستخدم غير موجود', 'en': 'Username not found'},
          'field': 'username',
        }, status: 404),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      final remote = AuthRemoteDataSource(dio: dio);

      await expectLater(
        remote.lookup('nobody'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'E27')
              .having((e) => e.statusCode, 'status', 404)
              .having((e) => e.field, 'field', 'username'),
        ),
      );
    });

    test('maps 403 E28 (mosque unavailable)', () async {
      final adapter = _RecordingAdapter(
        (_) async => _json({
          'code': 'E28',
          'message': {'ar': 'المسجد غير متاح حاليًا', 'en': 'Mosque unavailable'},
        }, status: 403),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      final remote = AuthRemoteDataSource(dio: dio);

      await expectLater(
        remote.lookup('closed-user'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'E28')
              .having((e) => e.statusCode, 'status', 403),
        ),
      );
    });

    test('maps 429 throttle to a THROTTLED ApiException with Arabic text',
        () async {
      final adapter = _RecordingAdapter(
        (_) async => ResponseBody.fromString('Too Many Attempts.', 429),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
        ..httpClientAdapter = adapter;
      final remote = AuthRemoteDataSource(dio: dio);

      await expectLater(
        remote.lookup('frq-532'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 429)
              .having((e) => e.code, 'code', 'THROTTLED')
              .having((e) => e.messageAr, 'messageAr', contains('المحاولات')),
        ),
      );
    });
  });

  group('F1 AuthRepository.lookup', () {
    test('delegates to the remote and stores no token or cache', () async {
      final remote = _FakeRemote();
      final session = ApiSession();
      final repository = AuthRepository(
        remote: remote,
        storage: SecureStorage(),
        session: session,
      );

      final lookup = await repository.lookup('frq-532');

      expect(remote.lookupCalls, 1);
      expect(remote.lastUsername, 'frq-532');
      expect(lookup.mosqueName, 'جامع الفرقان');
      // No session/profile side effects; SecureStorage would throw
      // MissingPluginException in a unit test if a token were written.
      expect(session.profile, isNull);
      expect(remote.lastMeJson, isNull);
    });
  });
}
