import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/widgets/character_art.dart';
import 'package:raqim/core/widgets/raqim_character.dart';

void main() {
  group('Raqim character poses', () {
    test('all 16 poses have a bundled shadowless SVG', () {
      expect(RaqimPose.values, hasLength(16));
      for (final pose in RaqimPose.values) {
        final file = File('assets/character/${pose.assetName}.svg');
        expect(file.existsSync(), isTrue, reason: 'missing ${pose.assetName}');
      }
    });

    testWidgets('RaqimCharacter renders its asset at the requested size', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: RaqimCharacter(pose: RaqimPose.waveHi, size: 120),
          ),
        ),
      );
      await tester.pump();
      final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
      expect(svg.width, 120);
      expect(svg.height, 120);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CharacterArt supports every state and an explicit pose', (
      tester,
    ) async {
      for (final state in CharacterState.values) {
        await tester.pumpWidget(
          MaterialApp(home: Center(child: CharacterArt(state: state, size: 90))),
        );
        await tester.pump();
        expect(find.byType(RaqimCharacter), findsOneWidget);
        final art = tester.widget<CharacterArt>(find.byType(CharacterArt));
        expect(art.size, 90);
        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(
        const MaterialApp(
          home: CharacterArt(state: CharacterState.waiting, pose: RaqimPose.dua),
        ),
      );
      await tester.pump();
      final character = tester.widget<RaqimCharacter>(
        find.byType(RaqimCharacter),
      );
      expect(character.pose, RaqimPose.dua);
    });
  });
}
