import 'package:flutter/material.dart';

import 'raqim_character.dart';

/// Cover character slot sizes (prototype `.cv-char`, `.sm`, `.xs`).
enum RaqimCoverCharSize { md, sm, xs }

/// A [RaqimCharacter] placed inside the cover [Stack] at the fixed `.cv-char`
/// slot: bottom-start of the cover (86 / 80 / 72 px wide), or bottom-end with
/// [atEnd] (`.right`, 8 px from the edge).
///
/// Prototype covers also use one-off slot dimensions beyond the three enum
/// sizes (for example 158 px at `left: 2; bottom: 38`). Pass [width], [bottom],
/// [left] or [right] to override the corresponding slot value while keeping
/// the enum's other defaults; [hopOnAppear] plays the one-shot success hop.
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
    this.width,
    this.bottom,
    this.left,
    this.right,
    this.hopOnAppear = false,
  });

  final RaqimPose pose;
  final RaqimCoverCharSize size;

  /// Anchors the character to the end edge (`right: 8`) instead of the start.
  final bool atEnd;
  final RaqimCharacterMotion motion;
  final bool slow;
  final List<String> say;
  final String? semanticLabel;

  /// Explicit slot width in logical px; overrides the [size] enum width.
  final double? width;

  /// Explicit bottom offset in logical px; overrides the [size] enum bottom.
  final double? bottom;

  /// Explicit physical left offset when [atEnd] is false; overrides the enum
  /// start offset (8 for md/sm, 10 for xs). Ignored when [atEnd] is true.
  final double? left;

  /// Explicit physical right offset when [atEnd] is true; defaults to 8.
  /// Ignored when [atEnd] is false.
  final double? right;

  /// Plays the prototype hop once when the cover first appears.
  final bool hopOnAppear;

  @override
  Widget build(BuildContext context) {
    final (double enumWidth, double enumBottom, double start) = switch (size) {
      RaqimCoverCharSize.md => (86, 24, 8),
      RaqimCoverCharSize.sm => (80, 24, 8),
      RaqimCoverCharSize.xs => (72, 26, 10),
    };
    final resolvedWidth = width ?? enumWidth;
    final resolvedBottom = bottom ?? enumBottom;
    final character = RaqimCharacter(
      pose: pose,
      size: resolvedWidth,
      semanticLabel: semanticLabel,
      motion: motion,
      slow: slow,
      say: say,
      hopOnAppear: hopOnAppear,
    );
    if (atEnd) {
      return Positioned(
        right: right ?? 8,
        bottom: resolvedBottom,
        width: resolvedWidth,
        child: character,
      );
    }
    return Positioned(
      left: left ?? start,
      bottom: resolvedBottom,
      width: resolvedWidth,
      child: character,
    );
  }
}
