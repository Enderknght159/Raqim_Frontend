import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';
import 'app_button.dart';
import 'raqim_icon.dart';

/// Empty-state placeholder with optional action.
///
/// Motion (`ui-lab/haraka.html` — «الحالة الفارغة»):
/// - entrance pop: 420 ms on [RaqimMotion.spring] (`scale .82 → 1`,
///   `opacity 0 → 1`);
/// - ambient loop: float ±7 px / 3.8 s plus sway ±2° / 6.5 s, only while
///   [RaqimMotion.ambient] is true (never under reduced motion);
/// - tap on the illustration: 720 ms spring squash-jump and return;
/// - under [RaqimMotion.reduced] everything is static with no ticker.
///
/// The illustration tile itself is unchanged; the optional action uses
/// [AppButton].
class EmptyState extends StatefulWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.iconName,
    this.actionLabel,
    this.onAction,
  });

  /// Entrance pop duration (haraka.html empty state: 420 ms spring).
  static const Duration popDuration = Duration(milliseconds: 420);

  /// Tap jump duration (haraka.html empty state: 720 ms spring).
  static const Duration jumpDuration = Duration(milliseconds: 720);

  final String title;
  final String? message;
  final IconData icon;
  final String? iconName;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState>
    with TickerProviderStateMixin {
  /// CSS `transform-origin: 50% 94%`.
  static const Alignment _pivot = Alignment(0, 0.88);
  static const double _deg = math.pi / 180;

  /// Half periods: `repeat(reverse: true)` makes one full cycle 3.8 s / 6.5 s
  /// (same loops as the character `.bob`).
  static const Duration _floatHalf = Duration(milliseconds: 1900);
  static const Duration _swayHalf = Duration(milliseconds: 3250);

  AnimationController? _pop;
  AnimationController? _float;
  AnimationController? _sway;
  AnimationController? _jump;
  bool _reduced = false;
  bool _popPlayed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  /// Creates, disposes and restarts the controllers to match the current
  /// reduced-motion and ambient state. No ticker runs unless one is needed.
  void _sync() {
    _reduced = RaqimMotion.reduced(context);
    if (_reduced) {
      _disposeControllers();
      return;
    }

    final ambient = RaqimMotion.ambient(context);
    if (ambient) {
      _float ??= AnimationController(vsync: this, duration: _floatHalf)
        ..repeat(reverse: true);
      _sway ??= AnimationController(vsync: this, duration: _swayHalf)
        ..repeat(reverse: true);
    } else {
      _float?.dispose();
      _float = null;
      _sway?.dispose();
      _sway = null;
    }

    if (_pop == null) {
      final pop = AnimationController(
        vsync: this,
        duration: EmptyState.popDuration,
      );
      _pop = pop;
      if (_popPlayed) {
        pop.value = 1;
      } else {
        _popPlayed = true;
        pop.forward(from: 0);
      }
    }

    _jump ??= AnimationController(
      vsync: this,
      duration: EmptyState.jumpDuration,
    );
  }

  void _disposeControllers() {
    _pop?.dispose();
    _pop = null;
    _float?.dispose();
    _float = null;
    _sway?.dispose();
    _sway = null;
    _jump?.dispose();
    _jump = null;
  }

  void _handleJump() {
    if (_reduced) return;
    final jump = _jump ??= AnimationController(
      vsync: this,
      duration: EmptyState.jumpDuration,
    );
    jump.forward(from: 0);
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;

    Widget art = Container(
      width: 84,
      height: 84,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: AppColors.greenTint,
        shape: RaqimRadii.squircle(RaqimRadii.r4),
      ),
      child: widget.iconName != null
          ? RaqimIcon(
              widget.iconName!,
              size: 38,
              color: AppColors.tealLight,
            )
          : Icon(widget.icon, size: 38, color: AppColors.tealLight),
    );

    final sway = _sway;
    if (sway != null) {
      art = AnimatedBuilder(
        animation: sway,
        child: art,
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
      art = AnimatedBuilder(
        animation: float,
        child: art,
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

    final jump = _jump;
    if (jump != null) {
      art = AnimatedBuilder(
        animation: jump,
        child: art,
        builder: (context, child) {
          final pose = _JumpPose.at(jump.value);
          return Transform.translate(
            offset: Offset(0, pose.dy),
            child: Transform.scale(
              scaleX: pose.scaleX,
              scaleY: pose.scaleY,
              alignment: _pivot,
              child: child,
            ),
          );
        },
      );
    }

    final pop = _pop;
    if (pop != null) {
      art = AnimatedBuilder(
        animation: pop,
        child: art,
        builder: (context, child) {
          final value = pop.value;
          final t = RaqimMotion.spring.transform(value);
          return Opacity(
            opacity: value.clamp(0.0, 1.0).toDouble(),
            child: Transform.scale(
              scale: 0.82 + 0.18 * t,
              alignment: _pivot,
              child: child,
            ),
          );
        },
      );
    }

    art = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _handleJump,
      child: art,
    );

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            art,
            const SizedBox(height: 16),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.h3,
                color: tokens.textPrimary,
              ),
            ),
            if (widget.message != null) ...[
              const SizedBox(height: 6),
              Text(
                widget.message!,
                textAlign: TextAlign.center,
                style: RaqimType.styleOf(
                  RaqimType.body,
                  color: tokens.textSecondary,
                ),
              ),
            ],
            if (widget.actionLabel != null) ...[
              const SizedBox(height: 16),
              AppButton(
                label: widget.actionLabel!,
                onPressed: widget.onAction,
                icon: Icons.add,
                expand: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

double _mix(double from, double to, double t) => from + (to - from) * t;

/// Keyframes of the empty-state tap jump (720 ms, [RaqimMotion.spring]):
/// quick squash, lift, land and settle.
class _JumpPose {
  const _JumpPose(this.dy, this.scaleX, this.scaleY);

  final double dy;
  final double scaleX;
  final double scaleY;

  static final Animatable<double> _dy = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      _item(0, 2, 20),
      _item(2, -18, 35),
      _item(-18, 1, 25),
      _item(1, 0, 20),
    ],
  );

  static final Animatable<double> _scaleX = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      _item(1, 1.06, 20),
      _item(1.06, 0.97, 35),
      _item(0.97, 1.03, 25),
      _item(1.03, 1, 20),
    ],
  );

  static final Animatable<double> _scaleY = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      _item(1, 0.92, 20),
      _item(0.92, 1.05, 35),
      _item(1.05, 0.97, 25),
      _item(0.97, 1, 20),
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

  static _JumpPose at(double t) =>
      _JumpPose(_dy.transform(t), _scaleX.transform(t), _scaleY.transform(t));
}
