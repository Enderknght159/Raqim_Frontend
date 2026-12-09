import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';

class WhatsAppSettings {
  const WhatsAppSettings({
    this.enabled = true,
    this.linksEnabled = true,
    this.defaultCountryCode = '+963',
    this.maxConsecutiveAbsences = 3,
    this.quietHoursEnabled = false,
    this.quietStart = '21:00',
    this.quietEnd = '06:00',
    this.primaryPhoneOnly = false,
    this.allPhonesDefault = true,
  });

  static const defaults = WhatsAppSettings();

  final bool enabled;
  final bool linksEnabled;
  final String defaultCountryCode;
  final int maxConsecutiveAbsences;
  final bool quietHoursEnabled;
  final String quietStart;
  final String quietEnd;
  final bool primaryPhoneOnly;
  final bool allPhonesDefault;

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'linksEnabled': linksEnabled,
    'defaultCountryCode': defaultCountryCode,
    'maxConsecutiveAbsences': maxConsecutiveAbsences,
    'quietHoursEnabled': quietHoursEnabled,
    'quietStart': quietStart,
    'quietEnd': quietEnd,
    'primaryPhoneOnly': primaryPhoneOnly,
    'allPhonesDefault': allPhonesDefault,
  };

  factory WhatsAppSettings.fromJson(Map<String, dynamic> json) {
    final primaryPhoneOnly = _bool(json['primaryPhoneOnly'], false);
    return WhatsAppSettings(
      enabled: _bool(json['enabled'], true),
      linksEnabled: _bool(json['linksEnabled'], true),
      defaultCountryCode: _string(json['defaultCountryCode'], '+963'),
      maxConsecutiveAbsences: _int(json['maxConsecutiveAbsences'], 3),
      quietHoursEnabled: _bool(json['quietHoursEnabled'], false),
      quietStart: _string(json['quietStart'], '21:00'),
      quietEnd: _string(json['quietEnd'], '06:00'),
      primaryPhoneOnly: primaryPhoneOnly,
      allPhonesDefault: _bool(json['allPhonesDefault'], !primaryPhoneOnly),
    );
  }

  WhatsAppSettings copyWith({
    bool? enabled,
    bool? linksEnabled,
    String? defaultCountryCode,
    int? maxConsecutiveAbsences,
    bool? quietHoursEnabled,
    String? quietStart,
    String? quietEnd,
    bool? primaryPhoneOnly,
    bool? allPhonesDefault,
  }) {
    return WhatsAppSettings(
      enabled: enabled ?? this.enabled,
      linksEnabled: linksEnabled ?? this.linksEnabled,
      defaultCountryCode: defaultCountryCode ?? this.defaultCountryCode,
      maxConsecutiveAbsences:
          maxConsecutiveAbsences ?? this.maxConsecutiveAbsences,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStart: quietStart ?? this.quietStart,
      quietEnd: quietEnd ?? this.quietEnd,
      primaryPhoneOnly: primaryPhoneOnly ?? this.primaryPhoneOnly,
      allPhonesDefault: allPhonesDefault ?? this.allPhonesDefault,
    );
  }
}

class WhatsAppLogEntry {
  const WhatsAppLogEntry({
    required this.name,
    required this.phoneE164,
    required this.status,
    required this.at,
    this.reason,
    this.template,
  });

  static const String sent = 'sent';
  static const String skipped = 'skipped';
  static const String failed = 'failed';

  final String name;
  final String phoneE164;

  final String status;
  final DateTime at;
  final String? reason;
  final String? template;

  Map<String, dynamic> toJson() => {
    'name': name,
    'phoneE164': phoneE164,
    'status': status,
    'at': at.toIso8601String(),
    'reason': reason,
    'template': template,
  };

  factory WhatsAppLogEntry.fromJson(Map<String, dynamic> json) {
    final rawAt = json['at'];
    return WhatsAppLogEntry(
      name: _string(json['name'], ''),
      phoneE164: _string(json['phoneE164'], ''),
      status: _string(json['status'], failed),
      at: rawAt is String
          ? DateTime.tryParse(rawAt) ?? DateTime.now()
          : DateTime.now(),
      reason: _optionalString(json['reason']),
      template: _optionalString(json['template']),
    );
  }
}

