import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/data/admin_api_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';

void main() {
  late _RecordingAdapter adapter;
  late AdminApiRepository repository;

  setUp(() {
    adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = adapter;
    repository = AdminApiRepository(dio, ApiSession());
  });

  test('reuses studentProfile and students inside the TTL', () async {
    await repository.studentProfile(1);
    await repository.studentProfile(1);
    expect(
      adapter.paths.where((p) => p == '/students/1/overview'),
      hasLength(1),
    );

    await repository.students();
    await repository.students();
    expect(adapter.paths.where((p) => p == '/students'), hasLength(1));
  });

  test('a phone write clears the cached profile and list', () async {
    await repository.studentProfile(1);
    await repository.students();

    await repository.addPhone(1, '+963900000000', 'parent');

    await repository.studentProfile(1);
    await repository.students();
    expect(
      adapter.paths.where((p) => p == '/students/1/overview'),
      hasLength(2),
    );
    expect(adapter.paths.where((p) => p == '/students'), hasLength(2));
  });

  test('phone-search fallback rows carry the parsed teamList badge', () async {
    final phoneAdapter = _RecordingAdapter(emptyStudents: true);
    final dio = Dio(BaseOptions(baseUrl: 'https://raqim.test'))
      ..httpClientAdapter = phoneAdapter;
    final repo = AdminApiRepository(dio, ApiSession());

    final page = await repo.studentsPage(query: '0955123456');

    final row = page.items.single;
    expect(row.name, 'طالب الهاتف');
    expect(row.teamList, ['حلقة الفجر', 'حلقة النور']);
    expect(row.teamNames, 'حلقة الفجر · حلقة النور');
    // The badge must be the short team label, not the joined string.
    expect(row.teamBadge, 'ح +1');
  });
}

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter({this.emptyStudents = false});

  final bool emptyStudents;
  final List<String> paths = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    paths.add(path);
    return ResponseBody.fromString(
      jsonEncode(_body(path, method: options.method)),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  dynamic _body(String path, {String method = 'GET'}) {
    if (path == '/search/students' && method == 'POST') {
      return [
        {
          'status': 'found',
          'id': 7,
          'name': 'طالب الهاتف',
          'teams': [
            {'id': 1, 'name': 'حلقة الفجر'},
            {'id': 2, 'name': 'حلقة النور'},
          ],
        },
      ];
    }
    if (path == '/students') {
      if (emptyStudents) {
        return {'results': <dynamic>[], 'count': 0, 'next': null};
      }
      return {
        'results': [
          {'id': 1, 'name': 'طالب'},
        ],
        'count': 1,
        'next': null,
      };
    }
    if (path.endsWith('/overview')) {
      return {
        'profile': {'id': 1, 'name': 'طالب', 'phones': <dynamic>[]},
        'stats': <String, dynamic>{},
        'teams': <dynamic>[],
        'subjects': <dynamic>[],
        'certificates': <dynamic>[],
        'matnProgress': <dynamic>[],
        'examResults': <dynamic>[],
        'memorizations': <dynamic>[],
        'matnRecitationLog': <dynamic>[],
      };
    }
    return <String, dynamic>{};
  }

  @override
  void close({bool force = false}) {}
}
