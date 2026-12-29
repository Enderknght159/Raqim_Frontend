import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';

Finder _characterTransforms() => find.descendant(
  of: find.byType(RaqimCharacter),
  matching: find.byType(Transform),
);

List<List<double>> _matrices(WidgetTester tester) => tester
    .widgetList<Transform>(_characterTransforms())
    .map((t) => t.transform.storage.toList())
    .toList();

void _expectIdentity(List<List<double>> matrices) {
  final identity = Matrix4.identity().storage.toList();
  expect(matrices, isNotEmpty);
  for (final matrix in matrices) {
    for (var i = 0; i < identity.length; i++) {
      expect(matrix[i], moreOrLessEquals(identity[i], epsilon: 1e-6));
    }
  }
}

/// A 360 x 300 cover-sized Stack holding one positioned cover character.
Widget _cover(Widget child, {bool reduced = false}) {
  final body = Center(
    child: SizedBox(
      width: 360,
      height: 300,
      child: Stack(children: <Widget>[child]),
    ),
  );
  return MaterialApp(
    home: reduced
        ? MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: body,
          )
        : body,
  );
}

Positioned _slot(WidgetTester tester) => tester.widget<Positioned>(
  find.descendant(
    of: find.byType(RaqimCoverCharacter),
    matching: find.byType(Positioned),
  ),
);

