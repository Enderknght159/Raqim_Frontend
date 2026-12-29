import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_contrast.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_shadows.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';
import 'package:raqim/core/widgets/responsive_shell.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
import 'package:raqim/features/student/presentation/student_navigation.dart';
import 'package:raqim/features/teacher/presentation/teacher_navigation.dart';

const _indicatorKey = ValueKey<String>('raqim-dock-indicator');

const _dests = <ResponsiveDestination>[
  ResponsiveDestination(icon: Icons.home, label: 'الرئيسية', path: '/'),
  ResponsiveDestination(icon: Icons.menu_book, label: 'القرآن', path: '/quran'),
  ResponsiveDestination(
    icon: Icons.emoji_events,
    label: 'التحصيل',
    path: '/a',
  ),
  ResponsiveDestination(icon: Icons.groups, label: 'حلقاتي', path: '/teams'),
  ResponsiveDestination(icon: Icons.person, label: 'الملف', path: '/profile'),
];

const _labels = <String>['الرئيسية', 'القرآن', 'التحصيل', 'حلقاتي', 'الملف'];

void _setSurface(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _dockApp({
  Size size = const Size(390, 844),
  int? selected = 0,
  List<ResponsiveDestination> destinations = _dests,
  ValueChanged<int>? onSelect,
  bool reduced = false,
  double textScale = 1.0,
  TextDirection direction = TextDirection.rtl,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) =>
        Directionality(textDirection: direction, child: child!),
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
        disableAnimations: reduced,
      ),
      child: Scaffold(
        bottomNavigationBar: RaqimDock(
          destinations: destinations,
          selectedIndex: selected,
          onDestinationSelected: onSelect ?? (_) {},
        ),
      ),
    ),
  );
}

Widget _liveDockApp({
  required ValueNotifier<int> index,
  List<ResponsiveDestination> destinations = _dests,
  Size size = const Size(390, 844),
  bool reduced = false,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
        disableAnimations: reduced,
      ),
      child: Scaffold(
        bottomNavigationBar: ValueListenableBuilder<int>(
          valueListenable: index,
          builder: (context, value, _) => RaqimDock(
            destinations: destinations,
            selectedIndex: value,
            onDestinationSelected: (i) => index.value = i,
          ),
        ),
      ),
    ),
  );
}

/// Keeps one [MaterialApp] mounted and toggles the dock's presence/selection,
/// mirroring how a compact route switch unmounts the old dock and mounts a
/// new one on the same destination set.
Widget _remountApp({
  required ValueNotifier<bool> show,
  required ValueNotifier<int> selected,
  bool reduced = false,
  Size size = const Size(390, 844),
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: MediaQuery(
      data: MediaQueryData(size: size, disableAnimations: reduced),
      child: Scaffold(
        bottomNavigationBar: ValueListenableBuilder<bool>(
          valueListenable: show,
          builder: (context, visible, _) {
            if (!visible) return const SizedBox.shrink();
            return ValueListenableBuilder<int>(
              valueListenable: selected,
              builder: (context, index, _) => RaqimDock(
                destinations: _dests,
                selectedIndex: index,
                onDestinationSelected: (_) {},
              ),
            );
          },
        ),
      ),
    ),
  );
}

double _widthOf(WidgetTester tester, String label) =>
    tester.getSize(find.bySemanticsLabel(label)).width;

List<double> _widths(WidgetTester tester) => <double>[
  for (final label in _labels) _widthOf(tester, label),
];

double _sum(List<double> values) => values.fold<double>(0, (a, b) => a + b);

Offset _indicatorCenter(WidgetTester tester) =>
    tester.getCenter(find.byKey(_indicatorKey));

ShapeDecoration _indicatorDecoration(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.byKey(_indicatorKey),
      matching: find.byType(DecoratedBox),
    ),
  );
  return box.decoration as ShapeDecoration;
}

List<ShapeDecoration> _pillDecorations(WidgetTester tester) {
  final radius = BorderRadius.circular(RaqimRadii.r4);
  return tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(RaqimDock),
          matching: find.byType(DecoratedBox),
        ),
      )
      .map((b) => b.decoration)
      .whereType<ShapeDecoration>()
      .where((d) {
        final shape = d.shape;
        return shape is RoundedSuperellipseBorder &&
            shape.borderRadius == radius;
      })
      .toList();
}

