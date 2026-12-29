import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_shadows.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/list_row.dart';
import 'package:raqim/core/widgets/stat_tile.dart';

/// Focused motion tests for the `ui-lab/haraka.html` rows + stat cards specs.
Widget _wrap(Widget child, {bool reduced = false}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder: (context) {
        final base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            disableAnimations: reduced,
            accessibleNavigation: false,
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: Center(child: child)),
          ),
        );
      },
    ),
  );
}

/// The shadow-bearing card [DecoratedBox] of a [ListRow] (unique per row).
Finder _rowCard(Finder scope) => find.descendant(
  of: scope,
  matching: find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration is ShapeDecoration &&
        listEquals(
          (w.decoration as ShapeDecoration).shadows,
          RaqimShadows.card,
        ),
  ),
);

double? _entranceOpacity(WidgetTester tester, Finder scope) {
  final finder = find.ancestor(
    of: _rowCard(scope),
    matching: find.byType(Opacity),
  );
  if (finder.evaluate().isEmpty) return null;
  return tester.widget<Opacity>(finder.first).opacity;
}

double _dxOfCard(WidgetTester tester, Finder scope) {
  var dx = 0.0;
  final transforms = tester.widgetList<Transform>(
    find.ancestor(of: _rowCard(scope), matching: find.byType(Transform)),
  );
  for (final t in transforms) {
    final x = t.transform.storage[12];
    if (x.abs() > dx.abs()) dx = x;
  }
  return dx;
}

double _scaleOfAncestors(WidgetTester tester, Finder card) {
  var scale = 1.0;
  final transforms = tester.widgetList<Transform>(
    find.ancestor(of: card, matching: find.byType(Transform)),
  );
  for (final t in transforms) {
    scale *= t.transform.storage[0];
  }
  return scale;
}

Finder _statCard() => find.descendant(
  of: find.byType(StatTile),
  matching: find.byType(AppCard),
);

