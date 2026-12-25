import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_state.dart';
import 'package:raqim/features/excel/data/excel_file_io.dart';
import 'package:raqim/features/excel/data/excel_repository.dart';
import 'package:raqim/features/excel/domain/excel_models.dart';

/// Auth cubit that only holds a forced state (no storage/network).
class StubAuthCubit extends AuthCubit {
  StubAuthCubit()
    : super(
        AuthRepository(
          remote: AuthRemoteDataSource(dio: Dio()),
          storage: SecureStorage(),
          session: ApiSession(),
        ),
      );

  void forceState(AuthState state) => emit(state);
}

List<ExcelEntity> defaultExcelCatalog() => const [
  ExcelEntity(
    key: 'students',
    labelAr: 'الطلاب',
    supportsImport: true,
    supportsExport: true,
    phase: 1,
  ),
  ExcelEntity(
    key: 'teachers',
    labelAr: 'المدرسون',
    supportsImport: true,
    supportsExport: true,
    phase: 1,
  ),
  ExcelEntity(
    key: 'sessions',
    labelAr: 'الجلسات',
    supportsImport: true,
    supportsExport: true,
    phase: 1,
  ),
  ExcelEntity(
    key: 'attendance',
    labelAr: 'الحضور',
    supportsImport: false,
    supportsExport: false,
    phase: 2,
    reason: 'phase 2 - deferred',
  ),
  ExcelEntity(
    key: 'certificates',
    labelAr: 'الشهادات',
    supportsImport: false,
    supportsExport: false,
    phase: 2,
    reason: 'phase 2 - deferred',
  ),
];

ImportUploadResult defaultUploadResult({int importId = 7}) =>
    ImportUploadResult(
      importId: importId,
      columns: const ['الاسم', 'سنة الميلاد', 'عمود غريب'],
      sample: const [
        ['أحمد', '2012', 'قيمة'],
        ['سالم', '2013', 'قيمة2'],
      ],
      suggestedMapping: const {'الاسم': 'name', 'سنة الميلاد': 'yearOfBirth'},
      templateVersion: 1,
    );

class FakeExcelFileSaver implements ExcelFileSaver {
  final List<({String fileName, Uint8List bytes})> saved = [];
  Object? error;

  @override
  Future<void> save({required String fileName, required Uint8List bytes}) async {
    if (error != null) throw error!;
    saved.add((fileName: fileName, bytes: bytes));
  }
}

class FakeExcelFilePicker implements ExcelFilePicker {
  PickedExcelFile? result;
  Object? error;
  int calls = 0;

  @override
  Future<PickedExcelFile?> pick() async {
    calls++;
    if (error != null) throw error!;
    return result;
  }
}

/// In-memory [ExcelRepository] with hooks for async/error scenarios.
class FakeExcelRepository implements ExcelRepository {
  FakeExcelRepository({List<ExcelEntity>? catalog})
    : catalog = catalog ?? defaultExcelCatalog();

  List<ExcelEntity> catalog;

  // ── Catalog ──
  int entitiesCalls = 0;
  Object? entitiesError;
  Future<List<ExcelEntity>> Function()? onEntities;

  // ── Exports ──
  int createExportCalls = 0;
  String? lastScope;
  String? lastEntity;
  Map<String, dynamic>? lastFilters;
  Object? createExportError;
  Future<ExportJob> Function(
    String scope,
    String? entity,
    Map<String, dynamic>? filters,
  )?
  onCreateExport;
  final List<ExportJob> createdJobs = [];

  int exportStatusCalls = 0;
  final List<ExportJob> exportStatusQueue = [];
  Future<ExportJob> Function(int id)? onExportStatus;

  int exportHistoryCalls = 0;
  List<ExportJob> exportHistoryItems = [];
  Object? exportHistoryError;
  Future<ExcelPage<ExportJob>> Function(int page)? onExportHistory;

