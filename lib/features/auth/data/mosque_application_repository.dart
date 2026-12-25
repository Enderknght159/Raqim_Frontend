import 'package:dio/dio.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../domain/auth_failures.dart';
import '../domain/models/mosque_application.dart';

/// Public mosque-registration endpoints (no auth, no token, no cache).
class MosqueApplicationRepository {
  MosqueApplicationRepository(this._dio);

  final Dio _dio;

  static final Options _public = Options(extra: {'skipAuth': true});

  /// `GET /policy/current`.
  Future<PrivacyPolicy> currentPolicy() async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.policyCurrent,
        options: _public,
      );
      return PrivacyPolicy.fromJson(_payload(response.data));
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  /// `POST /platform/applications` → `{ applicationId, status: "pending" }`.
  Future<MosqueApplicationReceipt> submit(
    MosqueApplicationRequest request,
  ) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.platformApplications,
        data: request.toJson(),
        options: _public,
      );
      return MosqueApplicationReceipt.fromJson(_payload(response.data));
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  /// `GET /platform/applications/{id}/status?email=`.
  Future<ApplicationStatus> status({
    required int applicationId,
    required String email,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.platformApplicationStatus(applicationId),
        queryParameters: {'email': email},
        options: _public,
      );
      return ApplicationStatus.fromJson(_payload(response.data));
    } on DioException catch (e) {
      throw _error(e);
    }
  }

  Map<String, dynamic> _payload(Object? data) {
    if (data is Map) {
      final root = Map<String, dynamic>.from(data);
      final nested = root['data'];
      return nested is Map ? Map<String, dynamic>.from(nested) : root;
    }
    throw const ApiException(
      code: 'BAD_RESPONSE',
      messageAr: 'استجابة غير متوقعة من الخادم',
      messageEn: 'Unexpected server response',
    );
  }

  ApiException _error(DioException e) {
    final status = e.response?.statusCode;
    if (status == 429) {
      return const ApiException(
        code: 'THROTTLED',
        messageAr: throttledMessageAr,
        messageEn: 'Too many attempts',
        statusCode: 429,
      );
    }
    final data = e.response?.data;
    if (status == 422 && data is Map) {
      final errors = data['errors'];
      final fieldErrors = <String, String>{};
      if (errors is Map) {
        errors.forEach((key, value) {
          final text = _firstMessage(value);
          if (text != null) fieldErrors['$key'] = text;
        });
      }
      if (fieldErrors.isNotEmpty) {
        final rawMessage = data['message'];
        return FieldErrorsException(
          fieldErrors: fieldErrors,
          code: 'VALIDATION_ERROR',
          messageAr: fieldErrors.values.first,
          messageEn: rawMessage is String ? rawMessage : null,
          field: fieldErrors.keys.first,
          statusCode: 422,
        );
      }
    }
    if (data is Map) {
      final message = data['message'];
      return ApiException(
        code: data['code'] is String ? data['code'] as String : null,
        messageAr: message is Map ? message['ar'] as String? : null,
        messageEn: message is Map
            ? message['en'] as String?
            : (message is String ? message : null),
        field: data['field'] as String?,
        statusCode: status,
      );
    }
    final mapped = e.error;
    if (mapped is ApiException) return mapped;
    if (status == null) return const ApiException.network();
    return ApiException.server(statusCode: status);
  }

  static String? _firstMessage(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    if (value is List) {
      for (final item in value) {
        if (item is String && item.trim().isNotEmpty) return item.trim();
      }
    }
    return null;
  }
}
