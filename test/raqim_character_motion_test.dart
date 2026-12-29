import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_confetti.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';

Finder _characterTransforms() => find.descendant(
  of: find.byType(RaqimCharacter),
  matching: find.byType(Transform),
);

List<List<double>> _matrices(WidgetTester tester) => tester
    .widgetList<Transform>(_characterTransforms())
    .map((t) => t.transform.storage.toList())
    .toList();

void main() {
  // The infinite ambient loops (sway/float/bob) are off under the widget-test
  // binding by default so `pumpAndSettle` on screens with a cover character
  // terminates; this motion suite opts back in.
  setUp(() => RaqimCharacter.debugAmbientLoopsInTests = true);
  tearDown(() => RaqimCharacter.debugAmbientLoopsInTests = false);

  group('RaqimCharacter', () {
    testWidgets('static character keeps the bare SVG and schedules no frames', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(child: RaqimCharacter(pose: RaqimPose.medal, size: 96)),
        ),
      );
      await tester.pump();

      final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
      expect(svg.width, 96);
      expect(svg.height, 96);
      expect(svg.semanticsLabel, isNull);
      expect(_characterTransforms(), findsNothing);
      expect(
        find.descendant(
          of: find.byType(RaqimCharacter),
          matching: find.byType(GestureDetector),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    for (final motion in const <RaqimCharacterMotion>[
      RaqimCharacterMotion.sway,
      RaqimCharacterMotion.float,
      RaqimCharacterMotion.bob,
    ]) {
      testWidgets('${motion.name} loops the character transforms', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: RaqimCharacter(
                pose: RaqimPose.wave,
                size: 120,
                motion: motion,
              ),
            ),
          ),
        );
        await tester.pump();

        final before = _matrices(tester);
        expect(before, isNotEmpty);
        expect(tester.binding.transientCallbackCount, greaterThan(0));

        await tester.pump(const Duration(milliseconds: 500));
        final after = _matrices(tester);
        expect(after, isNot(equals(before)));

        // Disposing the tree stops and disposes every ticker.
        await tester.pumpWidget(const SizedBox());
        expect(tester.binding.transientCallbackCount, 0);
        expect(tester.takeException(), isNull);
      });
    }

    test('RaqimPose and RaqimCharacterMotion keep their contract', () {
      expect(RaqimPose.values, hasLength(16));
      expect(RaqimPose.values.first.assetName, 'clipboard');
      expect(RaqimPose.values.last.assetName, 'wave');
      expect(RaqimPose.thumbsUp.assetName, 'thumbs-up');
      expect(RaqimCharacterMotion.values, const <RaqimCharacterMotion>[
        RaqimCharacterMotion.none,
        RaqimCharacterMotion.sway,
        RaqimCharacterMotion.float,
        RaqimCharacterMotion.bob,
      ]);
    });

    testWidgets('reduced motion skips idle loops, hop and transforms', (
      tester,
    ) async {
      for (final motion in RaqimCharacterMotion.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Center(
                child: RaqimCharacter(
                  pose: RaqimPose.wave,
                  size: 120,
                  motion: motion,
                  say: const <String>['بالتوفيق!'],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.binding.transientCallbackCount, 0, reason: motion.name);
        expect(_characterTransforms(), findsNothing, reason: motion.name);
        final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
        expect(svg.width, 120);
        expect(svg.height, 120);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('tap hops, calls onTap and cycles the say phrases', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: RaqimCharacter(
              pose: RaqimPose.waveHi,
              say: const <String>['بالتوفيق!', 'أحسنت!'],
              onTap: () => taps++,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('بالتوفيق!'), findsNothing);
      final rest = _matrices(tester);

      await tester.tap(find.byType(RaqimCharacter));
      await tester.pump();
      expect(taps, 1);
      expect(find.text('بالتوفيق!'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pump(const Duration(milliseconds: 180));
      expect(_matrices(tester), isNot(equals(rest)));

      // Hop (820 ms) and bubble entrance (420 ms) finish; hold still running.
      await tester.pump(const Duration(milliseconds: 1000));
      // The hop transform returns to identity (it stays in the tree, settled).
      final identity = Matrix4.identity().storage.toList();
      final settled = _matrices(tester);
      expect(settled.length, greaterThanOrEqualTo(rest.length));
      for (final matrix in settled) {
        for (var i = 0; i < identity.length; i++) {
          expect(matrix[i], moreOrLessEquals(identity[i], epsilon: 1e-6));
        }
      }
      expect(find.text('بالتوفيق!'), findsOneWidget);

      await tester.tap(find.byType(RaqimCharacter));
      await tester.pump();
      expect(taps, 2);
      expect(find.text('بالتوفيق!'), findsNothing);
      expect(find.text('أحسنت!'), findsOneWidget);

      await tester.tap(find.byType(RaqimCharacter));
      await tester.pump();
      expect(find.text('بالتوفيق!'), findsOneWidget);
      expect(find.text('أحسنت!'), findsNothing);

      // 1500 ms hold, then the 300 ms fade-out removes the bubble.
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.text('بالتوفيق!'), findsNothing);
      expect(find.text('أحسنت!'), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion tap shows the bubble without hop, then hides', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Center(
              child: RaqimCharacter(
                pose: RaqimPose.wave,
                say: const <String>['بالتوفيق!', 'أحسنت!'],
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);

      await tester.tap(find.byType(RaqimCharacter));
      await tester.pump();
      expect(taps, 1);
      expect(find.text('بالتوفيق!'), findsOneWidget);
      expect(_characterTransforms(), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pump();
      expect(find.text('بالتوفيق!'), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('RaqimCoverCharacter', () {
    Future<Positioned> pumpSlot(
      WidgetTester tester, {
      RaqimCoverCharSize size = RaqimCoverCharSize.md,
      bool atEnd = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            children: <Widget>[
              const SizedBox(width: 360, height: 300),
              RaqimCoverCharacter(
                pose: RaqimPose.wave,
                size: size,
                atEnd: atEnd,
                motion: RaqimCharacterMotion.none,
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      return tester.widget<Positioned>(
        find.descendant(
          of: find.byType(RaqimCoverCharacter),
          matching: find.byType(Positioned),
        ),
      );
    }

    testWidgets('fills the .cv-char slot in a cover Stack', (tester) async {
      // New-identity enum defaults: md 104 / sm 96 / xs 88 and bottoms
      // 30 / 30 / 32.
      var slot = await pumpSlot(tester);
      expect(slot.left, 8);
      expect(slot.right, isNull);
      expect(slot.bottom, 30);
      expect(slot.width, 104);

      slot = await pumpSlot(tester, size: RaqimCoverCharSize.sm);
      expect(slot.left, 8);
      expect(slot.right, isNull);
      expect(slot.bottom, 30);
      expect(slot.width, 96);

      slot = await pumpSlot(tester, size: RaqimCoverCharSize.xs);
      expect(slot.left, 10);
      expect(slot.right, isNull);
      expect(slot.bottom, 32);
      expect(slot.width, 88);

      slot = await pumpSlot(tester, atEnd: true);
      expect(slot.left, isNull);
      expect(slot.right, 8);
      expect(slot.bottom, 30);
      expect(slot.width, 104);

      final character = tester.widget<RaqimCharacter>(
        find.byType(RaqimCharacter),
      );
      expect(character.pose, RaqimPose.wave);
      expect(character.size, 104);
      expect(character.motion, RaqimCharacterMotion.none);
      expect(tester.takeException(), isNull);
    });

    testWidgets('defaults to a bobbing 104 px character', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Stack(
            children: <Widget>[RaqimCoverCharacter(pose: RaqimPose.waveHi)],
          ),
        ),
      );
      await tester.pump();

      final character = tester.widget<RaqimCharacter>(
        find.byType(RaqimCharacter),
      );
      expect(character.motion, RaqimCharacterMotion.bob);
      expect(character.size, 104);
      expect(character.semanticLabel, isNull);
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pumpWidget(const SizedBox());
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('RaqimConfetti', () {
    testWidgets('does nothing under reduced motion', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (c) {
                context = c;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );

      final done = RaqimConfetti.show(context);
      await tester.pump();
      expect(find.byKey(raqimConfettiKey), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      await done;
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows a burst layer and removes it after the flight', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.expand();
            },
          ),
        ),
      );

      final done = RaqimConfetti.show(context, x: 0.5, y: 0.42, count: 10);
      await tester.pump();
      expect(find.byKey(raqimConfettiKey), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(raqimConfettiKey), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1200));
      expect(find.byKey(raqimConfettiKey), findsNothing);
      await done;
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });
}
