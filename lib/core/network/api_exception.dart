/// Maps backend error codes to user-friendly Arabic/English messages.
///
/// The Django API is expected to return errors shaped like:
/// ```json
/// { "code": "INVALID_CREDENTIALS", "message": { "ar": "...", "en": "..." }, "field": "password" }
/// ```
class ApiException implements Exception {
  const ApiException({
    this.code,
    this.messageAr,
    this.messageEn,
    this.field,
    this.statusCode,
  });

  const ApiException.network()
    : code = 'NETWORK',
      messageAr = 'تعذر الاتصال بالخادم',
      messageEn = 'Could not connect to the server',
      field = null,
      statusCode = null;

  const ApiException.unauthorized()
    : code = 'UNAUTHORIZED',
      messageAr = 'انتهت صلاحية الجلسة',
      messageEn = 'Your session has expired',
      field = null,
      statusCode = 401;

  const ApiException.server({this.statusCode})
    : code = 'SERVER',
      messageAr = 'حدث خطأ في الخادم',
      messageEn = 'A server error occurred',
      field = null;

  /// Machine-readable error code, e.g. `INVALID_CREDENTIALS`.
  final String? code;

  /// Arabic user-facing message.
  final String? messageAr;

  /// English user-facing message.
  final String? messageEn;

  /// Related form field, when the error is field-specific.
  final String? field;

  /// HTTP status code, when applicable.
  final int? statusCode;

  /// Message for the active locale.
  ///
  /// Arabic never falls back to English: when the server sent no Arabic text
  /// a friendly Arabic message is derived from [code]/[statusCode]. [messageEn]
  /// stays available for diagnostics and logging.
  String message({bool arabic = true}) {
    final ar = _nonEmpty(messageAr);
    if (arabic) return ar ?? _fallbackAr();
    return _nonEmpty(messageEn) ?? ar ?? _fallbackAr();
  }

  String _fallbackAr() {
    final byCode = switch (code) {
      'E16' => 'لا تملك الصلاحية لعمل هذا الإجراء',
      'E27' => 'اسم المستخدم غير موجود',
      'E28' => 'المسجد غير متاح حاليًا',
      'E29' => 'يتطلب تأكيد تحديث السجلات الموجودة',
      'E12' => 'لا يمكن التراجع عن الاستيراد لوجود تعديلات لاحقة',
      'UNAUTHENTICATED' || 'UNAUTHORIZED' => 'انتهت صلاحية الجلسة، سجّل الدخول مرة أخرى',
      'VALIDATION_ERROR' ||
      'E4' ||
      'E6' ||
      'E8' ||
      'E9' ||
      'E10' ||
      'E14' ||
      'E15' ||
      'E18' ||
      'E19' ||
      'E20' ||
      'E25' ||
      'E26' => 'تحقق من البيانات المدخلة',
      'NETWORK' => 'تعذر الاتصال بالخادم. تحقق من اتصالك بالإنترنت ثم حاول مجددًا',
      'SERVER' => 'حدث خطأ في الخادم، حاول مرة أخرى',
      _ => null,
    };
    if (byCode != null) return byCode;
    if (isNetwork) {
      return 'تعذر الاتصال بالخادم. تحقق من اتصالك بالإنترنت ثم حاول مجددًا';
    }
    return switch (statusCode) {
      429 => 'تجاوزت عدد المحاولات المسموح بها، انتظر قليلًا ثم حاول مجددًا',
      403 => 'لا تملك الصلاحية لعمل هذا الإجراء',
      404 => 'العنصر المطلوب غير موجود',
      401 => 'انتهت صلاحية الجلسة، سجّل الدخول مرة أخرى',
      _ => 'حدث خطأ، حاول مرة أخرى',
    };
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  bool get isNetwork => code == 'NETWORK';
  bool get isUnauthorized => code == 'UNAUTHORIZED' || statusCode == 401;
  bool get isForbidden => statusCode == 403;

  @override
  String toString() =>
      'ApiException($code, $statusCode, ${field ?? ''}): ${messageAr ?? messageEn}';
}
