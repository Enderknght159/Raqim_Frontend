import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_grow.dart';
import '../../../../core/widgets/section_header.dart';
import '../../data/excel_file_io.dart';
import '../../data/excel_repository.dart';
import '../../domain/excel_labels.dart';
import '../../domain/excel_models.dart';
import 'excel_common.dart';
import 'excel_entity_picker.dart';

/// Import wizard: entity → template → pick xlsx → upload → mapping →
/// validate → mandatory update confirmation → commit → result/errors file.
class ExcelImportWizard extends StatefulWidget {
  const ExcelImportWizard({
    super.key,
    required this.repository,
    required this.saver,
    required this.picker,
    required this.entities,
    this.onHistoryChanged,
  });

  final ExcelRepository repository;
  final ExcelFileSaver saver;
  final ExcelFilePicker picker;
  final List<ExcelEntity> entities;
  final VoidCallback? onHistoryChanged;

  @override
  State<ExcelImportWizard> createState() => _ExcelImportWizardState();
}

class _ExcelImportWizardState extends State<ExcelImportWizard> {
  ExcelEntity? _entity;

  PickedExcelFile? _picked;
  String? _fileError;
  bool _picking = false;

  bool _templateBusy = false;
  String? _templateError;

  bool _uploading = false;
  double? _uploadProgress;
  String? _uploadError;
  ImportUploadResult? _upload;

  Map<String, String?> _mapping = {};
  bool _mappingSaved = false;
  bool _savingMapping = false;
  String? _mappingError;

  ImportValidation? _validation;
  bool _validating = false;
  String? _validateError;

  bool _committing = false;
  String? _commitError;
  ImportCommitResult? _commitResult;

  bool _downloadingErrors = false;
  String? _downloadErrorsError;

  bool get _busy => _uploading || _savingMapping || _validating || _committing;

  int get _currentStep {
    if (_commitResult != null) return 5;
    if (_validation != null) return 4;
    if (_upload != null) return 3;
    if (_picked != null || _uploading || _uploadError != null) return 2;
    return 1;
  }

  void _clearFileState() {
    _picked = null;
    _fileError = null;
    _picking = false;
    _templateError = null;
    _uploading = false;
    _uploadProgress = null;
    _uploadError = null;
    _upload = null;
    _mapping = {};
    _mappingSaved = false;
    _savingMapping = false;
    _mappingError = null;
    _validation = null;
    _validating = false;
    _validateError = null;
    _committing = false;
    _commitError = null;
    _commitResult = null;
    _downloadingErrors = false;
    _downloadErrorsError = null;
  }

  void _selectEntity(ExcelEntity entity) {
    if (!entity.supportsImport || _busy || _picking || _templateBusy) return;
    if (_entity?.key == entity.key && _upload == null && _picked == null) {
      return;
    }
    setState(() {
      _entity = entity;
      _clearFileState();
    });
  }

