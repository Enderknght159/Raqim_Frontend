import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/cubits/auth_cubit.dart';
import '../core/icons/raqim_icons.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/raqim_motion.dart';
import '../core/theme/raqim_radii.dart';
import '../core/theme/raqim_type.dart';
import '../core/widgets/raqim_character.dart';
import '../core/widgets/raqim_icon.dart';

/// Prototype auto-advance (`a1-splash`: `autoNext: 'a2-welcome', autoMs: 2500`).
const Duration _kAutoAdvance = Duration(milliseconds: 2500);

/// Splash shown while the session is being restored on startup.
///
/// Mirrors prototype `a1-splash` with the new-identity hero scale: the green
/// board (`#00A572`) with its three `.sp-blob` shapes, the white logo (76) at
/// the top-right, the waving character (190, `bob`) above «رقيم» and the
/// subtitle, the three preparing dots, the secure-boot pill and the skip
/// button. Full-screen — no dock and no cover scaffold. Session restoration
/// logic is unchanged.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// Test hook (mirrors [RaqimCharacter.debugAmbientLoopsInTests]): the
  /// infinite ambient loops (floating blobs, pulsing dots) stay off under the
  /// widget-test binding so `pumpAndSettle` terminates. Motion tests opt back
  /// in by setting this to true in `setUp`.
  @visibleForTesting
  static bool debugAmbientLoopsInTests = false;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _autoTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AuthCubit>().restoreSession();
    });
    _autoTimer = Timer(_kAutoAdvance, _leaveForWelcome);
  }

  /// Prototype skip / auto-advance: `clearTimeout` then replace with welcome.
  void _leaveForWelcome() {
    _autoTimer?.cancel();
    _autoTimer = null;
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    router?.go('/welcome');
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _autoTimer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // CSS `.splash` padding: 58px 24px 30px and `.sp-top` top 44 / right 22.
    // The first 20px is the prototype's fake status bar, so the real status
    // bar inset is added on top (docs/COVER_SYSTEM.md §2.2).
    final topInset = mq.padding.top;
    final bottomInset = mq.padding.bottom;
    const white = Colors.white;
    final subColor = Colors.white.withValues(alpha: 0.88);

    final mid = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: _SplashPop(
            delay: const Duration(milliseconds: 120),
            duration: const Duration(milliseconds: 900),
            curve: RaqimMotion.spring,
            child: const RaqimCharacter(
              pose: RaqimPose.waveHi,
              size: 190,
              motion: RaqimCharacterMotion.bob,
              semanticLabel: 'شخصية رقيم ترحب',
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: _SplashPop(
            delay: const Duration(milliseconds: 250),
            child: Text(
              'رقيم',
              textAlign: TextAlign.center,
              style: RaqimType.display.style(color: white),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: _SplashPop(
            delay: const Duration(milliseconds: 350),
            child: Text(
              'منصة إدارة الحلقات والمدارس القرآنية',
              textAlign: TextAlign.center,
              style: RaqimType.bodySm.style(color: subColor),
            ),
          ),
        ),
        const SizedBox(height: 18),
        const _SplashDots(),
      ],
    );

    final foot = _SplashPop(
      delay: const Duration(milliseconds: 450),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          const Flexible(child: _SplashPill()),
          const SizedBox(width: 10),
          _SplashSkip(onTap: _leaveForWelcome),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.brand,
      body: _SplashEnter(
        child: Stack(
          children: <Widget>[
            const Positioned.fill(child: _SplashBlobs()),
            PositionedDirectional(
              top: topInset + 24,
              start: 22,
              child: const _SplashPop(child: _WhiteLogo()),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                topInset + 38,
                24,
                bottomInset + 30,
              ),
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.topCenter,
                      child: SingleChildScrollView(
                        clipBehavior: Clip.none,
                        child: mid,
                      ),
                    ),
                  ),
                  foot,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Root entrance for the splash (`haraka.html` root transition:
/// «Splash → Welcome → Login → Home: تلاشٍ وتكبير هادئ»): fade + gentle
/// `scale(.96→1)` over [RaqimMotion.page] (500 ms) on [RaqimMotion.out].
/// One-shot; under [RaqimMotion.reduced] the child renders immediately with no
/// controller or ticker. Only `Opacity` + `Transform.scale` are animated and
/// the wrappers drop out once settled.
class _SplashEnter extends StatefulWidget {
  const _SplashEnter({required this.child});

  final Widget child;

  @override
  State<_SplashEnter> createState() => _SplashEnterState();
}

class _SplashEnterState extends State<_SplashEnter>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = RaqimMotion.page;
  static const double _fromScale = 0.96;

  AnimationController? _controller;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    final wasReduced = _reduced;
    _reduced = reduced;
    if (reduced) {
      _controller?.stop();
      return;
    }
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: _duration,
    );
    if (wasReduced || controller.value == 0) {
      controller.value = 0;
      controller.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_reduced || controller == null) return widget.child;
    return AnimatedBuilder(
      animation: controller,
      child: widget.child,
      builder: (context, child) {
        if (controller.value >= 1) return child!;
        final t = RaqimMotion.out
            .transform(controller.value)
            .clamp(0.0, 1.0)
            .toDouble();
        return Opacity(
          opacity: t,
          child: Transform.scale(
            scale: _fromScale + (1 - _fromScale) * t,
            child: child,
          ),
        );
      },
    );
  }
}

/// White brand mark (`logoW(76)` — `Raqim_Character_White.svg`).
///
/// The bundled SVG styles its paths with `<style>` classes, which
/// `flutter_svg` does not resolve (they would paint opaque black instead of
/// white). The class rules are inlined here so the mark keeps its white body
/// and sun accent; an asset with inline fills passes through untouched.
/// Handoff: `docs/handoffs/auth-splash.md`.
class _WhiteLogo extends StatefulWidget {
  const _WhiteLogo();

  static const double size = 76;

  @override
  State<_WhiteLogo> createState() => _WhiteLogoState();
}

class _WhiteLogoState extends State<_WhiteLogo> {
  late final Future<String> _svg = _load();

  static Future<String> _load() async {
    final raw = await rootBundle.loadString(
      'assets/logo/Raqim_Character_White.svg',
    );
    return raw
        .replaceAll(RegExp(r'<style[^>]*>.*?</style>', dotAll: true), '')
        .replaceAll('class="cls-1"', 'fill="#FFFFFF"')
        .replaceAll('class="cls-2"', 'fill="#F59E0B"');
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _svg,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) {
          return const SizedBox(
            key: Key('splash-logo'),
            width: _WhiteLogo.size,
            height: _WhiteLogo.size,
          );
        }
        return SvgPicture.string(
          data,
          key: const Key('splash-logo'),
          width: _WhiteLogo.size,
          height: _WhiteLogo.size,
          fit: BoxFit.contain,
          semanticsLabel: 'شعار رقيم الأبيض',
        );
      },
    );
  }
}

