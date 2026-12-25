/// Models for public mosque registration (`F2`):
/// `GET /policy/current`, `POST /platform/applications`,
/// `GET /platform/applications/{id}/status?email=`.
library;

String? _string(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? 0;
  return 0;
}

class PrivacyPolicy {
  const PrivacyPolicy({
    required this.id,
    required this.version,
    required this.title,
    required this.contentAr,
    this.contentEn,
    this.effectiveAt,
  });

  factory PrivacyPolicy.fromJson(Map<String, dynamic> json) {
    return PrivacyPolicy(
      id: _int(json['id']),
      version: _string(json['version']) ?? '',
      title: _string(json['title']) ?? 'سياسة الخصوصية',
      contentAr: _string(json['contentAr']) ?? '',
      contentEn: _string(json['contentEn']),
      effectiveAt: _string(json['effectiveAt']),
    );
  }

  final int id;
  final String version;
  final String title;
  final String contentAr;
  final String? contentEn;
  final String? effectiveAt;

  /// Short single-paragraph preview shown next to the required checkbox.
  String get excerpt {
    final flat = contentAr.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.length <= 160) return flat;
    return '${flat.substring(0, 160)}…';
  }
}

class MosqueApplicationRequest {
  const MosqueApplicationRequest({
    required this.mosqueName,
    required this.contactName,
    required this.contactEmail,
    required this.contactPhone,
    required this.adminUsername,
    required this.adminPassword,
    this.desiredCode,
    this.city,
    this.message,
    this.policyAccepted = true,
  });

  final String mosqueName;
  final String? desiredCode;
  final String contactName;
  final String contactEmail;
  final String contactPhone;
  final String? city;
  final String? message;
  final String adminUsername;
  final String adminPassword;
  final bool policyAccepted;

  Map<String, dynamic> toJson() => {
    'mosqueName': mosqueName,
    if (desiredCode != null && desiredCode!.isNotEmpty)
      'desiredCode': desiredCode,
    'contactName': contactName,
    'contactEmail': contactEmail,
    'contactPhone': contactPhone,
    if (city != null && city!.isNotEmpty) 'city': city,
    if (message != null && message!.isNotEmpty) 'message': message,
    'adminUsername': adminUsername,
    'adminPassword': adminPassword,
    'policyAccepted': policyAccepted,
  };
}

class MosqueApplicationReceipt {
  const MosqueApplicationReceipt({
    required this.applicationId,
    required this.status,
  });

  factory MosqueApplicationReceipt.fromJson(Map<String, dynamic> json) {
    return MosqueApplicationReceipt(
      applicationId: _int(json['applicationId']),
      status: _string(json['status']) ?? 'pending',
    );
  }

  final int applicationId;
  final String status;

  String get statusLabelAr => applicationStatusLabelAr(status);
}

class ApplicationStatus {
  const ApplicationStatus({
    required this.applicationId,
    required this.status,
    this.rejectionReason,
    this.mosqueCode,
    this.adminUsername,
  });

  factory ApplicationStatus.fromJson(Map<String, dynamic> json) {
    return ApplicationStatus(
      applicationId: _int(json['applicationId']),
      status: (_string(json['status']) ?? 'pending').toLowerCase(),
      rejectionReason: _string(json['rejectionReason']),
      mosqueCode: _string(json['mosqueCode']),
      adminUsername: _string(json['adminUsername']),
    );
  }

  final int applicationId;

  /// `pending | approved | rejected`.
  final String status;
  final String? rejectionReason;
  final String? mosqueCode;
  final String? adminUsername;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';

  String get statusLabelAr => applicationStatusLabelAr(status);
}

String applicationStatusLabelAr(String status) {
  switch (status.toLowerCase()) {
    case 'pending':
      return 'قيد المراجعة';
    case 'approved':
      return 'تمت الموافقة';
    case 'rejected':
      return 'مرفوض';
    default:
      return 'قيد المراجعة';
  }
}
