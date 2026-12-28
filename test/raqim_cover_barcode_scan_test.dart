import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/presentation/screens/student_barcode_scan_screen.dart';

const _scannerMethodChannel = MethodChannel(
  'dev.steenbakker.mobile_scanner/scanner/method',
);
const _scannerEventChannel = MethodChannel(
  'dev.steenbakker.mobile_scanner/scanner/event',
);
const _scannerOrientationChannel = MethodChannel(
  'dev.steenbakker.mobile_scanner/scanner/deviceOrientation',
);

/// Makes the scanner report an unavailable camera so the screen renders its
/// deterministic fallback (`_ScanEmptyState`) instead of a native camera.
void _mockScannerUnavailable() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_scannerMethodChannel, (call) async {
    throw PlatformException(code: 'test', message: 'camera unavailable');
  });
  messenger.setMockMethodCallHandler(
    _scannerEventChannel,
    (call) async => null,
  );
  messenger.setMockMethodCallHandler(
    _scannerOrientationChannel,
    (call) async => null,
  );
  addTearDown(() {
    messenger.setMockMethodCallHandler(_scannerMethodChannel, null);
    messenger.setMockMethodCallHandler(_scannerEventChannel, null);
    messenger.setMockMethodCallHandler(_scannerOrientationChannel, null);
  });
}

void _surface(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

Widget _wrap(
  Widget child, {
  TextScaler? textScaler,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (context, widget) {
      final media = MediaQuery.of(context).copyWith(
        textScaler: textScaler,
        disableAnimations: disableAnimations,
      );
      return MediaQuery(data: media, child: widget!);
    },
    home: child,
  );
}

void main() {
  testWidgets('barcode scan uses the d4-scan cover (224/deep), back bar and '
      'keeps the scan + manual entry flow', (tester) async {
    _mockScannerUnavailable();
    _surface(tester, const Size(390, 844));

    await tester.pumpWidget(
      _wrap(const StudentBarcodeScanScreen()),
    );
    await tester.pumpAndSettle();

    final frame = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(frame.coverHeight, 224);
    expect(frame.backdrop, RaqimBackdropVariant.deep);
    expect(frame.showBack, isTrue);
    expect(frame.title, 'تسجيل الحضور');
    expect(frame.subtitle, 'مسح باركود الطالب');
    expect(frame.actions, isNotEmpty);
    expect(frame.bottomBar, isNull);
    expect(frame.floatingActionButton, isNull);

    // Floating bar: back button + prototype «كشك» pill.
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byType(RaqimBarPill), findsOneWidget);
    expect(find.text('كشك'), findsOneWidget);

    // Cover: badge, headline, subtitle (prototype d4-scan markup).
    expect(find.text('مسح الباركود + بحث يدوي'), findsOneWidget);
    expect(find.text('سجّل الحضور بسرعة'), findsOneWidget);
    expect(
      find.text('وجّه الكاميرا نحو باركود الطالب — يُسجَّل الوقت تلقائيًا.'),
      findsOneWidget,
    );

    // Sheet: scan hint, existing manual entry strings, camera fallback text.
    expect(
      find.text('وجّه الكاميرا نحو باركود الطالب · frq-xxx'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('الباركود'), findsOneWidget);
    expect(find.text('frq-532'), findsOneWidget);
    expect(find.text('استخدام الباركود'), findsOneWidget);
    expect(
      find.text('الكاميرا غير متاحة — أدخل الباركود يدويًا'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('camera fallback shows the think character (84, bob, لا نتائج)', (
    tester,
  ) async {
    _mockScannerUnavailable();
    _surface(tester, const Size(390, 844));

    await tester.pumpWidget(
      _wrap(const StudentBarcodeScanScreen()),
    );
    await tester.pumpAndSettle();

    final character = tester.widget<RaqimCharacter>(
      find.byType(RaqimCharacter),
    );
    expect(character.pose, RaqimPose.think);
    expect(character.size, 84);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.semanticLabel, 'لا نتائج');
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual entry pops the trimmed barcode value', (tester) async {
    _mockScannerUnavailable();
    _surface(tester, const Size(390, 844));

    String? popped;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  popped = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) => const StudentBarcodeScanScreen(),
                    ),
                  );
                },
                child: const Text('فتح المسح'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('فتح المسح'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentBarcodeScanScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  frq-532  ');
    await tester.tap(find.text('استخدام الباركود'));
    await tester.pumpAndSettle();

    expect(popped, 'frq-532');
    expect(find.byType(StudentBarcodeScanScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('barcode scan does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    _mockScannerUnavailable();
    _surface(tester, const Size(320, 640));

    await tester.pumpWidget(
      _wrap(
        const StudentBarcodeScanScreen(),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Scroll the sheet to the manual entry card and re-check the tight layout.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('استخدام الباركود'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion keeps the screen and character intact', (
    tester,
  ) async {
    _mockScannerUnavailable();
    _surface(tester, const Size(390, 844));

    await tester.pumpWidget(
      _wrap(const StudentBarcodeScanScreen(), disableAnimations: true),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCharacter), findsOneWidget);
    expect(find.text('سجّل الحضور بسرعة'), findsOneWidget);
    expect(find.text('استخدام الباركود'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