  Future<void> _downloadTemplate() async {
    final entity = _entity;
    if (entity == null || _templateBusy) return;
    setState(() {
      _templateBusy = true;
      _templateError = null;
    });
    try {
      final bytes = await widget.repository.importTemplate(entity.key);
      final fileName = 'template-${entity.key}.xlsx';
      await widget.saver.save(fileName: fileName, bytes: bytes);
      if (!mounted) return;
      setState(() => _templateBusy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('تم تنزيل القالب: $fileName')));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _templateBusy = false;
        _templateError = excelErrorMessage(error);
      });
    }
  }

  Future<void> _pickFile() async {
    if (_picking || _uploading) return;
    setState(() {
      _picking = true;
      _fileError = null;
    });
    try {
      final picked = await widget.picker.pick();
      if (!mounted) return;
      if (picked == null) {
        setState(() => _picking = false);
        return;
      }
      if (!isXlsxFileName(picked.name)) {
        setState(() {
          _picking = false;
          _picked = null;
          _fileError = 'صيغة الملف غير مدعومة. اختر ملف Excel بصيغة xlsx فقط.';
          _upload = null;
          _uploadError = null;
          _uploadProgress = null;
          _mapping = {};
          _mappingSaved = false;
          _mappingError = null;
          _validation = null;
          _validateError = null;
          _commitError = null;
          _commitResult = null;
          _downloadingErrors = false;
          _downloadErrorsError = null;
        });
        return;
      }
      setState(() {
        _picking = false;
        _picked = picked;
        _fileError = null;
        _upload = null;
        _uploadError = null;
        _uploadProgress = null;
        _mapping = {};
        _mappingSaved = false;
        _mappingError = null;
        _validation = null;
        _validateError = null;
        _commitError = null;
        _commitResult = null;
        _downloadingErrors = false;
        _downloadErrorsError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _picking = false;
        _fileError = error is ExcelFilePickException
            ? error.message
            : 'تعذر فتح نافذة اختيار الملف. حاول مرة أخرى.';
      });
    }
  }

  Future<void> _uploadFile() async {
    final entity = _entity;
    final picked = _picked;
    if (entity == null || picked == null || _uploading) return;
    setState(() {
      _uploading = true;
      _uploadProgress = 0;
      _uploadError = null;
      _validation = null;
      _validateError = null;
      _commitError = null;
      _commitResult = null;
      _mappingError = null;
      _downloadErrorsError = null;
    });
    try {
      final result = await widget.repository.uploadImport(
        entity: entity.key,
        fileName: picked.name,
        bytes: picked.bytes,
        onProgress: (sent, total) {
          if (!mounted) return;
          setState(() {
            _uploadProgress = total > 0 ? (sent / total).clamp(0.0, 1.0) : null;
          });
        },
      );
      if (!mounted) return;
      final mapping = <String, String?>{};
      for (final column in result.columns) {
        final suggested = result.suggestedMapping[column];
        mapping[column] = (suggested == null || suggested.trim().isEmpty)
            ? null
            : suggested;
      }
      setState(() {
        _uploading = false;
        _uploadProgress = null;
        _upload = result;
        _mapping = mapping;
        _mappingSaved = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _uploadProgress = null;
        _uploadError = excelErrorMessage(error);
      });
    }
  }

  Future<bool> _saveMapping() async {
    final upload = _upload;
    if (upload == null || _savingMapping) return false;
    setState(() {
      _savingMapping = true;
      _mappingError = null;
    });
    try {
      final saved = await widget.repository.saveMapping(
        upload.importId,
        Map<String, String?>.from(_mapping),
      );
      if (!mounted) return false;
      setState(() {
        _savingMapping = false;
        _mappingSaved = true;
        _mapping = {
          for (final column in upload.columns)
            column: saved.containsKey(column)
                ? saved[column]
                : _mapping[column],
        };
      });
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() {
        _savingMapping = false;
        _mappingError = excelErrorMessage(error);
      });
      return false;
    }
  }

  Future<void> _validate() async {
    final upload = _upload;
    if (upload == null || _validating || _savingMapping || _committing) return;
    setState(() {
      _validating = true;
      _validateError = null;
      _commitError = null;
      _mappingError = null;
    });
    try {
      final saved = await widget.repository.saveMapping(
        upload.importId,
        Map<String, String?>.from(_mapping),
      );
      if (!mounted) return;
      _mapping = {
        for (final column in upload.columns)
          column: saved.containsKey(column) ? saved[column] : _mapping[column],
      };
      _mappingSaved = true;
      final result = await widget.repository.validateImport(upload.importId);
      if (!mounted) return;
      setState(() {
        _validating = false;
        _validation = result;
        _commitResult = null;
        _commitError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _validating = false;
        _validateError = excelErrorMessage(error);
      });
    }
  }

  Future<void> _onCommitPressed() async {
    final validation = _validation;
    if (validation == null || _committing) return;
    var confirmUpdates = false;
    if (validation.needsUpdateConfirmation) {
      final confirmed = await showRaqimDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) =>
            _UpdateConfirmDialog(validation: validation),
      );
      if (confirmed != true || !mounted) return;
      confirmUpdates = true;
    }
    await _commit(confirmUpdates: confirmUpdates);
  }

  Future<void> _commit({required bool confirmUpdates}) async {
    final upload = _upload;
    if (upload == null || _committing) return;
    setState(() {
      _committing = true;
      _commitError = null;
      _downloadErrorsError = null;
    });
    try {
      final result = await widget.repository.commitImport(
        upload.importId,
        confirmUpdates: confirmUpdates,
      );
      if (!mounted) return;
      setState(() {
        _committing = false;
        _commitResult = result;
      });
      widget.onHistoryChanged?.call();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _committing = false;
        _commitError = excelErrorMessage(error);
      });
    }
  }

  Future<void> _downloadErrors() async {
    final upload = _upload;
    if (upload == null || _downloadingErrors) return;
    setState(() {
      _downloadingErrors = true;
      _downloadErrorsError = null;
    });
    try {
      final bytes = await widget.repository.importErrors(upload.importId);
      final fileName = 'import-${upload.importId}-errors.xlsx';
      await widget.saver.save(fileName: fileName, bytes: bytes);
      if (!mounted) return;
      setState(() => _downloadingErrors = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تنزيل ملف الأخطاء: $fileName')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloadingErrors = false;
        _downloadErrorsError = excelErrorMessage(error);
      });
    }
  }

  void _startOver() {
    if (_committing) return;
    setState(_clearFileState);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ImportStepBar(current: _currentStep),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(
                icon: Icons.category_outlined,
                title: '١. اختر الكيان',
              ),
              const SizedBox(height: 6),
              Text(
                'اختر نوع البيانات التي تريد استيرادها من ملف Excel.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: tokens.textSecondary),
              ),
              const SizedBox(height: 10),
              ExcelEntityPicker(
                entities: widget.entities,
                mode: ExcelEntityPickerMode.import,
                selectedKey: _entity?.key,
                onSelected: _selectEntity,
                keyPrefix: 'import',
              ),
            ],
          ),
        ),
        if (_entity != null) ...[
          const SizedBox(height: 12),
          _buildFileCard(context, tokens),
        ],
        if (_upload != null && _commitResult == null) ...[
          const SizedBox(height: 12),
          _buildMappingCard(context, tokens),
        ],
        if (_validation != null) ...[
          const SizedBox(height: 12),
          _buildValidationCard(context, tokens),
        ],
        if (_commitResult != null && _upload != null) ...[
          const SizedBox(height: 12),
          _buildResultCard(context, tokens),
        ],
      ],
    );
  }

  Widget _buildFileCard(BuildContext context, AppTokens tokens) {
    final picked = _picked;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            icon: Icons.upload_file_outlined,
            title: '٢. قالب Excel والملف',
          ),
          const SizedBox(height: 6),
          Text(
            'نزّل قالب الكيان واملأه ثمّ ارفعه بصيغة xlsx.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: tokens.textSecondary),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AppButton(
                key: const ValueKey('import-template-download'),
                label: _templateBusy ? 'جارٍ تنزيل القالب…' : 'تنزيل القالب',
                variant: AppButtonVariant.secondary,
                icon: Icons.file_download_outlined,
                expand: false,
                loading: _templateBusy,
                onPressed: _templateBusy || _uploading
                    ? null
                    : _downloadTemplate,
              ),
              AppButton(
                key: const ValueKey('import-pick-file'),
                label: picked == null ? 'اختيار ملف xlsx' : 'تغيير الملف',
                variant: AppButtonVariant.secondary,
                icon: Icons.folder_open_outlined,
                expand: false,
                loading: _picking,
                onPressed: _picking || _uploading ? null : _pickFile,
              ),
            ],
          ),
          if (_templateError != null) ...[
            const SizedBox(height: 10),
            ExcelInlineError(
              key: const ValueKey('import-template-error'),
              message: _templateError!,
              retryKey: const ValueKey('import-template-retry'),
              onRetry: _templateBusy ? null : _downloadTemplate,
            ),
          ],
          if (picked != null) ...[
            const SizedBox(height: 12),
            AppCard(
              key: const ValueKey('import-picked-file'),
              color: tokens.surfaceSubtle,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.insert_drive_file_outlined,
                    size: 20,
                    color: tokens.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      picked.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(picked.bytes.lengthInBytes / 1024).toStringAsFixed(1)} ك.ب',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                ],
              ),
            ),
          ],
          if (_fileError != null) ...[
            const SizedBox(height: 10),
            ExcelInlineError(
              key: const ValueKey('import-file-error'),
              message: _fileError!,
              retryKey: const ValueKey('import-file-retry'),
              retryLabel: 'اختيار ملف آخر',
              onRetry: _picking || _uploading ? null : _pickFile,
            ),
          ],
          if (picked != null && _upload == null && _fileError == null) ...[
            const SizedBox(height: 12),
            AppButton(
              key: const ValueKey('import-upload'),
              label: _uploading ? 'جارٍ رفع الملف…' : 'رفع الملف',
              icon: Icons.cloud_upload_outlined,
              loading: _uploading,
              onPressed: _uploading ? null : _uploadFile,
            ),
          ],
          if (_uploading) ...[
            const SizedBox(height: 10),
            ExcelProgressLine(
              key: const ValueKey('import-upload-progress'),
              value: _uploadProgress,
              label: _uploadProgress == null
                  ? 'جارٍ رفع الملف…'
                  : 'جارٍ رفع الملف… ${(_uploadProgress! * 100).round()}%',
            ),
          ],
          if (_uploadError != null) ...[
            const SizedBox(height: 10),
            ExcelInlineError(
              key: const ValueKey('import-upload-error'),
              message: _uploadError!,
              retryKey: const ValueKey('import-upload-retry'),
              onRetry: _uploading ? null : _uploadFile,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMappingRow(
    BuildContext context,
    String heading,
    int index,
    ImportUploadResult upload,
    List<String> fields,
  ) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final preview = upload.samplePreview(index);
    final current = _mapping[heading] ?? '';
    final options = [
      ...fields,
      if (current.isNotEmpty && !fields.contains(current)) current,
    ];
    final locked = _uploading || _savingMapping || _validating || _committing;
    return Padding(
      key: ValueKey('mapping-row-$heading'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'العمود: $heading',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (preview.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'عيّنة: $preview',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              ),
            ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            key: ValueKey('mapping-$heading'),
            initialValue: options.contains(current) ? current : '',
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'الحقل المقابل',
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: [
              const DropdownMenuItem<String>(
                value: '',
                child: Text('تجاهل (عدم الاستيراد)'),
              ),
              for (final field in options)
                DropdownMenuItem<String>(
                  value: field,
                  child: Text('${excelFieldLabelAr(field)} ($field)'),
                ),
            ],
            onChanged: locked
                ? null
                : (value) {
                    setState(() {
                      final next = value ?? '';
                      _mapping[heading] = next.isEmpty ? null : next;
                      _mappingSaved = false;
                      _mappingError = null;
                    });
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildMappingCard(BuildContext context, AppTokens tokens) {
    final upload = _upload!;
    final fields = excelCanonicalFieldsFor(_entity?.key ?? '');
    return AppCard(
      key: const ValueKey('import-mapping-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            icon: Icons.view_column_outlined,
            title: '٣. مطابقة الأعمدة',
          ),
          const SizedBox(height: 6),
          Text(
            'طابق كل عمود في الملف مع الحقل المناسب. اختر «تجاهل» لعدم استيراد العمود.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: tokens.textSecondary),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < upload.columns.length; i++)
            _buildMappingRow(context, upload.columns[i], i, upload, fields),
          if (_mappingError != null) ...[
            ExcelInlineError(
              key: const ValueKey('import-mapping-error'),
              message: _mappingError!,
              retryKey: const ValueKey('import-mapping-retry'),
              onRetry: (_savingMapping || _validating) ? null : _saveMapping,
            ),
            const SizedBox(height: 10),
          ],
          if (_mappingSaved)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(Icons.check_circle, size: 16, color: tokens.rewardText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'تم حفظ المطابقة',
                      key: const ValueKey('import-mapping-saved'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.rewardText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AppButton(
                key: const ValueKey('import-save-mapping'),
                label: _savingMapping ? 'جارٍ الحفظ…' : 'حفظ المطابقة',
                variant: AppButtonVariant.secondary,
                icon: Icons.save_outlined,
                expand: false,
                loading: _savingMapping,
                onPressed: (_savingMapping || _validating || _committing)
                    ? null
                    : _saveMapping,
              ),
              AppButton(
                key: const ValueKey('import-validate'),
                label: _validating ? 'جارٍ التحقق…' : 'تحقق من البيانات',
                icon: Icons.fact_check_outlined,
                expand: false,
                loading: _validating,
                onPressed: (_validating || _savingMapping || _committing)
                    ? null
                    : _validate,
              ),
            ],
          ),
          if (_validateError != null) ...[
            const SizedBox(height: 10),
            ExcelInlineError(
              key: const ValueKey('import-validate-error'),
              message: _validateError!,
              retryKey: const ValueKey('import-validate-retry'),
              onRetry: _validating ? null : _validate,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildValidationCard(BuildContext context, AppTokens tokens) {
    final validation = _validation!;
    final canCommit =
        !_committing &&
        !_validating &&
        !_uploading &&
        !_savingMapping &&
        validation.valid > 0 &&
        _commitResult == null;
    return RaqimFadePop(
      key: ValueKey(
        'import-validation-pop-${validation.valid}-${validation.toUpdate}-'
        '${validation.errors.length}',
      ),
      child: AppCard(
        key: const ValueKey('import-validation-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              icon: Icons.fact_check_outlined,
              title: '٤. نتيجة التحقق',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ExcelCountCard(
                  key: const ValueKey('validation-valid'),
                  label: 'صفوف صالحة',
                  value: validation.valid,
                  icon: Icons.check_circle_outline,
                  tone: ExcelTone.success,
                  valueKey: const ValueKey('validation-valid-value'),
                ),
                ExcelCountCard(
                  key: const ValueKey('validation-new'),
                  label: 'سجلات جديدة',
                  value: validation.toCreate,
                  icon: Icons.add_circle_outline,
                  tone: ExcelTone.info,
                  valueKey: const ValueKey('validation-new-value'),
                ),
                ExcelCountCard(
                  key: const ValueKey('validation-update'),
                  label: 'سجلات للتحديث',
                  value: validation.toUpdate,
                  icon: Icons.sync_outlined,
                  tone: ExcelTone.warning,
                  valueKey: const ValueKey('validation-update-value'),
                ),
                ExcelCountCard(
                  key: const ValueKey('validation-errors'),
                  label: 'أخطاء',
                  value: validation.errors.length,
                  icon: Icons.error_outline,
                  tone: ExcelTone.danger,
                  valueKey: const ValueKey('validation-errors-value'),
                ),
              ],
            ),
            if (validation.valid == 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'لا توجد صفوف صالحة للاستيراد. صحّح الأخطاء ثم ارفع ملفًا جديدًا.',
                  key: const ValueKey('validation-none-valid'),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.dangerText),
                ),
              ),
            if (validation.errors.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'أخطاء الصفوف (${validation.errors.length})',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < validation.errors.length; i++)
                _ErrorRow(index: i, error: validation.errors[i]),
            ],
            if (validation.updateSamples.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'سجلات سيتم تحديثها (${validation.updateCount})',
                key: const ValueKey('validation-update-samples-title'),
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'راجعها قبل المتابعة؛ سيُطلب منك تأكيد التحديث قبل تنفيذ الاستيراد.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              ),
              const SizedBox(height: 6),
              for (final sample in validation.updateSamples)
                _UpdateSampleRow(sample: sample),
            ],
            if (validation.warnings.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'ملاحظات (${validation.warnings.length})',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Column(
                key: const ValueKey('validation-warnings'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final warning in validation.warnings)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: tokens.textMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'صف ${warning.row}: ${warning.messageAr}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: tokens.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            if (_commitError != null) ...[
              const SizedBox(height: 12),
              ExcelInlineError(
                key: const ValueKey('import-commit-error'),
                message: _commitError!,
                retryKey: const ValueKey('import-commit-retry'),
                onRetry: (_committing || validation.valid == 0)
                    ? null
                    : _onCommitPressed,
              ),
            ],
            if (_commitResult == null) ...[
              const SizedBox(height: 14),
              AppButton(
                key: const ValueKey('import-commit'),
                label: _committing ? 'جارٍ الاستيراد…' : 'استيراد البيانات',
                icon: Icons.cloud_upload_outlined,
                loading: _committing,
                onPressed: canCommit ? _onCommitPressed : null,
              ),
              if (validation.valid == 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'زر الاستيراد معطّل لعدم وجود صفوف صالحة.',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(BuildContext context, AppTokens tokens) {
    final result = _commitResult!;
    final upload = _upload!;
    return RaqimFadePop(
      key: ValueKey(
        'import-result-pop-${result.imported}-${result.created}-'
        '${result.updated}-${result.failed}',
      ),
      child: AppCard(
        key: const ValueKey('import-result-card'),
        color: tokens.surfaceSubtle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              icon: Icons.task_alt,
              title: '٥. نتيجة الاستيراد',
            ),
            const SizedBox(height: 10),
            Text(
              result.failed > 0
                  ? 'تمت عملية الاستيراد مع وجود صفوف متعذرة.'
                  : 'تم استيراد البيانات بنجاح.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ExcelCountCard(
                  key: const ValueKey('result-imported'),
                  label: 'إجمالي المستورد',
                  value: result.imported,
                  icon: Icons.check_circle_outline,
                  tone: ExcelTone.success,
                  valueKey: const ValueKey('result-imported-value'),
                ),
                ExcelCountCard(
                  key: const ValueKey('result-created'),
                  label: 'سجلات جديدة',
                  value: result.created,
                  icon: Icons.add_circle_outline,
                  tone: ExcelTone.info,
                  valueKey: const ValueKey('result-created-value'),
                ),
                ExcelCountCard(
                  key: const ValueKey('result-updated'),
                  label: 'سجلات محدّثة',
                  value: result.updated,
                  icon: Icons.sync_outlined,
                  tone: ExcelTone.warning,
                  valueKey: const ValueKey('result-updated-value'),
                ),
                ExcelCountCard(
                  key: const ValueKey('result-failed'),
                  label: 'صفوف فاشلة',
                  value: result.failed,
                  icon: Icons.error_outline,
                  tone: result.failed > 0
                      ? ExcelTone.danger
                      : ExcelTone.neutral,
                  valueKey: const ValueKey('result-failed-value'),
                ),
              ],
            ),
            if (result.failed > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'تعذر استيراد ${result.failed} صفًا. نزّل ملف الأخطاء لمعرفة التفاصيل.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.dangerText),
                ),
              ),
            if (_downloadErrorsError != null) ...[
              const SizedBox(height: 10),
              ExcelInlineError(
                key: const ValueKey('import-errors-download-error'),
                message: _downloadErrorsError!,
                retryKey: const ValueKey('import-errors-download-retry'),
                onRetry: _downloadingErrors ? null : _downloadErrors,
              ),
            ],
            if (result.hasErrorsFile) ...[
              const SizedBox(height: 12),
              AppButton(
                key: const ValueKey('import-download-errors'),
                label: _downloadingErrors
                    ? 'جارٍ تنزيل ملف الأخطاء…'
                    : 'تنزيل ملف الأخطاء',
                variant: AppButtonVariant.secondary,
                icon: Icons.download_outlined,
                loading: _downloadingErrors,
                onPressed: _downloadingErrors ? null : _downloadErrors,
              ),
            ],
            const SizedBox(height: 12),
            AppButton(
              key: const ValueKey('import-new'),
              label: 'استيراد ملف آخر',
              variant: AppButtonVariant.secondary,
              icon: Icons.restart_alt,
              onPressed: _committing ? null : _startOver,
            ),
            const SizedBox(height: 4),
            Text(
              'رقم عملية الاستيراد: #${upload.importId}',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mandatory confirmation shown whenever valid rows would update existing
/// records. Commit is only called after the user taps «متابعة الاستيراد».
class _UpdateConfirmDialog extends StatelessWidget {
  const _UpdateConfirmDialog({required this.validation});

  final ImportValidation validation;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final samples = validation.updateSamples;
    return AlertDialog(
      key: const ValueKey('update-confirm-dialog'),
      title: const Text('تأكيد تحديث سجلات موجودة'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: tokens.accentMatnText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'سيتم تحديث ${validation.updateCount} سجلًا موجودًا',
                    key: const ValueKey('update-confirm-count'),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'سيتم استبدال بيانات السجلات الموجودة بالقيم الجديدة من الملف. راجع العيّنة ثم أكّد المتابعة.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
            ),
            const SizedBox(height: 10),
            if (samples.isEmpty)
              Text(
                'سيتم تحديث سجلات موجودة مسبقًا في قاعدة البيانات.',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              for (final sample in samples)
                Padding(
                  key: ValueKey(
                    'update-confirm-sample-${sample.row}-${sample.id ?? 0}',
                  ),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: ShapeDecoration(
                      color: tokens.surfaceSubtle,
                      shape: RaqimRadii.squircle(RaqimRadii.r2),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${sample.label} · صف ${sample.row}',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'الحقول المتغيرة: ${sample.changedFieldsAr}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: tokens.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('update-confirm-cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        TextButton(
          key: const ValueKey('update-confirm-proceed'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('متابعة الاستيراد'),
        ),
      ],
    );
  }
}

class _ErrorRow extends StatelessWidget {
  const _ErrorRow({required this.index, required this.error});

  final int index;
  final ImportRowError error;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Container(
      key: ValueKey('error-row-$index'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: tokens.borderStructural),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcelStatusBadge(
            icon: Icons.table_rows_outlined,
            label: 'صف ${error.row}',
            tone: ExcelTone.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  excelFieldLabelAr(error.field),
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  error.arabicReason,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.dangerText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UpdateSampleRow extends StatelessWidget {
  const _UpdateSampleRow({required this.sample});

  final ImportUpdateSample sample;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      key: ValueKey('update-sample-${sample.row}-${sample.id ?? 0}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.sync_outlined,
              size: 16,
              color: tokens.accentMatnText,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${sample.label} · صف ${sample.row}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  'الحقول المتغيرة: ${sample.changedFieldsAr}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Prototype import header: `الخطوة N من 5 · <name>` + 5 progress dots
/// (`.wizard-dots`: done = green, current = teal, upcoming = line).
class _ImportStepBar extends StatelessWidget {
  const _ImportStepBar({required this.current});

  final int current;

  static const _steps = [
    'الكيان',
    'القالب والملف',
    'مطابقة الأعمدة',
    'التحقق',
    'النتيجة',
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final step = current.clamp(1, _steps.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'الخطوة $step من 5 · ${_steps[step - 1]}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: tokens.textPrimary,
                ).copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$step/5',
              textDirection: TextDirection.ltr,
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: tokens.info,
              ).copyWith(fontFeatures: RaqimType.tabularFigures),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          key: const ValueKey('import-step-dots'),
          children: [
            for (var i = 0; i < _steps.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: RaqimGrow(
                  index: i,
                  child: Container(
                    key: ValueKey('wizard-step-${i + 1}'),
                    height: 6,
                    decoration: ShapeDecoration(
                      color: i + 1 < step
                          ? tokens.brand
                          : (i + 1 == step
                                ? tokens.info
                                : tokens.borderStructural),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
