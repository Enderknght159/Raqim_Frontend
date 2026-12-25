/// Arabic copy, canonical field maps and error message helpers for the Excel
/// center. Field lists mirror the backend `ImportService::ALIASES` map.
library;

import '../../../core/network/api_exception.dart';
import 'excel_models.dart';

const String excelScreenTitle = 'الاستيراد والتصدير';

/// Canonical importable fields per catalog entity key.
const Map<String, List<String>> _canonicalFields = {
  'students': [
    'barcode',
    'name',
    'fatherName',
    'yearOfBirth',
    'phoneParent',
    'phoneStudent',
    'active',
  ],
  'teachers': ['name', 'active'],
  'teamTypes': ['name', 'note'],
  'teams': ['name', 'teamType', 'teacher', 'note'],
  'teamMemberships': ['studentBarcode', 'teamName'],
  'sessions': [
    'courseName',
    'date',
    'orderInCourse',
    'earlyPoints',
    'midPoints',
    'latePoints',
    'earlyUntil',
    'lateFrom',
  ],
  'courses': [
    'name',
    'startDate',
    'endDate',
    'goodMemorizationPoints',
    'veryGoodMemorizationPoints',
    'excellentMemorizationPoints',
    'quranCertificatePoints',
    'note',
  ],
  'subjects': ['name', 'book', 'note'],
  'levels': ['name', 'order', 'note'],
  'distributables': ['name', 'note'],
  'matns': ['name', 'pointsPerVerse', 'totalVerses'],
  'tajweedNotes': ['number', 'text'],
};

List<String> excelCanonicalFieldsFor(String entityKey) =>
    _canonicalFields[entityKey] ?? const [];

const Map<String, String> _fieldLabelsAr = {
  'id': 'المعرّف',
  'barcode': 'الباركود',
  'name': 'الاسم',
  'fatherName': 'اسم الأب',
  'yearOfBirth': 'سنة الميلاد',
  'phoneParent': 'هاتف ولي الأمر',
  'phoneStudent': 'هاتف الطالب',
  'active': 'مفعّل',
  'note': 'ملاحظة',
  'teamType': 'نوع الحلقة',
  'teacher': 'المعلم',
  'studentBarcode': 'باركود الطالب',
  'teamName': 'الحلقة',
  'courseName': 'الدورة',
  'date': 'التاريخ',
  'orderInCourse': 'الترتيب في الدورة',
  'earlyPoints': 'نقاط الحضور المبكر',
  'midPoints': 'نقاط الحضور في الوقت',
  'latePoints': 'نقاط الحضور المتأخر',
  'earlyUntil': 'بداية احتساب التأخير',
  'lateFrom': 'حد التأخير',
  'startDate': 'تاريخ البداية',
  'endDate': 'تاريخ النهاية',
  'goodMemorizationPoints': 'نقاط الحفظ الجيد',
  'veryGoodMemorizationPoints': 'نقاط الحفظ الجيد جدًا',
  'excellentMemorizationPoints': 'نقاط الحفظ الممتاز',
  'quranCertificatePoints': 'نقاط شهادة القرآن',
  'book': 'الكتاب',
  'order': 'الترتيب',
  'pointsPerVerse': 'نقاط البيت',
  'totalVerses': 'عدد الأبيات',
  'number': 'الرقم',
  'text': 'النص',
};

String excelFieldLabelAr(String? field) {
  if (field == null || field.trim().isEmpty) return 'عام';
  return _fieldLabelsAr[field] ?? field;
}

String excelEntityUnavailableNote(ExcelEntity entity) {
  final reason = (entity.reason ?? '').toLowerCase();
  if (entity.isPhase2 || reason.contains('phase 2')) {
    return 'غير متاح حاليًا — المرحلة الثانية';
  }
  return 'غير متاح حاليًا';
}

String exportStatusAr(String status) {
  return switch (status) {
    ExportJob.statusReady => 'جاهز للتنزيل',
    ExportJob.statusProcessing => 'قيد المعالجة',
    ExportJob.statusPending => 'قيد الانتظار',
    ExportJob.statusFailed => 'فشل التصدير',
    ExportJob.statusExpired => 'منتهي الصلاحية',
    _ => 'غير معروف',
  };
}

String importStatusAr(String status) {
  return switch (status) {
    ImportLogEntry.statusPending => 'قيد الانتظار',
    ImportLogEntry.statusValidated => 'تم التحقق',
    ImportLogEntry.statusImported => 'تم الاستيراد',
    ImportLogEntry.statusFailed => 'فشل أو تم التراجع',
    _ => 'غير معروف',
  };
}

bool _containsArabic(String value) =>
    RegExp(r'[\u0600-\u06FF]').hasMatch(value);

String? _deriveReasonAr(String reason) {
  final r = reason.trim().toLowerCase();
  if (r.isEmpty) return null;
  if (r == 'required') return 'حقل مطلوب';
  if (r.contains('integer')) return 'يجب أن يكون رقمًا صحيحًا';
  if (r.contains('date')) return 'تاريخ غير صالح';
  if (r.contains('not found')) return 'المعرّف غير موجود في هذا المسجد';
  if (r.contains('already exists') || r.contains('duplicate')) {
    return 'القيمة مستخدمة مسبقًا';
  }
  if (r.contains('refers to') || r.contains('does not exist')) {
    return 'القيمة المرجعية غير موجودة';
  }
  if (r.contains('boolean') || r.contains('must be') || r.contains('invalid')) {
    return 'قيمة غير صالحة';
  }
  return null;
}

extension ImportRowErrorL10n on ImportRowError {
  /// Prefers the server's Arabic reason; falls back to a local Arabic mapping
  /// when `reasonAr` is missing or echoes an untranslated English reason.
  String get arabicReason {
    final ar = (reasonAr ?? '').trim();
    final raw = reason.trim();
    if (ar.isNotEmpty && ar != raw) return ar;
    final derived = _deriveReasonAr(raw);
    if (derived != null) return derived;
    if (ar.isNotEmpty && _containsArabic(ar)) return ar;
    if (_containsArabic(raw)) return raw;
    return 'قيمة غير صالحة في الحقل';
  }
}

extension ImportUpdateSampleL10n on ImportUpdateSample {
  String get changedFieldsAr {
    if (changedFields.isEmpty) return 'بدون تفاصيل';
    return changedFields.map(excelFieldLabelAr).join('، ');
  }
}

/// Arabic message for any failure surfaced by the Excel center.
String excelErrorMessage(Object? error) {
  if (error is ExcelPollTimeout) {
    return 'استغرق تجهيز ملف التصدير وقتًا أطول من المتوقع. حاول مرة أخرى.';
  }
  if (error is ApiException) {
    final ar = error.messageAr?.trim() ?? '';
    if (ar.isNotEmpty) return ar;
    if (error.isNetwork) {
      return 'تعذر الاتصال بالخادم. تحقق من الشبكة وأعد المحاولة.';
    }
    switch (error.code) {
      case 'E29':
        return 'يتطلب هذا الاستيراد تأكيد تحديث السجلات الموجودة أولًا.';
      case 'E12':
        return 'تعذّر التراجع عن الاستيراد لوجود بيانات مرتبطة به.';
      case 'E16':
        return 'ليست لديك صلاحية استخدام الاستيراد والتصدير.';
      case 'E26':
        return 'هذا الكيان غير مدعوم لهذه العملية.';
    }
    return 'تعذر إتمام العملية. حاول مرة أخرى.';
  }
  return 'تعذر إتمام العملية. حاول مرة أخرى.';
}

/// Local hack-free date/time label for history rows.
String excelDateTimeLabel(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}
