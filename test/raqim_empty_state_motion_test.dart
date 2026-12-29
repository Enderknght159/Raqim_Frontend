import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_motion.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/empty_state.dart';

Widget _wrap(
  Widget child, {
  bool reduced = false,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: AppTheme.dark(),
    home: Builder(
      builder: (context) {
        final base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            disableAnimations: reduced,
            accessibleNavigation: false,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(body: Center(child: child)),
        );
      },
    ),
  );
}

double _opacityOf(WidgetTester tester) {
  return tester
      .widget<Opacity>(
        find.descendant(
          of: find.byType(EmptyState),
          matching: find.byType(Opacity),
        ),
      )
      .opacity;
}

List<Matrix4> _transforms(WidgetTester tester) {
  return tester
      .widgetList<Transform>(
        find.descendant(
          of: find.byType(EmptyState),
          matching: find.byType(Transform),
        ),
      )
      .map((t) => t.transform)
      .toList();
}

bool _isIdentity(Matrix4 m) {
  final id = Matrix4.identity().storage;
  for (var i = 0; i < 16; i++) {
    if ((m.storage[i] - id[i]).abs() > 1e-6) return false;
  }
  return true;
}

bool _anyNonIdentity(WidgetTester tester) =>
    _transforms(tester).any((m) => !_isIdentity(m));

bool _listsDiffer(List<Matrix4> a, List<Matrix4> b) {
  if (a.length != b.length) return true;
  for (var i = 0; i < a.length; i++) {
    for (var j = 0; j < 16; j++) {
      if ((a[i].storage[j] - b[i].storage[j]).abs() > 1e-6) return true;
    }
  }
  return false;
}

void main() {
  testWidgets('entrance pop runs 420ms on spring then settles', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const EmptyState(title: 'لا شيء هنا')));

    expect(_opacityOf(tester), lessThan(0.05));
    // Outermost transform is the pop scale (0.82 → 1).
    expect(_transforms(tester).first.storage[0], closeTo(0.82, 0.001));

    await tester.pump(const Duration(milliseconds: 210));
    final mid = _opacityOf(tester);
    expect(mid, greaterThan(0.2));
    expect(mid, lessThan(0.9));

    await tester.pump(const Duration(milliseconds: 189)); // 399 ms
    expect(_opacityOf(tester), lessThan(1));

    await tester.pump(const Duration(milliseconds: 22)); // 421 ms (> 420)
    expect(_opacityOf(tester), 1);
    expect(_transforms(tester).first.storage[0], closeTo(1, 0.001));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('ambient bob/sway loop ticks only while ambient is true', (
    tester,
  ) async {
    RaqimMotion.debugAmbientInTests = true;
    addTearDown(() => RaqimMotion.debugAmbientInTests = false);

    await tester.pumpWidget(_wrap(const EmptyState(title: 'لا شيء هنا')));
    await tester.pump(const Duration(milliseconds: 500)); // pop finished
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    final a = _transforms(tester);
    await tester.pump(const Duration(milliseconds: 600));
    final b = _transforms(tester);
    expect(_listsDiffer(a, b), isTrue);

    // Ambient off (flag reset + MediaQuery dependency change) stops loops.
    RaqimMotion.debugAmbientInTests = false;
    await tester.pumpWidget(
      _wrap(const EmptyState(title: 'لا شيء هنا'), textScale: 1.1),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.transientCallbackCount, 0);

    final c = _transforms(tester);
    await tester.pump(const Duration(milliseconds: 600));
    final d = _transforms(tester);
    expect(_listsDiffer(c, d), isFalse);
  });

  testWidgets('ambient off (default in tests) leaves no loop ticker', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const EmptyState(title: 'لا شيء هنا')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.binding.transientCallbackCount, 0);
    final a = _transforms(tester);
    await tester.pump(const Duration(milliseconds: 600));
    final b = _transforms(tester);
    expect(_listsDiffer(a, b), isFalse);
  });

  testWidgets('tap on the illustration plays a spring jump and returns', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const EmptyState(title: 'لا شيء هنا')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.binding.transientCallbackCount, 0);
    expect(_anyNonIdentity(tester), isFalse);

    await tester.tap(find.byIcon(Icons.inbox_outlined));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    await tester.pump(const Duration(milliseconds: 160));
    expect(_anyNonIdentity(tester), isTrue);

    await tester.pump(const Duration(milliseconds: 570)); // > 720 ms
    expect(_anyNonIdentity(tester), isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('reduced motion is static with no ticker and ignores tap', (
    tester,
  ) async {
    RaqimMotion.debugAmbientInTests = true;
    addTearDown(() => RaqimMotion.debugAmbientInTests = false);

    await tester.pumpWidget(
      _wrap(const EmptyState(title: 'لا شيء هنا'), reduced: true),
    );
    expect(tester.binding.transientCallbackCount, 0);
    expect(
      find.descendant(
        of: find.byType(EmptyState),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(EmptyState),
        matching: find.byType(Transform),
      ),
      findsNothing,
    );

    await tester.tap(find.byIcon(Icons.inbox_outlined));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.transientCallbackCount, 0);
    expect(_anyNonIdentity(tester), isFalse);
  });

  testWidgets('action uses AppButton, fits 320px at 1.3x, invokes callback', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        EmptyState(
          title: 'لا توجد إعلانات بعد',
          message: 'عندما ينشر المشرف إعلانًا جديدًا ستجده هنا مباشرة.',
          icon: Icons.campaign_outlined,
          actionLabel: 'إضافة إعلان',
          onAction: () => taps++,
        ),
        textScale: 1.3,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(AppButton), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text('إضافة إعلان'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('إضافة إعلان'));
    await tester.pump();
    expect(taps, 1);
  });
}
