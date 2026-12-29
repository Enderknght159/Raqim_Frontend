// Guards the owner decisions of 2026-12-28 for the shared theme tokens:
// 1. the light shadow («الظل الخفيف») is back in the identity — exact
//    `data-sh="soft"` values from `ui-lab/calm.css` (Flutter sigma-adjusted);
// 2. the identity radii scale is `r1..r8` from `ui-lab/hawiya-data.js`
//    (base × 1.4), with the legacy scale kept intact for existing widgets.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_shadows.dart';

typedef _ShadowSpec = ({
  int color,
  double dx,
  double dy,
  double blur,
  double spread,
});

void main() {
  group('RaqimShadows (calm.css data-sh="soft")', () {
    const specs = <String, _ShadowSpec>{
      'card': (color: 0x470E2E3A, dx: 0, dy: 10, blur: 16.5, spread: -18),
      'stat': (color: 0x4D08382A, dx: 0, dy: 8, blur: 13.0, spread: -14),
      'ticket': (color: 0x6B083626, dx: 0, dy: 12, blur: 18.0, spread: -18),
      'sheet': (color: 0x80023626, dx: 0, dy: -10, blur: 16.5, spread: -22),
      'dock': (color: 0x5208382A, dx: 0, dy: 12, blur: 20.0, spread: -18),
      'dockOn': (color: 0x73006E4C, dx: 0, dy: 6, blur: 10.0, spread: -8),
      'fab': (color: 0x8000805A, dx: 0, dy: 10, blur: 15.0, spread: -10),
      'cta': (color: 0x8000364E, dx: 0, dy: 10, blur: 13.0, spread: -10),
      'ctaSm': (color: 0x80002C40, dx: 0, dy: 8, blur: 11.0, spread: -10),
      'sticker': (color: 0x406E4600, dx: 0, dy: 6, blur: 8.0, spread: -8),
      'bell': (color: 0x40000000, dx: 0, dy: 6, blur: 10.0, spread: -8),
      'wordmark': (color: 0x52042836, dx: 0, dy: 10, blur: 15.0, spread: -12),
      'dot': (color: 0x380E2E3A, dx: 0, dy: 2, blur: 2.5, spread: -2),
    };

    final tokens = <String, List<BoxShadow>>{
      'card': RaqimShadows.card,
      'stat': RaqimShadows.stat,
      'ticket': RaqimShadows.ticket,
      'sheet': RaqimShadows.sheet,
      'dock': RaqimShadows.dock,
      'dockOn': RaqimShadows.dockOn,
      'fab': RaqimShadows.fab,
      'cta': RaqimShadows.cta,
      'ctaSm': RaqimShadows.ctaSm,
      'sticker': RaqimShadows.sticker,
      'bell': RaqimShadows.bell,
      'wordmark': RaqimShadows.wordmark,
      'dot': RaqimShadows.dot,
    };

    test('exposes the 13 soft tokens as single-element const lists', () {
      expect(tokens.length, 13);
      expect(specs.length, 13);
      for (final entry in tokens.entries) {
        expect(entry.value, hasLength(1), reason: entry.key);
      }
    });

    for (final entry in specs.entries) {
      test('${entry.key} matches the literal soft shadow', () {
        final spec = entry.value;
        final shadow = tokens[entry.key]!.single;
        expect(shadow.color.toARGB32(), spec.color, reason: '${entry.key} color');
        expect(shadow.offset, Offset(spec.dx, spec.dy), reason: '${entry.key} offset');
        expect(shadow.blurRadius, spec.blur, reason: '${entry.key} blur');
        expect(shadow.spreadRadius, spec.spread, reason: '${entry.key} spread');
        expect(shadow.blurStyle, BlurStyle.normal, reason: '${entry.key} style');
      });
    }

    test('`all` maps every CSS custom property to the same const token', () {
      expect(RaqimShadows.all, hasLength(13));
      const cssNames = <String, List<BoxShadow>>{
        '--sh-card': RaqimShadows.card,
        '--sh-stat': RaqimShadows.stat,
        '--sh-ticket': RaqimShadows.ticket,
        '--sh-sheet': RaqimShadows.sheet,
        '--sh-dock': RaqimShadows.dock,
        '--sh-dockon': RaqimShadows.dockOn,
        '--sh-fab': RaqimShadows.fab,
        '--sh-cta': RaqimShadows.cta,
        '--sh-ctasm': RaqimShadows.ctaSm,
        '--sh-sticker': RaqimShadows.sticker,
        '--sh-bell': RaqimShadows.bell,
        '--sh-wlogo': RaqimShadows.wordmark,
        '--sh-dot': RaqimShadows.dot,
      };
      for (final entry in cssNames.entries) {
        expect(identical(RaqimShadows.all[entry.key], entry.value), isTrue,
            reason: entry.key);
      }
    });
  });

  group('RaqimRadii', () {
    test('identity scale r1..r8 equals hawiya-data.js base × 1.4', () {
      expect(RaqimRadii.r1, 16.8);
      expect(RaqimRadii.r2, 22.4);
      expect(RaqimRadii.r3, 25.2);
      expect(RaqimRadii.r4, 28.0);
      expect(RaqimRadii.r5, 33.6);
      expect(RaqimRadii.r6, 36.4);
      expect(RaqimRadii.r7, 39.2);
      expect(RaqimRadii.r8, 56.0);
    });

    test('legacy scale is unchanged so existing widgets keep working', () {
      expect(RaqimRadii.xs, 10);
      expect(RaqimRadii.sm, 14);
      expect(RaqimRadii.md, 18);
      expect(RaqimRadii.lg, 22);
      expect(RaqimRadii.xl, 28);
      expect(RaqimRadii.xxl, 34);
      expect(RaqimRadii.hero, 39);
      expect(RaqimRadii.pill, 999);
    });

    test('squircle returns a RoundedSuperellipseBorder on all corners', () {
      final shape = RaqimRadii.squircle(RaqimRadii.r5);
      expect(shape, isA<RoundedSuperellipseBorder>());
      expect(shape.borderRadius, BorderRadius.circular(33.6));
      expect(shape.side, BorderSide.none);

      final outlined = RaqimRadii.squircle(
        RaqimRadii.r3,
        side: const BorderSide(color: Color(0xFF004C69), width: 1.5),
      );
      expect(outlined.borderRadius, BorderRadius.circular(25.2));
      expect(
        outlined.side,
        const BorderSide(color: Color(0xFF004C69), width: 1.5),
      );
    });

    test('squircleTop rounds only the top corners (bottom sheet r8)', () {
      final shape = RaqimRadii.squircleTop(RaqimRadii.r8);
      expect(shape, isA<RoundedSuperellipseBorder>());
      expect(
        shape.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(56)),
      );
      final radius = shape.borderRadius as BorderRadius;
      expect(radius.topLeft, const Radius.circular(56));
      expect(radius.topRight, const Radius.circular(56));
      expect(radius.bottomLeft, Radius.zero);
      expect(radius.bottomRight, Radius.zero);
      expect(shape.side, BorderSide.none);

      final outlined = RaqimRadii.squircleTop(
        RaqimRadii.r7,
        side: const BorderSide(width: 1),
      );
      expect(
        outlined.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(39.2)),
      );
      expect(outlined.side, const BorderSide(width: 1));
    });
  });
}