/// Whether infinite ambient loops may run: never under reduced motion, and
/// never under the widget-test binding unless explicitly opted in through
/// [RaqimMotion.ambient] / [RaqimMotion.debugAmbientInTests] or the splash's
/// own [SplashScreen.debugAmbientLoopsInTests] hook.
bool _ambientMotion(BuildContext context) {
  if (RaqimMotion.reduced(context)) return false;
  return RaqimMotion.ambient(context) || SplashScreen.debugAmbientLoopsInTests;
}

/// `#12B07C` — `.sp-blob.b1`.
const Color _kBlobGreen = Color(0xFF12B07C);

/// CSS `charSway`/`floatY` helper: one degree in radians.
const double _kDeg = math.pi / 180;

/// Prototype `.sp-blob` shapes:
/// - b1: 300×300, right -120, top -90, `#12B07C`, floatY 7s;
/// - b2: 150×150, left -56, bottom 150, sun 32%, floatY 9s reverse;
/// - b3: 88×88 squircle 32, left 22%, top 16%, white 12%, charSway 8s.
class _SplashBlobs extends StatefulWidget {
  const _SplashBlobs();

  @override
  State<_SplashBlobs> createState() => _SplashBlobsState();
}

class _SplashBlobsState extends State<_SplashBlobs>
    with TickerProviderStateMixin {
  // `repeat(reverse: true)` makes one full cycle 2× the half period (7/9/8 s).
  AnimationController? _b1;
  AnimationController? _b2;
  AnimationController? _b3;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    if (_ambientMotion(context)) {
      _b1 ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3500),
      )..repeat(reverse: true);
      _b2 ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 4500),
      )..repeat(reverse: true);
      _b3 ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 4000),
      )..repeat(reverse: true);
    } else {
      _b1?.dispose();
      _b1 = null;
      _b2?.dispose();
      _b2 = null;
      _b3?.dispose();
      _b3 = null;
    }
  }

  @override
  void dispose() {
    _b1?.dispose();
    _b2?.dispose();
    _b3?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ClipRect(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final height = constraints.maxHeight;
                return Stack(
                  children: <Widget>[
                    // b1 — 300×300, right -120, top -90.
                    Positioned(
                      right: -120,
                      top: -90,
                      width: 300,
                      height: 300,
                      child: _floatWrap(
                        _b1,
                        key: const Key('splash-blob-b1'),
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            color: _kBlobGreen,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                    // b2 — 150×150, left -56, bottom 150.
                    Positioned(
                      left: -56,
                      bottom: 150,
                      width: 150,
                      height: 150,
                      child: _floatWrap(
                        _b2,
                        key: const Key('splash-blob-b2'),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.sun.withValues(alpha: 0.32),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                    // b3 — 88×88 squircle 32, left 22%, top 16%.
                    Positioned(
                      left: width * 0.22,
                      top: height * 0.16,
                      width: 88,
                      height: 88,
                      child: _swayWrap(
                        _b3,
                        key: const Key('splash-blob-b3'),
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: RaqimRadii.squircle(32),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// `floatY`: `translateY(0)` ↔ `translateY(-8px)`, ease-in-out.
  Widget _floatWrap(
    AnimationController? controller, {
    required Key key,
    required Widget child,
  }) {
    if (controller == null) return KeyedSubtree(key: key, child: child);
    return AnimatedBuilder(
      key: key,
      animation: controller,
      child: child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(controller.value);
        return Transform.translate(
          offset: Offset(0, -8 * t),
          child: child,
        );
      },
    );
  }

  /// `charSway`: `rotate(-1.8deg) translateY(0)` ↔
  /// `rotate(2.2deg) translateY(-2px)`, ease-in-out.
  Widget _swayWrap(
    AnimationController? controller, {
    required Key key,
    required Widget child,
  }) {
    if (controller == null) return KeyedSubtree(key: key, child: child);
    return AnimatedBuilder(
      key: key,
      animation: controller,
      child: child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(controller.value);
        return Transform.rotate(
          angle: (-1.8 + 4.0 * t) * _kDeg,
          child: Transform.translate(offset: Offset(0, -2 * t), child: child),
        );
      },
    );
  }
}

/// Three preparing dots (`.sp-dots i`): 9 px circles at white 95%,
/// `dotPulse` 1.1 s with 0 / 160 / 320 ms delays. Static under reduced
/// motion (and while ambient loops are off under tests).
class _SplashDots extends StatefulWidget {
  const _SplashDots();

  @override
  State<_SplashDots> createState() => _SplashDotsState();
}

class _SplashDotsState extends State<_SplashDots>
    with SingleTickerProviderStateMixin {
  static const Duration _cycle = Duration(milliseconds: 1100);
  static const double _size = 9;
  static const double _gap = 7;

  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    if (_ambientMotion(context)) {
      _controller ??= AnimationController(vsync: this, duration: _cycle)
        ..repeat();
    } else {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  static BoxDecoration _dot(Color color) =>
      BoxDecoration(color: color, shape: BoxShape.circle);

  Widget _staticDot() => Container(
    width: _size,
    height: _size,
    decoration: _dot(Colors.white.withValues(alpha: 0.95)),
  );

  /// `dotPulse`: 0%/100% opacity .3 translateY(0), 50% opacity 1
  /// translateY(-3px); each dot is phase-shifted by its animation delay.
  Widget _pulsedDot(double cycleValue, int index) {
    var p = cycleValue - index * (160 / 1100);
    if (p < 0) p += 1;
    final double phase;
    if (p < 0.5) {
      phase = Curves.easeInOut.transform(p * 2);
    } else {
      phase = 1 - Curves.easeInOut.transform((p - 0.5) * 2);
    }
    final opacity = 0.3 + 0.7 * phase;
    return Transform.translate(
      offset: Offset(0, -3 * phase),
      child: Container(
        width: _size,
        height: _size,
        decoration: _dot(Colors.white.withValues(alpha: 0.95 * opacity)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Semantics(
      label: 'جارٍ التجهيز',
      child: ExcludeSemantics(
        child: Row(
          key: const Key('splash-dots'),
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var i = 0; i < 3; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: _gap),
              if (controller == null)
                _staticDot()
              else
                AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) => _pulsedDot(controller.value, i),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Foot pill (`.sp-pill`): 34 px capsule, white 14% fill, white 22% border,
/// 15 px shield icon and 11.5 w800 label.
class _SplashPill extends StatelessWidget {
  const _SplashPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('splash-pill'),
      height: 34,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 1),
      decoration: ShapeDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        shape: RaqimRadii.squircle(
          RaqimRadii.pill,
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1.5,
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const RaqimIcon(RaqimIcons.shieldCheck, size: 15, color: Colors.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'الإقلاع الآمن · استعادة الجلسة',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.label
                  .style(color: Colors.white)
                  .copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// Skip button (`.sp-skip`): transparent 36 px capsule with a white 30%
/// border, 12 w800 «تخطي» and a trailing arrow.
class _SplashSkip extends StatefulWidget {
  const _SplashSkip({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_SplashSkip> createState() => _SplashSkipState();
}

class _SplashSkipState extends State<_SplashSkip> {
  static const Duration _pressDuration = Duration(milliseconds: 350);

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const Key('splash-skip'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        child: AnimatedScale(
          scale: _pressed ? 0.94 : 1,
          duration: RaqimMotion.duration(context, _pressDuration),
          curve: RaqimMotion.spring,
          child: Container(
            height: 36,
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 1),
            decoration: ShapeDecoration(
              shape: RaqimRadii.squircle(
                RaqimRadii.pill,
                side: BorderSide(
                  color: Colors.white.withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'تخطي',
                  maxLines: 1,
                  softWrap: false,
                  style: RaqimType.label
                      .style(color: Colors.white)
                      .copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 5),
                const RaqimIcon(
                  RaqimIcons.arrowLeft,
                  size: 14,
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Prototype `splashPop`: from `opacity: 0; translateY(14px) scale(.85)`
/// through 60% `opacity: 1; translateY(-3px) scale(1.03)` to rest. One-shot;
/// under reduced motion the child is shown immediately with no ticker.
class _SplashPop extends StatefulWidget {
  const _SplashPop({
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 800),
    this.curve = RaqimMotion.soft,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final Curve curve;

  @override
  State<_SplashPop> createState() => _SplashPopState();
}

class _SplashPopState extends State<_SplashPop>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animatable<double>? _opacity;
  Animatable<double>? _ty;
  Animatable<double>? _scale;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (RaqimMotion.reduced(context)) {
      _halt();
      return;
    }
    if (_controller == null) _begin();
  }

  Animatable<double> _segment(double from, double mid, double to) {
    return TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: from,
          end: mid,
        ).chain(CurveTween(curve: widget.curve)),
        weight: 60,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: mid,
          end: to,
        ).chain(CurveTween(curve: widget.curve)),
        weight: 40,
      ),
    ]);
  }

  void _begin() {
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _opacity ??= TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 0,
          end: 1,
        ).chain(CurveTween(curve: widget.curve)),
        weight: 60,
      ),
      TweenSequenceItem<double>(
        tween: ConstantTween<double>(1),
        weight: 40,
      ),
    ]);
    _ty ??= _segment(14, -3, 0);
    _scale ??= _segment(0.85, 1.03, 1);
    controller.value = 0;
    if (widget.delay <= Duration.zero) {
      controller.forward();
      return;
    }
    _timer = Timer(widget.delay, () {
      _timer = null;
      if (mounted) controller.forward();
    });
  }

  void _halt() {
    _timer?.cancel();
    _timer = null;
    _controller?.stop();
  }

  @override
  void dispose() {
    _halt();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final opacity = _opacity;
    final ty = _ty;
    final scale = _scale;
    if (RaqimMotion.reduced(context) ||
        controller == null ||
        opacity == null ||
        ty == null ||
        scale == null) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: controller,
      child: widget.child,
      builder: (context, child) {
        final v = controller.value;
        return Opacity(
          opacity: opacity.transform(v).clamp(0.0, 1.0).toDouble(),
          child: Transform.translate(
            offset: Offset(0, ty.transform(v)),
            child: Transform.scale(scale: scale.transform(v), child: child),
          ),
        );
      },
    );
  }
}