int _greenFillCount(WidgetTester tester) => _pillDecorations(
  tester,
).where((d) => d.color == AppColors.greenDeep).length;

Finder _outerDockShadow() => find.descendant(
  of: find.byType(RaqimDock),
  matching: find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration is ShapeDecoration &&
        (w.decoration as ShapeDecoration).shadows == RaqimShadows.dock,
  ),
);

Opacity _nearestOpacity(WidgetTester tester, String label) =>
    tester.widget<Opacity>(
      find
          .ancestor(of: find.text(label), matching: find.byType(Opacity))
          .first,
    );

Text _labelText(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label));

/// Current scale of the press [AnimatedScale] on the tab holding [label]
/// (the outermost [ScaleTransition] inside the semantics box).
double _pressScale(WidgetTester tester, String label) => tester
    .widget<ScaleTransition>(
      find
          .descendant(
            of: find.bySemanticsLabel(label),
            matching: find.byType(ScaleTransition),
          )
          .first,
    )
    .scale
    .value;

/// Current Y translation of the label's Transform (slide-in progress).
double _labelSlide(WidgetTester tester, String label) => tester
    .widget<Transform>(
      find
          .ancestor(of: find.text(label), matching: find.byType(Transform))
          .first,
    )
    .transform
    .getTranslation()
    .y;

double _iconPopScale(WidgetTester tester, String path) => tester
    .widget<Transform>(
      find.byKey(ValueKey<String>('raqim-dock-icon-$path')),
    )
    .transform
    .storage[0];

