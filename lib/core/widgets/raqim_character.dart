import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_type.dart';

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

/// Default tap phrases of the prototype `TJM.charPop` (`data-say`), in order.
///
/// Pass `say: kRaqimCharPhrases` to [RaqimCharacter] (or
/// `RaqimCoverCharacter`) to make the character tappable with this rotation.
const List<String> kRaqimCharPhrases = <String>[
  'بالتوفيق!',
  'أحسنت!',
  'استمر، أنت رائع',
  'رقيم معك دائمًا',
];

/// Idle loop for [RaqimCharacter] (the prototype `.pa-char` classes).
///
/// - [none] — still image;
/// - [sway] — `.idle`: gentle sway of the image only (6.5 s, [RaqimCharacter.slow] → 8 s);
/// - [float] — `.bob` container float only (3.8 s);
/// - [bob] — float on the container plus sway on the image.
enum RaqimCharacterMotion { none, sway, float, bob }

/// One flat Raqim character pose, rendered from `assets/character/<pose>.svg`.
///
/// The identity is flat: no shadow, no tint, no decoration — the SVG is
/// already coloured. `flutter_svg` caches the decoded picture per asset, so
/// reusing the same pose across a screen parses it once. When [semanticLabel]
/// is null the illustration is treated as decorative.
///
/// With the default [motion] (`none`), an empty [say] and `hopOnAppear: false`
/// the bare SVG is rendered. [motion] adds the prototype idle loop;
/// [say] and/or [onTap] make the character tappable — an 820 ms spring hop
/// ([RaqimMotion.hop]) and, for [say], a speech bubble showing the phrases in
/// turn (e.g. `say: kRaqimCharPhrases`; pop [RaqimMotion.charPop], holds
/// [RaqimMotion.sheetDragClose], then hides). [hopOnAppear] plays the same
/// spring hop once on first mount. Loops and effects are skipped when
/// [RaqimMotion.reduced] is true, and idle loops also require
/// [RaqimMotion.ambient] (off under `flutter test` unless opted in via
/// [RaqimMotion.debugAmbientInTests] or [debugAmbientLoopsInTests]).
class RaqimCharacter extends StatefulWidget {
  const RaqimCharacter({
    super.key,
    required this.pose,
    this.size = 140,
    this.semanticLabel,
    this.motion = RaqimCharacterMotion.none,
    this.slow = false,
    this.say = const <String>[],
    this.onTap,
    this.hopOnAppear = false,
  });

  final RaqimPose pose;
  final double size;

  /// Screen-reader label. When null the character is excluded from semantics.
  final String? semanticLabel;

  /// Idle loop; [RaqimCharacterMotion.none] keeps the character still.
  final RaqimCharacterMotion motion;

  /// Slows the sway loop from 6.5 s to 8 s (prototype `.slow`).
  final bool slow;

  /// Phrases shown in the speech bubble on tap, one per tap, in order.
  final List<String> say;

  /// Called on every tap, alongside the hop and bubble.
  final VoidCallback? onTap;

  /// Plays the prototype 820 ms spring hop once when the character first
  /// appears, then settles at rest. Works with or without [say]/[onTap] and
  /// alongside [motion]; skipped under reduced motion.
  final bool hopOnAppear;

  /// Test hook: the infinite ambient loops ([motion] sway/float/bob) stay off
  /// under the Flutter test binding so `pumpAndSettle` on any screen with a
  /// breathing cover character still terminates. Motion tests opt back in by
  /// setting this to true in `setUp`.
  @visibleForTesting
  static bool debugAmbientLoopsInTests = false;

  @override
  State<RaqimCharacter> createState() => _RaqimCharacterState();
}

