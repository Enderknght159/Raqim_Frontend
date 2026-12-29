import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_shadows.dart';
import '../theme/raqim_type.dart';
import 'app_card.dart';
import 'icon_tile.dart';
import 'raqim_count_up.dart';

/// A compact dashboard stat card: the icon and its label share the top row,
/// and the numeric value sits large and centred underneath.
///
/// Uses the floating stat identity: squircle radius [RaqimRadii.r4] (28) and
/// the lighter [RaqimShadows.stat] shadow (not the card shadow).
///
/// The value is wrapped in a [FittedBox] so a long number can never collide
/// with (or push out) the header row.
///
/// Motion (`ui-lab/haraka.html` stat spec):
/// - count-up 0 → value over [RaqimMotion.countUp] (900 ms, easeOutCubic,
///   tabular Western digits with thousands grouping) via [RaqimCountUp];
///   later value changes snap to the new number;
/// - press pulse scale .97 (320 ms spring release);
/// - value-update pulse scale 1.03 (no full re-count).
///
/// Under [RaqimMotion.reduced] the final value is shown immediately and no
/// controller, ticker or timer is created.
class StatTile extends StatefulWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.iconName,
    this.color,
    this.onTap,
  });

  final String label;
  final int value;
  final IconData? icon;
  final String? iconName;
  final Color? color;
  final VoidCallback? onTap;

  @override
  State<StatTile> createState() => _StatTileState();
}

class _StatTileState extends State<StatTile> with TickerProviderStateMixin {
  /// Prototype press: scale .97; release over 320 ms spring.
  static const double _pressScale = 0.97;
  static const Duration _pressRelease = RaqimMotion.t3;

  /// Prototype value update: pulse to 1.03 (never a full re-count).
  static const double _pulseScale = 1.03;
  static const Duration _pulseDuration = RaqimMotion.fadePop;
  static final Animatable<double> _pulse = TweenSequence<double>([
    TweenSequenceItem<double>(
      tween: Tween<double>(
        begin: 1,
        end: _pulseScale,
      ).chain(CurveTween(curve: RaqimMotion.out)),
      weight: 45,
    ),
    TweenSequenceItem<double>(
      tween: Tween<double>(
        begin: _pulseScale,
        end: 1,
      ).chain(CurveTween(curve: RaqimMotion.out)),
      weight: 55,
    ),
  ]);

  AnimationController? _press;
  AnimationController? _pulseController;
  bool _reduced = false;
  bool _pressing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    _reduced = reduced;
    if (reduced) {
      _press?.stop();
      _press?.value = 0;
      _pulseController?.stop();
      _pulseController?.value = 0;
      _pressing = false;
      return;
    }
    _press ??= AnimationController(vsync: this, duration: _pressRelease);
    _pulseController ??= AnimationController(
      vsync: this,
      duration: _pulseDuration,
    );
  }

  @override
  void didUpdateWidget(covariant StatTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value || _reduced) return;
    _pulseController?.forward(from: 0);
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
    _press?.animateTo(0, duration: _pressRelease, curve: Curves.linear);
  }

  double _pressAmount(AnimationController controller) {
    if (_pressing) return controller.value;
    final release = (1 - controller.value).clamp(0.0, 1.0);
    return 1 - RaqimMotion.spring.transform(release);
  }

  @override
  void dispose() {
    _press?.dispose();
    _pulseController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final card = AppCard(
      onTap: widget.onTap,
      radius: RaqimRadii.r4,
      shadow: RaqimShadows.stat,
      padding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (widget.icon != null || widget.iconName != null) ...[
                  IconTile(
                    icon: widget.icon,
                    iconName: widget.iconName,
                    color: widget.color ?? AppColors.greenDeep,
                    size: 30,
                    iconSize: 16,
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Tooltip(
                    message: widget.label,
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: tokens.textSecondary,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: RaqimCountUp(
                  value: widget.value,
                  countOnce: true,
                  style: RaqimType.styleOf(
                    RaqimType.stat,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final press = _press;
    final pulse = _pulseController;
    if (_reduced || press == null || pulse == null) return card;

    return Listener(
      onPointerDown: (_) => _onPressDown(),
      onPointerUp: (_) => _onPressEnd(),
      onPointerCancel: (_) => _onPressEnd(),
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[press, pulse]),
        child: card,
        builder: (context, child) {
          var scale = 1 - (1 - _pressScale) * _pressAmount(press);
          scale *= _pulse.transform(pulse.value);
          return Transform.scale(scale: scale, child: child);
        },
      ),
    );
  }
}
