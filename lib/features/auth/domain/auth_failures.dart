import '../../../core/network/api_exception.dart';

/// 422 validation error from a public auth/registration endpoint, carrying the
/// server's Arabic per-field messages (Laravel `errors` map).
class FieldErrorsException extends ApiException {
  const FieldErrorsException({
    required this.fieldErrors,
    super.code,
    super.messageAr,
    super.messageEn,
    super.field,
    super.statusCode,
  });

  /// Backend field name → Arabic message (e.g. `desiredCode` → …).
  final Map<String, String> fieldErrors;

  /// One message per field, in the order returned by the server.
  List<String> get messages => fieldErrors.values.toList(growable: false);
}

const String throttledMessageAr =
    'تجاوزت عدد المحاولات المسموح بها، انتظر قليلًا ثم حاول مجددًا.';
const String networkMessageAr =
    'تعذر الاتصال بالخادم. تحقق من اتصالك بالإنترنت ثم حاول مجددًا.';

String? _nonEmpty(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// Arabic user-facing message for a failed `POST /auth/lookup`.
String lookupErrorMessage(ApiException error) {
  switch (error.code) {
    case 'E27':
      return 'اسم المستخدم غير موجود. تحقق من كتابته أو اطلبه من إدارة المسجد.';
    case 'E2':
      return 'هذا الحساب معطّل. تواصل مع إدارة المسجد.';
    case 'E28':
      return 'المسجد غير متاح حاليًا. تواصل مع إدارة المسجد.';
  }
  if (error.statusCode == 429) return throttledMessageAr;
  if (error.isNetwork) return networkMessageAr;
  return _nonEmpty(error.messageAr) ??
      'تعذر التحقق من اسم المستخدم، حاول مرة أخرى.';
}

/// Arabic user-facing message(s) for a failed application submission.
/// Field errors are returned one per line.
String applicationSubmitErrorMessage(ApiException error) {
  if (error is FieldErrorsException && error.messages.isNotEmpty) {
    return error.messages.join('\n');
  }
  if (error.statusCode == 429) return throttledMessageAr;
  if (error.isNetwork) return networkMessageAr;
  return _nonEmpty(error.messageAr) ?? 'تعذر إرسال الطلب، حاول مرة أخرى.';
}

/// Arabic user-facing message for a failed status follow-up lookup.
String applicationStatusErrorMessage(ApiException error) {
  if (error.statusCode == 404 || error.code == 'E5') {
    return 'لا يوجد طلب مطابق لهذا الرقم والبريد. تحقق من البيانات المدخلة.';
  }
  if (error.statusCode == 429) return throttledMessageAr;
  if (error.isNetwork) return networkMessageAr;
  return _nonEmpty(error.messageAr) ?? 'تعذر جلب حالة الطلب، حاول مرة أخرى.';
}
