import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The 16 flat Raqim character poses, drawn from `assets/character/*.svg`
/// (full-colour, shadowless, transparent background).
enum RaqimPose {
  clipboard('clipboard'),
  dua('dua'),
  jump('jump'),
  medal('medal'),
  point('point'),
  readRug('read-rug'),
  readStand('read-stand'),
  sad('sad'),
  sleep('sleep'),
  think('think'),
  thumbsUp('thumbs-up'),
  trophy('trophy'),
  walkBook('walk-book'),
  waveBook('wave-book'),
  waveHi('wave-hi'),
  wave('wave');

  const RaqimPose(this.assetName);

  /// File name (without `.svg`) under `assets/character/`.
  final String assetName;
}

/// One flat Raqim character pose, rendered from `assets/character/<pose>.svg`.
///
/// The identity is flat: no shadow, no tint, no decoration — the SVG is
/// already coloured. `flutter_svg` caches the decoded picture per asset, so
/// reusing the same pose across a screen parses it once. When [semanticLabel]
/// is null the illustration is treated as decorative.
class RaqimCharacter extends StatelessWidget {
  const RaqimCharacter({
    super.key,
    required this.pose,
    this.size = 140,
    this.semanticLabel,
  });

  final RaqimPose pose;
  final double size;

  /// Screen-reader label. When null the character is excluded from semantics.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/character/${pose.assetName}.svg',
      width: size,
      height: size,
      fit: BoxFit.contain,
      excludeFromSemantics: semanticLabel == null,
      semanticsLabel: semanticLabel,
      placeholderBuilder: (_) => SizedBox(width: size, height: size),
    );
  }
}