class _RaqimCharacterState extends State<RaqimCharacter>
    with TickerProviderStateMixin {
  /// CSS `transform-origin: 50% 94%`.
  static const Alignment _pivot = Alignment(0, 0.88);
  static const double _deg = math.pi / 180;

  /// Half periods: `repeat(reverse: true)` makes one full cycle 3.8 s / 6.5 s
  /// (8 s when `slow`).
  static const Duration _floatHalf = Duration(milliseconds: 1900);
  static const Duration _swayHalf = Duration(milliseconds: 3250);
  static const Duration _swaySlowHalf = Duration(milliseconds: 4000);

  static const Duration _hopDuration = RaqimMotion.hop;
  static const Duration _bubbleIn = RaqimMotion.charPop;

  /// Opacity finishes at 180 ms of the [RaqimMotion.charPop] (450 ms) pop.
  static const Duration _bubbleOpacity = Duration(milliseconds: 180);
  static const Duration _bubbleOut = RaqimMotion.backdropIn;
  static const Duration _bubbleHold = RaqimMotion.sheetDragClose;

  AnimationController? _float;
  AnimationController? _sway;
  AnimationController? _hop;
  AnimationController? _bubble;
  Timer? _bubbleTimer;

  bool _reduced = false;
  bool _hopAppeared = false;
  bool _bubbleVisible = false;
  String? _bubbleText;
  int _sayIndex = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant RaqimCharacter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.say, widget.say)) {
      _sayIndex = 0;
      if (widget.say.isEmpty) _clearBubble();
    }
    if (oldWidget.motion != widget.motion ||
        oldWidget.slow != widget.slow ||
        oldWidget.say.isEmpty != widget.say.isEmpty ||
        (oldWidget.onTap == null) != (widget.onTap == null) ||
        oldWidget.hopOnAppear != widget.hopOnAppear) {
      _sync();
    }
  }

  /// Creates, disposes and restarts the controllers to match the current
  /// [widget] and reduced-motion state. No ticker runs unless one is needed.
  void _sync() {
    _reduced = RaqimMotion.reduced(context);
    final motion = widget.motion;
    // Infinite ambient loops are gated by [RaqimMotion.ambient] (off under
    // `flutter test` unless `RaqimMotion.debugAmbientInTests` is set, and
    // always off under reduced motion) so `pumpAndSettle` never times out on a
    // screen that embeds a bobbing cover character. The legacy
    // [RaqimCharacter.debugAmbientLoopsInTests] opt-in keeps working too.
    // One-shot tap effects still run whenever motion is not reduced.
    final ambient =
        !_reduced &&
        (RaqimMotion.ambient(context) ||
            RaqimCharacter.debugAmbientLoopsInTests);

    final wantFloat =
        !_reduced &&
        ambient &&
        (motion == RaqimCharacterMotion.float ||
            motion == RaqimCharacterMotion.bob);
    if (wantFloat) {
      _float ??= AnimationController(vsync: this, duration: _floatHalf)
        ..repeat(reverse: true);
    } else {
      _float?.dispose();
      _float = null;
    }

    final wantSway =
        !_reduced &&
        ambient &&
        (motion == RaqimCharacterMotion.sway ||
            motion == RaqimCharacterMotion.bob);
    final swayHalf = widget.slow ? _swaySlowHalf : _swayHalf;
    if (wantSway) {
      if (_sway == null || _sway!.duration != swayHalf) {
        _sway?.dispose();
        _sway = AnimationController(vsync: this, duration: swayHalf)
          ..repeat(reverse: true);
      }
    } else {
      _sway?.dispose();
      _sway = null;
    }

    final tappable = widget.say.isNotEmpty || widget.onTap != null;
    final wantsHop = tappable || widget.hopOnAppear;
    if (!_reduced && wantsHop) {
      _hop ??= AnimationController(vsync: this, duration: _hopDuration);
    } else {
      _hop?.dispose();
      _hop = null;
    }
    // The appear hop is consumed once per State lifetime, even when mounted
    // under reduced motion (where no controller exists and nothing plays).
    if (widget.hopOnAppear && !_hopAppeared) {
      _hopAppeared = true;
      _startHop();
    }

    if (widget.say.isNotEmpty) {
      _bubble ??= AnimationController(
        vsync: this,
        duration: _bubbleIn,
        reverseDuration: _bubbleOut,
      )..addStatusListener(_onBubbleStatus);
    } else {
      _bubble?.removeStatusListener(_onBubbleStatus);
      _bubble?.dispose();
      _bubble = null;
    }
  }

  void _onBubbleStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && _bubbleVisible && mounted) {
      setState(() {
        _bubbleVisible = false;
        _bubbleText = null;
      });
    }
  }

  void _clearBubble() {
    _bubbleTimer?.cancel();
    _bubbleTimer = null;
    _bubbleVisible = false;
    _bubbleText = null;
  }

  /// Restarts the one-shot 820 ms spring hop; no-op under reduced motion.
  void _startHop() {
    if (_reduced) return;
    _hop?.forward(from: 0);
  }

  void _handleTap() {
    widget.onTap?.call();
    _startHop();
    if (widget.say.isEmpty) return;

    final phrase = widget.say[_sayIndex % widget.say.length];
    _sayIndex = (_sayIndex + 1) % widget.say.length;
    _bubbleTimer?.cancel();
    final bubble = _bubble;
    if (_reduced || bubble == null) {
      setState(() {
        _bubbleText = phrase;
        _bubbleVisible = true;
      });
      bubble?.value = 1;
    } else {
      // Restart from 0 while the bubble is flagged hidden, so the transient
      // `dismissed` status of the restart does not clear the new phrase.
      _bubbleVisible = false;
      bubble.forward(from: 0);
      setState(() {
        _bubbleText = phrase;
        _bubbleVisible = true;
      });
    }
    _bubbleTimer = Timer(_bubbleHold, _hideBubble);
  }

  void _hideBubble() {
    _bubbleTimer?.cancel();
    _bubbleTimer = null;
    if (!mounted || !_bubbleVisible) return;
    final bubble = _bubble;
    if (_reduced || bubble == null) {
      setState(() {
        _bubbleVisible = false;
        _bubbleText = null;
      });
      return;
    }
    bubble.animateBack(0, duration: _bubbleOut);
  }

  @override
  void dispose() {
    _bubbleTimer?.cancel();
    _bubble?.removeStatusListener(_onBubbleStatus);
    _bubble?.dispose();
    _hop?.dispose();
    _sway?.dispose();
    _float?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svg = SvgPicture.asset(
      'assets/character/${widget.pose.assetName}.svg',
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      excludeFromSemantics: widget.semanticLabel == null,
      semanticsLabel: widget.semanticLabel,
      placeholderBuilder: (_) =>
          SizedBox(width: widget.size, height: widget.size),
    );
    Widget content = svg;

    final sway = _sway;
    if (sway != null) {
      content = AnimatedBuilder(
        animation: sway,
        child: content,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(sway.value);
          return Transform.rotate(
            angle: _mix(-1.8, 2.2, t) * _deg,
            alignment: _pivot,
            child: Transform.translate(
              offset: Offset(0, _mix(0, -2, t)),
              child: child,
            ),
          );
        },
      );
    }

    final float = _float;
    if (float != null) {
      content = AnimatedBuilder(
        animation: float,
        child: content,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(float.value);
          return Transform.translate(
            offset: Offset(0, _mix(0, -7, t)),
            child: Transform.rotate(
              angle: _mix(-0.6, 0.8, t) * _deg,
              alignment: _pivot,
              child: child,
            ),
          );
        },
      );
    }

    final hop = _hop;
    if (hop != null) {
      content = AnimatedBuilder(
        animation: hop,
        child: content,
        builder: (context, child) {
          final pose = _HopPose.at(hop.value);
          return Transform.translate(
            offset: Offset(0, pose.dy),
            child: Transform.scale(
              scaleX: pose.scaleX,
              scaleY: pose.scaleY,
              alignment: _pivot,
              child: Transform.rotate(
                angle: pose.tilt * _deg,
                alignment: _pivot,
                child: child,
              ),
            ),
          );
        },
      );
    }

    if (widget.say.isNotEmpty || widget.onTap != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: content,
      );
    }

    if (widget.say.isNotEmpty) {
      content = Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: <Widget>[content, if (_bubbleVisible) _buildBubble()],
      );
    }

    return content;
  }

  Widget _buildBubble() {
    final bubble = Container(
      padding: const EdgeInsets.fromLTRB(11, 7, 11, 8),
      decoration: const ShapeDecoration(
        color: AppColors.paper,
        shape: RoundedSuperellipseBorder(
          side: BorderSide(color: AppColors.borderStructural, width: 1.5),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(22.4),
            topRight: Radius.circular(22.4),
            bottomRight: Radius.circular(22.4),
            bottomLeft: Radius.circular(8),
          ),
        ),
      ),
      child: Text(
        _bubbleText ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: RaqimType.label
            .style(color: AppColors.textPrimary)
            .copyWith(fontWeight: FontWeight.w800),
      ),
    );

    final controller = _bubble;
    Widget child = bubble;
    if (controller != null) {
      child = AnimatedBuilder(
        animation: controller,
        child: bubble,
        builder: (context, bubbleChild) {
          if (_reduced) return bubbleChild!;
          final value = controller.value;
          final t = RaqimMotion.spring.transform(value);
          final opacity = math.min(
            1.0,
            value * (_bubbleIn.inMilliseconds / _bubbleOpacity.inMilliseconds),
          );
          return Transform.translate(
            offset: Offset(0, 8 * (1 - t)),
            child: Transform.scale(
              scale: 0.82 + 0.18 * t,
              alignment: Alignment.bottomRight,
              child: Opacity(opacity: opacity, child: bubbleChild),
            ),
          );
        },
      );
    }

    return PositionedDirectional(
      start: 0,
      bottom: widget.size * 0.98,
      child: IgnorePointer(child: child),
    );
  }
}

