import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_contrast.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_shadows.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/responsive_scope.dart';
import 'package:raqim/core/widgets/responsive_shell.dart';

const _dests = [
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

Widget _shellApp({
  required Size size,
  int? selected = 0,
  ValueChanged<int>? onSelect,
  bool showNavigation = true,
  double textScale = 1.0,
  bool reducedMotion = false,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
        disableAnimations: reducedMotion,
      ),
      child: ResponsiveScope(
        data: ResponsiveData.fromSize(size),
        child: ResponsiveShell(
          destinations: _dests,
          selectedIndex: selected,
          onDestinationSelected: onSelect ?? (_) {},
          showNavigation: showNavigation,
          body: const Center(child: Text('body')),
        ),
      ),
    ),
  );
}

void main() {
  group('RaqimDock (compact)', () {
    testWidgets('shows the active label and reports taps', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int? tapped;
      await tester.pumpWidget(
        _shellApp(
          size: const Size(390, 844),
          onSelect: (i) => tapped = i,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(RaqimDock), findsOneWidget);
      expect(find.text('الرئيسية'), findsOneWidget);
      // Inactive destinations keep their label under the icon so legacy
      // navigation semantics (find.text / screen readers) keep working.
      expect(find.text('القرآن'), findsOneWidget);

      final label = tester.widget<Text>(find.text('الرئيسية'));
      expect(label.style?.color, RaqimSurface.greenDeep.on);
      expect(label.style?.fontWeight, FontWeight.w800);

      await tester.tap(find.bySemanticsLabel('القرآن'));
      await tester.pump();
      expect(tapped, 1);
    });

    testWidgets('active pill is a single static greenDeep indicator, never greenFab', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_shellApp(size: const Size(390, 844)));
      await tester.pumpAndSettle();

      final dock = find.byType(RaqimDock);
      final fills = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: dock, matching: find.byType(DecoratedBox)),
          )
          .map((c) => (c.decoration as ShapeDecoration?)?.color)
          .toList();
      expect(fills.where((c) => c == AppColors.greenDeep), hasLength(1));
      expect(fills, isNot(contains(AppColors.greenFab)));
      // The outer paper surface is the only other fill.
      expect(fills.where((c) => c == AppColors.paper), hasLength(1));

      // The active pill is one static r4 squircle carrying dockOn at rest.
      final active = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: dock, matching: find.byType(DecoratedBox)),
          )
          .where((c) {
            final d = c.decoration;
            return d is ShapeDecoration && d.color == AppColors.greenDeep;
          })
          .single;
      final indicator = active.decoration as ShapeDecoration;
      expect(indicator.shadows, RaqimShadows.dockOn);
      expect(indicator.shape, isA<RoundedSuperellipseBorder>());
      expect(
        (indicator.shape as RoundedSuperellipseBorder).borderRadius,
        BorderRadius.circular(RqDockSizes.itemRadius),
      );
      expect(RqDockSizes.itemRadius, RaqimRadii.r4);

      // Outer dock is the r7 squircle with the static dock shadow.
      final outer = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: dock, matching: find.byType(DecoratedBox)),
          )
          .map((c) => c.decoration)
          .whereType<ShapeDecoration>()
          .where((d) => d.color == AppColors.paper)
          .single;
      expect(outer.shadows, RaqimShadows.dock);
      expect(
        (outer.shape as RoundedSuperellipseBorder).borderRadius,
        BorderRadius.circular(RaqimRadii.r7),
      );

      // The pill decoration is static (no AnimatedContainer interpolating
      // shadows or geometry); only transform/opacity/colour animate.
      expect(
        find.descendant(of: dock, matching: find.byType(AnimatedContainer)),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('five tabs fit a 320px screen at 1.3x text scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _shellApp(size: const Size(320, 640), textScale: 1.3),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimDock), findsOneWidget);
      const labels = ['الرئيسية', 'القرآن', 'التحصيل', 'حلقاتي', 'الملف'];
      for (final label in labels) {
        expect(find.text(label), findsOneWidget);
        // 320 - 16 outer (tight) - 12 inner padding = 292 → 58.4 per slot.
        expect(
          tester.getSize(find.bySemanticsLabel(label)).width,
          closeTo(58.4, 0.01),
        );
      }
    });

    testWidgets('reduced motion and hidden navigation behave', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _shellApp(size: const Size(390, 844), reducedMotion: true),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimDock), findsOneWidget);

      await tester.pumpWidget(
        _shellApp(size: const Size(390, 844), showNavigation: false),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RaqimDock), findsNothing);
      expect(find.text('body'), findsOneWidget);
    });
  });

  testWidgets('wide window keeps the rail and reports taps', (tester) async {
    const size = Size(900, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    int? tapped;
    await tester.pumpWidget(
      _shellApp(size: size, onSelect: (i) => tapped = i),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RaqimDock), findsNothing);
    expect(find.byType(NavigationRail), findsOneWidget);

    await tester.tap(find.text('القرآن'));
    await tester.pump();
    expect(tapped, 1);
  });

  group('showAppSheet identity host', () {
    testWidgets('compact renders a sheet with content and grip', (
      tester,
    ) async {
      const size = Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(size: size),
            child: ResponsiveScope(
              data: ResponsiveData.fromSize(size),
              child: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => showAppSheet<void>(
                      context: context,
                      builder: (_) => const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('sheet-content'),
                      ),
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('sheet-content'), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('wide renders a dialog with the content', (tester) async {
      const size = Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(size: size),
            child: ResponsiveScope(
              data: ResponsiveData.fromSize(size),
              child: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => showAppSheet<void>(
                      context: context,
                      builder: (_) => const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('sheet-content'),
                      ),
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('sheet-content'), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
    });
  });
}
