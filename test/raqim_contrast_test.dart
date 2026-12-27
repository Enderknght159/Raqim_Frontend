import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/raqim_contrast.dart';

void main() {
  group('Raqim contrast rule — polarity', () {
    test('every coloured solid uses white, except amber/sun which use ink', () {
      for (final s in RaqimSurface.values.where((s) => s.isColouredSolid)) {
        final expectedLight = s != RaqimSurface.amber && s != RaqimSurface.sun;
        expect(
          s.hasLightContent,
          expectedLight,
          reason: '${s.name} has wrong content polarity',
        );
      }
    });

    test('no tint or light neutral ever takes white content', () {
      for (final s in RaqimSurface.values) {
        if (s.kind == RaqimSurfaceKind.tint ||
            s == RaqimSurface.soft ||
            s == RaqimSurface.softGreen ||
            s == RaqimSurface.background ||
            s == RaqimSurface.backgroundSoft ||
            s == RaqimSurface.paper ||
            s == RaqimSurface.paperSoft) {
          expect(s.hasLightContent, isFalse, reason: '${s.name} must be dark');
        }
      }
    });
  });

  group('Raqim contrast rule — measured ratios', () {
    test('every pair marked allowsSmallText reaches 4.5:1', () {
      for (final s in RaqimSurface.values.where((s) => s.allowsSmallText)) {
        expect(
          s.ratio,
          greaterThanOrEqualTo(kRaqimAaNormal - 1e-9),
          reason: '${s.name} ratio ${s.ratio.toStringAsFixed(2)} < 4.5',
        );
      }
    });

    test('green and greenFab reach 3:1 for icons/large text but not 4.5', () {
      for (final s in [RaqimSurface.green, RaqimSurface.greenFab]) {
        expect(s.allowsSmallText, isFalse);
        expect(s.ratio, greaterThanOrEqualTo(kRaqimAaLarge));
        expect(s.ratio, lessThan(kRaqimAaNormal));
      }
    });

    test('exact reference ratios match the identity table', () {
      double r(RaqimSurface s) => double.parse(s.ratio.toStringAsFixed(2));
      expect(r(RaqimSurface.green), 3.17);
      expect(r(RaqimSurface.greenFab), 3.60);
      expect(r(RaqimSurface.greenDeep), 5.09);
      expect(r(RaqimSurface.cta), 7.21);
      expect(r(RaqimSurface.teal), 9.38);
      expect(r(RaqimSurface.tealLight), 5.52);
      expect(r(RaqimSurface.danger), 5.45);
      expect(r(RaqimSurface.amber), 6.65);
      expect(r(RaqimSurface.sun), 9.33);
      expect(r(RaqimSurface.greenTint), 4.55);
      expect(r(RaqimSurface.tealTint), 7.86);
      expect(r(RaqimSurface.tealTintLight), 4.62);
      expect(r(RaqimSurface.amberTint), 6.01);
      expect(r(RaqimSurface.dangerTint), 4.77);
      expect(r(RaqimSurface.soft), 6.66);
      expect(r(RaqimSurface.paper), 14.28);
      expect(r(RaqimSurface.background), 13.21);
    });
  });

  group('Raqim contrast rule — forbidden pairs', () {
    const ink = Color(0xFF0E2E3A);
    const white = Color(0xFFFFFFFF);

    test('ink fails on red/blue and on fab/greenDeep solids', () {
      for (final s in [
        RaqimSurface.greenFab,
        RaqimSurface.greenDeep,
        RaqimSurface.cta,
        RaqimSurface.teal,
        RaqimSurface.tealLight,
        RaqimSurface.danger,
      ]) {
        expect(
          contrastRatio(s.fill, ink),
          lessThan(kRaqimAaNormal),
          reason: '${s.name} should reject ink content',
        );
      }
    });

    test('ink on brand green is only a borderline 4.51 and still forbidden', () {
      // Numerically it scrapes past AA, but the solid-fill rule is polarity,
      // not a per-hue exception: brand green must always carry white content.
      final ratio = contrastRatio(RaqimSurface.green.fill, ink);
      expect(ratio, closeTo(4.51, 0.01));
      expect(RaqimSurface.green.hasLightContent, isTrue);
    });

    test('white on any tint or on amber/sun fails badly', () {
      for (final s in [
        RaqimSurface.greenTint,
        RaqimSurface.tealTint,
        RaqimSurface.amberTint,
        RaqimSurface.dangerTint,
        RaqimSurface.amber,
        RaqimSurface.sun,
      ]) {
        expect(
          contrastRatio(s.fill, white),
          lessThan(2.5),
          reason: '${s.name} should reject white content',
        );
      }
    });

    test('amberDeep on amber/sun cannot carry small text', () {
      const amberDeep = Color(0xFF845000);
      expect(
        contrastRatio(RaqimSurface.amber.fill, amberDeep),
        lessThan(kRaqimAaNormal),
      );
      expect(
        contrastRatio(RaqimSurface.sun.fill, amberDeep),
        lessThan(kRaqimAaNormal),
      );
    });

    test('old green tint #E1F5ED with greenDeep is below AA', () {
      expect(
        contrastRatio(const Color(0xFFE1F5ED), const Color(0xFF007E59)),
        lessThan(kRaqimAaNormal),
      );
    });

    test('muted #6F858D fails normal text on background and paper', () {
      const muted = Color(0xFF6F858D);
      expect(
        contrastRatio(RaqimSurface.background.fill, muted),
        lessThan(kRaqimAaNormal),
      );
      expect(
        contrastRatio(RaqimSurface.paper.fill, muted),
        lessThan(kRaqimAaNormal),
      );
    });
  });
}
