import 'package:flutter/material.dart';

import 'raqim_character.dart';

/// Cover character slot sizes (prototype `.cv-char`, `.sm`, `.xs`).
enum RaqimCoverCharSize { md, sm, xs }

/// A [RaqimCharacter] placed inside the cover [Stack] at the fixed `.cv-char`
/// slot: bottom-start of the cover (86 / 80 / 72 px wide), or bottom-end with
/// [atEnd] (`.right`, 8 px from the edge).
class RaqimCoverCharacter extends StatelessWidget {
  const RaqimCoverCharacter({
    super.key,
    required this.pose,
    this.size = RaqimCoverCharSize.md,
    this.atEnd = false,
    this.motion = RaqimCharacterMotion.bob,
    this.slow = false,
    this.say = const <String>[],
    this.semanticLabel,
  });

  final RaqimPose pose;
  final RaqimCoverCharSize size;

  /// Anchors the character to the end edge (`right: 8`) instead of the start.
  final bool atEnd;
  final RaqimCharacterMotion motion;
  final bool slow;
  final List<String> say;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final (double width, double bottom, double start) = switch (size) {
      RaqimCoverCharSize.md => (86, 24, 8),
      RaqimCoverCharSize.sm => (80, 24, 8),
      RaqimCoverCharSize.xs => (72, 26, 10),
    };
    final character = RaqimCharacter(
      pose: pose,
      size: width,
      semanticLabel: semanticLabel,
      motion: motion,
      slow: slow,
      say: say,
    );
    if (atEnd) {
      return Positioned(
        right: 8,
        bottom: bottom,
        width: width,
        child: character,
      );
    }
    return Positioned(
      left: start,
      bottom: bottom,
      width: width,
      child: character,
    );
  }
}
