class WhatsAppRecipient {
  const WhatsAppRecipient({
    this.studentId,
    this.studentIds = const [],
    required this.name,
    this.phoneLabel,
    required this.phoneE164,
    this.childrenNames = const [],
    this.message,
    this.linkUrl,
    this.sensitive = false,
  });

  final int? studentId;
  final List<int> studentIds;
  final String name;
  final String? phoneLabel;
  final String phoneE164;
  final List<String> childrenNames;
  final String? message;
  final String? linkUrl;

  /// Carries secrets (e.g. credentials): never persist [message] to disk.
  final bool sensitive;

  WhatsAppRecipient copyWith({
    int? studentId,
    List<int>? studentIds,
    String? name,
    String? phoneLabel,
    String? phoneE164,
    List<String>? childrenNames,
    String? message,
    String? linkUrl,
    bool? sensitive,
  }) {
    return WhatsAppRecipient(
      studentId: studentId ?? this.studentId,
      studentIds: studentIds ?? this.studentIds,
      name: name ?? this.name,
      phoneLabel: phoneLabel ?? this.phoneLabel,
      phoneE164: phoneE164 ?? this.phoneE164,
      childrenNames: childrenNames ?? this.childrenNames,
      message: message ?? this.message,
      linkUrl: linkUrl ?? this.linkUrl,
      sensitive: sensitive ?? this.sensitive,
    );
  }

  Map<String, dynamic> toJson() => {
    'studentId': studentId,
    'studentIds': studentIds,
    'name': name,
    'phoneLabel': phoneLabel,
    'phoneE164': phoneE164,
    'childrenNames': childrenNames,
    'message': sensitive ? null : message,
    'linkUrl': linkUrl,
    if (sensitive) 'sensitive': true,
  };

  factory WhatsAppRecipient.fromJson(Map<String, dynamic> json) {
    final studentId = _int(json['studentId']);
    final studentIds = _ints(json['studentIds']);
    return WhatsAppRecipient(
      studentId: studentId,
      studentIds: studentIds.isNotEmpty
          ? studentIds
          : studentId == null
          ? const []
          : [studentId],
      name: _optionalString(json['name']) ?? '',
      phoneLabel: _optionalString(json['phoneLabel']),
      phoneE164: json['phoneE164'] is String ? json['phoneE164'] as String : '',
      childrenNames: switch (json['childrenNames']) {
        final List<dynamic> names => names.whereType<String>().toList(),
        _ => const [],
      },
      message: _optionalString(json['message']),
      linkUrl: _optionalString(json['linkUrl']),
      sensitive: json['sensitive'] == true,
    );
  }
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

List<int> _ints(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (_int(item) case final int parsed) parsed,
  ];
}

String? _optionalString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;
