import 'dart:typed_data';

import '../domain/excel_models.dart';

/// Data access for the Excel import/export center.
///
/// Kept independent from `AdminRepository` so the feature can evolve (and be
/// faked in tests) without touching the shared admin data layer.
abstract class ExcelRepository {
  Future<List<ExcelEntity>> entities();

  Future<ExportJob> createExport({
    required String scope,
    String? entity,
    Map<String, dynamic>? filters,
  });

  Future<ExportJob> exportStatus(int id);

  Future<ExcelPage<ExportJob>> exportHistory({int page = 1, int pageSize = 20});

  /// One-time download: [token] is consumed by the server.
  Future<Uint8List> downloadExport(int id, String token);

  Future<ExcelPage<ImportLogEntry>> importHistory({
    int page = 1,
    int pageSize = 20,
  });

  Future<Uint8List> importTemplate(String entity);

  Future<ImportUploadResult> uploadImport({
    required String entity,
    required String fileName,
    required List<int> bytes,
    void Function(int sent, int total)? onProgress,
  });

  Future<Map<String, String?>> saveMapping(
    int id,
    Map<String, String?> mapping,
  );

  Future<ImportValidation> validateImport(int id);

  Future<ImportCommitResult> commitImport(
    int id, {
    required bool confirmUpdates,
  });

  Future<Uint8List> importErrors(int id);

  /// Undo a committed import (204); throws `ApiException(code: 'E12')` when
  /// dependent data blocks the rollback.
  Future<void> undoImport(int id);
}
