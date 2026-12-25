/// Result of `POST /auth/lookup` — the public pre-login card.
///
/// Carries only what the login screen needs to show the account and its
/// mosque (no tokens, no permissions).
class UsernameLookup {
  const UsernameLookup({
    required this.displayName,
    required this.role,
    required this.mosqueName,
    required this.mosqueCode,
    this.mosqueCity,
    this.mosqueLogoUrl,
  });

  factory UsernameLookup.fromJson(Map<String, dynamic> json) {
    final account = _map(json['account']);
    final mosque = _map(json['mosque']);
    final displayName = _string(account['displayName']) ?? '';
    final role = _string(account['role']) ?? '';
    return UsernameLookup(
      displayName: displayName,
      role: role,
      mosqueName: _string(mosque['name']) ?? '',
      mosqueCode: _string(mosque['code']) ?? '',
      mosqueCity: _string(mosque['city']),
      mosqueLogoUrl: _string(mosque['logoUrl']),
    );
  }

  final String displayName;

  /// Raw backend role: `admin | supervisor | teacher | student`.
  final String role;
  final String mosqueName;
  final String mosqueCode;
  final String? mosqueCity;
  final String? mosqueLogoUrl;

  bool get hasLogo =>
      mosqueLogoUrl != null && mosqueLogoUrl!.trim().isNotEmpty;

  bool get hasCity => mosqueCity != null && mosqueCity!.trim().isNotEmpty;

  /// Arabic role label for display.
  String get roleLabelAr => usernameLookupRoleLabel(role);

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const <String, dynamic>{};

  static String? _string(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

String usernameLookupRoleLabel(String role) {
  switch (role.toLowerCase()) {
    case 'admin':
      return 'مدير المسجد';
    case 'supervisor':
      return 'مشرف';
    case 'teacher':
      return 'معلم';
    case 'student':
      return 'طالب';
    default:
      return 'عضو';
  }
}