  int downloadExportCalls = 0;
  final List<String> downloadedTokens = [];
  Object? downloadExportError;
  Uint8List exportBytes = Uint8List.fromList([1, 2, 3]);
  Future<Uint8List> Function(int id, String token)? onDownloadExport;

  // ── Imports ──
  int importHistoryCalls = 0;
  List<ImportLogEntry> importHistoryItems = [];
  Object? importHistoryError;
  Future<ExcelPage<ImportLogEntry>> Function(int page)? onImportHistory;

  int templateCalls = 0;
  String? lastTemplateEntity;
  Object? templateError;
  Uint8List templateBytes = Uint8List.fromList([4, 5, 6]);
  Future<Uint8List> Function(String entity)? onImportTemplate;

  int uploadCalls = 0;
  String? lastUploadEntity;
  String? lastUploadFileName;
  List<int>? lastUploadBytes;
  Object? uploadError;
  ImportUploadResult Function()? uploadResult;
  Future<ImportUploadResult> Function(
    String entity,
    String fileName,
    List<int> bytes,
    void Function(int sent, int total)? onProgress,
  )?
  onUploadImport;

  int saveMappingCalls = 0;
  int? lastMappingImportId;
  Map<String, String?>? lastSavedMapping;
  Object? saveMappingError;
  Future<Map<String, String?>> Function(int id, Map<String, String?> mapping)?
  onSaveMapping;

  int validateCalls = 0;
  Object? validateError;
  ImportValidation validationResult = const ImportValidation(
    valid: 0,
    toCreate: 0,
    toUpdate: 0,
  );
  Future<ImportValidation> Function(int id)? onValidateImport;

  int commitCalls = 0;
  final List<bool> commitConfirmCalls = [];
  Object? commitError;
  ImportCommitResult commitResult = const ImportCommitResult(
    imported: 0,
    created: 0,
    updated: 0,
    failed: 0,
    errorsFileAvailable: false,
  );
  Future<ImportCommitResult> Function(int id, bool confirmUpdates)?
  onCommitImport;

  int importErrorsCalls = 0;
  Object? importErrorsError;
  Uint8List importErrorsBytes = Uint8List.fromList([9, 9, 9]);
  Future<Uint8List> Function(int id)? onImportErrors;

  final List<int> undoneIds = [];
  Object? undoError;
  Future<void> Function(int id)? onUndoImport;

  ExportJob readyJob({
    int id = 1,
    String scope = 'entity',
    String? entity = 'students',
    String? fileName,
    String? token = 'tok-1',
    DateTime? expiresAt,
    DateTime? createdAt,
  }) {
    return ExportJob(
      id: id,
      scope: scope,
      entity: scope == 'entity' ? entity : null,
      status: ExportJob.statusReady,
      fileName: fileName ?? (scope == 'full' ? 'raqim-full-export.xlsx' : '$entity.xlsx'),
      downloadToken: token,
      expiresAt: expiresAt ?? DateTime.now().add(const Duration(hours: 1)),
      createdAt: createdAt ?? DateTime(2026, 12, 20, 10, 30),
    );
  }

  @override
  Future<List<ExcelEntity>> entities() async {
    entitiesCalls++;
    if (onEntities != null) return onEntities!();
    if (entitiesError != null) throw entitiesError!;
    return catalog;
  }

  @override
  Future<ExportJob> createExport({
    required String scope,
    String? entity,
    Map<String, dynamic>? filters,
  }) async {
    createExportCalls++;
    lastScope = scope;
    lastEntity = entity;
    lastFilters = filters;
    if (onCreateExport != null) return onCreateExport!(scope, entity, filters);
    if (createExportError != null) throw createExportError!;
    final id = createdJobs.length + 1;
    final job = readyJob(
      id: id,
      scope: scope,
      entity: entity,
      token: 'tok-$id',
    );
    createdJobs.add(job);
    return job;
  }

