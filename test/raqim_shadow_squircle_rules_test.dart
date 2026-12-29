import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_shadows.dart';
import 'package:raqim/core/widgets/adaptive_data_table.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/app_chip.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/core/widgets/info_banner.dart';
import 'package:raqim/core/widgets/list_row.dart';
import 'package:raqim/core/widgets/responsive_shell.dart';
import 'package:raqim/core/widgets/stat_tile.dart';
import 'package:raqim/core/widgets/status_badge.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pump();
}

/// Finds the first [DecoratedBox] shape decoration inside [scope] that
/// satisfies [test].
ShapeDecoration? _findDecoration(
  WidgetTester tester,
  Finder scope,
  bool Function(ShapeDecoration d) test,
) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(of: scope, matching: find.byType(DecoratedBox)),
  );
  for (final box in boxes) {
    final d = box.decoration;
    if (d is ShapeDecoration && test(d)) return d;
  }
  return null;
}

void _expectSquircle(ShapeBorder? shape, double radius) {
  expect(shape, isA<RoundedSuperellipseBorder>());
  expect(
    (shape! as RoundedSuperellipseBorder).borderRadius,
    BorderRadius.circular(radius),
  );
}

Directory _findRepoRoot() {
  var dir = Directory.current;
  while (true) {
    if (File('${dir.path}/pubspec.yaml').existsSync() &&
        Directory('${dir.path}/lib').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) return Directory.current;
    dir = parent;
  }
}

final Directory _repoRoot = _findRepoRoot();

String _repoPath(String relPath) =>
    '${_repoRoot.path}/${relPath.replaceAll('/', Platform.pathSeparator)}';

String _stripCommentLines(String source) {
  final lines = source.split(RegExp(r'\r?\n'));
  return lines
      .map((line) => line.trimLeft().startsWith('//') ? '' : line)
      .join('\n');
}

String _sourceCode(String relPath) =>
    _stripCommentLines(File(_repoPath(relPath)).readAsStringSync());

/// Every `lib/core/widgets/*.dart` file plus the shared bell widget and the
/// app theme, sorted for deterministic failure output.
List<String> _sharedWidgetSources() {
  final rootNorm = _repoRoot.path.replaceAll('\\', '/');
  final dir = Directory(_repoPath('lib/core/widgets'));
  final paths = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) {
        final norm = f.path.replaceAll('\\', '/');
        return norm.startsWith('$rootNorm/')
            ? norm.substring(rootNorm.length + 1)
            : norm;
      })
      .toList()
    ..sort();
  paths.addAll(const [
    'lib/shared/notifications_bell.dart',
    'lib/core/theme/app_theme.dart',
  ]);
  return paths;
}

