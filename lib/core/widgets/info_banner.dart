import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';

/// Dismissible, tinted inline notification banner (non-blocking).
/// Used for gentle reminders (e.g. default-password warning).
/// Flat tint (no alpha, no border, no shadow) with dark-hue icon, ink
/// message, identity squircle radius [RaqimRadii.r3] (25.2).
///
/// Motion (`ui-lab/haraka.js` «التنبيه داخل المحتوى»):
/// - first appearance: `opacity 0→1`, `translateY(-10px)` and `scale(.97)→1`
///   over 500 ms on [RaqimMotion.soft];
/// - the icon gives a single gentle 1.08× pulse on first appearance only
///   (never replayed on rebuilds);
/// - under reduced motion the banner is rendered at its rest state with no
///   ticker.
///
/// The default [margin] keeps 8px below the banner as well as above it so
/// stacked banners never stick together.
class InfoBanner extends StatefulWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
    this.iconName,
    this.color,
    this.dismissible = true,
    this.margin = const EdgeInsets.fromLTRB(12, 8, 12, 8),
  });

  final String message;
  final IconData icon;
  final String? iconName;
  final Color? color;
  final bool dismissible;
  final EdgeInsetsGeometry margin;

  @override
  State<InfoBanner> createState() => _InfoBannerState();
}

class _InfoBannerState extends State<InfoBanner>
    with TickerProviderStateMixin {
  /// Literal prototype entrance (`hdBanner`): 500 ms on `--e-soft`.
  static const Duration _enterDuration = Duration(milliseconds: 500);
  static const double _enterRise = -10;
  static const double _fromScale = 0.97;

  /// Single icon pulse peak (`نبضة خفيفة 1.08× عند أول ظهور فقط`).
  static const double _iconPulse = 1.08;

  AnimationController? _entry;
  CurvedAnimation? _entryMove;
  AnimationController? _pulse;
  Animation<double>? _pulseScale;
  bool _dismissed = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      // Turning reduced motion on mid-flight snaps to the rest state.
      if (RaqimMotion.reduced(context)) _halt();
      return;
    }
    _started = true;
    if (RaqimMotion.reduced(context)) return;

    final entry = _entry = AnimationController(
      vsync: this,
      duration: _enterDuration,
    );
    _entryMove = CurvedAnimation(parent: entry, curve: RaqimMotion.soft);

    final pulse = _pulse = AnimationController(
      vsync: this,
      duration: RaqimMotion.t4,
    );
    _pulseScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1,
          end: _iconPulse,
        ).chain(CurveTween(curve: RaqimMotion.out)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: _iconPulse,
          end: 1,
        ).chain(CurveTween(curve: RaqimMotion.soft)),
        weight: 60,
      ),
    ]).animate(pulse);

    entry.forward();
    pulse.forward();
  }

  void _halt() {
    _entry?.stop();
    _entryMove?.dispose();
    _entryMove = null;
    _entry?.dispose();
    _entry = null;
    _pulse?.stop();
    _pulse?.dispose();
    _pulse = null;
    _pulseScale = null;
  }

  @override
  void dispose() {
    _entryMove?.dispose();
    _entry?.dispose();
    _pulse?.dispose();
    super.dispose();
  }

  Widget _icon(Color fg) {
    final Widget glyph = widget.iconName != null
        ? RaqimIcon(widget.iconName!, size: 20, color: fg)
        : Icon(widget.icon, size: 20, color: fg);
    final scale = _pulseScale;
    if (scale == null) return glyph;
    return ScaleTransition(scale: scale, child: glyph);
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final (bg, fg) = _pair(widget.color);
    final banner = Container(
      margin: widget.margin,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(RaqimRadii.r3),
      ),
      child: Row(
        children: [
          _icon(fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.message,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: tokens.textPrimary,
              ),
            ),
          ),
          if (widget.dismissible)
            IconButton(
              onPressed: () => setState(() => _dismissed = true),
              visualDensity: VisualDensity.compact,
              tooltip: 'إغلاق',
              icon: Icon(Icons.close, size: 18, color: tokens.textSecondary),
            ),
        ],
      ),
    );

    final entry = _entry;
    final move = _entryMove;
    if (entry == null || move == null) return banner;
    return AnimatedBuilder(
      animation: entry,
      child: banner,
      builder: (context, child) {
        final t = move.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, _enterRise * (1 - t)),
            child: Transform.scale(
              scale: _fromScale + (1 - _fromScale) * t,
              child: child,
            ),
          ),
        );
      },
    );
  }

  static (Color bg, Color fg) _pair(Color? color) {
    if (color == null) return (AppColors.tealTint, AppColors.teal);
    if (color == AppColors.danger || color == AppColors.dangerText) {
      return (AppColors.dangerTint, AppColors.danger);
    }
    if (color == AppColors.reward ||
        color == AppColors.amber ||
        color == AppColors.rewardText ||
        color == AppColors.sun) {
      return (AppColors.amberTint, AppColors.rewardText);
    }
    if (color == AppColors.brand ||
        color == AppColors.greenDeep ||
        color == AppColors.greenFab ||
        color == AppColors.brandPressed) {
      return (AppColors.greenTint, AppColors.greenDeep);
    }
    return (AppColors.tealTint, AppColors.teal);
  }
}
