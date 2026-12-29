import 'package:flutter/material.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../data/admin_repository.dart';
import '../../domain/admin_models.dart';

/// Permission module guarding a session record kind; null = read-only kind
/// (tajweed / test / unknown).
String? sessionRecordModule(String kind) => switch (kind) {
  'memorization' => 'memorization',
  'recitation' => 'recitation',
  'matn' => 'matn',
  'transaction' => 'points',
  _ => null,
};

/// Arabic noun of the record kind used in dialogs and sheet titles.
String sessionRecordKindNoun(String kind) => switch (kind) {
  'memorization' => 'حفظ',
  'recitation' => 'تلاوة',
  'matn' => 'متن',
  'transaction' => 'معاملة',
  'tajweed' => 'تجويد',
  'test' => 'اختبار',
  _ => 'سجل',
};

/// Arabic user-facing message for a failed record update/delete.
String sessionRecordErrorText(Object error) {
  if (error is ApiException) {
    if (error.code == 'E16' || error.statusCode == 403) {
      return 'ليست لديك صلاحية تنفيذ هذا الإجراء';
    }
    if (error.statusCode == 404) {
      return 'السجل غير موجود أو ربما حُذف مسبقًا';
    }
    if (error.code == 'NETWORK') {
      return 'تعذر الاتصال بالخادم. تحقق من الاتصال وحاول مجددًا';
    }
    final message = error.message().trim();
    if (message.isNotEmpty) return message;
  }
  return 'تعذر تنفيذ الإجراء، حاول مجددًا';
}

/// Confirmation dialog naming the record kind and the student.
Future<bool> confirmDeleteSessionRecord(
  BuildContext context,
  AdminSessionRecord record,
) async {
  final tokens = Theme.of(context).extension<AppTokens>()!;
  final student = record.studentName.trim();
  final noun = sessionRecordKindNoun(record.kind);
  final result = await showRaqimDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: Icon(Icons.delete_outline, color: tokens.danger),
      title: const Text('حذف السجل'),
      content: Text(
        'حذف سجل $noun الطالب $student؟ لا يمكن التراجع.',
      ),
      actions: [
        TextButton(
          key: const ValueKey('record-delete-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('إلغاء'),
        ),
        TextButton(
          key: const ValueKey('record-delete-confirm'),
          style: TextButton.styleFrom(foregroundColor: tokens.danger),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('حذف'),
        ),
      ],
    ),
  );
  return result == true;
}

/// Calls the matching repository delete for [record].
Future<void> deleteSessionRecord(
  AdminRepository repo,
  AdminSessionRecord record,
) async {
  final id = record.id;
  if (id == null) throw const ApiException.server(statusCode: 404);
  switch (record.kind) {
    case 'memorization':
      await repo.deleteMemorization(id);
    case 'recitation':
      await repo.deleteRecitation(id);
    case 'matn':
      await repo.deleteMatnRecitation(id);
    case 'transaction':
      await repo.deleteTransaction(id);
    default:
      throw const ApiException.server(statusCode: 404);
  }
}
