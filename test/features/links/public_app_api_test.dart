import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/features/links/data/public_app_api.dart';

/// Minimal Dio adapter that answers from a handler instead of the network.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<String> paths = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add(options.path);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object body) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json; charset=utf-8'],
  },
);

Dio _dio(_FakeAdapter adapter) => Dio(BaseOptions(baseUrl: 'https://test.local'))
  ..httpClientAdapter = adapter;

const Map<String, dynamic> _linkPayload = {
  'mosqueName': 'مسجد النور',
  'students': ['أحمد محمد', 'سارة محمد'],
  'courseName': 'دورة الحفظ',
  'expiresAt': '2027-03-05T12:00:00Z',
  'app': {
    'apkUrl': 'https://raqim.app/app.apk',
    'downloadPageUrl': 'https://raqim.app/download',
  },
};

void main() {
  setUp(PublicAppApiRepository.clearCache);

  group('PublicLinkSummary.fromJson', () {
    test('parses the full contract payload', () {
      final summary = PublicLinkSummary.fromJson(_linkPayload);

      expect(summary.mosqueName, 'مسجد النور');
      expect(summary.students, ['أحمد محمد', 'سارة محمد']);
      expect(summary.courseName, 'دورة الحفظ');
      expect(summary.expiresAt, DateTime.utc(2027, 3, 5, 12));
      expect(summary.app.apkUrl, 'https://raqim.app/app.apk');
      expect(summary.app.downloadPageUrl, 'https://raqim.app/download');
    });

    test('tolerates missing and malformed fields without throwing', () {
      final summary = PublicLinkSummary.fromJson({
        'mosqueName': null,
        'students': ['  أحمد  ', '', 42, null],
        'courseName': '   ',
        'expiresAt': 'not-a-date',
        'app': null,
      });

      expect(summary.mosqueName, isNull);
      expect(summary.students, ['أحمد']);
      expect(summary.courseName, isNull);
      expect(summary.expiresAt, isNull);
      expect(summary.app.apkUrl, isNull);
      expect(summary.app.downloadPageUrl, isNull);
      expect(summary.app.hasAnyUrl, isFalse);
    });

    test('handles non-list students and non-string dates', () {
      final summary = PublicLinkSummary.fromJson({
        'students': 'أحمد',
        'expiresAt': 12345,
        'app': {'apkUrl': 7, 'downloadPageUrl': 'https://raqim.app/download'},
      });

      expect(summary.students, isEmpty);
      expect(summary.expiresAt, isNull);
      expect(summary.app.apkUrl, isNull);
      expect(summary.app.downloadPageUrl, 'https://raqim.app/download');
    });

    test('isExpiredAt compares against the expiry instant', () {
      final summary = PublicLinkSummary.fromJson(_linkPayload);
      expect(summary.isExpiredAt(DateTime.utc(2027, 3, 4)), isFalse);
      expect(summary.isExpiredAt(DateTime.utc(2027, 3, 6)), isTrue);
      expect(
        const PublicLinkSummary().isExpiredAt(DateTime.utc(2030)),
        isFalse,
      );
    });
  });

  group('PublicAppInfo.fromJson', () {
    test('parses urls, version and instructions', () {
      final info = PublicAppInfo.fromJson({
        'apkUrl': 'https://raqim.app/app.apk',
        'downloadPageUrl': 'https://raqim.app/download',
        'version': '1.2.3',
        'instructionsAr': 'حمّل التطبيق ثم سجّل الدخول.',
      });

      expect(info.apkUrl, 'https://raqim.app/app.apk');
      expect(info.downloadPageUrl, 'https://raqim.app/download');
      expect(info.version, '1.2.3');
      expect(info.instructionsAr, 'حمّل التطبيق ثم سجّل الدخول.');
      expect(info.hasAnyUrl, isTrue);
      expect(info.links.apkUrl, info.apkUrl);
    });

    test('accepts null urls when the backend env is unset', () {
      final info = PublicAppInfo.fromJson(const {
        'apkUrl': null,
        'downloadPageUrl': null,
        'version': '1.0.0',
        'instructionsAr': 'اطلب الرابط من إدارة المسجد.',
      });

      expect(info.apkUrl, isNull);
      expect(info.downloadPageUrl, isNull);
      expect(info.hasAnyUrl, isFalse);
      expect(info.version, '1.0.0');
    });
  });

  group('PublicAppApiRepository', () {
    test('fetchLinkSummary calls the public link path and parses', () async {
      final adapter = _FakeAdapter((_) => _json(200, _linkPayload));
      final repo = PublicAppApiRepository(dio: _dio(adapter));

      final summary = await repo.fetchLinkSummary('abc123XYZ');

      expect(adapter.paths, ['/public/links/abc123XYZ']);
      expect(summary.mosqueName, 'مسجد النور');
      expect(summary.students, hasLength(2));
    });

    test('maps HTTP 404 to PublicLinkNotFoundException', () async {
      final adapter = _FakeAdapter(
        (_) => _json(404, {
          'code': 'E5',
          'message': {'ar': 'الرابط غير موجود', 'en': 'Link not found'},
        }),
      );
      final repo = PublicAppApiRepository(dio: _dio(adapter));

      expect(
        () => repo.fetchLinkSummary('missing'),
        throwsA(isA<PublicLinkNotFoundException>()),
      );
    });

    test('maps HTTP 410 to PublicLinkExpiredException', () async {
      final adapter = _FakeAdapter(
        (_) => _json(410, {
          'code': 'E5',
          'message': {'ar': 'انتهت الصلاحية', 'en': 'Link expired'},
        }),
      );
      final repo = PublicAppApiRepository(dio: _dio(adapter));

      expect(
        () => repo.fetchLinkSummary('old'),
        throwsA(isA<PublicLinkExpiredException>()),
      );
    });

    test('maps HTTP 500 to ApiException with the status code', () async {
      final adapter = _FakeAdapter((_) => _json(500, {'message': 'boom'}));
      final repo = PublicAppApiRepository(dio: _dio(adapter));

      await expectLater(
        repo.fetchLinkSummary('abc'),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 500),
        ),
      );
    });

    test('maps connection failures to a network ApiException', () async {
      final adapter = _FakeAdapter((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      final repo = PublicAppApiRepository(dio: _dio(adapter));

      await expectLater(
        repo.fetchAppInfo(),
        throwsA(
          isA<ApiException>().having((e) => e.isNetwork, 'isNetwork', isTrue),
        ),
      );
    });

    test('fetchAppInfo caches for the session and can be refreshed', () async {
      final adapter = _FakeAdapter(
        (_) => _json(200, {
          'apkUrl': 'https://raqim.app/app.apk',
          'downloadPageUrl': 'https://raqim.app/download',
          'version': '1.0.0',
          'instructionsAr': 'حمّل التطبيق.',
        }),
      );
      final repo = PublicAppApiRepository(dio: _dio(adapter));

      final first = await repo.fetchAppInfo();
      final second = await repo.fetchAppInfo();
      expect(identical(first, second), isTrue);
      expect(adapter.paths, ['/public/app']);

      await repo.fetchAppInfo(forceRefresh: true);
      expect(adapter.paths, ['/public/app', '/public/app']);

      PublicAppApiRepository.clearCache();
      await repo.fetchAppInfo();
      expect(adapter.paths, ['/public/app', '/public/app', '/public/app']);
    });

    test('does not cache failed fetchAppInfo calls', () async {
      var fail = true;
      final adapter = _FakeAdapter((_) {
        if (fail) return _json(500, {'message': 'boom'});
        return _json(200, {'apkUrl': 'https://raqim.app/app.apk'});
      });
      final repo = PublicAppApiRepository(dio: _dio(adapter));

      await expectLater(repo.fetchAppInfo(), throwsA(isA<ApiException>()));
      fail = false;
      final info = await repo.fetchAppInfo();
      expect(info.apkUrl, 'https://raqim.app/app.apk');
      expect(adapter.paths, ['/public/app', '/public/app']);
    });
  });
}