abstract final class WhatsAppQueueStatus {
  static const String sent = 'sent';
  static const String skipped = 'skipped';
  static const String failed = 'failed';
  static const String opened = 'opened';
}

class WhatsAppQueueState {
  const WhatsAppQueueState({
    required this.recipients,
    this.index = 0,
    this.statuses = const [],
    int sent = 0,
    int skipped = 0,
    int failed = 0,
    this.log = const [],
    required this.updatedAt,
  }) : _legacySent = sent,
       _legacySkipped = skipped,
       _legacyFailed = failed;

  final List<WhatsAppRecipient> recipients;
  final int index;
  final List<String?> statuses;
  final List<WhatsAppLogEntry> log;
  final DateTime updatedAt;

  final int _legacySent;
  final int _legacySkipped;
  final int _legacyFailed;

  bool get isDone => index >= recipients.length;

  WhatsAppRecipient? get current =>
      isDone || index < 0 ? null : recipients[index];

  String? get currentStatus =>
      index < 0 || index >= recipients.length || index >= statuses.length
      ? null
      : statuses[index];

  int get sentCount => statuses.isEmpty
      ? _legacySent
      : statuses.where((status) => status == WhatsAppQueueStatus.sent).length;

  int get skippedCount => statuses.isEmpty
      ? _legacySkipped
      : statuses
            .where((status) => status == WhatsAppQueueStatus.skipped)
            .length;

  int get failedCount => statuses.isEmpty
      ? _legacyFailed
      : statuses.where((status) => status == WhatsAppQueueStatus.failed).length;

  int get sent => sentCount;

  int get skipped => skippedCount;

  int get failed => failedCount;

  double get progress {
    if (recipients.isEmpty) return 1;
    final completed = sentCount + skippedCount + failedCount;
    return (completed / recipients.length).clamp(0, 1).toDouble();
  }

  Map<String, dynamic> toJson() => {
    'recipients': [for (final recipient in recipients) recipient.toJson()],
    'index': index,
    'statuses': statuses,
    'sent': sentCount,
    'skipped': skippedCount,
    'failed': failedCount,
    'log': [for (final entry in log) entry.toJson()],
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory WhatsAppQueueState.fromJson(Map<String, dynamic> json) {
    final recipients = _objects(
      json['recipients'],
    ).map(WhatsAppRecipient.fromJson).toList();
    final rawIndex = _int(json['index'], 0);
    final index = rawIndex < 0
        ? 0
        : rawIndex > recipients.length
        ? recipients.length
        : rawIndex;
    final rawAt = json['updatedAt'];
    return WhatsAppQueueState(
      recipients: recipients,
      index: index,
      statuses: _statuses(json['statuses']),
      sent: _int(json['sent'], 0),
      skipped: _int(json['skipped'], 0),
      failed: _int(json['failed'], 0),
      log: _objects(json['log']).map(WhatsAppLogEntry.fromJson).toList(),
      updatedAt: rawAt is String
          ? DateTime.tryParse(rawAt) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  WhatsAppQueueState copyWith({
    List<WhatsAppRecipient>? recipients,
    int? index,
    List<String?>? statuses,
    int? sent,
    int? skipped,
    int? failed,
    List<WhatsAppLogEntry>? log,
    DateTime? updatedAt,
  }) {
    return WhatsAppQueueState(
      recipients: recipients ?? this.recipients,
      index: index ?? this.index,
      statuses: statuses ?? this.statuses,
      sent: sent ?? _legacySent,
      skipped: skipped ?? _legacySkipped,
      failed: failed ?? _legacyFailed,
      log: log ?? this.log,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

const Set<String> _allowedStatuses = {
  WhatsAppQueueStatus.sent,
  WhatsAppQueueStatus.skipped,
  WhatsAppQueueStatus.failed,
  WhatsAppQueueStatus.opened,
};

List<String?> _statuses(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is String && _allowedStatuses.contains(item)) item else null,
  ];
}

bool _bool(Object? value, bool fallback) => value is bool ? value : fallback;

int _int(Object? value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

String _string(Object? value, String fallback) =>
    value is String && value.isNotEmpty ? value : fallback;

String? _optionalString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

List<Map<String, dynamic>> _objects(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}
