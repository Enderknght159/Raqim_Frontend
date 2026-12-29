import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_contrast.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_shadows.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';

enum AppButtonVariant {
  primary,
  secondary,
  destructive,
  dangerOutline,
  success,
  amber,
}

/// Identity «و» app button: squircle radius [RaqimRadii.r3] (25.2), min-height
/// 52, no bottom bar. The filled [AppButtonVariant.primary] variant carries
/// the soft [RaqimShadows.cta] light shadow; every other (outlined/secondary)
/// variant stays flat. Disabled dims to 0.42.
///
/// Motion («حركة ز» — `ui-lab/haraka.html` buttons):
/// - press: `scale(.955) translateY(1px)` over 70ms ([RaqimMotion.snap]);
/// - release: spring bounce [RaqimMotion.spring] over 320ms ([RaqimMotion.t3]);
/// - danger ([AppButtonVariant.destructive]/[AppButtonVariant.dangerOutline]):
///   flat 1px translate, no scale and no bounce, 90ms ([RaqimMotion.press]);
/// - loading: spinner rotates 0.8s linear, taps blocked;
/// - reduced motion: no transform and no animation (immediate state).
/// Solid fills carry white content; `amber` carries ink.
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.iconName,
    this.loading = false,
    this.expand = true,
    this.trailingIcon,
    this.trailingIconName,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final String? iconName;
  final IconData? trailingIcon;
  final String? trailingIconName;
  final bool loading;
  final bool expand;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  /// Haraka press: `scale(.955) translateY(1px)` in 70ms.
  static const Duration pressDuration = Duration(milliseconds: 70);

  /// Haraka release: spring bounce over 320ms.
  static const Duration releaseDuration = RaqimMotion.t3;

  /// Haraka danger: flat, no bounce, 90ms.
  static const Duration dangerDuration = RaqimMotion.press;

  static const double pressScale = 0.955;
  static const double pressOffset = 1;

  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  bool get _isDanger =>
      widget.variant == AppButtonVariant.destructive ||
      widget.variant == AppButtonVariant.dangerOutline;

  Matrix4 _transform({required bool active, required bool danger}) {
    final m = Matrix4.identity();
    if (!active) return m;
    if (!danger) {
      m.setEntry(0, 0, pressScale);
      m.setEntry(1, 1, pressScale);
    }
    m.setEntry(1, 3, pressOffset);
    return m;
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg, side) = _colors();
    final reduced = RaqimMotion.reduced(context);
    final active = _pressed && _enabled && !reduced;

    final Duration duration;
    final Curve curve;
    if (reduced) {
      duration = Duration.zero;
      curve = RaqimMotion.snap;
    } else if (_isDanger) {
      duration = dangerDuration;
      curve = RaqimMotion.snap;
    } else if (active) {
      duration = pressDuration;
      curve = RaqimMotion.snap;
    } else {
      duration = releaseDuration;
      curve = RaqimMotion.spring;
    }

    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          _ButtonLoadingSpinner(color: fg)
        else ...[
          if (widget.iconName != null) ...[
            RaqimIcon(widget.iconName!, size: 19, color: fg),
            const SizedBox(width: 8),
          ] else if (widget.icon != null) ...[
            Icon(widget.icon, size: 19, color: fg),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                maxLines: 1,
                style: RaqimType.styleOf(RaqimType.button, color: fg),
              ),
            ),
          ),
          if (widget.trailingIconName != null) ...[
            const SizedBox(width: 8),
            RaqimIcon(widget.trailingIconName!, size: 19, color: fg),
          ] else if (widget.trailingIcon != null) ...[
            const SizedBox(width: 8),
            Icon(widget.trailingIcon, size: 19, color: fg),
          ],
        ],
      ],
    );

    return Opacity(
      opacity: _enabled ? 1 : 0.42,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
        onTap: _enabled ? widget.onPressed : null,
        child: AnimatedContainer(
          duration: duration,
          curve: curve,
          transform: _transform(active: active, danger: _isDanger),
          transformAlignment: Alignment.center,
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          decoration: ShapeDecoration(
            color: bg,
            shape: RaqimRadii.squircle(RaqimRadii.r3, side: side),
            shadows: widget.variant == AppButtonVariant.primary
                ? RaqimShadows.cta
                : const <BoxShadow>[],
          ),
          child: content,
        ),
      ),
    );
  }

  (Color bg, Color fg, BorderSide side) _colors() {
    switch (widget.variant) {
      case AppButtonVariant.primary:
        return (RaqimSurface.cta.fill, RaqimSurface.cta.on, BorderSide.none);
      case AppButtonVariant.secondary:
        return (
          AppColors.surfaceCard,
          AppColors.greenDeep,
          const BorderSide(color: AppColors.brandBorder, width: 1.5),
        );
      case AppButtonVariant.destructive:
        return (
          RaqimSurface.danger.fill,
          RaqimSurface.danger.on,
          BorderSide.none,
        );
      case AppButtonVariant.dangerOutline:
        return (
          AppColors.surfaceCard,
          AppColors.danger,
          const BorderSide(color: AppColors.dangerOutlineBorder, width: 1.5),
        );
      case AppButtonVariant.success:
        return (
          RaqimSurface.greenDeep.fill,
          RaqimSurface.greenDeep.on,
          BorderSide.none,
        );
      case AppButtonVariant.amber:
        return (
          RaqimSurface.amber.fill,
          RaqimSurface.amber.on,
          BorderSide.none,
        );
    }
  }
}

/// Haraka loading indicator: the spinner rotates one turn every 0.8s, linear.
/// Under reduced motion it stays static (no ticker).
class _ButtonLoadingSpinner extends StatefulWidget {
  const _ButtonLoadingSpinner({required this.color});

  final Color color;

  static const Duration rotation = Duration(milliseconds: 800);

  @override
  State<_ButtonLoadingSpinner> createState() => _ButtonLoadingSpinnerState();
}

class _ButtonLoadingSpinnerState extends State<_ButtonLoadingSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _ButtonLoadingSpinner.rotation,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (RaqimMotion.reduced(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final indicator = SizedBox(
      width: 19,
      height: 19,
      child: CircularProgressIndicator(
        value: 0.72,
        strokeWidth: 2,
        color: widget.color,
      ),
    );
    if (RaqimMotion.reduced(context)) return indicator;
    return RotationTransition(turns: _controller, child: indicator);
  }
}
