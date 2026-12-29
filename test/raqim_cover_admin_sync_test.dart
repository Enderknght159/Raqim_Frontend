import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/presentation/screens/admin_sync_kiosk_screen.dart';
import 'package:raqim/features/admin/presentation/screens/admin_tools_screen.dart';

Widget _wrap(Widget child, {TextScaler? textScaler}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (context, widget) {
      Widget app = Directionality(
        textDirection: TextDirection.rtl,
        child: widget!,
      );
      if (textScaler != null) {
        app = MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: app,
        );
      }
      return app;
    },
    home: child,
  );
}

Future<void> _scrollDown(WidgetTester tester, double dy) async {
  await tester.drag(find.byType(CustomScrollView), Offset(0, -dy));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sync screen uses the s7 cover (286 / deep, back) and texts', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const AdminSyncKioskScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 286);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.title, 'المزامنة والكشك');
    expect(scaffold.subtitle, 'العمل دون اتصال + القفل على شاشة واحدة');
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('الإشعارات الإدارية'), findsOneWidget);
    expect(find.byTooltip('حسابي'), findsOneWidget);
    expect(find.text('المزامنة والكشك'), findsWidgets);
    expect(find.text('LWW لكل حقل · طابور محلي'), findsNothing);
    expect(find.text('اعمل بلا إنترنت ثم زامن عند العودة'), findsOneWidget);
    expect(
      find.textContaining('اعمل بلا إنترنت ثم زامن عند العودة'),
      findsOneWidget,
    );
    expect(find.text('متصل بالخادم'), findsOneWidget);
    expect(find.text('3 تغييرات معلّقة بانتظار المزامنة'), findsOneWidget);
    expect(find.text('مقبول 1'), findsOneWidget);
    expect(find.text('معلّق 3'), findsOneWidget);
    expect(find.text('مرفوض 1'), findsOneWidget);
    expect(find.text('زامن الآن'), findsOneWidget);
    expect(find.text('طابور التغييرات'), findsOneWidget);
    expect(find.text('5 عناصر'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _scrollDown(tester, 420);
    expect(find.text('حضور · تمام جمال'), findsWidgets);
    expect(find.text('معلّق'), findsWidgets);
    expect(find.text('مرفوض'), findsWidgets);
    expect(find.text('مقبول'), findsWidgets);
    await _scrollDown(tester, 420);
    expect(find.text('وضع الكشك'), findsOneWidget);
    expect(find.text('تجريبي · حضور / نقاط'), findsOneWidget);
    expect(find.text('تسجيل الحضور'), findsOneWidget);
    expect(find.text('كشف النقاط'), findsOneWidget);
    expect(
      find.textContaining('يقفل التطبيق على شاشة واحدة بلا تنقّل'),
      findsOneWidget,
    );
    expect(find.text('تفعيل الكشك (تجريبي)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sync now accepts pending items and updates the counts', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const AdminSyncKioskScreen()));
    await tester.pumpAndSettle();

    expect(find.text('معلّق 3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('admin-sync-now')));
    await tester.pump();
    expect(find.text('جارٍ المزامنة…'), findsOneWidget);
    await tester.pumpAndSettle();

    expect(find.text('جارٍ المزامنة…'), findsNothing);
    expect(find.text('مقبول 4'), findsOneWidget);
    expect(find.text('معلّق 0'), findsOneWidget);
    expect(find.text('مرفوض 1'), findsOneWidget);
    expect(find.text('كل التغييرات مقبولة — لا شيء معلّق'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Nothing left to sync: the prototype only toasts.
    await tester.tap(find.byKey(const Key('admin-sync-now')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('لا تغييرات معلّقة — كل شيء متزامن'), findsOneWidget);
  });

  testWidgets('offline toggle switches the card to amber and blocks syncing', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const AdminSyncKioskScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('admin-sync-online')));
    await tester.pumpAndSettle();
    expect(find.text('غير متصل — وضع دون اتصال'), findsOneWidget);
    expect(
      find.text('القراءة من الكاش · السجلات الجديدة تُحفظ محليًا'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('admin-sync-now')));
    await tester.pumpAndSettle();
    expect(find.text('معلّق 3'), findsOneWidget);
    expect(
      find.text('لا يوجد اتصال — ستبقى التغييرات معلّقة حتى العودة'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('admin-sync-online')));
    await tester.pumpAndSettle();
    expect(find.text('متصل بالخادم'), findsOneWidget);
  });

  testWidgets('kiosk mode opens the full-bleed ink screen and unlocks by PIN', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const AdminSyncKioskScreen()));
    await tester.pumpAndSettle();

    await _scrollDown(tester, 420);
    await _scrollDown(tester, 420);
    await tester.tap(find.byKey(const Key('admin-kiosk-go')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Full-bleed kiosk: the cover frame is gone.
    expect(find.byType(RaqimCoverScaffold), findsNothing);
    final kioskScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(kioskScaffold.backgroundColor, AppColors.teal);
    expect(find.text('وضع الكشك'), findsOneWidget);
    expect(find.text('تسجيل الحضور'), findsOneWidget);
    expect(find.text('تسجيل الحضور · جامع الفرقان'), findsOneWidget);
    expect(find.text('13 / 18'), findsOneWidget);
    expect(find.text('بانتظار أول مسح في هذه الجلسة…'), findsOneWidget);
    expect(find.text('محاكاة مسح طالب'), findsOneWidget);
    expect(find.text('فتح القفل'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Simulate a scan: the next un-scanned student (يحيى وليد) is added.
    await tester.ensureVisible(find.byKey(const Key('admin-kiosk-sim')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('admin-kiosk-sim')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('14 / 18'), findsOneWidget);
    expect(find.text('يحيى وليد — مبكر'), findsOneWidget);
    expect(find.text('يحيى وليد'), findsOneWidget);
    expect(find.text('مبكر · مسح باركود'), findsOneWidget);
    expect(find.text('+5'), findsWidgets);

    // Open the unlock sheet and try a wrong PIN first.
    await tester.ensureVisible(find.byKey(const Key('admin-kiosk-unlock')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('admin-kiosk-unlock')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('فتح قفل الكشك'), findsOneWidget);
    expect(find.text('للمشرف فقط — أدخل رمز PIN'), findsOneWidget);
    expect(find.text('الشاشة مقفلة على تسجيل الحضور'), findsOneWidget);
    expect(find.text('رمز التجربة: 4821'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('admin-kiosk-pin-field')),
      '0000',
    );
    await tester.tap(find.byKey(const Key('admin-kiosk-pin-submit')));
    await tester.pump();
    expect(find.text('رمز PIN غير صحيح — حاول مجددًا'), findsOneWidget);
    expect(find.byType(RaqimCoverScaffold), findsNothing);

    await tester.enterText(
      find.byKey(const Key('admin-kiosk-pin-field')),
      '4821',
    );
    await tester.tap(find.byKey(const Key('admin-kiosk-pin-submit')));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.text('فُتح قفل الكشك — عدت إلى المزامنة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('points kiosk mode counts scans and unlocks back to sync', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const AdminSyncKioskScreen()));
    await tester.pumpAndSettle();

    await _scrollDown(tester, 420);
    await _scrollDown(tester, 420);
    await tester.tap(find.byKey(const Key('admin-kiosk-mode-points')));
    await tester.pumpAndSettle();
    expect(find.text('كشف النقاط'), findsOneWidget);

    await tester.tap(find.byKey(const Key('admin-kiosk-go')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('كشف النقاط'), findsOneWidget);
    expect(find.text('كشف النقاط · جامع الفرقان'), findsOneWidget);
    expect(find.text('آخر عمليات كشف النقاط'), findsOneWidget);
    expect(find.text('13 / 18'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('admin-kiosk-sim')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('admin-kiosk-sim')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('14 / 18'), findsOneWidget);
    expect(find.textContaining('المحصلة 460 نقطة'), findsOneWidget);
    expect(find.text('محصلة 460 · المتاح 322'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tools screen keeps its cover frame and sections', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const AdminToolsScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.showBack, isTrue);
    expect(scaffold.coverHeight, 260);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.title, 'الأدوات');
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.text('الأدوات'), findsWidgets);
    expect(find.text('أدوات مساعدة'), findsNothing);
    expect(find.text('تصدير سياقي · باركود PDF · أوراق التسميع'), findsOneWidget);
    expect(find.text('التصدير'), findsOneWidget);
    expect(find.text('باركود PDF'), findsOneWidget);
    expect(find.text('أوراق التسميع'), findsOneWidget);
    expect(find.textContaining('التصدير السياقي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sync, kiosk and tools never overflow at 320px with textScale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    const scaler = TextScaler.linear(1.3);

    // Sync screen (s7): scroll the whole sheet so every lazy row is built.
    await tester.pumpWidget(
      _wrap(const AdminSyncKioskScreen(), textScaler: scaler),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'sync initial 320x640 x1.3');
    for (var i = 0; i < 6; i++) {
      await _scrollDown(tester, 240);
      expect(
        tester.takeException(),
        isNull,
        reason: 'sync scroll $i at 320x640 x1.3',
      );
    }

    // Offline state at the narrow width.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-sync-online')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'sync offline 320x640 x1.3');
    expect(find.text('غير متصل — وضع دون اتصال'), findsOneWidget);
    // Let the offline toast dismiss so it does not cover the kiosk button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Kiosk screen (s8): enter, swipe through, scan several times.
    for (var i = 0; i < 6; i++) {
      await _scrollDown(tester, 240);
    }
    await tester.ensureVisible(find.byKey(const Key('admin-kiosk-go')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-kiosk-go')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.takeException(),
      isNull,
      reason: 'kiosk initial 320x640 x1.3',
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -240),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull, reason: 'kiosk scroll 320x640 x1.3');

    // Four new scans + a re-scan (the long «استبدال الوقت» title).
    for (var i = 0; i < 5; i++) {
      await tester.ensureVisible(find.byKey(const Key('admin-kiosk-sim')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('admin-kiosk-sim')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester.takeException(),
        isNull,
        reason: 'kiosk scan $i at 320x640 x1.3',
      );
    }
    expect(find.text('17 / 18'), findsOneWidget);

    // Leave the kiosk so its ticking clock timer is disposed with the view.
    await tester.ensureVisible(find.byKey(const Key('admin-kiosk-unlock')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const Key('admin-kiosk-unlock')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull, reason: 'unlock sheet 320x640 x1.3');
    await tester.enterText(
      find.byKey(const Key('admin-kiosk-pin-field')),
      '4821',
    );
    await tester.tap(find.byKey(const Key('admin-kiosk-pin-submit')));
    await tester.pumpAndSettle();
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);

    // Tools screen at the narrow width.
    await tester.pumpWidget(_wrap(const AdminToolsScreen(), textScaler: scaler));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'tools initial 320x640 x1.3');
    for (var i = 0; i < 4; i++) {
      await _scrollDown(tester, 220);
      expect(
        tester.takeException(),
        isNull,
        reason: 'tools scroll $i at 320x640 x1.3',
      );
    }
  });
}