double _mix(double from, double to, double t) => from + (to - from) * t;

/// Keyframes of the prototype `charHop` (0 / 22 / 55 / 78 / 100 %) and
/// `charTilt` (0 / 30 / 65 / 100 %); every segment is eased with the spring.
class _HopPose {
  const _HopPose(this.dy, this.scaleX, this.scaleY, this.tilt);

  final double dy;
  final double scaleX;
  final double scaleY;

  /// Inner tilt in degrees.
  final double tilt;

  static final Animatable<double> _dy = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      _item(0, 2, 22),
      _item(2, -20, 33),
      _item(-20, 1, 23),
      _item(1, 0, 22),
    ],
  );

  static final Animatable<double> _scaleX = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      _item(1, 1.06, 22),
      _item(1.06, 0.97, 33),
      _item(0.97, 1.04, 23),
      _item(1.04, 1, 22),
    ],
  );

  static final Animatable<double> _scaleY = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      _item(1, 0.93, 22),
      _item(0.93, 1.05, 33),
      _item(1.05, 0.96, 23),
      _item(0.96, 1, 22),
    ],
  );

  static final Animatable<double> _tilt = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      _item(0, -5, 30),
      _item(-5, 4, 35),
      _item(4, 0, 35),
    ],
  );

  static TweenSequenceItem<double> _item(
    double from,
    double to,
    double weight,
  ) {
    return TweenSequenceItem<double>(
      tween: Tween<double>(
        begin: from,
        end: to,
      ).chain(CurveTween(curve: RaqimMotion.spring)),
      weight: weight,
    );
  }

  static _HopPose at(double t) => _HopPose(
    _dy.transform(t),
    _scaleX.transform(t),
    _scaleY.transform(t),
    _tilt.transform(t),
  );
}
