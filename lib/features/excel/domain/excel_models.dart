/// Domain models for the Excel import/export center.
///
/// All parsers are tolerant: the API mixes camelCase payloads (`jobPayload`,
/// upload/validate responses) with raw Eloquent rows in history lists
/// (`snake_case`, e.g. `file_name`, `download_token`, `mapped_rows`).
library;

String? _str(dynamic value) {
  if (value == null) return null;
  final text = '$value'.trim();
  return text.isEmpty ? null : text;
}

int? _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

bool _bool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final v = value.trim().toLowerCase();
    return v == 'true' || v == '1' || v == 'yes';
  }
  return false;
}

DateTime? _date(dynamic value) {
  final text = _str(value);
  if (text == null) return null;
  return DateTime.tryParse(text);
}

Map<String, dynamic>? _map(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}

List<String> _stringList(dynamic value) {
  if (value is! List) return const [];
  return value.map((e) => '$e').toList();
}

String _cellText(dynamic value) {
  if (value == null) return '';
  if (value is String) return value.trim();
  if (value is bool) return value ? 'نعم' : 'لا';
  if (value is double && value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return '$value'.trim();
}

/// One entry of `GET /excel/entities`.
class ExcelEntity {
  const ExcelEntity({
    required this.key,
    required this.labelAr,
    required this.supportsImport,
    required this.supportsExport,
    required this.phase,
    this.reason,
  });

  final String key;
  final String labelAr;
  final bool supportsImport;
  final bool supportsExport;
  final int phase;
  final String? reason;

  bool get isPhase2 => phase >= 2;

  bool get isAvailable => supportsImport || supportsExport;

  factory ExcelEntity.fromJson(Map<String, dynamic> json) {
    final key = _str(json['key']) ?? '';
    return ExcelEntity(
      key: key,
      labelAr: _str(json['labelAr'] ?? json['label_ar']) ?? key,
      supportsImport: _bool(json['supportsImport'] ?? json['supports_import']),
      supportsExport: _bool(json['supportsExport'] ?? json['supports_export']),
      phase: _int(json['phase']) ?? 1,
      reason: _str(json['reason']),
    );
  }

  /// Accepts `{entities: [...]}` or a bare list.
  static List<ExcelEntity> listFromJson(dynamic data) {
    dynamic raw = data;
    if (data is Map) {
      raw = data['entities'] ?? data['data'] ?? data['results'];
    }
    if (raw is! List) return const [];
    return raw
        .map(_map)
        .whereType<Map<String, dynamic>>()
        .map(ExcelEntity.fromJson)
        .where((entity) => entity.key.isNotEmpty)
        .toList();
  }
}

/// An export job: `POST /exports` payload, `GET /exports/{id}` or a raw
/// `ExportJob` history row.
class ExportJob {
  const ExportJob({
    required this.id,
    required this.scope,
    required this.status,
    this.entity,
    this.fileName,
    this.downloadToken,
    this.expiresAt,
    this.error,
    this.createdAt,
    this.trigger,
  });

  static const String scopeFull = 'full';
  static const String scopeEntity = 'entity';

  static const String statusPending = 'pending';
  static const String statusProcessing = 'processing';
  static const String statusReady = 'ready';
  static const String statusFailed = 'failed';
  static const String statusExpired = 'expired';

  final int id;
  final String scope;
  final String status;
  final String? entity;
  final String? fileName;
  final String? downloadToken;
  final DateTime? expiresAt;
  final String? error;
  final DateTime? createdAt;
  final String? trigger;

  bool get isFull => scope == scopeFull;
  bool get isReady => status == statusReady;
  bool get isFailed => status == statusFailed || status == statusExpired;
  bool get isPending =>
      status == statusProcessing || status == statusPending;

  bool get isExpired =>
      status == statusExpired ||
      (expiresAt != null && !expiresAt!.isAfter(DateTime.now()));

  bool get hasToken => downloadToken != null && downloadToken!.isNotEmpty;

  bool get canDownload => isReady && hasToken && !isExpired;

  factory ExportJob.fromJson(Map<String, dynamic> json) {
    final id = _int(json['exportId'] ?? json['export_id'] ?? json['id']) ?? 0;
    final entity = _str(json['entity']);
    final scope =
        _str(json['scope']) ??
        (entity == null ? scopeFull : scopeEntity);
    final token = _str(json['downloadToken'] ?? json['download_token']);
    final status = _str(json['status']) ?? statusPending;
    return ExportJob(
      id: id,
      scope: scope,
      entity: entity,
      status: status,
      fileName: _str(json['fileName'] ?? json['file_name']),
      downloadToken: token,
      expiresAt: _date(json['expiresAt'] ?? json['expires_at']),
      error: _str(json['error']),
      createdAt: _date(json['createdAt'] ?? json['created_at']),
      trigger: _str(json['trigger']),
    );
  }
}

/// Result of `POST /imports/upload`.
class ImportUploadResult {
  const ImportUploadResult({
    required this.importId,
    required this.columns,
    required this.sample,
    required this.suggestedMapping,
    required this.templateVersion,
  });

  final int importId;
  final List<String> columns;
  final List<List<String>> sample;
  final Map<String, String> suggestedMapping;
  final int templateVersion;

  factory ImportUploadResult.fromJson(Map<String, dynamic> json) {
    final columns = (json['columns'] as List? ?? const [])
        .map(_cellText)
        .toList();
    final sampleRaw = json['sample'];
    final sample = <List<String>>[];
    if (sampleRaw is List) {
      for (final row in sampleRaw) {
        if (row is List) {
          sample.add(row.map(_cellText).toList());
        }
      }
    }
    final mappingRaw = _map(json['suggestedMapping'] ?? json['suggested_mapping']);
    final suggested = <String, String>{};
    if (mappingRaw != null) {
      for (final entry in mappingRaw.entries) {
        final field = _str(entry.value);
        if (field != null) suggested[entry.key] = field;
      }
    }
    return ImportUploadResult(
      importId: _int(json['importId'] ?? json['import_id'] ?? json['id']) ?? 0,
      columns: columns,
      sample: sample,
      suggestedMapping: suggested,
      templateVersion: _int(json['templateVersion'] ?? json['template_version']) ?? 1,
    );
  }

  /// Preview values for a column across the sample rows.
  String samplePreview(int columnIndex, {int maxRows = 3}) {
    final values = <String>[];
    for (final row in sample) {
      if (values.length >= maxRows) break;
      final cell = columnIndex < row.length ? row[columnIndex].trim() : '';
      if (cell.isNotEmpty) values.add(cell);
    }
    return values.join(' · ');
  }
}

class ImportUpdateSample {
  const ImportUpdateSample({
    required this.row,
    required this.id,
    required this.label,
    required this.changedFields,
  });

  final int row;
  final int? id;
  final String label;
  final List<String> changedFields;

  factory ImportUpdateSample.fromJson(Map<String, dynamic> json) {
    return ImportUpdateSample(
      row: _int(json['row']) ?? 0,
      id: _int(json['id']),
      label: _str(json['label']) ?? 'سجل #${_int(json['id']) ?? '؟'}',
      changedFields: _stringList(json['changedFields'] ?? json['changed_fields']),
    );
  }
}

class ImportRowError {
  const ImportRowError({
    required this.row,
    required this.field,
    required this.reason,
    this.reasonAr,
  });

  final int row;
  final String? field;
  final String reason;
  final String? reasonAr;

  factory ImportRowError.fromJson(Map<String, dynamic> json) {
    return ImportRowError(
      row: _int(json['row']) ?? 0,
      field: _str(json['field']),
      reason: _str(json['reason']) ?? '',
      reasonAr: _str(json['reasonAr'] ?? json['reason_ar']),
    );
  }
}

class ImportWarning {
  const ImportWarning({
    required this.row,
    required this.code,
    required this.messageAr,
  });

  final int row;
  final String code;
  final String messageAr;

  factory ImportWarning.fromJson(Map<String, dynamic> json) {
    return ImportWarning(
      row: _int(json['row']) ?? 0,
      code: _str(json['code']) ?? '',
      messageAr: _str(json['messageAr'] ?? json['message_ar']) ?? '',
    );
  }
}

/// Result of `POST /imports/{id}/validate`.
class ImportValidation {
  const ImportValidation({
    required this.valid,
    required this.toCreate,
    required this.toUpdate,
    this.updateSamples = const [],
    this.errors = const [],
    this.warnings = const [],
  });

  final int valid;
  final int toCreate;
  final int toUpdate;
  final List<ImportUpdateSample> updateSamples;
  final List<ImportRowError> errors;
  final List<ImportWarning> warnings;

  /// Updates require an explicit confirmation before commit.
  bool get needsUpdateConfirmation => toUpdate > 0 || updateSamples.isNotEmpty;

  int get updateCount => toUpdate > 0 ? toUpdate : updateSamples.length;

  factory ImportValidation.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(dynamic raw, T Function(Map<String, dynamic>) fromJson) {
      if (raw is! List) return <T>[];
      return raw
          .map(_map)
          .whereType<Map<String, dynamic>>()
          .map(fromJson)
          .toList();
    }

    return ImportValidation(
      valid: _int(json['valid']) ?? 0,
      toCreate: _int(json['toCreate'] ?? json['to_create']) ?? 0,
      toUpdate: _int(json['toUpdate'] ?? json['to_update']) ?? 0,
      updateSamples: parseList(
        json['updateSamples'] ?? json['update_samples'],
        ImportUpdateSample.fromJson,
      ),
      errors: parseList(json['errors'], ImportRowError.fromJson),
      warnings: parseList(json['warnings'], ImportWarning.fromJson),
    );
  }
}