  @override
  Future<ExportJob> exportStatus(int id) async {
    exportStatusCalls++;
    if (onExportStatus != null) return onExportStatus!(id);
    if (exportStatusQueue.isNotEmpty) return exportStatusQueue.removeAt(0);
    for (final job in createdJobs.reversed) {
      if (job.id == id) return job;
    }
    return readyJob(id: id, scope: 'full');
  }

  @override
  Future<ExcelPage<ExportJob>> exportHistory({
    int page = 1,
    int pageSize = 20,
  }) async {
    exportHistoryCalls++;
    if (onExportHistory != null) return onExportHistory!(page);
    if (exportHistoryError != null) throw exportHistoryError!;
    if (page > 1) return ExcelPage<ExportJob>(count: exportHistoryItems.length, items: const []);
    return ExcelPage<ExportJob>(
      count: exportHistoryItems.length,
      items: List.of(exportHistoryItems),
    );
  }

  @override
  Future<Uint8List> downloadExport(int id, String token) async {
    downloadExportCalls++;
    downloadedTokens.add(token);
    if (onDownloadExport != null) return onDownloadExport!(id, token);
    if (downloadExportError != null) throw downloadExportError!;
    return exportBytes;
  }

  @override
  Future<ExcelPage<ImportLogEntry>> importHistory({
    int page = 1,
    int pageSize = 20,
  }) async {
    importHistoryCalls++;
    if (onImportHistory != null) return onImportHistory!(page);
    if (importHistoryError != null) throw importHistoryError!;
    if (page > 1) return ExcelPage<ImportLogEntry>(count: importHistoryItems.length, items: const []);
    return ExcelPage<ImportLogEntry>(
      count: importHistoryItems.length,
      items: List.of(importHistoryItems),
    );
  }

  @override
  Future<Uint8List> importTemplate(String entity) async {
    templateCalls++;
    lastTemplateEntity = entity;
    if (onImportTemplate != null) return onImportTemplate!(entity);
    if (templateError != null) throw templateError!;
    return templateBytes;
  }

  @override
  Future<ImportUploadResult> uploadImport({
    required String entity,
    required String fileName,
    required List<int> bytes,
    void Function(int sent, int total)? onProgress,
  }) async {
    uploadCalls++;
    lastUploadEntity = entity;
    lastUploadFileName = fileName;
    lastUploadBytes = bytes;
    if (onUploadImport != null) {
      return onUploadImport!(entity, fileName, bytes, onProgress);
    }
    if (uploadError != null) throw uploadError!;
    return uploadResult?.call() ?? defaultUploadResult();
  }

  @override
  Future<Map<String, String?>> saveMapping(
    int id,
    Map<String, String?> mapping,
  ) async {
    saveMappingCalls++;
    lastMappingImportId = id;
    lastSavedMapping = Map<String, String?>.from(mapping);
    if (onSaveMapping != null) return onSaveMapping!(id, mapping);
    if (saveMappingError != null) throw saveMappingError!;
    return mapping;
  }

  @override
  Future<ImportValidation> validateImport(int id) async {
    validateCalls++;
    if (onValidateImport != null) return onValidateImport!(id);
    if (validateError != null) throw validateError!;
    return validationResult;
  }

  @override
  Future<ImportCommitResult> commitImport(
    int id, {
    required bool confirmUpdates,
  }) async {
    commitCalls++;
    commitConfirmCalls.add(confirmUpdates);
    if (onCommitImport != null) return onCommitImport!(id, confirmUpdates);
    if (commitError != null) throw commitError!;
    return commitResult;
  }

  @override
  Future<Uint8List> importErrors(int id) async {
    importErrorsCalls++;
    if (onImportErrors != null) return onImportErrors!(id);
    if (importErrorsError != null) throw importErrorsError!;
    return importErrorsBytes;
  }

  @override
  Future<void> undoImport(int id) async {
    undoneIds.add(id);
    if (onUndoImport != null) return onUndoImport!(id);
    if (undoError != null) throw undoError!;
  }
}

/// Convenience: a completer-backed future for loading-state tests.
Future<T> pending<T>(Completer<T> completer) => completer.future;