void main() {
  group('ListRow motion (haraka rows spec)', () {
    testWidgets('entrance slides 14px with opacity over 520ms soft', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(ListRow(title: 'دورة القرآن المكثفة', onTap: () {})),
      );
      final row = find.byType(ListRow);
      expect(_entranceOpacity(tester, row), 0);
      expect(_dxOfCard(tester, row), closeTo(14, 0.001));

      await tester.pump(const Duration(milliseconds: 130));
      final midOpacity = _entranceOpacity(tester, row)!;
      final midDx = _dxOfCard(tester, row);
      expect(midOpacity, greaterThan(0.2));
      expect(midOpacity, lessThan(1));
      expect(midDx, greaterThan(0));
      expect(midDx, lessThan(14));

      await tester.pump(const Duration(milliseconds: 370)); // 500ms
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pump(const Duration(milliseconds: 20)); // 520ms
      expect(_entranceOpacity(tester, row), 1);
      expect(_dxOfCard(tester, row), closeTo(0, 0.001));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('stagger 45ms per index caps at index 5 (5 and 9 same)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListRow(key: const Key('r0'), title: 'صف 0', index: 0),
              ListRow(key: const Key('r5'), title: 'صف 5', index: 5),
              ListRow(key: const Key('r9'), title: 'صف 9', index: 9),
            ],
          ),
        ),
      );
      final r0 = find.byKey(const Key('r0'));
      final r5 = find.byKey(const Key('r5'));
      final r9 = find.byKey(const Key('r9'));

      // At 224ms the capped rows have not started (225ms delay) while index 0
      // is already well into its entrance.
      await tester.pump(const Duration(milliseconds: 224));
      expect(_entranceOpacity(tester, r5), 0);
      expect(_dxOfCard(tester, r5), closeTo(14, 0.001));
      expect(_entranceOpacity(tester, r9), 0);
      expect(_dxOfCard(tester, r9), closeTo(14, 0.001));
      expect(_dxOfCard(tester, r0), lessThan(14));
      expect(_entranceOpacity(tester, r0), greaterThan(0));

      // Just past the 225ms cap both index 5 and index 9 move identically.
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final o5 = _entranceOpacity(tester, r5)!;
      final o9 = _entranceOpacity(tester, r9)!;
      final d5 = _dxOfCard(tester, r5);
      final d9 = _dxOfCard(tester, r9);
      expect(o5, greaterThan(0));
      expect(o5, lessThan(1));
      expect(o9, closeTo(o5, 1e-6));
      expect(d9, closeTo(d5, 1e-6));
      expect(d5, lessThan(14));
      expect(_dxOfCard(tester, r0), lessThan(d5));

      // 225 + 520 = 745ms; everything settles and releases its ticker.
      await tester.pump(const Duration(milliseconds: 600));
      for (final row in [r0, r5, r9]) {
        expect(_entranceOpacity(tester, row), 1);
        expect(_dxOfCard(tester, row), closeTo(0, 0.001));
      }
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('press scales to 0.98 and releases over 320ms spring', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(ListRow(title: 'صف', onTap: () => taps++)),
      );
      final row = find.byType(ListRow);
      final card = _rowCard(row);
      await tester.pump(const Duration(milliseconds: 520));
      expect(_scaleOfAncestors(tester, card), closeTo(1, 1e-6));

      final gesture = await tester.startGesture(tester.getCenter(row));
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump(const Duration(milliseconds: 120));
      expect(_scaleOfAncestors(tester, card), closeTo(0.98, 0.0005));

      await gesture.up();
      await tester.pump();
      expect(taps, 1);

      // Spring release: still depressed early, then passes rest before 320ms.
      await tester.pump(const Duration(milliseconds: 40));
      final early = _scaleOfAncestors(tester, card);
      expect(early, lessThan(1));
      expect(early, greaterThan(0.98));

      await tester.pump(const Duration(milliseconds: 120));
      expect(_scaleOfAncestors(tester, card), greaterThan(1));

      await tester.pump(const Duration(milliseconds: 200));
      expect(_scaleOfAncestors(tester, card), closeTo(1, 1e-6));
      await tester.pumpAndSettle();
      expect(_scaleOfAncestors(tester, card), closeTo(1, 1e-6));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion renders final frame immediately, no ticker', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          ListRow(
            title: 'صف',
            subtitle: 'وصف',
            index: 9,
            onTap: () => taps++,
          ),
          reduced: true,
        ),
      );
      final row = find.byType(ListRow);
      final card = _rowCard(row);
      expect(find.text('صف'), findsOneWidget);
      expect(_entranceOpacity(tester, row), isNull);
      expect(
        find.ancestor(of: card, matching: find.byType(Transform)),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);

      // No delayed timer/ticker wakes up later either.
      await tester.pump(const Duration(milliseconds: 600));
      expect(_entranceOpacity(tester, row), isNull);
      expect(tester.binding.transientCallbackCount, 0);

      final gesture = await tester.startGesture(tester.getCenter(row));
      await tester.pump(const Duration(milliseconds: 120));
      expect(
        find.ancestor(of: card, matching: find.byType(Transform)),
        findsNothing,
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  });

  group('StatTile motion (haraka stat spec)', () {
    testWidgets('count-up runs 900ms and keeps formatted ink text', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const StatTile(label: 'الطلاب', value: 1234, icon: Icons.groups),
        ),
      );
      expect(find.text('0'), findsOneWidget);
      expect(find.text('1,234'), findsNothing);

      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('0'), findsNothing);
      expect(find.text('1,234'), findsNothing);

      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('1,234'), findsOneWidget);
      final text = tester.widget<Text>(find.text('1,234'));
      expect(text.style?.color, AppColors.textPrimary);
      expect(text.style?.fontWeight, FontWeight.w800);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('press pulses to 0.97 and releases over 320ms spring', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(StatTile(label: 'الطلاب', value: 42, onTap: () => taps++)),
      );
      await tester.pump(const Duration(milliseconds: 950));
      final card = _statCard();
      expect(_scaleOfAncestors(tester, card), closeTo(1, 1e-6));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(StatTile)),
      );
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump(const Duration(milliseconds: 120));
      expect(_scaleOfAncestors(tester, card), closeTo(0.97, 0.0005));

      await gesture.up();
      await tester.pump();
      expect(taps, 1);

      await tester.pump(const Duration(milliseconds: 40));
      final early = _scaleOfAncestors(tester, card);
      expect(early, lessThan(1));
      expect(early, greaterThan(0.97));

      await tester.pump(const Duration(milliseconds: 120));
      expect(_scaleOfAncestors(tester, card), greaterThan(1));

      await tester.pump(const Duration(milliseconds: 200));
      expect(_scaleOfAncestors(tester, card), closeTo(1, 1e-6));
      await tester.pumpAndSettle();
      expect(_scaleOfAncestors(tester, card), closeTo(1, 1e-6));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('value update snaps the number and pulses scale 1.03', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const StatTile(label: 'الطلاب', value: 100)),
      );
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('100'), findsOneWidget);
      final card = _statCard();
      expect(_scaleOfAncestors(tester, card), closeTo(1, 1e-6));

      await tester.pumpWidget(
        _wrap(const StatTile(label: 'الطلاب', value: 250)),
      );
      // countOnce: snaps to the new value, never counts from 0 again.
      expect(find.text('250'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      expect(_scaleOfAncestors(tester, card), closeTo(1, 1e-6));

      // 45% of the 450ms pulse = 202.5ms → peak 1.03.
      await tester.pump(const Duration(milliseconds: 202));
      expect(_scaleOfAncestors(tester, card), closeTo(1.03, 0.001));

      await tester.pump(const Duration(milliseconds: 300));
      expect(_scaleOfAncestors(tester, card), closeTo(1, 1e-6));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion shows final value immediately, no ticker', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          StatTile(label: 'الطلاب', value: 1234, onTap: () {}),
          reduced: true,
        ),
      );
      expect(find.text('1,234'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      expect(
        find.ancestor(of: _statCard(), matching: find.byType(Transform)),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);

      // Value update in reduced mode is immediate with no pulse.
      await tester.pumpWidget(
        _wrap(
          StatTile(label: 'الطلاب', value: 5000, onTap: () {}),
          reduced: true,
        ),
      );
      expect(find.text('5,000'), findsOneWidget);
      expect(
        find.ancestor(of: _statCard(), matching: find.byType(Transform)),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(_scaleOfAncestors(tester, _statCard()), closeTo(1, 1e-6));
      expect(tester.binding.transientCallbackCount, 0);
    });
  });
}