void main() {
  group('RaqimCoverCharacter parity', () {
    testWidgets('enum sizes keep the prototype cv-char slots', (tester) async {
      Future<Positioned> pumpSlot(RaqimCoverCharacter character) async {
        await tester.pumpWidget(_cover(character));
        await tester.pump();
        return _slot(tester);
      }

      // Enum defaults now carry the new-identity scale: md 104 / sm 96 /
      // xs 88 and bottoms 30 / 30 / 32 (old: 86/80/72, 24/24/26).
      var slot = await pumpSlot(
        const RaqimCoverCharacter(
          pose: RaqimPose.wave,
          motion: RaqimCharacterMotion.none,
        ),
      );
      expect(slot.width, 104);
      expect(slot.left, 8);
      expect(slot.right, isNull);
      expect(slot.bottom, 30);
      expect(tester.getSize(find.byType(SvgPicture)), const Size(104, 104));

      slot = await pumpSlot(
        const RaqimCoverCharacter(
          pose: RaqimPose.wave,
          size: RaqimCoverCharSize.sm,
          motion: RaqimCharacterMotion.none,
        ),
      );
      expect(slot.width, 96);
      expect(slot.left, 8);
      expect(slot.bottom, 30);
      expect(tester.getSize(find.byType(SvgPicture)), const Size(96, 96));

      slot = await pumpSlot(
        const RaqimCoverCharacter(
          pose: RaqimPose.wave,
          size: RaqimCoverCharSize.xs,
          motion: RaqimCharacterMotion.none,
        ),
      );
      expect(slot.width, 88);
      expect(slot.left, 10);
      expect(slot.bottom, 32);
      expect(tester.getSize(find.byType(SvgPicture)), const Size(88, 88));

      slot = await pumpSlot(
        const RaqimCoverCharacter(
          pose: RaqimPose.wave,
          atEnd: true,
          motion: RaqimCharacterMotion.none,
        ),
      );
      expect(slot.width, 104);
      expect(slot.left, isNull);
      expect(slot.right, 8);
      expect(slot.bottom, 30);
      expect(tester.takeException(), isNull);
    });

    testWidgets('explicit width overrides the slot size and keeps enum offsets', (
      tester,
    ) async {
      await tester.pumpWidget(
        _cover(
          const RaqimCoverCharacter(
            pose: RaqimPose.wave,
            width: 158,
            motion: RaqimCharacterMotion.none,
            semanticLabel: 'شخصية الغلاف',
          ),
        ),
      );
      await tester.pump();

      var slot = _slot(tester);
      expect(slot.width, 158);
      expect(slot.left, 8); // md start kept
      expect(slot.right, isNull);
      expect(slot.bottom, 30); // md bottom kept
      expect(tester.getSize(find.byType(SvgPicture)), const Size(158, 158));
      final character = tester.widget<RaqimCharacter>(
        find.byType(RaqimCharacter),
      );
      expect(character.size, 158);
      expect(character.semanticLabel, 'شخصية الغلاف');
      expect(
        tester.widget<SvgPicture>(find.byType(SvgPicture)).semanticsLabel,
        'شخصية الغلاف',
      );

      // Prototype welcome a2: 158 px at left 2 / bottom 38.
      await tester.pumpWidget(
        _cover(
          const RaqimCoverCharacter(
            pose: RaqimPose.waveBook,
            size: RaqimCoverCharSize.xs,
            width: 158,
            left: 2,
            bottom: 38,
            motion: RaqimCharacterMotion.none,
          ),
        ),
      );
      await tester.pump();
      slot = _slot(tester);
      expect(slot.width, 158);
      expect(slot.left, 2);
      expect(slot.right, isNull);
      expect(slot.bottom, 38);
      expect(tester.getSize(find.byType(SvgPicture)), const Size(158, 158));

      // End-anchored override (e.g. courses 114 px at bottom 30).
      await tester.pumpWidget(
        _cover(
          const RaqimCoverCharacter(
            pose: RaqimPose.trophy,
            atEnd: true,
            width: 114,
            right: 12,
            bottom: 30,
            motion: RaqimCharacterMotion.none,
          ),
        ),
      );
      await tester.pump();
      slot = _slot(tester);
      expect(slot.width, 114);
      expect(slot.left, isNull);
      expect(slot.right, 12);
      expect(slot.bottom, 30);
      expect(tester.getSize(find.byType(SvgPicture)), const Size(114, 114));
      expect(tester.takeException(), isNull);
    });

    testWidgets('new default slots fit inside the new cover heights at 320 px', (
      tester,
    ) async {
      Future<void> expectFits({
        required double width,
        required double height,
        required RaqimCoverCharacter character,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(children: <Widget>[character]),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        // Stack is pinned at (0, 0), so the SVG rect is cover-local.
        final rect = tester.getRect(find.byType(SvgPicture));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(width));
        expect(rect.bottom, lessThanOrEqualTo(height));
      }

      // md at the smallest new cover height (260): top = 260 - 30 - 104 = 126.
      await expectFits(
        width: 320,
        height: 260,
        character: const RaqimCoverCharacter(
          pose: RaqimPose.wave,
          motion: RaqimCharacterMotion.none,
        ),
      );
      // sm at the new backdrop default height (298): top = 172.
      await expectFits(
        width: 320,
        height: 298,
        character: const RaqimCoverCharacter(
          pose: RaqimPose.wave,
          size: RaqimCoverCharSize.sm,
          motion: RaqimCharacterMotion.none,
        ),
      );
      // xs at 260: top = 260 - 32 - 88 = 140.
      await expectFits(
        width: 320,
        height: 260,
        character: const RaqimCoverCharacter(
          pose: RaqimPose.wave,
          size: RaqimCoverCharSize.xs,
          motion: RaqimCharacterMotion.none,
        ),
      );
      // End-anchored md at 320 px: left = 320 - 8 - 104 = 208.
      await expectFits(
        width: 320,
        height: 260,
        character: const RaqimCoverCharacter(
          pose: RaqimPose.wave,
          atEnd: true,
          motion: RaqimCharacterMotion.none,
        ),
      );
      // Welcome hero (182 px) on the explicit 560 cover with bottom 38.
      await expectFits(
        width: 390,
        height: 560,
        character: const RaqimCoverCharacter(
          pose: RaqimPose.waveHi,
          width: 182,
          left: 2,
          bottom: 38,
          motion: RaqimCharacterMotion.none,
        ),
      );
    });

    testWidgets('hopOnAppear hops once on mount and settles', (tester) async {
      await tester.pumpWidget(
        _cover(
          const RaqimCoverCharacter(
            pose: RaqimPose.thumbsUp,
            hopOnAppear: true,
          ),
        ),
      );
      await tester.pump();

      final rest = _matrices(tester);
      expect(rest, isNotEmpty);
      _expectIdentity(rest);
      final restTopLeft = tester.getTopLeft(find.byType(SvgPicture));
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      // 22 % of 820 ms: the downward dip with squash (dy 0 → 2).
      await tester.pump(const Duration(milliseconds: 180));
      final dip = _matrices(tester);
      expect(dip, isNot(equals(rest)));
      expect(dip.first[13], greaterThan(0.5));
      expect(tester.getTopLeft(find.byType(SvgPicture)), isNot(restTopLeft));

      // 55 % of 820 ms: the lift (dy → -20).
      await tester.pump(const Duration(milliseconds: 270));
      final lift = _matrices(tester);
      expect(lift.first[13], lessThan(-10));

      // The one-shot hop finishes so pumpAndSettle terminates.
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
      _expectIdentity(_matrices(tester));
      final settledTopLeft = tester.getTopLeft(find.byType(SvgPicture));
      expect(settledTopLeft.dx, moreOrLessEquals(restTopLeft.dx, epsilon: 1e-6));
      expect(settledTopLeft.dy, moreOrLessEquals(restTopLeft.dy, epsilon: 1e-6));

      // A parent rebuild does not replay the appear hop.
      await tester.pumpWidget(
        _cover(
          const RaqimCoverCharacter(
            pose: RaqimPose.thumbsUp,
            hopOnAppear: true,
          ),
        ),
      );
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);

      // Nor does it replay on its own later.
      await tester.pump(const Duration(seconds: 2));
      expect(tester.binding.transientCallbackCount, 0);
      _expectIdentity(_matrices(tester));
      expect(tester.takeException(), isNull);
    });

    testWidgets('hopOnAppear is skipped under reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(
        _cover(
          const RaqimCoverCharacter(
            pose: RaqimPose.thumbsUp,
            hopOnAppear: true,
          ),
          reduced: true,
        ),
      );
      await tester.pump();

      expect(_characterTransforms(), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      final restTopLeft = tester.getTopLeft(find.byType(SvgPicture));
      final restSize = tester.getSize(find.byType(SvgPicture));

      await tester.pump(const Duration(milliseconds: 180));
      await tester.pump(const Duration(milliseconds: 270));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_characterTransforms(), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.getTopLeft(find.byType(SvgPicture)), restTopLeft);
      expect(tester.getSize(find.byType(SvgPicture)), restSize);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hopOnAppear plays alongside the ambient bob loop', (
      tester,
    ) async {
      RaqimCharacter.debugAmbientLoopsInTests = true;
      addTearDown(() => RaqimCharacter.debugAmbientLoopsInTests = false);

      await tester.pumpWidget(
        _cover(
          const RaqimCoverCharacter(
            pose: RaqimPose.thumbsUp,
            hopOnAppear: true,
          ),
        ),
      );
      await tester.pump();

      // Hop (translate/scale/rotate) + float + sway transforms.
      final before = _matrices(tester);
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pump(const Duration(milliseconds: 180));
      expect(_matrices(tester), isNot(equals(before)));

      // The hop finishes, the ambient loop keeps running.
      await tester.pump(const Duration(milliseconds: 820));
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      // Disposing the tree stops and disposes every ticker.
      await tester.pumpWidget(const SizedBox());
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    test('RaqimCoverCharacter stays const-constructible', () {
      const character = RaqimCoverCharacter(
        pose: RaqimPose.thumbsUp,
        width: 158,
        hopOnAppear: true,
        motion: RaqimCharacterMotion.none,
      );
      expect(character.width, 158);
      expect(character.hopOnAppear, isTrue);
      expect(character.size, RaqimCoverCharSize.md);
      expect(character.atEnd, isFalse);
      expect(character.bottom, isNull);
      expect(character.left, isNull);
      expect(character.right, isNull);

      const base = RaqimCharacter(pose: RaqimPose.thumbsUp, hopOnAppear: true);
      expect(base.hopOnAppear, isTrue);
      expect(
        const RaqimCharacter(pose: RaqimPose.thumbsUp).hopOnAppear,
        isFalse,
      );
    });
  });
}
