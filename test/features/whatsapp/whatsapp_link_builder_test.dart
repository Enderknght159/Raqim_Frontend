import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_link_builder.dart';

void main() {
  group('WhatsAppLinkBuilder.chat', () {
    test('builds a wa.me link with digits only and no query', () {
      final uri = WhatsAppLinkBuilder.chat('0955123456');

      expect(uri.scheme, 'https');
      expect(uri.host, 'wa.me');
      expect(uri.path, '/963955123456');
      expect(uri.hasQuery, isFalse);
      expect(uri.toString(), 'https://wa.me/963955123456');
      expect(uri.toString(), isNot(contains('?text=')));
    });

    test('keeps a foreign country code', () {
      final uri = WhatsAppLinkBuilder.chat('+966501234567');

      expect(uri.toString(), 'https://wa.me/966501234567');
    });
  });

  group('WhatsAppLinkBuilder.message', () {
    test('percent-encodes newlines as %0A and spaces as %20', () {
      const text = 'مرحبا\nسطر ثانٍ مع مسافة';
      final uri = WhatsAppLinkBuilder.message('0955123456', text);

      expect(uri.toString(), contains('https://wa.me/963955123456?text='));
      expect(uri.toString(), contains('%0A'));
      expect(uri.toString(), contains('%20'));
      expect(uri.queryParameters['text'], text);
    });

    test('does not leave a literal newline in the URL', () {
      final uri = WhatsAppLinkBuilder.message('0955123456', 'سطر\nسطر');

      expect(uri.toString(), isNot(contains('\n')));
      expect('%0A'.allMatches(uri.toString()), hasLength(1));
    });
  });

  group('WhatsAppLinkBuilder.fromRaw', () {
    test('without text opens an empty chat', () {
      final uri = WhatsAppLinkBuilder.fromRaw('0955123456');

      expect(uri.toString(), 'https://wa.me/963955123456');
      expect(uri.hasQuery, isFalse);
    });

    test('with text opens a prefilled message', () {
      final uri = WhatsAppLinkBuilder.fromRaw('0955123456', text: 'اختبار');

      expect(uri.path, '/963955123456');
      expect(uri.queryParameters['text'], 'اختبار');
    });

    test('uses the provided default country code', () {
      final uri = WhatsAppLinkBuilder.fromRaw(
        '0501234567',
        defaultCountryCode: '+966',
      );

      expect(uri.toString(), 'https://wa.me/966501234567');
    });
  });

  group('WhatsAppLinkBuilder — invalid input', () {
    test('chat throws ArgumentError', () {
      expect(() => WhatsAppLinkBuilder.chat('abc'), throwsArgumentError);
    });

    test('message throws ArgumentError', () {
      expect(
        () => WhatsAppLinkBuilder.message('0', 'مرحبا'),
        throwsArgumentError,
      );
    });

    test('fromRaw throws ArgumentError', () {
      expect(() => WhatsAppLinkBuilder.fromRaw(''), throwsArgumentError);
    });
  });
}
