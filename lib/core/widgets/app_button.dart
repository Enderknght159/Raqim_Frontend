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
/// variant stays flat. Press translates down 2px; disabled dims to 0.42.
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
  static const Duration _pressDuration = RaqimMotion.press;

  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, side) = _colors();
    final duration = RaqimMotion.reduced(context)
        ? Duration.zero
        : _pressDuration;

    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          SizedBox(
            width: 19,
            height: 19,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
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
          transform: Matrix4.translationValues(0, _pressed ? 2 : 0, 0),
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
