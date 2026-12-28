import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/core/widgets/status_badge.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/links/data/public_app_api.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/whatsapp/data/credentials_api.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/credentials_send_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/custom_message_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_message_options_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_send_settings_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_send_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';

const _recipients = [
  WhatsAppRecipient(
    studentId: 1,
    name: 'أحمد علي',
    phoneE164: '+966500000001',
    childrenNames: ['أحمد'],
    message: 'رسالة تجريبية طويلة لاختبار المعاينة داخل الورقة.',
  ),
  WhatsAppRecipient(
    studentId: 2,
    name: 'بدر سالم',
    phoneE164: '+966500000002',
    childrenNames: ['بدر'],
    message: 'رسالة ثانية',
  ),
  WhatsAppRecipient(
    studentId: 3,
    name: 'خالد عمر',
    phoneE164: '+966500000003',
    childrenNames: ['خالد'],
    message: 'رسالة ثالثة',
  ),
];

const _credentialPreview = CredentialsPreview(
  groups: [
    CredentialGroup(
      phoneE164: '+963991234567',
      phoneLabel: '+963991234567',
      students: [
        CredentialStudent(
          studentId: 1,
          name: 'أحمد',
          username: 'frq-1',
          passwordStatus: CredentialPasswordStatus.defaultPassword,
          password: '0991234567',
        ),
      ],
    ),
  ],
  excluded: [
    CredentialExcluded(
      studentId: 4,
      name: 'سالم',
      reasonCode: 'noParentPhone',
    ),
  ],
);

class _FakeCredentialsRepo implements CredentialsRepository {
  const _FakeCredentialsRepo(this.result);

  final CredentialsPreview result;

  @override
  Future<CredentialsPreview> preview(List<int> studentIds) async => result;

  @override
  Future<CredentialsPreview> reset(List<int> studentIds) async => result;
}

Future<PublicAppInfo> _okAppInfo() async => const PublicAppInfo(
  apkUrl: 'https://raqim.app/app.apk',
  downloadPageUrl: 'https://raqim.app/download',
);

Widget _wrap(Widget child, {TextScaler? textScaler}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: textScaler == null
        ? null
        : (context, widget) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: widget!,
          ),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  );
}

Widget _launcher(void Function(BuildContext context) onTap) {
  return Builder(
    builder: (context) => Center(
      child: TextButton(
        onPressed: () => onTap(context),
        child: const Text('فتح'),
      ),
    ),
  );
}