/// Result of `POST /imports/{id}/commit`.
class ImportCommitResult {
  const ImportCommitResult({
    required this.imported,
    required this.created,
    required this.updated,
    required this.failed,
    required this.errorsFileAvailable,
  });

  final int imported;
  final int created;
  final int updated;
  final int failed;
  final bool errorsFileAvailable;

  bool get hasErrorsFile => failed > 0 || errorsFileAvailable;

  factory ImportCommitResult.fromJson(Map<String, dynamic> json) {
    final failed = _int(json['failed']) ?? 0;
    return ImportCommitResult(
      imported: _int(json['imported']) ?? 0,
      created: _int(json['created']) ?? 0,
      updated: _int(json['updated']) ?? 0,
      failed: failed,
      errorsFileAvailable: _bool(
        json['errorsFileAvailable'] ?? json['errors_file_available'],
      ),
    );
  }
}

/// A raw `ImportLog` history row (`GET /imports`).
class ImportLogEntry {
  const ImportLogEntry({
    required this.id,
    required this.filename,
    required this.status,
    required this.mappedRows,
    required this.errors,
    this.timestamp,
    this.userId,
  });

  static const String statusPending = 'pending';
  static const String statusValidated = 'validated';
  static const String statusImported = 'imported';
  static const String statusFailed = 'failed';

