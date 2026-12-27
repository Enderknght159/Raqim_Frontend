import 'package:flutter/material.dart';

import 'raqim_character.dart';

/// Emotional states of the flat Raqim student character.
///
/// Each state maps to an approved pose from [RaqimPose]; screens that need a
/// pose outside this list can pass `pose` to [CharacterArt] directly.
enum CharacterState {
  welcome(RaqimPose.waveHi),
  busy(RaqimPose.readRug),
  proud(RaqimPose.medal),
  celebrating(RaqimPose.jump),
  surprised(RaqimPose.think),
  encouraging(RaqimPose.walkBook),
  crowned(RaqimPose.trophy),
  waiting(RaqimPose.sleep);

  const CharacterState(this.pose);

  /// Default pose for this state.
  final RaqimPose pose;
}

/// Flat student character illustration for a [CharacterState].
///
/// Renders [RaqimCharacter] with the state's pose, or with [pose] when given.
/// [color] is kept only for source compatibility with older call sites and is
/// ignored: the character SVGs are already coloured and must not be tinted.
class CharacterArt extends StatelessWidget {
  const CharacterArt({
    super.key,
    this.state = CharacterState.welcome,
    this.size = 140,
    this.color,
    this.pose,
  });

  final CharacterState state;
  final double size;

  /// Ignored — kept so existing callers (`color: ...`) still compile.
  final Color? color;

  /// Explicit pose override; defaults to [CharacterState.pose].
  final RaqimPose? pose;

  @override
  Widget build(BuildContext context) {
    return RaqimCharacter(pose: pose ?? state.pose, size: size);
  }
}