void _phoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('send sheet wears the «و» header, badge and prototype note', (
    tester,
  ) async {
    _tall(tester);
    await tester.pumpWidget(
      _wrap(
        _launcher(
          (context) => showWhatsAppSendSheet(
            context,
            intro: 'راجع المستلمين ثم أرسل يدويًا عبر واتساب.',
            recipients: _recipients,
          ),
        ),
      ),
    );
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(find.byType(IconTile), findsOneWidget);
    expect(find.byType(StatusBadge), findsOneWidget);
    expect(find.text('3 مستلم'), findsOneWidget);
    expect(find.text('إرسال عبر واتساب'), findsOneWidget);
    expect(find.text('راجع المستلمين ثم أرسل يدويًا عبر واتساب.'), findsOneWidget);
    expect(find.text('إعدادات الإرسال'), findsOneWidget);
    expect(find.text('محتوى الرسالة'), findsOneWidget);
    expect(find.text('إلغاء الكل'), findsOneWidget);
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('معاينة'), findsOneWidget);
    expect(
      find.text('يدوي بالكامل: «تم الإرسال» تأكيد بشري بلا إثبات تسليم.'),
      findsOneWidget,
    );
    expect(find.text('متابعة (3)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('send sheet fits 320x640 at textScale 1.3 without overflow', (
    tester,
  ) async {
    _phoneView(tester);
    await tester.pumpWidget(
      _wrap(
        _launcher(
          (context) => showWhatsAppSendSheet(
            context,
            intro: 'راجع المستلمين ثم أرسل يدويًا عبر واتساب.',
            recipients: _recipients,
          ),
        ),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(find.text('3 مستلم'), findsOneWidget);
    expect(find.text('متابعة (3)'), findsOneWidget);
    await tester.ensureVisible(find.text('متابعة (3)'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('send settings sheet shows identity rows and fits 320x640', (
    tester,
  ) async {
    _phoneView(tester);
    await tester.pumpWidget(
      _wrap(
        _launcher(
          (context) => showWhatsAppSendSettingsSheet(
            context,
            initial: WhatsAppSettings.defaults,
          ),
        ),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(find.byType(IconTile), findsWidgets);
    expect(find.text('إعدادات الإرسال'), findsOneWidget);
    expect(find.text('روابط الملخص'), findsOneWidget);
    expect(find.text('كل الأرقام'), findsOneWidget);
    expect(find.text('رمز الدولة'), findsOneWidget);
    expect(find.text('غياب متتالٍ'), findsOneWidget);
    expect(find.text('حفظ'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('حفظ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('إعدادات الإرسال'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('message content sheet lists scope options and fits 320x640', (
    tester,
  ) async {
    _phoneView(tester);
    await tester.pumpWidget(
      _wrap(
        _launcher(
          (context) => showWhatsAppMessageOptionsSheet(
            context,
            scope: WhatsAppMessageScope.session,
            initial: WhatsAppMessageOptions.defaultsFor(
              WhatsAppMessageScope.session,
            ),
          ),
        ),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    expect(find.byType(IconTile), findsOneWidget);
    expect(find.text('محتوى الرسالة'), findsOneWidget);
    expect(find.text('الجلسة'), findsOneWidget);
    expect(find.text('الحضور والغياب'), findsOneWidget);
    expect(find.text('الغياب المتتالي'), findsOneWidget);
    expect(find.text('التسميع'), findsOneWidget);
    expect(find.text('النقاط'), findsOneWidget);
    expect(find.text('المتون'), findsOneWidget);
    expect(find.text('الرابط'), findsOneWidget);
    expect(find.text('التذييل'), findsOneWidget);
    expect(find.text('تطبيق'), findsOneWidget);
    expect(find.text('إلغاء'), findsOneWidget);
    await tester.ensureVisible(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone list and custom composer fit 320x640 at textScale 1.3', (
    tester,
  ) async {
    _phoneView(tester);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await seedDemoDataIfNeeded(db);
    final repo = AdminLocalRepository(db);
    final students = await repo.studentsByIds([1, 3]);

    await tester.pumpWidget(
      _wrap(
        StudentPhonesSheet(
          repository: repo,
          students: students,
          message: 'مرحبا',
        ),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(IconTile), findsWidgets);
    expect(find.text('الأرقام'), findsOneWidget);
    expect(find.byType(WhatsAppAction), findsNWidgets(3));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      _wrap(
        CustomMessageSheet(repository: repo, students: students),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(IconTile), findsOneWidget);
    expect(find.text('رسالة مخصصة (2)'), findsOneWidget);
    await tester.ensureVisible(find.text('متابعة إلى الأرقام (2)'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('credentials sheet keeps its keys and fits 320x640', (
    tester,
  ) async {
    _phoneView(tester);
    await tester.pumpWidget(
      _wrap(
        CredentialsSendSheet(
          studentIds: const [1],
          mosqueName: 'جامع الفرقان',
          repository: const _FakeCredentialsRepo(_credentialPreview),
          fetchAppInfo: _okAppInfo,
        ),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(IconTile), findsOneWidget);
    expect(find.text('بيانات الدخول'), findsOneWidget);
    expect(find.text('جامع الفرقان'), findsOneWidget);
    expect(find.text('لا يوجد رقم هاتف لولي الأمر'), findsOneWidget);
    expect(
      tester
          .widget<AppButton>(find.byKey(const Key('credentials-send')))
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });
}
