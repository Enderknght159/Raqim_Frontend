import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/whatsapp/domain/phone_normalizer.dart';

void main() {
  group('PhoneNormalizer — valid numbers', () {
    test('local Syrian number with a leading zero gets +963', () {
      final result = PhoneNormalizer.normalize('0955123456');

      expect(result.isValid, isTrue);
      expect(result.e164, '+963955123456');
      expect(result.digits, '963955123456');
      expect(result.errorCode, isNull);
    });

    test('international number keeps its own country code', () {
      final result = PhoneNormalizer.normalize('+966501234567');

      expect(result.isValid, isTrue);
      expect(result.e164, '+966501234567');
      expect(result.digits, '966501234567');
    });

    test('00 international prefix becomes +', () {
      final result = PhoneNormalizer.normalize('00963 955 123 456');

      expect(result.isValid, isTrue);
      expect(result.e164, '+963955123456');
    });

    test('country code without + is completed', () {
      final result = PhoneNormalizer.normalize('963955123456');

      expect(result.isValid, isTrue);
      expect(result.e164, '+963955123456');
    });

    test('Saudi country code without + is completed', () {
      final result = PhoneNormalizer.normalize('966501234567');

      expect(result.isValid, isTrue);
      expect(result.e164, '+966501234567');
    });

    test('separators (spaces, dashes, dots, parentheses) are ignored', () {
      final result = PhoneNormalizer.normalize('(0955) 123-456');

      expect(result.isValid, isTrue);
      expect(result.e164, '+963955123456');
    });

    test('Arabic-Indic digits are converted', () {
      final result = PhoneNormalizer.normalize('٠٩٥٥١٢٣٤٥٦');

      expect(result.isValid, isTrue);
      expect(result.e164, '+963955123456');
    });

    test('Persian digits are converted', () {
      final result = PhoneNormalizer.normalize('۰۹۵۵۱۲۳۴۵۶');

      expect(result.isValid, isTrue);
      expect(result.e164, '+963955123456');
    });

    test('defaultCountryCode from settings is honoured', () {
      final result = PhoneNormalizer.normalize(
        '0501234567',
        defaultCountryCode: '+966',
      );

      expect(result.isValid, isTrue);
      expect(result.e164, '+966501234567');
    });

    test('defaultCountryCode without + is tolerated', () {
      final result = PhoneNormalizer.normalize(
        '0501234567',
        defaultCountryCode: '966',
      );

      expect(result.isValid, isTrue);
      expect(result.e164, '+966501234567');
    });

    test('00 international prefix wins over the default country code', () {
      final result = PhoneNormalizer.normalize(
        '00 963 955 123 456',
        defaultCountryCode: '+966',
      );

      expect(result.isValid, isTrue);
      expect(result.e164, '+963955123456');
    });

    test('raw value is preserved untouched', () {
      const raw = ' 0955-123-456 ';
      final result = PhoneNormalizer.normalize(raw);

      expect(result.raw, raw);
    });
  });

  group('PhoneNormalizer — invalid numbers', () {
    test('empty string is rejected as empty', () {
      final result = PhoneNormalizer.normalize('   ');

      expect(result.isValid, isFalse);
      expect(result.errorCode, 'empty');
      expect(result.e164, '');
      expect(result.digits, '');
    });

    test('letters are rejected', () {
      final result = PhoneNormalizer.normalize('0955 abc 456');

      expect(result.isValid, isFalse);
      expect(result.errorCode, 'containsLetters');
    });

    test('Arabic letters are rejected', () {
      final result = PhoneNormalizer.normalize('رقم 0955123456');

      expect(result.isValid, isFalse);
      expect(result.errorCode, 'containsLetters');
    });

    test('separators only are rejected as having no digits', () {
      final result = PhoneNormalizer.normalize('() - .');

      expect(result.isValid, isFalse);
      expect(result.errorCode, 'noDigits');
    });

    test('a lone zero is not a valid number', () {
      final result = PhoneNormalizer.normalize('0');

      expect(result.isValid, isFalse);
      expect(result.e164, '');
      expect(result.digits, '');
    });

    test('too short numbers are rejected', () {
      final result = PhoneNormalizer.normalize('+96312');

      expect(result.isValid, isFalse);
      expect(result.errorCode, 'tooShort');
    });

    test('too long numbers are rejected', () {
      final result = PhoneNormalizer.normalize('+9631234567890123');

      expect(result.isValid, isFalse);
      expect(result.errorCode, 'tooLong');
    });

    test('a plus followed by zero is invalid', () {
      final result = PhoneNormalizer.normalize('+0123456789');

      expect(result.isValid, isFalse);
      expect(result.errorCode, 'invalid');
    });

    test('unexpected symbols are rejected', () {
      final result = PhoneNormalizer.normalize('+963#955');

      expect(result.isValid, isFalse);
      expect(result.errorCode, 'invalid');
    });
  });
}
