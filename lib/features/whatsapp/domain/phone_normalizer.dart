import 'normalized_phone.dart';

abstract final class PhoneNormalizer {
  static final RegExp _letters = RegExp(r'\p{L}', unicode: true);

  static final RegExp _separators = RegExp(
    r'[\s\u00A0\u200B\u200E\u200F\u2010\u2011\u2012\u2013\u2014\u2015\u2212().\-]',
  );

  static final RegExp _allowed = RegExp(r'^\+?[0-9]+$');
  static final RegExp _leadingZeros = RegExp(r'^0+');
  static final RegExp _nonDigits = RegExp('[^0-9]');
  static final RegExp _e164 = RegExp(r'^\+[1-9][0-9]{7,14}$');

  static NormalizedPhone normalize(
    String raw, {
    String defaultCountryCode = '+963',
  }) {
    if (raw.trim().isEmpty) {
      return _invalid(raw, 'empty');
    }

    final ascii = _toAsciiDigits(raw);
    if (_letters.hasMatch(ascii)) {
      return _invalid(raw, 'containsLetters');
    }

    final compact = ascii.replaceAll(_separators, '');
    if (compact.isEmpty) {
      return _invalid(raw, 'noDigits');
    }
    if (!_allowed.hasMatch(compact)) {
      return _invalid(raw, 'invalid');
    }

    final prefix = _countryPrefix(defaultCountryCode);
    final String value;
    if (compact.startsWith('00')) {
      value = '+${compact.substring(2)}';
    } else if (compact.startsWith('0')) {
      final rest = _stripLeadingZeros(compact.substring(1));
      value = '$prefix$rest';
    } else if (compact.startsWith('+')) {
      value = compact;
    } else if (compact.startsWith('963') || compact.startsWith('966')) {
      value = '+$compact';
    } else {
      value = '$prefix$compact';
    }

    final digits = value.substring(1);
    if (!_e164.hasMatch(value)) {
      return _invalid(
        raw,
        digits.length < 8
            ? 'tooShort'
            : digits.length > 15
            ? 'tooLong'
            : 'invalid',
      );
    }

    return NormalizedPhone(
      raw: raw,
      e164: value,
      digits: digits,
      isValid: true,
    );
  }

  static NormalizedPhone _invalid(String raw, String errorCode) {
    return NormalizedPhone(
      raw: raw,
      e164: '',
      digits: '',
      isValid: false,
      errorCode: errorCode,
    );
  }

  static String _countryPrefix(String code) {
    final digits = _toAsciiDigits(code).replaceAll(_nonDigits, '');
    return '+${_stripLeadingZeros(digits)}';
  }

  static String _stripLeadingZeros(String value) =>
      value.replaceFirst(_leadingZeros, '');

  // Arabic-Indic (٠–٩) and Persian (۰–۹) digits → ASCII.
  static String _toAsciiDigits(String input) {
    final buffer = StringBuffer();
    for (final unit in input.codeUnits) {
      if (unit >= 0x0660 && unit <= 0x0669) {
        buffer.writeCharCode(0x30 + unit - 0x0660);
      } else if (unit >= 0x06F0 && unit <= 0x06F9) {
        buffer.writeCharCode(0x30 + unit - 0x06F0);
      } else {
        buffer.writeCharCode(unit);
      }
    }
    return buffer.toString();
  }
}
