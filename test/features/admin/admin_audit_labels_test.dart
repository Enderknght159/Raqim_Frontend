import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/presentation/screens/admin_audit_screen.dart';

void main() {
  group('adminAuditModelLabel', () {
    test('maps known backend models to Arabic', () {
      expect(adminAuditModelLabel('Attendance'), 'الحضور');
      expect(adminAuditModelLabel('Memorization'), 'الحفظ');
      expect(adminAuditModelLabel('Transaction'), 'المعاملات');
      expect(adminAuditModelLabel('ExamSubmission'), 'الامتحانات');
      expect(adminAuditModelLabel('Certificate'), 'الشهادات');
      expect(adminAuditModelLabel('Student'), 'الطلاب');
      expect(adminAuditModelLabel('PhoneNumber'), 'أرقام الهواتف');
    });

    test('unknown model never shows the raw English class name', () {
      const raw = 'SomeFutureModel';
      final label = adminAuditModelLabel(raw);
      expect(label, 'سجل');
      expect(label, isNot(contains(raw)));
      expect(adminAuditModelLabel(''), 'سجل');
    });
  });

  group('adminAuditActionLabel', () {
    test('maps known actions and hides unknown raw values', () {
      expect(adminAuditActionLabel('create'), 'إنشاء');
      expect(adminAuditActionLabel('update'), 'تعديل');
      expect(adminAuditActionLabel('delete'), 'حذف');
      expect(adminAuditActionLabel('restore'), 'استرجاع');
      const raw = 'archive';
      final label = adminAuditActionLabel(raw);
      expect(label, 'تغيير');
      expect(label, isNot(contains(raw)));
    });
  });
}
