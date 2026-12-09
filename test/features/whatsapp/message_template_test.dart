import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/whatsapp/domain/message_template.dart';

void main() {
  group('MessageTemplate', () {
    test('renders every known token', () {
      const data = MessageTemplateData(
        name: 'عبد الرحمن',
        firstTeam: 'حلقة أ',
        teams: 'حلقة أ · حلقة ب',
        year: '2012',
        barcode: 'frq-1',
        course: 'دورة الحفظ',
        points: '12',
        pages: '4',
      );
      const body =
          '{{name}}|{{firstTeam}}|{{teams}}|{{year}}|{{barcode}}|'
          '{{course}}|{{points}}|{{pages}}';

      expect(
        MessageTemplate.render(body, data),
        'عبد الرحمن|حلقة أ|حلقة أ · حلقة ب|2012|frq-1|'
        'دورة الحفظ|12|4',
      );
    });

    test('repeats tokens and keeps line breaks and Arabic punctuation', () {
      const data = MessageTemplateData(name: 'يوسف', points: '7');
      const body = 'أهلًا {{name}}،\n\nنقاطك: {{points}}.\n{{name}} — شكرًا!';

      expect(
        MessageTemplate.render(body, data),
        'أهلًا يوسف،\n\nنقاطك: 7.\nيوسف — شكرًا!',
      );
    });

    test('unknown tokens render empty', () {
      const body = 'أ{{nickname}}ب{{name}}ج';
      expect(
        MessageTemplate.render(body, const MessageTemplateData(name: 'خالد')),
        'أبخالدج',
      );
    });

    test('missing values render empty', () {
      const body = '[{{name}}][{{barcode}}][{{points}}]';
      expect(
        MessageTemplate.render(body, const MessageTemplateData()),
        '[][][]',
      );
    });

    test('accepts spaces inside braces', () {
      expect(
        MessageTemplate.render(
          '{{ name }}',
          const MessageTemplateData(name: 'سامي'),
        ),
        'سامي',
      );
    });

    test('builds student data from teams, year, barcode and totals', () {
      const student = AdminStudentRow(
        id: 7,
        name: '  مصعب وليد ',
        teamNames: 'حلقة أ · حلقة ب',
        barcode: 'frq-7',
        yearOfBirth: 2011,
        teamList: ['حلقة أ', 'حلقة ب'],
      );

      final data = MessageTemplateData.fromStudent(
        student,
        course: 'دورة رمضانية',
        points: 9,
        pages: 3,
      );

      expect(data.name, 'مصعب وليد');
      expect(data.firstTeam, 'حلقة أ');
      expect(data.teams, 'حلقة أ · حلقة ب');
      expect(data.year, '2011');
      expect(data.barcode, 'frq-7');
      expect(
        MessageTemplate.render('{{course}} {{points}} {{pages}}', data),
        'دورة رمضانية 9 3',
      );
      expect(data.valueFor('unknown'), '');
    });

    test('falls back to teamNames when teamList is empty', () {
      const student = AdminStudentRow(id: 2, name: 'عمر', teamNames: 'حلقة ج');
      final data = MessageTemplateData.fromStudent(student);
      expect(data.firstTeam, 'حلقة ج');
      expect(data.year, '');
    });

    test('exposes token chips for the composer', () {
      expect(MessageTemplate.tokens.map((token) => token.placeholder), [
        '{{name}}',
        '{{firstTeam}}',
        '{{teams}}',
        '{{year}}',
        '{{barcode}}',
        '{{course}}',
        '{{points}}',
        '{{pages}}',
      ]);
      expect(MessageTemplate.tokens.first.label, 'الاسم');
    });
  });
}
