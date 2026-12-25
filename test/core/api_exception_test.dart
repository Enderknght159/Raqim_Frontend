import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/network/api_exception.dart';

void main() {
  group('ApiException.message Arabic behaviour', () {
    test('uses messageAr first and never leaks messageEn', () {
      const e = ApiException(
        code: 'E1',
        messageAr: 'رسالة عربية',
        messageEn: 'English message',
      );
      expect(e.message(), 'رسالة عربية');
      expect(e.message(arabic: true), 'رسالة عربية');
      expect(e.message(arabic: false), 'English message');
      expect(e.messageEn, 'English message');
    });

    test('treats blank/whitespace messageAr as missing', () {
      const e = ApiException(
        code: 'E1',
        messageAr: '   ',
        messageEn: 'Invalid username or password',
      );
      final ar = e.message();
      expect(ar, isNot(contains('Invalid')));
      expect(ar, isNot(''));
      expect(e.message(arabic: false), 'Invalid username or password');
    });

    test('maps common error codes to Arabic when messageAr is missing', () {
      const expected = {
        'E16': 'لا تملك الصلاحية لعمل هذا الإجراء',
        'E27': 'اسم المستخدم غير موجود',
        'E28': 'المسجد غير متاح حاليًا',
        'E29': 'يتطلب تأكيد تحديث السجلات الموجودة',
        'E12': 'لا يمكن التراجع عن الاستيراد لوجود تعديلات لاحقة',
        'UNAUTHENTICATED':
            'انتهت صلاحية الجلسة، سجّل الدخول مرة أخرى',
        'VALIDATION_ERROR': 'تحقق من البيانات المدخلة',
      };
      for (final entry in expected.entries) {
        final e = ApiException(
          code: entry.key,
          messageEn: 'English fallback',
        );
        expect(e.message(), entry.value, reason: entry.key);
        expect(
          e.message(arabic: false),
          'English fallback',
          reason: '${entry.key} keeps English for diagnostics',
        );
      }
    });

    test('network constructor and status-code fallbacks are Arabic', () {
      expect(const ApiException.network().message(), contains('الاتصال'));
      expect(
        const ApiException(statusCode: 429, messageEn: 'Too many').message(),
        contains('المحاولات'),
      );
      expect(
        const ApiException(statusCode: 403, messageEn: 'Forbidden').message(),
        contains('الصلاحية'),
      );
      expect(
        const ApiException(statusCode: 404, messageEn: 'Not found').message(),
        isNot('Not found'),
      );
      expect(
        const ApiException(statusCode: 404, messageEn: 'Not found').message(),
        isNotEmpty,
      );
      expect(
        const ApiException.unauthorized().message(),
        contains('الجلسة'),
      );
      expect(const ApiException.server().message(), contains('الخادم'));
    });

    test('unknown code/status falls back to a generic Arabic message', () {
      const e = ApiException(
        code: 'SOMETHING_NEW',
        statusCode: 418,
        messageEn: 'I am a teapot',
      );
      expect(e.message(), 'حدث خطأ، حاول مرة أخرى');
      expect(e.message(), isNot(contains('teapot')));
      expect(e.messageEn, 'I am a teapot');
      expect(e.toString(), contains('I am a teapot'));
    });

    test('messageEn stays accessible when only Arabic is known', () {
      const e = ApiException(
        code: 'E16',
        messageEn: 'Permission denied',
      );
      expect(e.message(), 'لا تملك الصلاحية لعمل هذا الإجراء');
      expect(e.messageEn, 'Permission denied');
      expect(e.message(arabic: false), 'Permission denied');
    });

    test('arabic:false without messageEn still returns Arabic', () {
      const e = ApiException(code: 'E16');
      expect(e.message(arabic: false), 'لا تملك الصلاحية لعمل هذا الإجراء');
      expect(e.message(), 'لا تملك الصلاحية لعمل هذا الإجراء');
    });
  });
}
