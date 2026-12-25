import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../domain/excel_models.dart';
import 'excel_repository.dart';
import 'excel_save_native_stub.dart'
    if (dart.library.io) 'excel_save_native.dart'
    as native_save;
import 'excel_save_web_stub.dart'
    if (dart.library.js_interop) 'excel_save_web.dart'
    as web_save;

/// File picked for import; only `.xlsx` is accepted by the wizard.
class PickedExcelFile {
  const PickedExcelFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

class ExcelFilePickException implements Exception {
  const ExcelFilePickException(this.message);

  final String message;
}

bool isXlsxFileName(String name) =>
    name.trim().toLowerCase().endsWith('.xlsx');

/// Picks one Excel workbook from the device/browser.
abstract class ExcelFilePicker {
  Future<PickedExcelFile?> pick();
}

class PlatformExcelFilePicker implements ExcelFilePicker {
  const PlatformExcelFilePicker();

  static const List<String> allowedExtensions = ['xlsx'];

  @override
  Future<PickedExcelFile?> pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      throw const ExcelFilePickException('تعذر قراءة الملف المحدد. حاول مرة أخرى.');
    }
    return PickedExcelFile(name: file.name, bytes: bytes);
  }
}

/// Hands generated/downloaded workbooks to the user (browser download on web,
/// temporary file + share sheet on mobile/desktop).
abstract class ExcelFileSaver {
  Future<void> save({required String fileName, required Uint8List bytes});
}

class PlatformExcelFileSaver implements ExcelFileSaver {
  const PlatformExcelFileSaver();

  @override
  Future<void> save({required String fileName, required Uint8List bytes}) {
    if (kIsWeb) {
      return web_save.saveBytesOnWeb(fileName: fileName, bytes: bytes);
    }
    return native_save.saveBytesOnNative(fileName: fileName, bytes: bytes);
  }
}

/// Polls `GET /exports/{id}` while the job is `processing`/`pending`, bounded
/// by [interval] and [timeout]. Throws [ExcelPollTimeout] when the deadline
/// passes first.
Future<ExportJob> waitForExportJob(
  ExcelRepository repository,
  ExportJob job, {
  Duration interval = const Duration(milliseconds: 800),
  Duration timeout = const Duration(seconds: 60),
  bool Function()? isCancelled,
  void Function(ExportJob job)? onUpdate,
}) async {
  var current = job;
  final deadline = DateTime.now().add(timeout);
  while (current.isPending) {
    if (isCancelled?.call() ?? false) return current;
    if (!DateTime.now().isBefore(deadline)) throw const ExcelPollTimeout();
    await Future<void>.delayed(interval);
    if (isCancelled?.call() ?? false) return current;
    current = await repository.exportStatus(current.id);
    onUpdate?.call(current);
  }
  return current;
}