void main() {
  group('AppCard / ListRow / StatTile shadow + radius tokens', () {
    testWidgets('AppCard is r5 with the card light shadow', (tester) async {
      await _pump(tester, const AppCard(child: Text('بطاقة')));

      final deco = _findDecoration(
        tester,
        find.byType(AppCard),
        (d) => d.color == AppColors.surfaceCard,
      );
      expect(deco, isNotNull);
      expect(deco!.shadows, RaqimShadows.card);
      _expectSquircle(deco.shape, RaqimRadii.r5);
      // Non-tappable cards need no ink layer at all.
      expect(
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(Material),
        ),
        findsNothing,
      );
    });

    testWidgets('tappable AppCard keeps shadow outside and ripple inside', (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        AppCard(onTap: () => taps++, child: const Text('اضغط')),
      );

      final deco = _findDecoration(
        tester,
        find.byType(AppCard),
        (d) => d.color == AppColors.surfaceCard,
      );
      expect(deco!.shadows, RaqimShadows.card);
      _expectSquircle(deco.shape, RaqimRadii.r5);

      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(Material),
        ),
      );
      // Inner Material only supplies the clipped ink layer: transparent fill
      // and no box shadow of its own (no doubled shadow, no clipped shadow).
      expect(material.type, MaterialType.transparency);
      expect(material.clipBehavior, Clip.antiAlias);
      expect(material.elevation, 0);

      final decoratedAncestor = find.ancestor(
        of: find.byType(Material),
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is ShapeDecoration &&
              (w.decoration as ShapeDecoration).shadows == RaqimShadows.card,
        ),
      );
      expect(decoratedAncestor, findsWidgets);
      expect(
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(InkWell),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byType(AppCard));
      expect(taps, 1);
    });

    testWidgets('StatTile uses the stat shadow and r4 radius, not card', (
      tester,
    ) async {
      await _pump(
        tester,
        const StatTile(label: 'الطلاب', value: 42, icon: Icons.groups),
      );

      final card = tester.widget<AppCard>(
        find.descendant(
          of: find.byType(StatTile),
          matching: find.byType(AppCard),
        ),
      );
      expect(card.shadow, RaqimShadows.stat);
      expect(card.radius, RaqimRadii.r4);

      final deco = _findDecoration(
        tester,
        find.byType(StatTile),
        (d) => d.shadows != null,
      );
      expect(deco!.shadows, RaqimShadows.stat);
      _expectSquircle(deco.shape, RaqimRadii.r4);
    });

    testWidgets('ListRow is r5 with the card shadow and keeps ink', (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        ListRow(title: 'صف', subtitle: 'وصف', onTap: () => taps++),
      );

      final deco = _findDecoration(
        tester,
        find.byType(ListRow),
        (d) => d.color == AppColors.surfaceCard,
      );
      expect(deco!.shadows, RaqimShadows.card);
      _expectSquircle(deco.shape, RaqimRadii.r5);

      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(ListRow),
          matching: find.byType(Material),
        ),
      );
      expect(material.type, MaterialType.transparency);
      expect(material.clipBehavior, Clip.antiAlias);

      await tester.tap(find.byType(ListRow));
      expect(taps, 1);
    });
  });

  group('AppButton', () {
    testWidgets('primary is r3 with cta shadow; outlined stays flat', (
      tester,
    ) async {
      await _pump(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppButton(
              key: const Key('primary'),
              label: 'حفظ',
              onPressed: () {},
            ),
            const SizedBox(height: 12),
            AppButton(
              key: const Key('secondary'),
              label: 'إلغاء',
              variant: AppButtonVariant.secondary,
              onPressed: _noop,
            ),
          ],
        ),
      );

      final primary = tester
          .widget<AnimatedContainer>(
            find.descendant(
              of: find.byKey(const Key('primary')),
              matching: find.byType(AnimatedContainer),
            ),
          )
          .decoration! as ShapeDecoration;
      expect(primary.shadows, RaqimShadows.cta);
      _expectSquircle(primary.shape, RaqimRadii.r3);

      final secondary = tester
          .widget<AnimatedContainer>(
            find.descendant(
              of: find.byKey(const Key('secondary')),
              matching: find.byType(AnimatedContainer),
            ),
          )
          .decoration! as ShapeDecoration;
      expect(secondary.shadows, isEmpty);
      _expectSquircle(secondary.shape, RaqimRadii.r3);
    });

    testWidgets('primary keeps the 1px press translate and .955 scale', (
      tester,
    ) async {
      await _pump(
        tester,
        AppButton(
          key: const Key('press'),
          label: 'حفظ',
          onPressed: () {},
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('press'))),
      );
      await tester.pump(const Duration(milliseconds: 120));
      var container = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byKey(const Key('press')),
          matching: find.byType(AnimatedContainer),
        ),
      );
      // Haraka spec: press = scale(.955) translateY(1px) over 70ms.
      expect(container.transform!.storage[13], 1);
      expect(container.transform!.storage[0], closeTo(0.955, 0.0001));
      expect(container.transform!.storage[5], closeTo(0.955, 0.0001));

      await gesture.up();
      await tester.pump();
      container = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byKey(const Key('press')),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(container.transform!.storage[13], 0);
      expect(container.transform!.storage[0], 1);
      expect(container.transform!.storage[5], 1);
    });
  });

  group('flat chips, badges, tiles and banners', () {
    testWidgets('AppChip is r1 and flat', (tester) async {
      await _pump(
        tester,
        AppChip(label: 'الكل', selected: true, onTap: () {}),
      );

      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(AppChip),
          matching: find.byType(Material),
        ),
      );
      _expectSquircle(material.shape, RaqimRadii.r1);
      expect(material.elevation, 0);
      final deco = _findDecoration(
        tester,
        find.byType(AppChip),
        (d) => d.color == AppColors.greenTint,
      );
      expect(deco, isNull, reason: 'AppChip paints no shadow layer');
    });

    testWidgets('StatusBadge is r1 and flat', (tester) async {
      await _pump(
        tester,
        const StatusBadge(label: 'نشط', color: AppColors.brand),
      );

      final deco = _findDecoration(
        tester,
        find.byType(StatusBadge),
        (d) => d.color == AppColors.greenTint,
      );
      expect(deco!.shadows, isNull);
      _expectSquircle(deco.shape, RaqimRadii.r1);
    });

    testWidgets('IconTile defaults to r1', (tester) async {
      await _pump(tester, const IconTile(icon: Icons.star));

      final deco = _findDecoration(
        tester,
        find.byType(IconTile),
        (d) => d.color == AppColors.tealTint,
      );
      _expectSquircle(deco!.shape, RaqimRadii.r1);
      expect(deco.shadows, isNull);
    });

    testWidgets('InfoBanner has r3, is flat and its default margin has bottom 8', (
      tester,
    ) async {
      await _pump(tester, const InfoBanner(message: 'تنبيه مهم'));

      final banner = tester.widget<InfoBanner>(find.byType(InfoBanner));
      expect(banner.margin, const EdgeInsets.fromLTRB(12, 8, 12, 8));

      final container = tester
          .widgetList<Container>(
            find.descendant(
              of: find.byType(InfoBanner),
              matching: find.byType(Container),
            ),
          )
          .first;
      expect(container.margin, const EdgeInsets.fromLTRB(12, 8, 12, 8));
      final deco = container.decoration! as ShapeDecoration;
      expect(deco.shadows, isNull);
      _expectSquircle(deco.shape, RaqimRadii.r3);
    });

    testWidgets('AppDataTable is a flat r5 surface', (tester) async {
      await _pump(
        tester,
        const AppDataTable(
          columns: [DataColumn(label: Text('الاسم'))],
          rows: [
            DataRow(cells: [DataCell(Text('أحمد'))]),
          ],
        ),
      );

      final deco = _findDecoration(
        tester,
        find.byType(AppDataTable),
        (d) => d.color == AppColors.paper,
      );
      expect(deco!.shadows, isNull);
      _expectSquircle(deco.shape, RaqimRadii.r5);
    });
  });

  group('RaqimDock', () {
    testWidgets('outer dock carries dock shadow; active item carries dockOn', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            bottomNavigationBar: RaqimDock(
              destinations: const [
                ResponsiveDestination(
                  icon: Icons.home,
                  label: 'الرئيسية',
                  path: '/',
                ),
                ResponsiveDestination(
                  icon: Icons.person,
                  label: 'الملف',
                  path: '/profile',
                ),
              ],
              selectedIndex: 0,
              onDestinationSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(RqDockSizes.radius, RaqimRadii.r7);
      expect(RqDockSizes.itemRadius, RaqimRadii.r4);

      final dock = find.byType(RaqimDock);
      final outer = _findDecoration(
        tester,
        dock,
        (d) => d.color == AppColors.paper,
      );
      expect(outer, isNotNull);
      expect(outer!.shadows, RaqimShadows.dock);
      _expectSquircle(outer.shape, RaqimRadii.r7);

      // The shadow-bearing DecoratedBox wraps (not follows) the clipping
      // Material, so the dock shadow is never cut.
      final outerBox = find.ancestor(
        of: find.descendant(of: dock, matching: find.byType(Material)),
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is ShapeDecoration &&
              (w.decoration as ShapeDecoration).shadows == RaqimShadows.dock,
        ),
      );
      expect(outerBox, findsWidgets);

      // A single static indicator pill (a DecoratedBox, never
      // AnimatedContainer) carries the r4 squircle and the dockOn shadow at
      // rest; inactive tabs draw no fill of their own.
      expect(
        find.descendant(of: dock, matching: find.byType(AnimatedContainer)),
        findsNothing,
      );
      final itemRadius = BorderRadius.circular(RaqimRadii.r4);
      final items = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: dock, matching: find.byType(DecoratedBox)),
          )
          .map((c) => c.decoration)
          .whereType<ShapeDecoration>()
          .where((d) {
            final shape = d.shape;
            return shape is RoundedSuperellipseBorder &&
                shape.borderRadius == itemRadius;
          })
          .toList();
      expect(items, hasLength(1));
      final active = items.single;
      expect(active.color, AppColors.greenDeep);
      expect(active.shadows, RaqimShadows.dockOn);
      _expectSquircle(active.shape, RaqimRadii.r4);

      // Inactive tabs are flat (no decoration fill, no shadow).
      expect(
        find.descendant(
          of: dock,
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration is ShapeDecoration &&
                (w.decoration as ShapeDecoration).color !=
                    AppColors.paper &&
                (w.decoration as ShapeDecoration).color != AppColors.greenDeep,
          ),
        ),
        findsNothing,
      );
    });
  });

  group('AppTheme shapes use identity squircles', () {
    final theme = AppTheme.light();

    test('buttons, chips, snack bar, cards, FAB', () {
      _expectSquircle(
        theme.filledButtonTheme.style!.shape!.resolve({}),
        RaqimRadii.r3,
      );
      _expectSquircle(
        theme.elevatedButtonTheme.style!.shape!.resolve({}),
        RaqimRadii.r3,
      );
      _expectSquircle(
        theme.outlinedButtonTheme.style!.shape!.resolve({}),
        RaqimRadii.r3,
      );
      _expectSquircle(theme.chipTheme.shape, RaqimRadii.r1);
      _expectSquircle(theme.snackBarTheme.shape, RaqimRadii.r2);
      _expectSquircle(theme.cardTheme.shape, RaqimRadii.r5);
      _expectSquircle(theme.floatingActionButtonTheme.shape, RaqimRadii.r4);
      _expectSquircle(theme.popupMenuTheme.shape, RaqimRadii.r7);
    });

    test('dialogs r7 and bottom sheet top-only r8', () {
      _expectSquircle(theme.dialogTheme.shape, RaqimRadii.r7);
      final sheet = theme.bottomSheetTheme.shape;
      expect(sheet, isA<RoundedSuperellipseBorder>());
      expect(
        (sheet! as RoundedSuperellipseBorder).borderRadius,
        BorderRadius.vertical(top: Radius.circular(RaqimRadii.r8)),
      );
      // Bottom corners stay square (top-only squircle).
      final r = (sheet as RoundedSuperellipseBorder).borderRadius as BorderRadius;
      expect(r.bottomLeft, Radius.zero);
      expect(r.bottomRight, Radius.zero);
    });

    test('text fields stay OutlineInputBorder at identity r3 (exception)', () {
      final border = theme.inputDecorationTheme.enabledBorder;
      expect(border, isA<OutlineInputBorder>());
      expect(
        (border! as OutlineInputBorder).borderRadius,
        BorderRadius.circular(RaqimRadii.r3),
      );
    });
  });

  group('owned shared widget sources stay token-only', () {
    final widgets = _sharedWidgetSources();

    test('covers every lib/core/widgets/*.dart file', () {
      final coreWidgets =
          widgets.where((p) => p.startsWith('lib/core/widgets/')).toList();
      expect(
        coreWidgets.length,
        greaterThanOrEqualTo(51),
        reason: 'Expected all core widgets to be guarded; found '
            '${coreWidgets.length}',
      );
      for (final required in const [
        'lib/core/widgets/adaptive_sheet.dart',
        'lib/core/widgets/raqim_cover_scaffold.dart',
        'lib/core/widgets/raqim_character.dart',
        'lib/core/widgets/raqim_tabs.dart',
        'lib/core/widgets/raqim_scan_line.dart',
        'lib/core/widgets/raqim_confetti.dart',
        'lib/core/widgets/metric_charts.dart',
        'lib/core/widgets/progress_bar.dart',
        'lib/core/widgets/rating_bar.dart',
        'lib/core/widgets/sparkline.dart',
        'lib/core/widgets/app_loading.dart',
        'lib/core/widgets/raqim_feedback.dart',
        'lib/core/widgets/raqim_fab.dart',
        'lib/core/widgets/responsive_shell.dart',
      ]) {
        expect(widgets, contains(required), reason: '$required must be guarded');
      }
    });

    test('no inline BoxShadow( — shadows come from RaqimShadows tokens', () {
      final offenders = <String>[
        for (final path in widgets)
          if (_sourceCode(path).contains('BoxShadow(')) path,
      ];
      expect(
        offenders,
        isEmpty,
        reason: 'Use RaqimShadows tokens, not inline BoxShadow(:\n'
            '${offenders.join('\n')}',
      );
    });

    test('no gradients, blur or BackdropFilter in shared widgets/theme', () {
      final pattern = RegExp(
        r'LinearGradient|RadialGradient|SweepGradient'
        r'|ImageFilter\.blur|BackdropFilter',
      );
      final offenders = <String>[
        for (final path in widgets)
          if (pattern.hasMatch(_sourceCode(path))) path,
      ];
      expect(
        offenders,
        isEmpty,
        reason: 'Gradients, blur and BackdropFilter are banned:\n'
            '${offenders.join('\n')}',
      );
    });

    test('no plain RoundedRectangleBorder( in shared widgets/theme', () {
      final offenders = <String>[
        for (final path in widgets)
          if (_sourceCode(path).contains('RoundedRectangleBorder(')) path,
      ];
      expect(
        offenders,
        isEmpty,
        reason: 'Use RaqimRadii.squircle / squircleTop, not '
            'RoundedRectangleBorder(:\n${offenders.join('\n')}',
      );
    });

    test('plain BorderRadius.circular only in documented input/pill exceptions', () {
      const exceptionFiles = <String>{
        // Input fields keep OutlineInputBorder (cannot be superellipse).
        'lib/core/widgets/ghost_text_field.dart',
        'lib/core/widgets/sheet_search_field.dart',
        'lib/core/widgets/search_picker_field.dart',
        'lib/core/widgets/number_stepper.dart',
        // Pill / bar-cap / grip exceptions (§0-12) + theme shapes.
        'lib/core/widgets/adaptive_sheet.dart',
        'lib/core/widgets/metric_charts.dart',
        'lib/core/widgets/progress_bar.dart',
        'lib/core/widgets/raqim_fab.dart',
        'lib/core/widgets/raqim_scan_line.dart',
        'lib/core/theme/app_theme.dart',
      };
      final offenders = <String>[
        for (final path in widgets)
          if (!exceptionFiles.contains(path) &&
              _sourceCode(path).contains('BorderRadius.circular('))
            path,
      ];
      expect(
        offenders,
        isEmpty,
        reason: 'Use RaqimRadii.squircle(rN), not BorderRadius.circular(:\n'
            '${offenders.join('\n')}',
      );
    });

    test('shape-bearing shared widgets use RaqimRadii or '
        'RoundedSuperellipseBorder', () {
      const shapeWidgets = <String>[
        'lib/core/widgets/adaptive_data_table.dart',
        'lib/core/widgets/adaptive_sheet.dart',
        'lib/core/widgets/app_button.dart',
        'lib/core/widgets/app_card.dart',
        'lib/core/widgets/app_chip.dart',
        'lib/core/widgets/connectivity_banner.dart',
        'lib/core/widgets/date_grouped_list.dart',
        'lib/core/widgets/empty_state.dart',
        'lib/core/widgets/ghost_text_field.dart',
        'lib/core/widgets/icon_tile.dart',
        'lib/core/widgets/icon_toggle_group.dart',
        'lib/core/widgets/info_banner.dart',
        'lib/core/widgets/list_row.dart',
        'lib/core/widgets/number_stepper.dart',
        'lib/core/widgets/raqim_backdrop.dart',
        'lib/core/widgets/raqim_character.dart',
        'lib/core/widgets/raqim_cover.dart',
        'lib/core/widgets/raqim_cover_scaffold.dart',
        'lib/core/widgets/raqim_fab.dart',
        'lib/core/widgets/raqim_tabs.dart',
        'lib/core/widgets/rating_bar.dart',
        'lib/core/widgets/responsive_shell.dart',
        'lib/core/widgets/search_picker_field.dart',
        'lib/core/widgets/sheet_search_field.dart',
        'lib/core/widgets/skeleton.dart',
        'lib/core/widgets/stat_tile.dart',
        'lib/core/widgets/status_badge.dart',
      ];
      final squircle = RegExp(r'RaqimRadii\.|RoundedSuperellipseBorder\(');
      final missing = <String>[
        for (final path in shapeWidgets)
          if (!squircle.hasMatch(_sourceCode(path))) path,
      ];
      expect(
        missing,
        isEmpty,
        reason: 'These shape-bearing widgets do not use RaqimRadii / '
            'RoundedSuperellipseBorder:\n${missing.join('\n')}',
      );
    });

    test('specific widget contracts (AdaptiveSheet, cover scaffold, RaqimFab)', () {
      final sheet = _sourceCode('lib/core/widgets/adaptive_sheet.dart');
      expect(
        RegExp(r'RaqimRadii\.squircle\(\s*RaqimRadii\.r7\b').hasMatch(sheet),
        isTrue,
        reason: 'adaptive_sheet.dart dialog radius must be RaqimRadii.r7',
      );
      expect(
        RegExp(r'RaqimRadii\.squircleTop\(\s*RaqimRadii\.r8\b')
            .hasMatch(sheet),
        isTrue,
        reason: 'adaptive_sheet.dart sheet top must be '
            'squircleTop(RaqimRadii.r8)',
      );

      final scaffold = _sourceCode('lib/core/widgets/raqim_cover_scaffold.dart');
      expect(
        scaffold.contains('RaqimShadows.sheet'),
        isTrue,
        reason: 'raqim_cover_scaffold.dart must keep RaqimShadows.sheet',
      );
      expect(
        scaffold.contains('RaqimRadii.r7'),
        isTrue,
        reason: 'raqim_cover_scaffold.dart sheet radius must stay RaqimRadii.r7',
      );

      final fab = _sourceCode('lib/core/widgets/raqim_fab.dart');
      expect(
        fab.contains('BoxShadow('),
        isFalse,
        reason: 'RaqimFab stays flat (no BoxShadow)',
      );
      expect(
        fab.contains('RaqimShadows'),
        isFalse,
        reason: 'RaqimFab stays flat (RaqimShadows.fab is not applied)',
      );
      for (final line in fab.split('\n')) {
        final match =
            RegExp(r'elevation\s*:\s*([0-9]+(?:\.[0-9]+)?)').firstMatch(line);
        expect(
          match == null || double.parse(match.group(1)!) <= 0,
          isTrue,
          reason: 'RaqimFab stays flat (elevation must be 0): $line',
        );
      }
    });
  });
}

void _noop() {}
