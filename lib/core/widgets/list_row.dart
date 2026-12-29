import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_shadows.dart';

/// List row on a paper squircle surface ([RaqimRadii.r5] = 33.6) with a
/// hairline border and the light identity shadow ([RaqimShadows.card]);
/// [selected] rows switch to the green tint and brand outline. The shadow is
/// painted by an outer [DecoratedBox] and the ink ripple by a transparent
/// inner [Material] clipped to the same squircle, so neither is cut off.
///
/// Motion (`ui-lab/haraka.html` rows spec):
/// - entrance: opacity 0 → 1 with `translateX(14px) → 0` over 520 ms on
///   [RaqimMotion.soft], delayed by `min(index, 5) * 45 ms` (index 0..5 →
///   0..225 ms; index ≥ 6 stays capped at 225 ms);
/// - press: scale .98 on tap-down, released over 320 ms on
///   [RaqimMotion.spring].
///
/// Under [RaqimMotion.reduced] the row renders at its final frame immediately
/// with no controller, ticker or timer.
class ListRow extends StatefulWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.index = 0,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;

  /// Position in its list, used only for the staggered entrance delay
  /// (`min(index, 5) * 45 ms`). Defaults to 0 (no delay).
  final int index;

  @override
  State<ListRow> createState() => _ListRowState();
}

class _ListRowState extends State<ListRow> with TickerProviderStateMixin {
  /// Prototype row entrance: `translateX(14px)`, 520 ms, [RaqimMotion.soft].
  static const double _slideFrom = 14;
  static const Duration _entranceDuration = Duration(milliseconds: 520);

  /// Prototype stagger: 45 ms per row, capped at 6 rows (index 0..5).
  static const Duration _staggerStep = Duration(milliseconds: 45);
  static const int _staggerCap = 5;

  /// Prototype press: scale .98, 320 ms spring release.
  static const double _pressScale = 0.98;
  static const Duration _pressRelease = RaqimMotion.t3;

  AnimationController? _entrance;
  AnimationController? _press;
  Timer? _delayTimer;
  bool _reduced = false;
  bool _pressing = false;
  bool _entranceStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    _reduced = reduced;
    if (reduced) {
      _entranceStarted = false;
      _halt();
      return;
    }
    _entrance ??= AnimationController(
      vsync: this,
      duration: _entranceDuration,
    );
    _press ??= AnimationController(vsync: this, duration: _pressRelease);
    if (!_entranceStarted) {
      _entranceStarted = true;
      _beginEntrance();
    }
  }

  void _beginEntrance() {
    final controller = _entrance!;
    _delayTimer?.cancel();
    _delayTimer = null;
    controller.value = 0;
    final steps = math.min(widget.index < 0 ? 0 : widget.index, _staggerCap);
    final delay = _staggerStep * steps;
    if (delay <= Duration.zero) {
      controller.forward();
      return;
    }
    _delayTimer = Timer(delay, () {
      _delayTimer = null;
      if (mounted && !_reduced) controller.forward();
    });
  }

  void _halt() {
    _delayTimer?.cancel();
    _delayTimer = null;
    _entrance?.stop();
    _press?.stop();
    _press?.value = 0;
    _entrance?.value = 0;
    _pressing = false;
  }

  void _onPressDown() {
    if (_reduced || widget.onTap == null) return;
    _pressing = true;
    _press?.animateTo(
      1,
      duration: RaqimMotion.press,
      curve: RaqimMotion.snap,
    );
  }

  void _onPressEnd() {
    if (!_pressing) return;
    _pressing = false;
    if (_reduced) return;
    _press?.animateTo(
      0,
      duration: _pressRelease,
      curve: Curves.linear,
    );
  }

  double _pressAmount(AnimationController controller) {
    if (_pressing) return controller.value;
    final release = (1 - controller.value).clamp(0.0, 1.0);
    return 1 - RaqimMotion.spring.transform(release);
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _entrance?.dispose();
    _press?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final textTheme = Theme.of(context).textTheme;
    final shape = RaqimRadii.squircle(
      RaqimRadii.r5,
      side: BorderSide(
        color: widget.selected ? tokens.brandBorder : tokens.borderStructural,
      ),
    );
    final content = Row(
      children: [
        if (widget.leading != null) ...[
          widget.leading!,
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  widget.subtitle!,
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (widget.trailing != null) ...[
          const SizedBox(width: 12),
          widget.trailing!,
        ],
      ],
    );

    final row = DecoratedBox(
      decoration: ShapeDecoration(
        color: widget.selected ? tokens.brandTint : tokens.surfaceCard,
        shape: shape,
        shadows: RaqimShadows.card,
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onTapDown: widget.onTap == null ? null : (_) => _onPressDown(),
          onTapUp: widget.onTap == null ? null : (_) => _onPressEnd(),
          onTapCancel: widget.onTap == null ? null : _onPressEnd,
          customBorder: shape,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: content,
          ),
        ),
      ),
    );

    final entrance = _entrance;
    final press = _press;
    if (_reduced || entrance == null || press == null) return row;

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[entrance, press]),
      child: row,
      builder: (context, child) {
        final t = RaqimMotion.soft.transform(entrance.value);
        final scale = 1 - (1 - _pressScale) * _pressAmount(press);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(_slideFrom * (1 - t), 0),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}
