import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/raqim_type.dart';

/// The approved table from TYPOGRAPHY.md: name -> (size, weight, height).
const Map<String, (double, FontWeight, double)> _approved = {
  'display': (34, FontWeight.w800, 1.2),
  'stat': (24, FontWeight.w800, 1.15),
  'h1': (26, FontWeight.w800, 1.3),
  'h2': (22, FontWeight.w800, 1.35),
  'h3': (19, FontWeight.w800, 1.4),
  'title': (17, FontWeight.w800, 1.45),
  'bodyLg': (16, FontWeight.w600, 1.55),
  'body': (15, FontWeight.w600, 1.6),
  'button': (15, FontWeight.w800, 1.2),
  'bodySm': (13, FontWeight.w600, 1.55),
  'buttonSm': (13, FontWeight.w800, 1.2),
  'label': (12, FontWeight.w700, 1.4),
  'caption': (11, FontWeight.w700, 1.4),
  'micro': (10, FontWeight.w700, 1.35),
};

const Color _ink = Color(0xFF0E2E3A);
const Color _ink2 = Color(0xFF51666F);

void main() {
  group('RaqimType scale', () {
    test('every token matches the approved TYPOGRAPHY.md table', () {
      expect(RaqimType.all.length, _approved.length);
      for (final t in RaqimType.all) {
        final expected = _approved[t.name];
        expect(expected, isNotNull, reason: 'unknown token ${t.name}');
        expect(t.size, expected!.$1, reason: '${t.name} size');
        expect(t.weight, expected.$2, reason: '${t.name} weight');
        expect(t.height, expected.$3, reason: '${t.name} height');
      }
    });

    test('token names are unique', () {
      final names = RaqimType.all.map((t) => t.name).toList();
      expect(names.toSet().length, names.length);
    });

    test('sizes stay in 10..34, heights in 1.0..1.7', () {
      for (final t in RaqimType.all) {
        expect(t.size, inInclusiveRange(10, 34), reason: t.name);
        expect(t.height, inInclusiveRange(1.0, 1.7), reason: t.name);
      }
    });

    test('weights are only w600 / w700 / w800', () {
      // Not const: FontWeight overrides ==, which const sets do not allow.
      final allowed = {FontWeight.w600, FontWeight.w700, FontWeight.w800};
      for (final t in RaqimType.all) {
        expect(allowed, contains(t.weight), reason: t.name);
      }
    });

    test('only stat uses tabular figures', () {
      final tabular = RaqimType.all.where((t) => t.tabular).map((t) => t.name);
      expect(tabular, ['stat']);
    });

    test('font family, constants and styleOf()', () {
      expect(RaqimType.fontFamily, 'Baloo Bhaijaan 2');
      expect(RaqimType.minScaleFactor, 0.9);
      expect(RaqimType.maxScaleFactor, 1.3);
      expect(RaqimType.baselineWidth, 360);

      final style = RaqimType.styleOf(RaqimType.h3, color: _ink);
      expect(style.fontFamily, 'Baloo Bhaijaan 2');
      expect(style.fontSize, 19);
      expect(style.fontWeight, FontWeight.w800);
      expect(style.height, 1.4);
      expect(style.color, _ink);
      expect(style.fontFeatures, isNull);

      final stat = RaqimType.styleOf(RaqimType.stat);
      expect(stat.fontFamily, 'Baloo Bhaijaan 2');
      expect(stat.fontSize, 24);
      expect(stat.fontFeatures, RaqimType.tabularFigures);
    });
  });

  group('RaqimType.clampScaler', () {
    test('clamps the system scale to 0.9..1.3', () {
      // (system scale, expected clamped scale) — list of records, not a
      // map keyed by double: const maps reject double keys in Dart 3.11.
      const inputs = <(double, double)>[
        (0.5, 0.9),
        (0.9, 0.9),
        (1.0, 1.0),
        (1.15, 1.15),
        (1.3, 1.3),
        (3.0, 1.3),
      ];
      for (final (input, expected) in inputs) {
        final scaler = RaqimType.clampScaler(TextScaler.linear(input));
        expect(
          scaler.scale(10),
          closeTo(expected * 10, 1e-9),
          reason: 'input $input',
        );
      }
    });

    test('noScaling stays 1.0', () {
      expect(
        RaqimType.clampScaler(TextScaler.noScaling).scale(14),
        closeTo(14, 1e-9),
      );
    });
  });

  group('RaqimType.textTheme', () {
    final theme = RaqimType.textTheme(ink: _ink, ink2: _ink2);

    test('maps the Material text styles to Raqim tokens', () {
      expect(theme.displayLarge!.fontSize, 34); // display
      expect(theme.displayMedium!.fontSize, 34);
      expect(theme.displaySmall!.fontSize, 34);
      expect(theme.headlineLarge!.fontSize, 26); // h1
      expect(theme.headlineMedium!.fontSize, 22); // h2
      expect(theme.headlineSmall!.fontSize, 19); // h3
      expect(theme.titleLarge!.fontSize, 22); // h2
      expect(theme.titleMedium!.fontSize, 17); // title
      expect(theme.titleSmall!.fontSize, 15); // body w700
      expect(theme.titleSmall!.fontWeight, FontWeight.w700);
      expect(theme.bodyLarge!.fontSize, 16); // bodyLg
      expect(theme.bodyMedium!.fontSize, 15); // body
      expect(theme.bodySmall!.fontSize, 13); // bodySm
      expect(theme.labelLarge!.fontSize, 15); // button
      expect(theme.labelLarge!.fontWeight, FontWeight.w800);
      expect(theme.labelLarge!.height, 1.2);
      expect(theme.labelMedium!.fontSize, 13); // buttonSm
      expect(theme.labelMedium!.fontWeight, FontWeight.w800);
      expect(theme.labelSmall!.fontSize, 11); // caption
      expect(theme.labelSmall!.fontWeight, FontWeight.w700);
    });

    test('uses the requested colors and the Raqim font everywhere', () {
      expect(theme.displayLarge!.color, _ink);
      expect(theme.headlineLarge!.color, _ink);
      expect(theme.bodyMedium!.color, _ink);
      expect(theme.labelLarge!.color, _ink);
      expect(theme.bodySmall!.color, _ink2);
      expect(theme.labelSmall!.color, _ink2);
      expect(theme.bodySmall!.fontWeight, FontWeight.w600);
      expect(theme.bodySmall!.height, 1.55);

      final styles = <TextStyle?>[
        theme.displayLarge,
        theme.displayMedium,
        theme.displaySmall,
        theme.headlineLarge,
        theme.headlineMedium,
        theme.headlineSmall,
        theme.titleLarge,
        theme.titleMedium,
        theme.titleSmall,
        theme.bodyLarge,
        theme.bodyMedium,
        theme.bodySmall,
        theme.labelLarge,
        theme.labelMedium,
        theme.labelSmall,
      ];
      for (final s in styles) {
        expect(s!.fontFamily, 'Baloo Bhaijaan 2');
      }
    });
  });

  group('Text scale clamp in the widget tree', () {
    testWidgets('explicit 2.5x MediaQuery is clamped to 1.3', (tester) async {
      double? scaled;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.5)),
          child: Builder(
            builder: (context) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(
                  textScaler: RaqimType.clampScaler(mq.textScaler),
                ),
                child: Builder(
                  builder: (inner) {
                    scaled = MediaQuery.textScalerOf(inner).scale(10);
                    return const SizedBox.shrink();
                  },
                ),
              );
            },
          ),
        ),
      );
      expect(scaled, 13.0);
    });

    testWidgets('MaterialApp builder clamps a 2.5x system scale to 13.0', (
      tester,
    ) async {
      double? scaled;
      await tester.pumpWidget(
        MaterialApp(
          // Same clamp as RaqimApp's MaterialApp.router builder in app.dart.
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            // Simulate a device reporting a 2.5x accessibility scale.
            final raw = mq.copyWith(
              textScaler: const TextScaler.linear(2.5),
            );
            return MediaQuery(
              data: mq.copyWith(
                textScaler: RaqimType.clampScaler(raw.textScaler),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: Builder(
            builder: (context) {
              scaled = MediaQuery.textScalerOf(context).scale(10);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(scaled, 13.0);
    });

    testWidgets('a 0.5x system scale is clamped up to 0.9', (tester) async {
      double? scaled;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final raw = mq.copyWith(
              textScaler: const TextScaler.linear(0.5),
            );
            return MediaQuery(
              data: mq.copyWith(
                textScaler: RaqimType.clampScaler(raw.textScaler),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: Builder(
            builder: (context) {
              scaled = MediaQuery.textScalerOf(context).scale(10);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(scaled, 9.0);
    });
  });
}
