import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../domain/excel_models.dart';
import 'excel_repository.dart';

/// Dio-backed [ExcelRepository] using the shared authenticated client.
class ExcelApiRepository implements ExcelRepository {
  ExcelApiRepository(this.dio);

  final Dio dio;

  static const String _xlsxMime =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  static final Options _bytesOptions = Options(
    responseType: ResponseType.bytes,
    headers: {'Accept': '$_xlsxMime, application/octet-stream, */*'},
  );

  @override
  Future<List<ExcelEntity>> entities() async {
    return _guard(() async {
      final response = await dio.get<dynamic>(ApiEndpoints.excelEntities);
      return ExcelEntity.listFromJson(response.data);
    });
  }

  @override
  Future<ExportJob> createExport({
    required String scope,
    String? entity,
    Map<String, dynamic>? filters,
  }) async {
    return _guard(() async {
      final activeFilters = (filters != null && filters.isNotEmpty)
          ? filters
          : null;
      final response = await dio.post<dynamic>(
        ApiEndpoints.exports,
        data: <String, dynamic>{
          'scope': scope,
          'entity': ?entity,
          'filters': ?activeFilters,
        },
      );
      return ExportJob.fromJson(_asMap(response.data));
    });
  }

  @override
  Future<ExportJob> exportStatus(int id) async {
    return _guard(() async {
      final response = await dio.get<dynamic>(ApiEndpoints.exportDetail(id));
      return ExportJob.fromJson(_asMap(response.data));
    });
  }

  @override
  Future<ExcelPage<ExportJob>> exportHistory({
    int page = 1,
    int pageSize = 20,
  }) async {
    return _guard(() async {
      final response = await dio.get<dynamic>(
        ApiEndpoints.exports,
        queryParameters: {'page': page, 'page_size': pageSize},
      );
      return ExcelPage.fromJson(_asMap(response.data), ExportJob.fromJson);
    });
  }

  @override
  Future<Uint8List> downloadExport(int id, String token) async {
    return _guard(() async {
      final response = await dio.get<dynamic>(
        ApiEndpoints.exportDownload(id),
        queryParameters: {'token': token},
        options: _bytesOptions,
      );
      return _bytes(response.data);
    });
  }

  @override
  Future<ExcelPage<ImportLogEntry>> importHistory({
    int page = 1,
    int pageSize = 20,
  }) async {
    return _guard(() async {
      final response = await dio.get<dynamic>(
        ApiEndpoints.imports,
        queryParameters: {'page': page, 'page_size': pageSize},
      );
      return ExcelPage.fromJson(_asMap(response.data), ImportLogEntry.fromJson);
    });
  }

  @override
  Future<Uint8List> importTemplate(String entity) async {
    return _guard(() async {
      final response = await dio.get<dynamic>(
        ApiEndpoints.importTemplate(entity),
        options: _bytesOptions,
      );
      return _bytes(response.data);
    });
  }

  @override
  Future<ImportUploadResult> uploadImport({
    required String entity,
    required String fileName,
    required List<int> bytes,
    void Function(int sent, int total)? onProgress,
  }) async {
    return _guard(() async {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
        'entity': entity,
      });
      final response = await dio.post<dynamic>(
        ApiEndpoints.importsUpload,
        data: form,
        onSendProgress: onProgress,
      );
      return ImportUploadResult.fromJson(_asMap(response.data));
    });
  }

  @override
  Future<Map<String, String?>> saveMapping(
    int id,
    Map<String, String?> mapping,
  ) async {
    return _guard(() async {
      final response = await dio.patch<dynamic>(
        ApiEndpoints.importMapping(id),
        data: {'mapping': mapping},
      );
      final body = _asMap(response.data);
      final raw = body['mapping'];
      if (raw is! Map) return Map<String, String?>.from(mapping);
      return {
        for (final entry in raw.entries)
          '${entry.key}': entry.value == null ? null : '${entry.value}',
      };
    });
  }

  @override
  Future<ImportValidation> validateImport(int id) async {
    return _guard(() async {
      final response = await dio.post<dynamic>(
        ApiEndpoints.importValidate(id),
        data: const <String, dynamic>{},
      );
      return ImportValidation.fromJson(_asMap(response.data));
    });
  }

  @override
  Future<ImportCommitResult> commitImport(
    int id, {
    required bool confirmUpdates,
  }) async {
    return _guard(() async {
      final response = await dio.post<dynamic>(
        ApiEndpoints.importCommit(id),
        data: {'confirmUpdates': confirmUpdates},
      );
      return ImportCommitResult.fromJson(_asMap(response.data));
    });
  }

  @override
  Future<Uint8List> importErrors(int id) async {
    return _guard(() async {
      final response = await dio.get<dynamic>(
        ApiEndpoints.importErrors(id),
        options: _bytesOptions,
      );
      return _bytes(response.data);
    });
  }

  @override
  Future<void> undoImport(int id) async {
    return _guard(() async {
      await dio.delete<dynamic>(ApiEndpoints.importDetail(id));
    });
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  ApiException _mapError(DioException error) {
    final existing = error.error;
    final structured = _structuredError(error.response?.data);
    if (structured != null) return structured;
    if (existing is ApiException) return existing;
    final status = error.response?.statusCode;
    if (status == 401) return const ApiException.unauthorized();
    return ApiException.server(statusCode: status);
  }

  /// Reads the backend `{code, message:{ar,en}, field}` envelope, including
  /// when a binary download failed and the body arrived as bytes.
  ApiException? _structuredError(dynamic data) {
    dynamic body = data;
    if (body is List<int> || body is Uint8List) {
      try {
        final text = utf8.decode(
          body is Uint8List ? body : Uint8List.fromList(body as List<int>),
          allowMalformed: true,
        );
        body = jsonDecode(text);
      } catch (_) {
        return null;
      }
    }
    if (body is! Map) return null;
    final message = body['message'];
    final code = body['code'];
    final messageAr = message is Map ? message['ar'] : null;
    final messageEn = message is Map ? message['en'] : null;
    if (code == null && messageAr == null && messageEn == null) return null;
    return ApiException(
      code: code is String ? code : null,
      messageAr: messageAr is String ? messageAr : null,
      messageEn: messageEn is String ? messageEn : null,
      field: body['field'] is String ? body['field'] as String : null,
      statusCode: null,
    );
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const <String, dynamic>{};
  }

  Uint8List _bytes(dynamic data) {
    if (data is Uint8List) return data;
    if (data is List<int>) return Uint8List.fromList(data);
    if (data is ByteBuffer) return data.asUint8List();
    throw const ApiException(
      code: 'EMPTY_FILE',
      messageAr: 'تعذر قراءة الملف من الخادم. حاول مرة أخرى.',
    );
  }
}