void main() {
  setUp(RaqimDock.debugResetSelectionMemory);
  tearDown(RaqimDock.debugResetSelectionMemory);

  testWidgets('(a) first mount settles immediately with the pill on the slot', (
    tester,
  ) async {
    _setSurface(tester, const Size(390, 844));
    await tester.pumpWidget(_dockApp());
    await tester.pump();

    expect(tester.binding.transientCallbackCount, 0);
    expect(_greenFillCount(tester), 1);
    final indicator = _indicatorDecoration(tester);
    expect(indicator.color, AppColors.greenDeep);
    expect(indicator.shadows, RaqimShadows.dockOn);
    expect(indicator.shape, isA<RoundedSuperellipseBorder>());
    expect(
      (indicator.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(RaqimRadii.r4),
    );
    expect(
      (indicator.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(RqDockSizes.itemRadius),
    );
    // Outer dock keeps the static dock shadow (never clipped).
    expect(_outerDockShadow(), findsOneWidget);

    // Indicator = one slot wide, inner dock tall, centred on the active slot.
    final size = tester.getSize(find.byKey(_indicatorKey));
    expect(size.width, closeTo(354 / 5, 0.01));
    expect(size.height, closeTo(RqDockSizes.height - 12, 0.01));
    final slot = tester.getCenter(find.bySemanticsLabel('الرئيسية'));
    final center = _indicatorCenter(tester);
    expect(center.dx, closeTo(slot.dx, 0.01));
    expect(center.dy, closeTo(slot.dy, 0.01));

    final label = _labelText(tester, 'الرئيسية');
    expect(label.style?.color, RaqimSurface.greenDeep.on);
    expect(label.style?.fontWeight, FontWeight.w800);
    expect(_nearestOpacity(tester, 'الرئيسية').opacity, 1.0);
    expect(_labelSlide(tester, 'الرئيسية'), closeTo(0.0, 0.01));
    // Inactive labels stay visible (legacy find.text/semantics) and secondary.
    final inactive = _labelText(tester, 'القرآن');
    expect(inactive.style?.color, AppTokens.light.textSecondary);
    expect(inactive.style?.fontWeight, FontWeight.w700);
    expect(_nearestOpacity(tester, 'القرآن').opacity, 1.0);

    // Static decorations only: no AnimatedContainer in the dock.
    expect(
      find.descendant(
        of: find.byType(RaqimDock),
        matching: find.byType(AnimatedContainer),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '(b) same-dock 0→1 slides past and bounces beyond target, then settles',
    (tester) async {
      _setSurface(tester, const Size(390, 844));
      final index = ValueNotifier<int>(0);
      addTearDown(index.dispose);
      await tester.pumpWidget(_liveDockApp(index: index));
      await tester.pumpAndSettle();

      final startCenter = _indicatorCenter(tester);
      final targetCenter = tester.getCenter(find.bySemanticsLabel('القرآن'));
      // RTL: slot 0 sits on the right, so travelling to slot 1 moves left.
      expect(targetCenter.dx, lessThan(startCenter.dx));
      expect(index.value, 0);

      index.value = 1;
      await tester.pump(); // rebuild: the pill still sits on the old slot
      expect(_indicatorCenter(tester).dx, closeTo(startCenter.dx, 0.01));
      // Newly selected label starts faded and 4px low; icon pops from 0.92.
      expect(_nearestOpacity(tester, 'القرآن').opacity, 0.0);
      expect(_labelSlide(tester, 'القرآن'), closeTo(4.0, 0.01));
      expect(_iconPopScale(tester, '/quran'), closeTo(0.92, 0.001));
      expect(
        _labelText(tester, 'القرآن').style?.color,
        AppTokens.light.textSecondary,
      );
      // The old label is still white while the pill is still over it.
      expect(
        _labelText(tester, 'الرئيسية').style?.color,
        RaqimSurface.greenDeep.on,
      );
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pump(); // ticker first tick (elapsed 0)
      await tester.pump(const Duration(milliseconds: 105)); // 25%
      final midCenter = _indicatorCenter(tester);
      expect(midCenter.dx, lessThan(startCenter.dx));
      expect(midCenter.dx, greaterThan(targetCenter.dx));
      // Colours blend over the 250ms window inside the 420ms slide.
      final midNewColor = _labelText(tester, 'القرآن').style?.color;
      expect(midNewColor, isNot(AppTokens.light.textSecondary));
      expect(midNewColor, isNot(RaqimSurface.greenDeep.on));
      final midOldColor = _labelText(tester, 'الرئيسية').style?.color;
      expect(midOldColor, isNot(RaqimSurface.greenDeep.on));
      expect(midOldColor, isNot(AppTokens.light.textSecondary));

      await tester.pump(const Duration(milliseconds: 235)); // 340ms ≈ 81%
      final overshootCenter = _indicatorCenter(tester);
      // Small bounce: the pill centre passes slightly beyond the target
      // centre in the travel direction (leftwards in RTL) before settling.
      expect(overshootCenter.dx, lessThan(targetCenter.dx));
      expect(overshootCenter.dx, greaterThan(targetCenter.dx - 10));

      await tester.pumpAndSettle();
      expect(_indicatorCenter(tester).dx, closeTo(targetCenter.dx, 0.01));
      expect(tester.binding.transientCallbackCount, 0);
      expect(_greenFillCount(tester), 1);
      expect(_indicatorDecoration(tester).shadows, RaqimShadows.dockOn);

      final active = _labelText(tester, 'القرآن');
      expect(active.style?.color, RaqimSurface.greenDeep.on);
      expect(active.style?.fontWeight, FontWeight.w800);
      expect(_nearestOpacity(tester, 'القرآن').opacity, 1.0);
      expect(_labelSlide(tester, 'القرآن'), closeTo(0.0, 0.01));
      expect(_iconPopScale(tester, '/quran'), closeTo(1.0, 0.01));
      final old = _labelText(tester, 'الرئيسية');
      expect(old.style?.color, AppTokens.light.textSecondary);
      expect(old.style?.fontWeight, FontWeight.w700);
      expect(old.style?.fontSize, lessThan(active.style!.fontSize!));
      expect(_nearestOpacity(tester, 'الرئيسية').opacity, 1.0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('(c) a freshly mounted dock slides from the remembered tab', (
    tester,
  ) async {
    _setSurface(tester, const Size(390, 844));
    final show = ValueNotifier<bool>(true);
    final selected = ValueNotifier<int>(0);
    addTearDown(show.dispose);
    addTearDown(selected.dispose);
    await tester.pumpWidget(_remountApp(show: show, selected: selected));
    await tester.pumpAndSettle();
    final slot0 = tester.getCenter(find.bySemanticsLabel('الرئيسية'));
    final slot1 = tester.getCenter(find.bySemanticsLabel('القرآن'));
    expect(_indicatorCenter(tester).dx, closeTo(slot0.dx, 0.01));
    expect(slot1.dx, lessThan(slot0.dx));

    // Real route switches unmount the old dock and mount a new one.
    show.value = false;
    await tester.pump();
    expect(find.byType(RaqimDock), findsNothing);

    selected.value = 1;
    show.value = true;
    await tester.pump();
    // First frame of the new dock already starts on the remembered tab.
    expect(_indicatorCenter(tester).dx, closeTo(slot0.dx, 0.01));
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    await tester.pump(); // ticker first tick
    await tester.pump(const Duration(milliseconds: 105));
    final mid = _indicatorCenter(tester);
    expect(mid.dx, lessThan(slot0.dx));
    expect(mid.dx, greaterThan(slot1.dx));

    await tester.pumpAndSettle();
    expect(_indicatorCenter(tester).dx, closeTo(slot1.dx, 0.01));
    expect(_greenFillCount(tester), 1);
    expect(_indicatorDecoration(tester).shadows, RaqimShadows.dockOn);
    expect(_labelText(tester, 'القرآن').style?.color, RaqimSurface.greenDeep.on);
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('(d) equal slot widths at rest and taps report correct indexes', (
    tester,
  ) async {
    _setSurface(tester, const Size(390, 844));
    final taps = <int>[];
    await tester.pumpWidget(_dockApp(onSelect: taps.add));
    await tester.pumpAndSettle();

    final widths = _widths(tester);
    for (final w in widths) {
      expect(w, closeTo(354 / 5, 0.01));
    }
    expect(_sum(widths), closeTo(354, 0.01));

    for (var i = 0; i < _labels.length; i++) {
      await tester.tap(find.bySemanticsLabel(_labels[i]));
      await tester.pump();
      expect(taps.last, i);
    }
    expect(taps, <int>[0, 1, 2, 3, 4]);
    // Selection is controlled by the parent, so the pill did not move.
    expect(_indicatorCenter(tester).dx, closeTo(
      tester.getCenter(find.bySemanticsLabel('الرئيسية')).dx,
      0.01,
    ));
    expect(tester.takeException(), isNull);
  });

  testWidgets('(e) press scales below 1 and springs back; tap fires once', (
    tester,
  ) async {
    _setSurface(tester, const Size(390, 844));
    int? tapped;
    await tester.pumpWidget(_dockApp(onSelect: (i) => tapped = i));
    await tester.pump();

    final item = find.bySemanticsLabel('القرآن');
    final gesture = await tester.startGesture(tester.getCenter(item));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    final midScale = _pressScale(tester, 'القرآن');
    expect(midScale, lessThan(1.0));
    expect(midScale, closeTo(0.93, 0.06));
    expect(tapped, isNull);

    await gesture.up();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(_pressScale(tester, 'القرآن'), closeTo(1.0, 0.0001));
    expect(tapped, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '(f) reduced motion lands on final state instantly with no ticker or scale',
    (tester) async {
      _setSurface(tester, const Size(390, 844));
      final index = ValueNotifier<int>(0);
      addTearDown(index.dispose);
      await tester.pumpWidget(_liveDockApp(index: index, reduced: true));
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      final slot1 = tester.getCenter(find.bySemanticsLabel('القرآن'));
      expect(
        _indicatorCenter(tester).dx,
        closeTo(tester.getCenter(find.bySemanticsLabel('الرئيسية')).dx, 0.01),
      );

      index.value = 1;
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      expect(_indicatorCenter(tester).dx, closeTo(slot1.dx, 0.01));
      expect(_greenFillCount(tester), 1);
      expect(_indicatorDecoration(tester).shadows, RaqimShadows.dockOn);
      expect(_nearestOpacity(tester, 'القرآن').opacity, 1.0);
      expect(_labelSlide(tester, 'القرآن'), closeTo(0.0, 0.01));
      expect(_iconPopScale(tester, '/quran'), closeTo(1.0, 0.001));
      expect(_labelText(tester, 'القرآن').style?.color, RaqimSurface.greenDeep.on);
      expect(
        _labelText(tester, 'الرئيسية').style?.color,
        AppTokens.light.textSecondary,
      );

      final item = find.bySemanticsLabel('القرآن');
      final gesture = await tester.startGesture(tester.getCenter(item));
      await tester.pump(const Duration(milliseconds: 160));
      expect(_pressScale(tester, 'القرآن'), 1.0);
      expect(
        tester
            .widget<AnimatedScale>(
              find
                  .descendant(
                    of: item,
                    matching: find.byType(AnimatedScale),
                  )
                  .first,
            )
            .duration,
        Duration.zero,
      );
      await gesture.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('(f2) reduced motion remount snaps to the remembered tab', (
    tester,
  ) async {
    _setSurface(tester, const Size(390, 844));
    final show = ValueNotifier<bool>(true);
    final selected = ValueNotifier<int>(0);
    addTearDown(show.dispose);
    addTearDown(selected.dispose);
    await tester.pumpWidget(
      _remountApp(show: show, selected: selected, reduced: true),
    );
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    final slot1 = tester.getCenter(find.bySemanticsLabel('القرآن'));

    show.value = false;
    await tester.pump();
    expect(find.byType(RaqimDock), findsNothing);
    selected.value = 1;
    show.value = true;
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    expect(_indicatorCenter(tester).dx, closeTo(slot1.dx, 0.01));
    expect(_greenFillCount(tester), 1);
    expect(_nearestOpacity(tester, 'القرآن').opacity, 1.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('(g) five tabs fit 320px at 1.3x text scale without overflow', (
    tester,
  ) async {
    _setSurface(tester, const Size(320, 640));
    final index = ValueNotifier<int>(0);
    addTearDown(index.dispose);
    await tester.pumpWidget(
      _liveDockApp(index: index, size: const Size(320, 640), textScale: 1.3),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final widths = _widths(tester);
    // 320 - 16 outer (tight) - 12 inner padding = 292 → 58.4 per slot.
    expect(_sum(widths), closeTo(292, 0.01));
    for (final w in widths) {
      expect(w, closeTo(58.4, 0.01));
      expect(w, greaterThanOrEqualTo(0));
    }
    for (final label in _labels) {
      expect(find.text(label), findsOneWidget);
    }
    final size = tester.getSize(find.byKey(_indicatorKey));
    expect(size.width, closeTo(58.4, 0.01));
    expect(size.height, closeTo(RqDockSizes.height - 12, 0.01));

    index.value = 1;
    await tester.pump();
    for (var step = 0; step < 6; step++) {
      await tester.pump(const Duration(milliseconds: 70));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_greenFillCount(tester), 1);
    final slot1 = tester.getCenter(find.bySemanticsLabel('القرآن'));
    expect(_indicatorCenter(tester).dx, closeTo(slot1.dx, 0.01));
  });

  testWidgets('(h) indicator carries dockOn only at rest; never travels', (
    tester,
  ) async {
    _setSurface(tester, const Size(390, 844));
    final index = ValueNotifier<int>(0);
    addTearDown(index.dispose);
    await tester.pumpWidget(_liveDockApp(index: index));
    await tester.pumpAndSettle();

    expect(_indicatorDecoration(tester).shadows, RaqimShadows.dockOn);
    expect(_outerDockShadow(), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(RaqimDock),
        matching: find.byType(AnimatedContainer),
      ),
      findsNothing,
    );

    index.value = 1;
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    expect(_indicatorDecoration(tester).shadows, isEmpty);
    expect(_indicatorDecoration(tester).color, AppColors.greenDeep);
    expect(_outerDockShadow(), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    expect(_indicatorDecoration(tester).shadows, isEmpty);
    expect(_outerDockShadow(), findsOneWidget);

    await tester.pumpAndSettle();
    expect(_indicatorDecoration(tester).shadows, RaqimShadows.dockOn);
    expect(_outerDockShadow(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('null selection hides the pill; empty/out-of-range are safe', (
    tester,
  ) async {
    _setSurface(tester, const Size(390, 844));
    await tester.pumpWidget(_dockApp(selected: null));
    await tester.pump();
    expect(find.byKey(_indicatorKey), findsNothing);
    expect(_greenFillCount(tester), 0);
    for (final label in _labels) {
      expect(find.text(label), findsOneWidget);
      expect(
        _labelText(tester, label).style?.color,
        AppTokens.light.textSecondary,
      );
    }
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(_dockApp(selected: 99));
    await tester.pump();
    expect(find.byKey(_indicatorKey), findsNothing);
    expect(_greenFillCount(tester), 0);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      _dockApp(destinations: const <ResponsiveDestination>[], selected: 0),
    );
    await tester.pump();
    expect(find.byKey(_indicatorKey), findsNothing);
    expect(find.byType(RaqimDock), findsOneWidget);
    expect(tester.takeException(), isNull);

    // A single-destination dock fills the dock with the pill at x = 0.
    await tester.pumpWidget(
      _dockApp(
        destinations: const <ResponsiveDestination>[
          ResponsiveDestination(icon: Icons.home, label: 'الرئيسية', path: '/'),
        ],
        selected: 0,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_indicatorKey), findsOneWidget);
    expect(
      tester.getSize(find.byKey(_indicatorKey)).width,
      closeTo(354, 0.01),
    );
    expect(tester.takeException(), isNull);
  });

  group('(i) dock icon compatibility', () {
    test('every navigation tab icon is a RaqimIcons constant with an asset', () {
      final iconsSource = File(
        'lib/core/icons/raqim_icons.dart',
      ).readAsStringSync();
      final names = <String>{
        for (final t in adminTabs) ...[t.iconName, t.selectedIconName],
        for (final t in studentTabs) ...[t.iconName, t.selectedIconName],
        for (final t in teacherTabs) ...[t.iconName, t.selectedIconName],
      };
      expect(names, isNotEmpty);
      for (final name in names) {
        expect(
          RaqimIcons.all,
          contains(name),
          reason: '$name is not part of the RaqimIcons set',
        );
        expect(
          iconsSource.contains("= '$name';"),
          isTrue,
          reason: 'RaqimIcons has no constant for "$name"',
        );
        expect(
          File('${RaqimIcons.assetDir}$name.svg').existsSync(),
          isTrue,
          reason: 'missing SVG asset ${RaqimIcons.assetDir}$name.svg',
        );
      }
    });

    testWidgets('admin dock crossfades folder→layers and sliders→shield', (
      tester,
    ) async {
      _setSurface(tester, const Size(390, 844));
      final index = ValueNotifier<int>(0);
      addTearDown(index.dispose);
      await tester.pumpWidget(
        _liveDockApp(index: index, destinations: adminDestinations(adminTabs)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimIcon), findsNWidgets(adminTabs.length));

      Iterable<String> iconNames() => tester
          .widgetList<RaqimIcon>(find.byType(RaqimIcon))
          .map((i) => i.name);
      expect(iconNames(), contains('grid'));

      // المحتوى (index 2): folder → layers crossfade.
      await tester.tap(find.bySemanticsLabel('المحتوى'));
      await tester.pump();
      expect(index.value, 2);
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(iconNames().where((n) => n == 'folder'), hasLength(1));
      expect(iconNames().where((n) => n == 'layers'), hasLength(1));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(iconNames(), contains('layers'));
      expect(iconNames(), isNot(contains('folder')));
      expect(iconNames(), hasLength(adminTabs.length));

      // النظام (index 3): sliders → shield.
      await tester.tap(find.bySemanticsLabel('النظام'));
      await tester.pump();
      expect(index.value, 3);
      await tester.pumpAndSettle();
      expect(iconNames(), contains('shield'));
      expect(iconNames(), isNot(contains('sliders')));
      expect(iconNames(), hasLength(adminTabs.length));

      // الطلاب (index 1): users → users (same name) never switches.
      await tester.tap(find.bySemanticsLabel('الطلاب'));
      await tester.pump();
      expect(index.value, 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(iconNames().where((n) => n == 'users'), hasLength(1));
      await tester.pumpAndSettle();
      expect(iconNames().where((n) => n == 'users'), hasLength(1));
      expect(_indicatorDecoration(tester).shadows, RaqimShadows.dockOn);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('student and teacher docks render their identity icons', (
      tester,
    ) async {
      _setSurface(tester, const Size(390, 844));
      for (final destinations in <List<ResponsiveDestination>>[
        studentDestinations,
        teacherDestinations,
      ]) {
        await tester.pumpWidget(
          _dockApp(destinations: destinations, selected: 0),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(RaqimIcon), findsNWidgets(destinations.length));
        expect(_indicatorDecoration(tester).shadows, RaqimShadows.dockOn);
      }
    });
  });
}
