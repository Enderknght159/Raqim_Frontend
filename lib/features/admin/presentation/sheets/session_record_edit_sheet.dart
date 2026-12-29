import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/rating_bar.dart';
import '../../../student/domain/models/student_models.dart';
import '../../../student/domain/transaction_type_style.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import '../widgets/session_record_actions.dart';

/// Opens the edit sheet for one session record (memorization / recitation /
/// matn / transaction), prefilled from `record.editable`. Returns true when
/// the PATCH succeeded.
Future<bool> showSessionRecordEditSheet(
  BuildContext context, {
  required AdminSessionRecord record,
}) async {
  final saved = await showAppSheet<bool>(
    context: context,
    maxWidth: 560,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _SessionRecordEditSheet(record: record),
  );
  return saved == true;
}

class _SessionRecordEditSheet extends StatefulWidget {
  const _SessionRecordEditSheet({required this.record});

  final AdminSessionRecord record;

  @override
  State<_SessionRecordEditSheet> createState() =>
      _SessionRecordEditSheetState();
}

class _SessionRecordEditSheetState extends State<_SessionRecordEditSheet> {
  late int _rating;
  late DateTime _date;
  late TransactionType _txType;
  late final TextEditingController _note;
  late final TextEditingController _lastVerse;
  late final TextEditingController _points;
  late final TextEditingController _description;
  bool _saving = false;
  String? _error;

  AdminSessionRecord get _record => widget.record;

  @override
  void initState() {
    super.initState();
    final editable = _record.editable;
    _rating = (editable?.rating ?? 3).clamp(1, 3);
    _date =
        editable?.date ??
        DateTime(_record.when.year, _record.when.month, _record.when.day);
    _txType =
        editable?.transactionType ??
        _record.transactionType ??
        TransactionType.reward;
    _note = TextEditingController(text: editable?.note ?? '');
    _lastVerse = TextEditingController(
      text: '${editable?.lastVerse ?? _legacyVerse() ?? 1}',
    );
    _points = TextEditingController(
      text: '${editable?.pointsValue ?? _record.pointsValue ?? ''}',
    );
    _description = TextEditingController(text: editable?.description ?? '');
  }