  final int id;
  final String filename;
  final String status;
  final int mappedRows;
  final int errors;
  final DateTime? timestamp;
  final int? userId;

  bool get canUndo => status == statusImported;

  factory ImportLogEntry.fromJson(Map<String, dynamic> json) {
    final id = _int(json['id']) ?? 0;
    return ImportLogEntry(
      id: id,
      filename: _str(json['filename'] ?? json['file_name']) ?? 'ملف #$id',
      status: _str(json['status']) ?? statusPending,
      mappedRows: _int(json['mappedRows'] ?? json['mapped_rows']) ?? 0,
      errors: _int(json['errors']) ?? 0,
      timestamp: _date(json['timestamp'] ?? json['created_at']),
      userId: _int(json['userId'] ?? json['user_id']),
    );
  }
}

/// One page of a Laravel paginator (`{count, next, previous, results}`).
class ExcelPage<T> {
  const ExcelPage({
    required this.count,
    required this.items,
    this.next,
    this.previous,
  });

  final int count;
  final List<T> items;
  final String? next;
  final String? previous;

  bool get hasMore => next != null && next!.isNotEmpty;

  factory ExcelPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemFromJson,
  ) {
    final results = json['results'];
    final items = <T>[];
    if (results is List) {
      for (final row in results) {
        final map = _map(row);
        if (map != null) items.add(itemFromJson(map));
      }
    }
    return ExcelPage(
      count: _int(json['count']) ?? items.length,
      items: items,
      next: _str(json['next']),
      previous: _str(json['previous']),
    );
  }

  static ExcelPage<T> empty<T>() =>
      ExcelPage<T>(count: 0, items: const []);
}

/// Thrown when a `processing` export job does not finish before the timeout.
class ExcelPollTimeout implements Exception {
  const ExcelPollTimeout();
}
