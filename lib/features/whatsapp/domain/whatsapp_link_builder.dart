import 'normalized_phone.dart';
import 'phone_normalizer.dart';

abstract final class WhatsAppLinkBuilder {
  static Uri chat(String phoneE164) {
    final normalized = _requireValid(phoneE164);
    return Uri.parse('https://wa.me/${normalized.digits}');
  }

  static Uri message(String phoneE164, String text) {
    final normalized = _requireValid(phoneE164);
    return Uri.parse(
      'https://wa.me/${normalized.digits}?text=${Uri.encodeComponent(text)}',
    );
  }

  static Uri fromRaw(
    String raw, {
    String defaultCountryCode = '+963',
    String? text,
  }) {
    final normalized = _requireValid(
      raw,
      defaultCountryCode: defaultCountryCode,
    );
    return text == null
        ? chat(normalized.e164)
        : message(normalized.e164, text);
  }

  static NormalizedPhone _requireValid(
    String value, {
    String defaultCountryCode = '+963',
  }) {
    final normalized = PhoneNormalizer.normalize(
      value,
      defaultCountryCode: defaultCountryCode,
    );
    if (!normalized.isValid) {
      throw ArgumentError.value(value, 'phone', 'رقم واتساب غير صالح');
    }
    return normalized;
  }
}