  int? _legacyVerse() {
    final parts = _record.title.split('—');
    final source = parts.length > 1 ? parts.sublist(1).join('—') : _record.title;
    final match = RegExp(r'\d+').firstMatch(source);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  @override
  void dispose() {
    _note.dispose();
    _lastVerse.dispose();
    _points.dispose();
    _description.dispose();
    super.dispose();
  }

  static String _ymd(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    final kind = _record.kind;
    final id = _record.id;
    if (id == null) {
      setState(() => _error = 'تعذر تحديد السجل المطلوب تعديله');
      return;
    }
    String? validation;
    int? lastVerse;
    int? points;
    if (kind == 'matn') {
      lastVerse = int.tryParse(_lastVerse.text.trim());
      if (lastVerse == null || lastVerse < 1) {
        validation = 'رقم البيت يجب أن يكون 1 أو أكثر';
      }
    }
    if (kind == 'transaction') {
      final raw = _points.text.trim();
      points = int.tryParse(raw);
      if (points == null) {
        validation = raw.isEmpty
            ? 'أدخل قيمة النقاط'
            : 'قيمة النقاط يجب أن تكون عددًا صحيحًا';
      }
    }
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    final repo = AdminRepositoryScope.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      switch (kind) {
        case 'memorization':
          await repo.updateMemorization(
            id,
            rating: _rating,
            note: _note.text.trim(),
            date: _date,
          );
        case 'recitation':
          await repo.updateRecitation(
            id,
            note: _note.text.trim(),
            date: _date,
          );
        case 'matn':
          await repo.updateMatnRecitation(id, lastVerse: lastVerse);
        case 'transaction':
          await repo.updateTransaction(
            id,
            type: _txType.value,
            pointsValue: points,
            description: _description.text.trim(),
            date: _date,
          );
        default:
          throw StateError('read-only record kind');
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = sessionRecordErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final kind = _record.kind;
    final student = _record.studentName.trim();
    return Padding(
      padding: EdgeInsets.only(left: 20, right: 20, bottom: 28 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تعديل سجل ${sessionRecordKindNoun(kind)}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (student.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                student,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              ),
            ],
            const SizedBox(height: 16),
            ..._fields(context, tokens),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: ShapeDecoration(
                  color: AppColors.dangerTint,
                  shape: RaqimRadii.squircle(
                    RaqimRadii.r2,
                    side: BorderSide(color: tokens.danger),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 18,
                      color: tokens.dangerText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        key: const ValueKey('record-edit-error'),
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(
                              color: tokens.dangerText,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            AppButton(
              key: const ValueKey('record-edit-save'),
              label: _saving ? 'جارٍ الحفظ…' : 'حفظ التعديل',
              icon: Icons.check,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
            const SizedBox(height: 6),
            TextButton(
              key: const ValueKey('record-edit-cancel'),
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _fields(BuildContext context, AppTokens tokens) {
    switch (_record.kind) {
      case 'memorization':
        return [
          Text(
            'التقييم',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
          ),
          const SizedBox(height: 6),
          RatingBar(
            levels: kMemorizationRatingLevels,
            value: _rating,
            onChanged: (v) => setState(() => _rating = v),
          ),
          const SizedBox(height: 12),
          _noteField(),
          const SizedBox(height: 12),
          _dateTile(context),
        ];
      case 'recitation':
        return [_noteField(), const SizedBox(height: 12), _dateTile(context)];
      case 'matn':
        return [
          TextField(
            key: const ValueKey('record-lastverse-field'),
            controller: _lastVerse,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'آخر بيت'),
          ),
        ];
      case 'transaction':
        return [
          DropdownButtonFormField<TransactionType>(
            key: const ValueKey('record-tx-type-field'),
            initialValue: _txType,
            decoration: const InputDecoration(labelText: 'نوع المعاملة'),
            items: [
              for (final type in TransactionType.values)
                DropdownMenuItem(
                  value: type,
                  child: Row(
                    children: [
                      Icon(
                        TransactionTypeStyle.of(type, tokens).icon,
                        size: 18,
                        color: TransactionTypeStyle.of(type, tokens).color,
                      ),
                      const SizedBox(width: 8),
                      Text(TransactionTypeStyle.of(type, tokens).label),
                    ],
                  ),
                ),
            ],
            onChanged: _saving
                ? null
                : (value) {
                    if (value == null) return;
                    setState(() => _txType = value);
                  },
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('record-tx-points-field'),
            controller: _points,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            decoration: const InputDecoration(labelText: 'قيمة النقاط'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('record-tx-desc-field'),
            controller: _description,
            decoration: const InputDecoration(labelText: 'الوصف (اختياري)'),
          ),
          const SizedBox(height: 12),
          _dateTile(context),
        ];
      default:
        return const [
          Text('هذا النوع من السجلات غير قابل للتعديل من هنا.'),
        ];
    }
  }

  Widget _noteField() => TextField(
    key: const ValueKey('record-note-field'),
    controller: _note,
    maxLines: 2,
    decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
  );

  Widget _dateTile(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return InkWell(
      key: const ValueKey('record-date-field'),
      customBorder: RaqimRadii.squircle(RaqimRadii.r2),
      onTap: _saving ? null : _pickDate,
      child: InputDecorator(
        decoration: const InputDecoration(labelText: 'التاريخ'),
        child: Row(
          children: [
            Icon(Icons.event_outlined, size: 18, color: tokens.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _ymd(_date),
                textDirection: TextDirection.ltr,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: tokens.textPrimary,
                ),
              ),
            ),
            Icon(Icons.edit_outlined, size: 16, color: tokens.textMuted),
          ],
        ),
      ),
    );
  }
}
