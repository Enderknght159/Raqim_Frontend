import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/excel/domain/excel_access.dart';
import 'package:raqim/features/excel/domain/excel_labels.dart';
import 'package:raqim/features/excel/domain/excel_models.dart';

import 'support/fake_excel.dart';

void main() {
  group('ExcelEntity catalog', () {
    test('parses {entities:[...]} payloads with phase flags and reason', () {
      final list = ExcelEntity.listFromJson({
        'entities': [
          {
            'key': 'students',
            'labelAr': 'الطلاب',
            'supportsImport': true,
            'supportsExport': true,
            'phase': 1,
          },
          {
            'key': 'attendance',
            'labelAr': 'الحضور',
            'supportsImport': false,
            'supportsExport': false,
            'phase': 2,
            'reason': 'phase 2 - deferred',
          },
        ],
      });
      expect(list, hasLength(2));
      expect(list.first.labelAr, 'الطلاب');
      expect(list.first.supportsImport, isTrue);
      expect(list.first.isPhase2, isFalse);
      expect(list.last.supportsImport, isFalse);
      expect(list.last.supportsExport, isFalse);
      expect(list.last.isPhase2, isTrue);
      expect(excelEntityUnavailableNote(list.last), contains('المرحلة الثانية'));
      expect(list.last.labelAr, 'الحضور');
    });

    test('accepts snake_case fields and falls back to the key as label', () {
      final list = ExcelEntity.listFromJson({
        'entities': [
          {
            'key': 'mystery',
            'supports_import': true,
            'supports_export': false,
            'phase': 2,
          },
        ],
      });
      expect(list.single.labelAr, 'mystery');
      expect(list.single.supportsImport, isTrue);
      expect(list.single.supportsExport, isFalse);
      expect(ExcelEntity.listFromJson(const {}), isEmpty);
      expect(ExcelEntity.listFromJson(null), isEmpty);
    });
  });

  group('ExportJob mapping', () {
    test('parses the camelCase POST /exports payload', () {
      final job = ExportJob.fromJson({
        'exportId': 14,
        'status': 'ready',
        'fileName': 'students.xlsx',
        'downloadToken': 'abc',
        'expiresAt': '2099-01-01T10:00:00+00:00',
        'error': null,
      });
      expect(job.id, 14);
      expect(job.scope, ExportJob.scopeFull);
      expect(job.isReady, isTrue);
      expect(job.canDownload, isTrue);
      expect(job.fileName, 'students.xlsx');
      expect(job.downloadToken, 'abc');
      expect(job.isPending, isFalse);
    });

    test('parses a raw snake_case history row (ExportJob model)', () {
      final job = ExportJob.fromJson({
        'id': 9,
        'mosque_id': 3,
        'trigger': 'onDemand',
        'format': 'xlsx',
        'entity': 'students',
        'status': 'ready',
        'file_path': 'exports/3/9.xlsx',
        'file_name': 'students.xlsx',
        'download_token': 'raw-token',
        'error': null,
        'expires_at': '2099-05-05T12:00:00.000000Z',
        'created_at': '2026-12-20T09:00:00.000000Z',
        'updated_at': '2026-12-20T09:00:01.000000Z',
      });
      expect(job.id, 9);
      expect(job.scope, ExportJob.scopeEntity);
      expect(job.entity, 'students');
      expect(job.fileName, 'students.xlsx');
      expect(job.downloadToken, 'raw-token');
      expect(job.createdAt, isNotNull);
      expect(job.expiresAt!.year, 2099);
      expect(job.canDownload, isTrue);
      expect(job.trigger, 'onDemand');
    });

    test('raw full export row has no entity → scope full', () {
      final job = ExportJob.fromJson({
        'id': 2,
        'entity': null,
        'status': 'failed',
        'file_name': 'raqim-full-export.xlsx',
        'download_token': null,
        'error': 'boom',
        'created_at': '2026-12-20T09:00:00Z',
      });
      expect(job.isFull, isTrue);
      expect(job.isFailed, isTrue);
      expect(job.canDownload, isFalse);
      expect(job.error, 'boom');
    });

    test('canDownload requires ready + token + not expired', () {
      final expired = ExportJob.fromJson({
        'exportId': 3,
        'status': 'ready',
        'downloadToken': 't',
        'expiresAt': '2000-01-01T00:00:00Z',
      });
      expect(expired.isExpired, isTrue);
      expect(expired.canDownload, isFalse);

      final consumed = ExportJob.fromJson({
        'id': 4,
        'status': 'ready',
        'entity': 'teachers',
        'download_token': null,
      });
      expect(consumed.hasToken, isFalse);
      expect(consumed.canDownload, isFalse);

      final processing = ExportJob.fromJson({
        'exportId': 5,
        'status': 'processing',
        'downloadToken': null,
      });
      expect(processing.isPending, isTrue);
      expect(processing.isReady, isFalse);
    });
  });

  group('Import payloads', () {
    test('upload result parses columns, sample, suggestedMapping', () {
      final upload = ImportUploadResult.fromJson({
        'importId': 21,
        'columns': ['الاسم', 'سنة الميلاد', ''],
        'sample': [
          ['أحمد', 2012, null],
          ['سالم', true, 'x'],
        ],
        'suggestedMapping': {'الاسم': 'name', 'سنة الميلاد': 'yearOfBirth'},
        'templateVersion': 1,
      });
      expect(upload.importId, 21);
      expect(upload.columns, ['الاسم', 'سنة الميلاد', '']);
      expect(upload.sample[0], ['أحمد', '2012', '']);
      expect(upload.sample[1][1], 'نعم');
      expect(upload.suggestedMapping['الاسم'], 'name');
      expect(upload.samplePreview(0), 'أحمد · سالم');
      expect(upload.samplePreview(2), 'x');
    });

    test('validation parses cards, samples, errors and warnings', () {
      final validation = ImportValidation.fromJson({
        'valid': 10,
        'toCreate': 7,
        'toUpdate': 3,
        'updateSamples': [
          {
            'row': 4,
            'id': 12,
            'label': 'أحمد محمد',
            'changedFields': ['name', 'note'],
          },
        ],
        'errors': [
          {
            'row': 6,
            'field': 'yearOfBirth',
            'reason': 'must be integer',
            'reasonAr': 'سنة الميلاد يجب أن تكون رقمًا',
          },
          {'row': 7, 'field': 'name', 'reason': 'required'},
          {
            'row': 8,
            'field': 'active',
            'reason': 'must be boolean',
            'reasonAr': 'must be boolean',
          },
        ],
        'warnings': [
          {'row': 4, 'code': 'willUpdate', 'messageAr': 'سيتم تحديث سجل موجود'},
        ],
      });
      expect(validation.valid, 10);
      expect(validation.toCreate, 7);
      expect(validation.toUpdate, 3);
      expect(validation.needsUpdateConfirmation, isTrue);
      expect(validation.updateCount, 3);
      expect(validation.updateSamples.single.label, 'أحمد محمد');
      expect(validation.updateSamples.single.changedFieldsAr, 'الاسم، ملاحظة');
      expect(validation.errors, hasLength(3));
      expect(validation.errors[0].arabicReason, 'سنة الميلاد يجب أن تكون رقمًا');
      expect(validation.errors[1].arabicReason, 'حقل مطلوب');
      expect(validation.errors[2].arabicReason, 'قيمة غير صالحة');
      expect(validation.warnings.single.messageAr, 'سيتم تحديث سجل موجود');
      expect(excelFieldLabelAr('yearOfBirth'), 'سنة الميلاد');
      expect(excelFieldLabelAr('unknownField'), 'unknownField');
      expect(excelFieldLabelAr(null), 'عام');
    });

    test('validation without updates does not need confirmation', () {
      const validation = ImportValidation(valid: 2, toCreate: 2, toUpdate: 0);
      expect(validation.needsUpdateConfirmation, isFalse);

      const samplesOnly = ImportValidation(
        valid: 1,
        toCreate: 0,
        toUpdate: 0,
        updateSamples: [
          ImportUpdateSample(row: 2, id: 1, label: 'س', changedFields: []),
        ],
      );
      expect(samplesOnly.needsUpdateConfirmation, isTrue);
      expect(samplesOnly.updateCount, 1);
      expect(samplesOnly.updateSamples.single.changedFieldsAr, 'بدون تفاصيل');
    });

    test('commit result exposes errors-file availability', () {
      final ok = ImportCommitResult.fromJson({
        'imported': 5,
        'created': 4,
        'updated': 1,
        'failed': 0,
        'errorsFileAvailable': false,
      });
      expect(ok.hasErrorsFile, isFalse);
      expect(ok.updated, 1);

      final partial = ImportCommitResult.fromJson({
        'imported': 1,
        'created': 1,
        'updated': 0,
        'failed': 2,
        'errorsFileAvailable': true,
      });
      expect(partial.hasErrorsFile, isTrue);
    });

    test('raw ImportLog rows (snake_case) map tolerantly', () {
      final entry = ImportLogEntry.fromJson({
        'id': 33,
        'mosque_id': 1,
        'filename': 'students.xlsx',
        'mapped_rows': 12,
        'errors': 2,
        'status': 'imported',
        'user_id': 5,
        'timestamp': '2026-12-20T10:15:00.000000Z',
        'updated_at': '2026-12-20T10:16:00.000000Z',
      });
      expect(entry.id, 33);
      expect(entry.filename, 'students.xlsx');
      expect(entry.mappedRows, 12);
      expect(entry.errors, 2);
      expect(entry.userId, 5);
      expect(entry.status, ImportLogEntry.statusImported);
      expect(entry.canUndo, isTrue);
      expect(entry.timestamp, isNotNull);
      expect(importStatusAr(entry.status), 'تم الاستيراد');
      expect(importStatusAr('validated'), 'تم التحقق');
      expect(importStatusAr('failed'), 'فشل أو تم التراجع');

      final validated = ImportLogEntry.fromJson({
        'id': 34,
        'filename': 'f.xlsx',
        'mapped_rows': 0,
        'errors': 4,
        'status': 'validated',
      });
      expect(validated.canUndo, isFalse);
      expect(validated.timestamp, isNull);
    });

    test('ExcelPage parses paginator envelope with raw items', () {
      final page = ExcelPage.fromJson(
        {
          'count': 45,
          'next': 'https://api.test/api/v1/exports?page=2',
          'previous': null,
          'results': [
            {
              'id': 2,
              'entity': 'students',
              'status': 'ready',
              'file_name': 'students.xlsx',
              'download_token': 't2',
            },
            {
              'id': 1,
              'entity': null,
              'status': 'ready',
              'file_name': 'raqim-full-export.xlsx',
              'download_token': 't1',
            },
          ],
        },
        ExportJob.fromJson,
      );
      expect(page.count, 45);
      expect(page.hasMore, isTrue);
      expect(page.items.map((e) => e.id), [2, 1]);
      expect(page.items.first.entity, 'students');
      expect(page.items.last.isFull, isTrue);

      final empty = ExcelPage.fromJson(const {}, ExportJob.fromJson);
      expect(empty.items, isEmpty);
      expect(empty.hasMore, isFalse);
    });
  });

  group('labels and error messages', () {
    test('canonical fields exist for every phase-1 import entity', () {
      for (final entity in defaultExcelCatalog().where((e) => e.supportsImport)) {
        expect(
          excelCanonicalFieldsFor(entity.key),
          isNotEmpty,
          reason: entity.key,
        );
      }
      expect(excelCanonicalFieldsFor('students'), contains('barcode'));
      expect(excelCanonicalFieldsFor('unknown'), isEmpty);
    });

    test('excelErrorMessage prefers server Arabic and maps E29/E12/E16', () {
      expect(
        excelErrorMessage(
          const ApiException(code: 'E29', statusCode: 422),
        ),
        contains('تأكيد تحديث'),
      );
      expect(
        excelErrorMessage(
          const ApiException(
            code: 'E12',
            statusCode: 422,
            messageAr: 'لا يمكن التراجع لوجود بيانات مرتبطة.',
          ),
        ),
        'لا يمكن التراجع لوجود بيانات مرتبطة.',
      );
      expect(
        excelErrorMessage(const ApiException(code: 'E12', statusCode: 422)),
        contains('بيانات مرتبطة'),
      );
      expect(excelErrorMessage(const ApiException.network()), contains('الاتصال'));
      expect(excelErrorMessage(StateError('x')), contains('تعذر'));
      expect(excelErrorMessage(const ExcelPollTimeout()), contains('التصدير'));
    });

    test('export status labels are Arabic', () {
      expect(exportStatusAr('ready'), 'جاهز للتنزيل');
      expect(exportStatusAr('processing'), 'قيد المعالجة');
      expect(exportStatusAr('failed'), 'فشل التصدير');
      expect(exportStatusAr('expired'), 'منتهي الصلاحية');
    });
  });

  group('excel access rule', () {
    UserProfile profile({
      AppRole role = AppRole.supervisor,
      List<String> abilities = const [],
    }) => UserProfile(
      id: 1,
      name: 'مستخدم',
      role: role,
      specialAbilities: abilities,
    );

    test('admin always; others only with excelImportExport', () {
      expect(profileCanAccessExcel(profile(role: AppRole.admin)), isTrue);
      expect(
        profileCanAccessExcel(profile(abilities: ['excelImportExport'])),
        isTrue,
      );
      expect(profileCanAccessExcel(profile(abilities: ['kiosk'])), isFalse);
      expect(profileCanAccessExcel(profile()), isFalse);
      expect(
        profileCanAccessExcel(
          profile(role: AppRole.teacher, abilities: ['excelImportExport']),
        ),
        isTrue,
      );
    });
  });
}
