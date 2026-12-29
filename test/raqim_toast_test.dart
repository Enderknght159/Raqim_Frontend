import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/widgets/raqim_toast.dart';

const Key _hostKey = Key('toast-host');

/// A normal Material app host with a [Scaffold] (no ScaffoldMessenger usage
/// by the toast itself).
Widget _host({bool reduced = false, double textScale = 1.0}) {
  return MaterialApp(
    home: Builder(
      builder: (context) {
        final base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            disableAnimations: reduced,
            accessibleNavigation: false,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => TextButton(
                  key: _hostKey,
                  onPressed: () {},
                  child: const Text('host'),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// A bare tree with an [Overlay] and NO [ScaffoldMessenger]/[Scaffold] at all.
Widget _bareOverlayHost() {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(800, 600)),
      child: Overlay(
        initialEntries: <OverlayEntry>[
          OverlayEntry(
            builder: (context) => Center(
              child: Builder(
                builder: (context) => GestureDetector(
                  key: _hostKey,
                  onTap: () {},
                  child: const Text('host'),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

BuildContext _hostContext(WidgetTester tester) =>
    tester.element(find.byKey(_hostKey));

Iterable<Transform> _toastTransforms(WidgetTester tester) {
  return tester.widgetList<Transform>(
    find.ancestor(
      of: find.byKey(raqimToastKey),
      matching: find.byType(Transform),
    ),
  );
}

double _toastOpacity(WidgetTester tester) {
  final opacity = tester.widgetList<Opacity>(
    find.ancestor(
      of: find.byKey(raqimToastKey),
      matching: find.byType(Opacity),
    ),
  );
  return opacity.first.opacity;
}

void main() {
  tearDown(RaqimToast.dismiss);

  testWidgets('appears via Overlay without ScaffoldMessenger', (tester) async {
    await tester.pumpWidget(_bareOverlayHost());
    expect(find.byType(ScaffoldMessenger), findsNothing);
    expect(find.byType(Overlay), findsOneWidget);

    final future = RaqimToast.show(_hostContext(tester), 'تم الحفظ');
    await tester.pump();

    expect(find.byKey(raqimToastKey), findsOneWidget);
    expect(find.text('تم الحفظ'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(
      find.ancestor(
        of: find.byKey(raqimToastKey),
        matching: find.byType(Overlay),
      ),
      findsOneWidget,
    );

    // Finishes after the full timeline and completes its future.
    var completed = false;
    future.then((_) => completed = true);
    await tester.pump(const Duration(milliseconds: 480));
    await tester.pump(const Duration(milliseconds: 3200));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.byKey(raqimToastKey), findsNothing);
    await tester.pump();
    expect(completed, isTrue);
  });

  testWidgets('shows message, icon and at most one action button', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    RaqimToast.show(
      _hostContext(tester),
      'سُجّل حضور أحمد — مبكر (+5)',
      actionLabel: 'تراجع',
      onAction: () {},
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 480));

    expect(find.text('سُجّل حضور أحمد — مبكر (+5)'), findsOneWidget);
    expect(find.text('تراجع'), findsOneWidget);
    // Default check glyph on the icon disc.
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    // Action label without a callback renders no action button.
    RaqimToast.show(
      _hostContext(tester),
      'رسالة بلا إجراء',
      actionLabel: 'تراجع',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.text('رسالة بلا إجراء'), findsOneWidget);
    expect(find.text('تراجع'), findsNothing);

    // Custom icon overrides the default check.
    RaqimToast.show(
      _hostContext(tester),
      'تم النسخ',
      icon: Icons.copy_rounded,
    );
    await tester.pump();
    expect(find.byIcon(Icons.copy_rounded), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing);

    // Surface uses the dark surface fill and sun action colour.
    final surface = tester.widget<DecoratedBox>(
      find.byKey(raqimToastKey),
    );
    final decoration = surface.decoration as ShapeDecoration;
    expect(decoration.color, AppColors.textPrimary);
  });

  testWidgets('action dismisses the toast before invoking onAction', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    var calls = 0;
    RaqimToast.show(
      _hostContext(tester),
      'سُجّل الحضور',
      actionLabel: 'تراجع',
      onAction: () => calls++,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.byKey(raqimToastKey), findsOneWidget);

    await tester.tap(find.text('تراجع'));
    await tester.pump();

    expect(calls, 1);
    expect(find.byKey(raqimToastKey), findsNothing);
    expect(find.text('سُجّل الحضور'), findsNothing);
    // No lingering tickers/timers after the action dismiss.
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('only one toast at a time: a second replaces the first', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    final first = RaqimToast.show(_hostContext(tester), 'الأول');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.text('الأول'), findsOneWidget);

    var firstDone = false;
    first.then((_) => firstDone = true);

    RaqimToast.show(_hostContext(tester), 'الثاني');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 480));

    expect(find.byKey(raqimToastKey), findsOneWidget);
    expect(find.text('الأول'), findsNothing);
    expect(find.text('الثاني'), findsOneWidget);
    await tester.pump();
    expect(firstDone, isTrue);
  });

  testWidgets('auto-dismisses after the 3.2s stay plus 200ms fade-out', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    RaqimToast.show(_hostContext(tester), 'رسالة مؤقتة');
    await tester.pump();

    // Enter (480ms) completes; dwell timer starts.
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.byKey(raqimToastKey), findsOneWidget);

    // Still visible at 3.0s into the dwell.
    await tester.pump(const Duration(milliseconds: 3000));
    expect(find.byKey(raqimToastKey), findsOneWidget);
    expect(_toastOpacity(tester), 1.0);

    // 3.2s reached: fade-out (200ms) starts, toast still painted.
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(raqimToastKey), findsOneWidget);
    expect(_toastOpacity(tester), 1.0);

    // Halfway through the 200ms fade-out.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(raqimToastKey), findsOneWidget);
    expect(_toastOpacity(tester), lessThan(1.0));

    // Fade-out completes and the entry is removed.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.byKey(raqimToastKey), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('enter: 18px + scale .92 -> 1 over 480ms spring, opacity 200ms', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    RaqimToast.show(_hostContext(tester), 'حركة الدخول');
    await tester.pump();

    // First frame: start state.
    expect(find.byKey(raqimToastKey), findsOneWidget);
    expect(_toastOpacity(tester), 0.0);
    final start = _toastTransforms(tester).toList();
    expect(
      start.any(
        (t) => (t.transform.getTranslation().y - RaqimToast.rise).abs() < 1e-6,
      ),
      isTrue,
      reason: 'starts translated 18px down',
    );
    expect(
      start.any(
        (t) => (t.transform.entry(0, 0) - RaqimToast.fromScale).abs() < 1e-6,
      ),
      isTrue,
      reason: 'starts scaled to 0.92',
    );

    // At 200ms: opacity fade is done, transform is still on the spring
    // (the spring curve overshoots slightly past the final position).
    await tester.pump(const Duration(milliseconds: 200));
    expect(_toastOpacity(tester), 1.0);
    final mid = _toastTransforms(tester).toList();
    expect(
      mid.any(
        (t) =>
            t.transform.getTranslation().y.abs() > 1e-3 &&
            t.transform.getTranslation().y.abs() < RaqimToast.rise,
      ),
      isTrue,
      reason: 'translation still settling at 200ms',
    );
    expect(
      mid.any((t) => t.transform.entry(0, 0) > RaqimToast.fromScale),
      isTrue,
      reason: 'spring has started lifting the scale from 0.92',
    );

    // 480ms: spring settled at identity.
    await tester.pump(const Duration(milliseconds: 280));
    final end = _toastTransforms(tester).toList();
    expect(
      end.any((t) => t.transform.getTranslation().y.abs() < 1e-6),
      isTrue,
      reason: 'translation settles to 0',
    );
    expect(
      end.any((t) => (t.transform.entry(0, 0) - 1.0).abs() < 1e-6),
      isTrue,
      reason: 'scale settles to 1',
    );
    expect(_toastOpacity(tester), 1.0);
  });

  testWidgets('reduced motion: instant show/hide, no ticker', (tester) async {
    await tester.pumpWidget(_host(reduced: true));
    RaqimToast.show(_hostContext(tester), 'بلا حركة', actionLabel: 'تراجع', onAction: () {});
    await tester.pump();

    // Final frame immediately: no Opacity/Transform wrappers, no ticker.
    expect(find.byKey(raqimToastKey), findsOneWidget);
    expect(find.text('بلا حركة'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byKey(raqimToastKey),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
    expect(_toastTransforms(tester), isEmpty);
    expect(tester.binding.transientCallbackCount, 0);

    // Still visible for the 3.2s dwell, then hides instantly.
    await tester.pump(const Duration(milliseconds: 3100));
    expect(find.byKey(raqimToastKey), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.byKey(raqimToastKey), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('hover pauses the 3.2s dwell timer', (tester) async {
    await tester.pumpWidget(_host());
    RaqimToast.show(_hostContext(tester), 'يتوقف عند التحويم');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 480));

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byKey(raqimToastKey)));
    await tester.pump();

    // Past the normal 3.2s dwell while hovered: still visible.
    await tester.pump(const Duration(milliseconds: 4000));
    expect(find.byKey(raqimToastKey), findsOneWidget);

    // Leaving restarts the dwell, then it fades out and leaves.
    await gesture.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3000));
    expect(find.byKey(raqimToastKey), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.byKey(raqimToastKey), findsNothing);
  });

  testWidgets('safe when the caller context unmounts', (tester) async {
    await tester.pumpWidget(_host());
    final future = RaqimToast.show(_hostContext(tester), 'بعد إغلاق الشاشة');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.byKey(raqimToastKey), findsOneWidget);

    var completed = false;
    future.then((_) => completed = true);

    // Tear down the whole app while the toast is still on screen.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(completed, isTrue);
  });
}
