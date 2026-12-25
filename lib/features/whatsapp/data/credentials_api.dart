import 'package:dio/dio.dart';

import 'package:raqim/core/config/api_endpoints.dart';
import 'package:raqim/core/network/api_client.dart';
import 'package:raqim/core/network/api_exception.dart';

abstract final class CredentialPasswordStatus {
  static const String defaultPassword = 'default';
  static const String changed = 'changed';
}

/// A single student inside a guardian phone group.
class CredentialStudent {
  const CredentialStudent({
    required this.studentId,
    required this.name,
    required this.username,
    this.passwordStatus = CredentialPasswordStatus.changed,
    this.password,
    this.phone = '',
  });

  factory CredentialStudent.fromJson(Map<String, dynamic> json) {
    final rawStatus = _string(json['passwordStatus']);
    final password = _optionalString(json['password']);
    return CredentialStudent(
      studentId: _int(json['studentId']) ?? 0,
      name: _string(json['name']),
      username: _string(json['username']),
      passwordStatus: rawStatus.isEmpty
          ? CredentialPasswordStatus.changed
          : rawStatus,
      // Never trust a password that arrives with a non-default status.
      password: rawStatus == CredentialPasswordStatus.defaultPassword
          ? password
          : null,
      phone: _string(json['phone']),
    );
  }

  final int studentId;
  final String name;
  final String username;
  final String passwordStatus;

  /// Only populated when [passwordStatus] is `default`.
  final String? password;
  final String phone;

  bool get hasDefaultPassword =>
      passwordStatus == CredentialPasswordStatus.defaultPassword;

  bool get isChanged => !hasDefaultPassword;

  /// The password that may be shown/sent; null for a changed or missing one.
  String? get visiblePassword {
    if (!hasDefaultPassword) return null;
    final value = password?.trim();
    return value == null || value.isEmpty ? null : value;
  }
}

/// One guardian phone with all of its children.
class CredentialGroup {
  const CredentialGroup({
    required this.phoneE164,
    this.phoneLabel = '',
    this.students = const [],
  });

  factory CredentialGroup.fromJson(Map<String, dynamic> json) {
    final raw = json['students'];
    final students = <CredentialStudent>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          students.add(
            CredentialStudent.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    return CredentialGroup(
      phoneE164: _string(json['phoneE164']),
      phoneLabel: _string(json['phoneLabel']),
      students: students,
    );
  }

  final String phoneE164;
  final String phoneLabel;
  final List<CredentialStudent> students;

  String get displayPhone {
    final label = phoneLabel.trim();
    return label.isNotEmpty ? label : phoneE164.trim();
  }

  bool get hasChangedPassword => students.any((student) => student.isChanged);
}

/// A student that cannot receive credentials, with the backend reason code.
class CredentialExcluded {
  const CredentialExcluded({
    required this.studentId,
    required this.name,
    required this.reasonCode,
  });

  factory CredentialExcluded.fromJson(Map<String, dynamic> json) =>
      CredentialExcluded(
        studentId: _int(json['studentId']) ?? 0,
        name: _string(json['name']),
        reasonCode: _string(json['reasonCode']),
      );

  final int studentId;
  final String name;
  final String reasonCode;

  String get reasonAr => switch (reasonCode) {
    'noParentPhone' => 'لا يوجد رقم هاتف لولي الأمر',
    'noAccount' => 'لا يوجد حساب للطالب',
    'noUsername' => 'لا يوجد اسم مستخدم',
    _ => 'غير مؤهل لإرسال بيانات الدخول',
  };
}

/// Response of `POST /students/credentials/preview` and `.../reset`.
class CredentialsPreview {
  const CredentialsPreview({
    this.groups = const [],
    this.excluded = const [],
  });

  factory CredentialsPreview.fromJson(Map<String, dynamic> json) {
    final rawGroups = json['groups'];
    final groups = <CredentialGroup>[];
    if (rawGroups is List) {
      for (final item in rawGroups) {
        if (item is Map) {
          groups.add(CredentialGroup.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    final rawExcluded = json['excluded'];
    final excluded = <CredentialExcluded>[];
    if (rawExcluded is List) {
      for (final item in rawExcluded) {
        if (item is Map) {
          excluded.add(
            CredentialExcluded.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    return CredentialsPreview(groups: groups, excluded: excluded);
  }

  final List<CredentialGroup> groups;
  final List<CredentialExcluded> excluded;

  bool get isEmpty => groups.isEmpty && excluded.isEmpty;

  bool get hasRecipients => groups.isNotEmpty;

  bool get hasChangedPassword =>
      groups.any((group) => group.hasChangedPassword);
}

abstract class CredentialsRepository {
  Future<CredentialsPreview> preview(List<int> studentIds);
  Future<CredentialsPreview> reset(List<int> studentIds);
}

/// Authenticated Dio implementation (shared [ApiClient.instance.dio]).
class CredentialsApiRepository implements CredentialsRepository {
  CredentialsApiRepository({Dio? dio}) : _dio = dio;

  final Dio? _dio;

  Dio get _client => _dio ?? ApiClient.instance.dio;

  @override
  Future<CredentialsPreview> preview(List<int> studentIds) =>
      _post(ApiEndpoints.studentCredentialsPreview, studentIds);

  @override
  Future<CredentialsPreview> reset(List<int> studentIds) =>
      _post(ApiEndpoints.studentCredentialsReset, studentIds);

  Future<CredentialsPreview> _post(String path, List<int> studentIds) async {
    try {
      final response = await _client.post<dynamic>(
        path,
        data: {'studentIds': studentIds},
      );
      final data = response.data;
      if (data is Map) {
        return CredentialsPreview.fromJson(Map<String, dynamic>.from(data));
      }
      throw ApiException.server(statusCode: response.statusCode);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  ApiException _mapError(DioException error) {
    final mapped = error.error;
    if (mapped is ApiException) return mapped;
    if (isConnectivityFailure(error)) return const ApiException.network();
    final status = error.response?.statusCode;
    final data = error.response?.data;
    if (data is Map) {
      final code = data['code'];
      final message = data['message'];
      return ApiException(
        code: code is String ? code : null,
        statusCode: status,
        messageAr: message is Map && message['ar'] is String
            ? message['ar'] as String
            : null,
        messageEn: message is Map && message['en'] is String
            ? message['en'] as String
            : null,
      );
    }
    return ApiException.server(statusCode: status);
  }
}

/// Arabic user-facing message for a credentials request failure.
String credentialsErrorMessage(Object error) {
  if (error is ApiException) {
    switch (error.statusCode) {
      case 401:
        return 'انتهت صلاحية الجلسة، سجّل الدخول من جديد';
      case 403:
        return 'ليس لديك صلاحية إرسال بيانات الدخول';
      case 404:
        return 'خدمة بيانات الدخول غير متاحة على الخادم';
      case 422:
        return 'بيانات الطلاب المحددين غير صالحة';
      case 429:
        return 'طلبات كثيرة، حاول بعد قليل';
    }
    if (error.isNetwork) {
      return 'تعذر الاتصال بالخادم. تحقق من الإنترنت وحاول مجددًا';
    }
    final message = error.messageAr?.trim() ?? '';
    if (message.isNotEmpty) return message;
  }
  return 'تعذر جلب بيانات الدخول، حاول مجددًا';
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String _string(Object? value) => value is String ? value.trim() : '';

String? _optionalString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;
