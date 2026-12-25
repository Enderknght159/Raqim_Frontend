import 'package:dio/dio.dart';

import 'package:raqim/core/config/api_endpoints.dart';
import 'package:raqim/core/config/app_config.dart';
import 'package:raqim/core/network/api_exception.dart';

/// App download links returned inside a public link summary.
class PublicAppLinks {
  const PublicAppLinks({this.apkUrl, this.downloadPageUrl});

  factory PublicAppLinks.fromJson(Map<String, dynamic>? json) {
    final map = json ?? const <String, dynamic>{};
    return PublicAppLinks(
      apkUrl: _stringOrNull(map['apkUrl']),
      downloadPageUrl: _stringOrNull(map['downloadPageUrl']),
    );
  }

  final String? apkUrl;
  final String? downloadPageUrl;

  bool get hasAnyUrl => apkUrl != null || downloadPageUrl != null;
}

/// Public app info from `GET /public/app`.
class PublicAppInfo {
  const PublicAppInfo({
    this.apkUrl,
    this.downloadPageUrl,
    this.version,
    this.instructionsAr,
  });

  factory PublicAppInfo.fromJson(Map<String, dynamic> json) => PublicAppInfo(
    apkUrl: _stringOrNull(json['apkUrl']),
    downloadPageUrl: _stringOrNull(json['downloadPageUrl']),
    version: _stringOrNull(json['version']),
    instructionsAr: _stringOrNull(json['instructionsAr']),
  );

  final String? apkUrl;
  final String? downloadPageUrl;
  final String? version;
  final String? instructionsAr;

  PublicAppLinks get links =>
      PublicAppLinks(apkUrl: apkUrl, downloadPageUrl: downloadPageUrl);

  bool get hasAnyUrl => links.hasAnyUrl;
}

/// Summary behind a shared group link `GET /public/links/{token}`.
class PublicLinkSummary {
  const PublicLinkSummary({
    this.mosqueName,
    this.students = const <String>[],
    this.courseName,
    this.expiresAt,
    this.app = const PublicAppLinks(),
  });

  factory PublicLinkSummary.fromJson(Map<String, dynamic> json) {
    final rawStudents = json['students'];
    final students = <String>[
      if (rawStudents is List)
        for (final item in rawStudents)
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
    final rawApp = json['app'];
    return PublicLinkSummary(
      mosqueName: _stringOrNull(json['mosqueName']),
      students: students,
      courseName: _stringOrNull(json['courseName']),
      expiresAt: _dateOrNull(json['expiresAt']),
      app: PublicAppLinks.fromJson(
        rawApp is Map ? Map<String, dynamic>.from(rawApp) : null,
      ),
    );
  }

  final String? mosqueName;
  final List<String> students;
  final String? courseName;
  final DateTime? expiresAt;
  final PublicAppLinks app;

  bool isExpiredAt(DateTime now) =>
      expiresAt != null && expiresAt!.isBefore(now);
}

String? _stringOrNull(dynamic value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

DateTime? _dateOrNull(dynamic value) {
  if (value is! String) return null;
  return DateTime.tryParse(value.trim());
}

/// Thrown when the link token is unknown (HTTP 404 / `E5`).
class PublicLinkNotFoundException implements Exception {
  const PublicLinkNotFoundException();

  @override
  String toString() => 'PublicLinkNotFoundException';
}

/// Thrown when the link has expired (HTTP 410 / `E5`).
class PublicLinkExpiredException implements Exception {
  const PublicLinkExpiredException();

  @override
  String toString() => 'PublicLinkExpiredException';
}

/// Public (unauthenticated) API used by deep links and app downloads.
abstract class PublicAppRepository {
  /// Fetches the group summary behind [token].
  ///
  /// Throws [PublicLinkNotFoundException] for 404, [PublicLinkExpiredException]
  /// for 410, and [ApiException] for network/server failures.
  Future<PublicLinkSummary> fetchLinkSummary(String token);

  /// Fetches the public app download info (cached for the session).
  Future<PublicAppInfo> fetchAppInfo({bool forceRefresh = false});
}

/// Dio implementation with its own unauthenticated client (no auth
/// interceptor, no cache fallback).
class PublicAppApiRepository implements PublicAppRepository {
  PublicAppApiRepository({Dio? dio}) : _dio = dio ?? _createDio();

  final Dio _dio;

  static PublicAppInfo? _cachedAppInfo;

  /// Clears the in-memory session cache (tests / manual refresh).
  static void clearCache() => _cachedAppInfo = null;

  static Dio _createDio() => Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: AppConfig.networkTimeout,
      receiveTimeout: AppConfig.networkTimeout,
      sendTimeout: AppConfig.networkTimeout,
      headers: const {'Accept-Language': 'ar'},
    ),
  );

  @override
  Future<PublicLinkSummary> fetchLinkSummary(String token) async {
    try {
      final data = await _getMap(
        ApiEndpoints.publicLink(Uri.encodeComponent(token.trim())),
      );
      return PublicLinkSummary.fromJson(data);
    } on ApiException catch (e) {
      if (e.statusCode == 404) throw const PublicLinkNotFoundException();
      if (e.statusCode == 410) throw const PublicLinkExpiredException();
      rethrow;
    }
  }

  @override
  Future<PublicAppInfo> fetchAppInfo({bool forceRefresh = false}) async {
    final cached = _cachedAppInfo;
    if (!forceRefresh && cached != null) return cached;
    final data = await _getMap(ApiEndpoints.publicApp);
    final info = PublicAppInfo.fromJson(data);
    _cachedAppInfo = info;
    return info;
  }

  Future<Map<String, dynamic>> _getMap(String path) async {
    try {
      final response = await _dio.get<dynamic>(path);
      final data = response.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      throw ApiException.server(statusCode: response.statusCode);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  bool _isConnectivityFailure(DioException error) =>
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.sendTimeout ||
      error.type == DioExceptionType.receiveTimeout;

  ApiException _mapError(DioException error) {
    final mapped = error.error;
    if (mapped is ApiException) return mapped;
    if (_isConnectivityFailure(error)) return const ApiException.network();
    return ApiException.server(statusCode: error.response?.statusCode);
  }
}
