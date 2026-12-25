import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/excel/data/excel_file_io.dart';
import 'package:raqim/features/excel/domain/excel_models.dart';
import 'package:raqim/features/excel/presentation/widgets/excel_import_wizard.dart';

import 'support/fake_excel.dart';

const _validationWithUpdate = ImportValidation(
  valid: 4,
  toCreate: 3,
  toUpdate: 1,
  updateSamples: [
    ImportUpdateSample(
      row: 4,
      id: 12,
      label: 'أحمد محمد',
      changedFields: ['name', 'note'],
    ),
  ],
  errors: [
    ImportRowError(row: 6, field: 'yearOfBirth', reason: 'must be integer'),
    ImportRowError(
      row: 8,
      field: 'name',
      reason: 'required',
      reasonAr: 'حقل مطلوب',
    ),
  ],
  warnings: [
    ImportWarning(row: 4, code: 'willUpdate', messageAr: 'سيتم تحديث سجل موجود'),
  ],
);

Future<void> _pumpWizard(
  WidgetTester tester,
  FakeExcelRepository repo,
  FakeExcelFileSaver saver,
  FakeExcelFilePicker picker, {
  VoidCallback? onHistoryChanged,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ExcelImportWizard(
            repository: repo,
            saver: saver,
            picker: picker,
            entities: defaultExcelCatalog(),
            onHistoryChanged: onHistoryChanged,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _pickStudentsFlow(
  WidgetTester tester,
  FakeExcelFilePicker picker,
) async {
  picker.result = PickedExcelFile(
    name: 'students.xlsx',
    bytes: Uint8List.fromList([1, 2, 3, 4]),
  );
  await _tapKey(tester, 'import-entity-students');
  await _tapKey(tester, 'import-pick-file');
}

Future<void> _uploadedFlow(
  WidgetTester tester,
  FakeExcelFilePicker picker,
) async {
  await _pickStudentsFlow(tester, picker);
  await _tapKey(tester, 'import-upload');
}

Future<void> _validatedFlow(
  WidgetTester tester,
  FakeExcelRepository repo,
  FakeExcelFilePicker picker,
  ImportValidation validation,
) async {
  repo.validationResult = validation;
  await _uploadedFlow(tester, picker);
  await _tapKey(tester, 'import-validate');
}

void main() {
  testWidgets('entity picker disables phase-2 entities with Arabic note', (
    tester,
  ) async {
    final repo = FakeExcelRepository();
    await _pumpWizard(tester, repo, FakeExcelFileSaver(), FakeExcelFilePicker());

    final attendance = find.byKey(const ValueKey('import-entity-attendance'));
    expect(attendance, findsOneWidget);
    expect(find.textContaining('غير متاح حاليًا — المرحلة الثانية'), findsWidgets);

    await _tapKey(tester, 'import-entity-attendance');
    expect(find.text('٢. قالب Excel والملف'), findsNothing);

    await _tapKey(tester, 'import-entity-students');
    expect(find.text('٢. قالب Excel والملف'), findsOneWidget);
  });

  testWidgets('non-xlsx files are rejected with an Arabic message', (
    tester,
  ) async {
    final repo = FakeExcelRepository();
    final picker = FakeExcelFilePicker()
      ..result = PickedExcelFile(
        name: 'students.csv',
        bytes: Uint8List.fromList([1]),
      );
    await _pumpWizard(tester, repo, FakeExcelFileSaver(), picker);
    await _tapKey(tester, 'import-entity-students');
    await _tapKey(tester, 'import-pick-file');

    expect(picker.calls, 1);
    expect(find.byKey(const ValueKey('import-file-error')), findsOneWidget);
    expect(
      find.text('صيغة الملف غير مدعومة. اختر ملف Excel بصيغة xlsx فقط.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('import-picked-file')), findsNothing);
    expect(find.byKey(const ValueKey('import-upload')), findsNothing);
    expect(repo.uploadCalls, 0);
  });

  testWidgets('template download saves the entity template and retries', (
    tester,
  ) async {
    final repo = FakeExcelRepository();
    final saver = FakeExcelFileSaver();
    await _pumpWizard(tester, repo, saver, FakeExcelFilePicker());
    await _tapKey(tester, 'import-entity-students');

    await _tapKey(tester, 'import-template-download');
    expect(repo.templateCalls, 1);
    expect(repo.lastTemplateEntity, 'students');
    expect(saver.saved.single.fileName, 'template-students.xlsx');
    expect(saver.saved.single.bytes, repo.templateBytes);
    // Let the success SnackBar expire so it cannot cover the retry button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    repo.templateError = const ApiException.network();
    await _tapKey(tester, 'import-template-download');
    expect(find.byKey(const ValueKey('import-template-error')), findsOneWidget);
    expect(find.textContaining('تعذر الاتصال بالخادم'), findsOneWidget);

    repo.templateError = null;
    await _tapKey(tester, 'import-template-retry');
    expect(saver.saved, hasLength(2));
    expect(find.byKey(const ValueKey('import-template-error')), findsNothing);
  });

  testWidgets('upload shows progress, mapping edits save, validation is Arabic', (
    tester,
  ) async {
    final repo = FakeExcelRepository();
    final saver = FakeExcelFileSaver();
    final picker = FakeExcelFilePicker();
    await _pumpWizard(tester, repo, saver, picker);
    await _pickStudentsFlow(tester, picker);

    expect(find.text('students.xlsx'), findsOneWidget);

    final completer = Completer<ImportUploadResult>();
    void Function(int sent, int total)? progress;
    repo.onUploadImport = (entity, fileName, bytes, onProgress) {
      progress = onProgress;
      return completer.future;
    };

    final upload = find.byKey(const ValueKey('import-upload'));
    await tester.ensureVisible(upload);
    await tester.pumpAndSettle();
    await tester.tap(upload);
    await tester.pump();

    expect(repo.uploadCalls, 1);
    expect(repo.lastUploadEntity, 'students');
    expect(repo.lastUploadFileName, 'students.xlsx');
    expect(find.byKey(const ValueKey('import-upload-progress')), findsOneWidget);

    progress!(5, 10);
    await tester.pump();
    expect(find.textContaining('50%'), findsOneWidget);

    progress!(10, 10);
    await tester.pump();
    expect(find.textContaining('100%'), findsOneWidget);

    completer.complete(defaultUploadResult(importId: 7));
    await tester.pumpAndSettle();

    // Mapping card: columns, sample preview and suggested mapping.
    expect(find.byKey(const ValueKey('import-mapping-card')), findsOneWidget);
    expect(find.text('العمود: الاسم'), findsOneWidget);
    expect(find.text('العمود: سنة الميلاد'), findsOneWidget);
    expect(find.text('العمود: عمود غريب'), findsOneWidget);
    expect(find.textContaining('عيّنة: أحمد · سالم'), findsOneWidget);

    // Edit mapping: ignore yearOfBirth, map the unknown column.
    await _tapKey(tester, 'mapping-سنة الميلاد');
    await tester.tap(find.text('تجاهل (عدم الاستيراد)').last);
    await tester.pumpAndSettle();
    await _tapKey(tester, 'mapping-عمود غريب');
    await tester.tap(find.text('اسم الأب (fatherName)').last);
    await tester.pumpAndSettle();

    await _tapKey(tester, 'import-save-mapping');
    expect(repo.saveMappingCalls, 1);
    expect(repo.lastMappingImportId, 7);
    expect(repo.lastSavedMapping, {
      'الاسم': 'name',
      'سنة الميلاد': null,
      'عمود غريب': 'fatherName',
    });
    expect(find.text('تم حفظ المطابقة'), findsOneWidget);

    // Validate saves the mapping first, then shows cards/errors/samples.
    repo.validationResult = _validationWithUpdate;
    await _tapKey(tester, 'import-validate');
    expect(repo.saveMappingCalls, 2);
    expect(repo.lastSavedMapping, {
      'الاسم': 'name',
      'سنة الميلاد': null,
      'عمود غريب': 'fatherName',
    });
    expect(repo.validateCalls, 1);
    expect(find.byKey(const ValueKey('import-validation-card')), findsOneWidget);

    String countValue(String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key))).data ?? '';
    expect(countValue('validation-valid-value'), '4');
    expect(countValue('validation-new-value'), '3');
    expect(countValue('validation-update-value'), '1');
    expect(countValue('validation-errors-value'), '2');

    expect(find.text('صف 6'), findsOneWidget);
    expect(find.text('سنة الميلاد'), findsWidgets);
    expect(find.text('يجب أن يكون رقمًا صحيحًا'), findsOneWidget);
    expect(find.text('صف 8'), findsOneWidget);
    expect(find.text('حقل مطلوب'), findsOneWidget);
    expect(find.text('سجلات سيتم تحديثها (1)'), findsOneWidget);
    expect(find.text('أحمد محمد · صف 4'), findsOneWidget);
    expect(find.textContaining('الحقول المتغيرة: الاسم، ملاحظة'), findsOneWidget);
    expect(find.textContaining('سيتم تحديث سجل موجود'), findsOneWidget);
  });

  testWidgets('commit is blocked by the mandatory update-confirm dialog', (
    tester,
  ) async {
    final repo = FakeExcelRepository();
    final picker = FakeExcelFilePicker();
    var historyChanged = 0;
    await _pumpWizard(
      tester,
      repo,
      FakeExcelFileSaver(),
      picker,
      onHistoryChanged: () => historyChanged++,
    );
    await _validatedFlow(tester, repo, picker, _validationWithUpdate);

    repo.commitResult = const ImportCommitResult(
      imported: 1,
      created: 0,
      updated: 1,
      failed: 0,
      errorsFileAvailable: false,
    );

    // First attempt: dialog appears, commit not called.
    await _tapKey(tester, 'import-commit');
    expect(repo.commitCalls, 0);
    expect(find.byKey(const ValueKey('update-confirm-dialog')), findsOneWidget);
    expect(find.text('سيتم تحديث 1 سجلًا موجودًا'), findsOneWidget);
    expect(find.text('أحمد محمد · صف 4'), findsWidgets);
    expect(find.textContaining('الحقول المتغيرة: الاسم، ملاحظة'), findsWidgets);

    // Cancel → nothing happens.
    await tester.tap(find.byKey(const ValueKey('update-confirm-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('update-confirm-dialog')), findsNothing);
    expect(repo.commitCalls, 0);
    expect(historyChanged, 0);
    expect(find.byKey(const ValueKey('import-result-card')), findsNothing);

    // Confirm → commit called once with confirmUpdates: true.
    await _tapKey(tester, 'import-commit');
    expect(repo.commitCalls, 0);
    await tester.tap(find.byKey(const ValueKey('update-confirm-proceed')));
    await tester.pumpAndSettle();

    expect(repo.commitCalls, 1);
    expect(repo.commitConfirmCalls, [true]);
    expect(historyChanged, 1);
    expect(find.byKey(const ValueKey('update-confirm-dialog')), findsNothing);
    expect(find.byKey(const ValueKey('import-result-card')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('result-updated-value'))).data,
      '1',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('result-created-value'))).data,
      '0',
    );
    expect(find.byKey(const ValueKey('import-download-errors')), findsNothing);
    expect(find.byKey(const ValueKey('import-commit')), findsNothing);
  });

  testWidgets('no updates → commit without dialog, errors file downloads', (
    tester,
  ) async {
    final repo = FakeExcelRepository();
    final saver = FakeExcelFileSaver();
    final picker = FakeExcelFilePicker();
    var historyChanged = 0;
    await _pumpWizard(
      tester,
      repo,
      saver,
      picker,
      onHistoryChanged: () => historyChanged++,
    );
    await _validatedFlow(
      tester,
      repo,
      picker,
      const ImportValidation(
        valid: 2,
        toCreate: 2,
        toUpdate: 0,
        errors: [
          ImportRowError(row: 5, field: 'barcode', reason: 'required'),
        ],
      ),
    );

    repo.commitResult = const ImportCommitResult(
      imported: 2,
      created: 2,
      updated: 0,
      failed: 1,
      errorsFileAvailable: true,
    );
    repo.importErrorsBytes = Uint8List.fromList([7, 7, 7]);

    await _tapKey(tester, 'import-commit');
    expect(find.byKey(const ValueKey('update-confirm-dialog')), findsNothing);
    expect(repo.commitCalls, 1);
    expect(repo.commitConfirmCalls, [false]);
    expect(historyChanged, 1);

    expect(find.byKey(const ValueKey('import-result-card')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('result-created-value'))).data,
      '2',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('result-failed-value'))).data,
      '1',
    );
    expect(find.textContaining('تعذر استيراد 1 صفًا'), findsOneWidget);

    await _tapKey(tester, 'import-download-errors');
    expect(repo.importErrorsCalls, 1);
    expect(saver.saved.last.fileName, 'import-7-errors.xlsx');
    expect(saver.saved.last.bytes, repo.importErrorsBytes);

    await _tapKey(tester, 'import-new');
    expect(find.byKey(const ValueKey('import-result-card')), findsNothing);
    expect(find.byKey(const ValueKey('import-mapping-card')), findsNothing);
    expect(find.byKey(const ValueKey('import-picked-file')), findsNothing);
    expect(find.text('٢. قالب Excel والملف'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-pick-file')), findsOneWidget);
  });

  testWidgets('E29 commit error is shown in Arabic and can be retried', (
    tester,
  ) async {
    final repo = FakeExcelRepository();
    final picker = FakeExcelFilePicker();
    await _pumpWizard(tester, repo, FakeExcelFileSaver(), picker);
    await _validatedFlow(
      tester,
      repo,
      picker,
      const ImportValidation(valid: 1, toCreate: 1, toUpdate: 0),
    );

    repo.commitError = const ApiException(
      code: 'E29',
      statusCode: 422,
      messageAr: 'يتطلب هذا الاستيراد تأكيد تحديث السجلات الموجودة أولًا.',
    );
    await _tapKey(tester, 'import-commit');
    expect(repo.commitCalls, 1);
    expect(find.byKey(const ValueKey('import-commit-error')), findsOneWidget);
    expect(
      find.text('يتطلب هذا الاستيراد تأكيد تحديث السجلات الموجودة أولًا.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('import-result-card')), findsNothing);

    repo.commitError = null;
    repo.commitResult = const ImportCommitResult(
      imported: 1,
      created: 1,
      updated: 0,
      failed: 0,
      errorsFileAvailable: false,
    );
    await _tapKey(tester, 'import-commit-retry');
    expect(repo.commitCalls, 2);
    expect(find.byKey(const ValueKey('import-commit-error')), findsNothing);
    expect(find.byKey(const ValueKey('import-result-card')), findsOneWidget);
  });

  testWidgets('upload and validation failures show Arabic errors with retry', (
    tester,
  ) async {
    final repo = FakeExcelRepository();
    final picker = FakeExcelFilePicker();
    await _pumpWizard(tester, repo, FakeExcelFileSaver(), picker);
    await _pickStudentsFlow(tester, picker);

    repo.uploadError = const ApiException.network();
    await _tapKey(tester, 'import-upload');
    expect(find.byKey(const ValueKey('import-upload-error')), findsOneWidget);
    expect(find.textContaining('تعذر الاتصال بالخادم'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-mapping-card')), findsNothing);

    repo.uploadError = null;
    await _tapKey(tester, 'import-upload-retry');
    expect(find.byKey(const ValueKey('import-upload-error')), findsNothing);
    expect(find.byKey(const ValueKey('import-mapping-card')), findsOneWidget);

    repo.validateError = const ApiException.network();
    await _tapKey(tester, 'import-validate');
    expect(find.byKey(const ValueKey('import-validate-error')), findsOneWidget);
    expect(find.textContaining('تعذر الاتصال بالخادم'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-validation-card')), findsNothing);

    repo.validateError = null;
    repo.validationResult = const ImportValidation(
      valid: 1,
      toCreate: 1,
      toUpdate: 0,
    );
    await _tapKey(tester, 'import-validate-retry');
    expect(find.byKey(const ValueKey('import-validate-error')), findsNothing);
    expect(find.byKey(const ValueKey('import-validation-card')), findsOneWidget);
  });

  testWidgets('zero valid rows disables commit with an Arabic note', (
    tester,
  ) async {
    final repo = FakeExcelRepository();
    final picker = FakeExcelFilePicker();
    await _pumpWizard(tester, repo, FakeExcelFileSaver(), picker);
    await _validatedFlow(
      tester,
      repo,
      picker,
      const ImportValidation(
        valid: 0,
        toCreate: 0,
        toUpdate: 0,
        errors: [ImportRowError(row: 2, field: 'name', reason: 'required')],
      ),
    );
    expect(find.byKey(const ValueKey('validation-none-valid')), findsOneWidget);
    expect(find.text('زر الاستيراد معطّل لعدم وجود صفوف صالحة.'), findsOneWidget);

    await _tapKey(tester, 'import-commit');
    expect(repo.commitCalls, 0);
    expect(find.byKey(const ValueKey('update-confirm-dialog')), findsNothing);
  });
}
