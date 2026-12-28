import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../icons/raqim_icons.dart';
import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';

/// One action in the [RaqimFab] expanding menu (prototype `.fab-act`).
class RaqimFabAction {
  const RaqimFabAction({
    required this.label,
    required this.iconName,
    required this.onPressed,
  });

  final String label;
  final String iconName;
  final VoidCallback onPressed;
}

/// Prototype floating action button (`.pa-fab`): 54×54 squircle 27 in
/// [AppColors.greenFab] with a white 24px icon. Flat — no shadow, halo or
/// gradient.
///
/// When [actions] is empty a tap calls [onPressed]. Otherwise a tap toggles
/// the pill menu stacked above the button (gap 9, pills gap 8, 420ms
/// [RaqimMotion.spring] move with 180ms fade and the prototype `.fab-act`
/// delays while opening); tapping a pill closes the menu and calls its
/// [RaqimFabAction.onPressed]. Renders only the button and menu — the screen
/// positions it.
class RaqimFab extends StatefulWidget {
  const RaqimFab({
    super.key,
    this.iconName = RaqimIcons.plus,
    this.onPressed,
    this.actions = const <RaqimFabAction>[],
    this.tooltip,
  });

  final String iconName;
  final VoidCallback? onPressed;
  final List<RaqimFabAction> actions;
  final String? tooltip;

  @override
  State<RaqimFab> createState() => _RaqimFabState();
}

class _RaqimFabState extends State<RaqimFab> with TickerProviderStateMixin {
  static const double _fabSize = 54;
  static const double _fabRadius = 27;
  static const double _iconSize = 24;
  static const double _menuGap = 9;
  static const double _pillHeight = 44;
  static const double _pillGap = 8;
  static const double _pillCircle = 30;
  static const double _pillIconSize = 16;
  static const double _pillRadius = 999;
  static const double _pillBorder = 1.5;
  static const double _pillFromY = 18;
  static const double _pillFromScale = 0.82;
  static const double _pressScale = 0.88;
  static const double _openTint = 135;

  static const Duration _pillDuration = Duration(milliseconds: 420);
  static const Duration _fadeDuration = Duration(milliseconds: 180);
  static const Duration _pillStagger = Duration(milliseconds: 40);
  static const Duration _iconRotateDuration = Duration(milliseconds: 450);
  static const Duration _tintDuration = Duration(milliseconds: 200);
  static const Duration _pressDuration = Duration(milliseconds: 420);

  /// Longest open chain: 80ms stagger + 420ms move (`.fab-act` CSS).
  static const Duration _openDuration = Duration(milliseconds: 500);

  /// Closing removes `.open`, so the pills drop their transition-delay and
  /// only run the 420ms move.
  static const Duration _closeDuration = Duration(milliseconds: 420);

  /// Prototype `.fab-act i` circle: background `var(--green-l)` #E1F5ED.
  static const Color _pillIconBackground = Color(0xFFE1F5ED);

  AnimationController? _menu;
  bool _open = false;
  bool _pressed = false;
  bool _reduced = false;

  /// Prototype delays while open (`.fab-act:nth-child(1..3)` = 80/40/0ms):
  /// the DOM list is reversed, so the two pills at the top of the column wait
  /// and the pill nearest the button starts first.
  Duration _pillDelay(int index, int count) {
    final fromTop = count - 1 - index;
    if (fromTop <= 0) return _pillStagger * 2;
    if (fromTop == 1) return _pillStagger;
    return Duration.zero;
  }

  /// Elapsed fraction of [span] for [v] in 0..1 of [total], after [delay].
  static double _ramp(double v, Duration total, Duration span, Duration delay) {
    final elapsed = v * total.inMicroseconds;
    final spanUs = math.min(span.inMicroseconds, total.inMicroseconds);
    return ((elapsed - delay.inMicroseconds) / spanUs).clamp(0.0, 1.0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (RaqimMotion.reduced(context)) {
      _reduced = true;
      _menu?.dispose();
      _menu = null;
      return;
    }
    _reduced = false;
    _menu ??= AnimationController(
      vsync: this,
      duration: _open ? _openDuration : _closeDuration,
      value: _open ? 1 : 0,
    );
  }

  @override
  void didUpdateWidget(covariant RaqimFab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.actions.isEmpty) _open = false;
    final menu = _menu;
    if (menu == null) return;
    final duration = _open ? _openDuration : _closeDuration;
    if (menu.duration == duration) return;
    menu.stop();
    menu.duration = duration;
    menu.value = _open ? 1 : 0;
  }

  @override
  void dispose() {
    _menu?.dispose();
    _menu = null;
    super.dispose();
  }

  void _setPressed(bool value) {
    if (_reduced || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleTap() {
    if (widget.actions.isEmpty) {
      widget.onPressed?.call();
      return;
    }
    final next = !_open;
    setState(() => _open = next);
    final menu = _menu;
    if (menu == null) return;
    if (next) {
      menu.duration = _openDuration;
      menu.forward(from: 0);
    } else {
      menu.duration = _closeDuration;
      menu.reverse();
    }
  }

  void _handleAction(RaqimFabAction action) {
    setState(() => _open = false);
    final menu = _menu;
    if (menu != null) {
      menu.duration = _closeDuration;
      menu.reverse();
    }
    action.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final menu = _menu;
    if (_reduced || menu == null) {
      return _buildContent(context, _open ? 1.0 : 0.0, reduced: true);
    }
    return AnimatedBuilder(
      animation: menu,
      builder: (context, _) =>
          _buildContent(context, menu.value, reduced: false),
    );
  }

  Widget _buildContent(
    BuildContext context,
    double v, {
    required bool reduced,
  }) {
    final actions = widget.actions;
    final hasActions = actions.isNotEmpty;
    final open = hasActions && _open;
    final showPills = hasActions && (reduced ? _open : (_open || v > 0));
    final button = _buildButton(
      v: v,
      open: open,
      hasActions: hasActions,
      reduced: reduced,
    );

    if (!hasActions) return button;

    Widget menu = const SizedBox.shrink();
    if (showPills) {
      final total = _open ? _openDuration : _closeDuration;
      final pills = <Widget>[];
      for (var i = 0; i < actions.length; i++) {
        final delay = _open ? _pillDelay(i, actions.length) : Duration.zero;
        final move = reduced ? 1.0 : _ramp(v, total, _pillDuration, delay);
        // Opening fades in from the start (elapsed = v); closing drops `.open`
        // in the prototype, so opacity runs 1 -> 0 over the first 180 ms
        // (elapsed = 1 - v) while the 420 ms move runs to completion.
        final fadeElapsed = _open ? v : 1 - v;
        final fade = reduced
            ? 1.0
            : _ramp(fadeElapsed, total, _fadeDuration, delay);
        pills.add(
          _buildPill(
            actions[i],
            t: reduced ? 1.0 : RaqimMotion.spring.transform(move),
            opacity: reduced ? 1.0 : Curves.ease.transform(fade),
          ),
        );
      }

      // Actions are listed nearest-to-button first; the column stacks them
      // bottom-up above the button (prototype reverses the DOM order).
      final menuChildren = <Widget>[];
      final ordered = pills.reversed.toList();
      for (var i = 0; i < ordered.length; i++) {
        if (i > 0) menuChildren.add(const SizedBox(height: _pillGap));
        menuChildren.add(ordered[i]);
      }
      menu = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: menuChildren,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        IgnorePointer(
          ignoring: !open,
          child: ExcludeSemantics(
            excluding: !open,
            child: menu,
          ),
        ),
        const SizedBox(height: _menuGap),
        button,
      ],
    );
  }

  Widget _buildButton({
    required double v,
    required bool open,
    required bool hasActions,
    required bool reduced,
  }) {
    final total = open ? _openDuration : _closeDuration;
    final double tilt;
    final double tint;
    if (!hasActions) {
      tilt = 0;
      tint = 0;
    } else if (reduced) {
      tilt = open ? 1 : 0;
      tint = open ? 1 : 0;
    } else {
      tilt = _ramp(v, total, _iconRotateDuration, Duration.zero);
      tint = _ramp(v, total, _tintDuration, Duration.zero);
    }
    final rotation = RaqimMotion.spring.transform(tilt);
    final background = Color.lerp(
      AppColors.greenFab,
      AppColors.greenDeep,
      Curves.ease.transform(tint),
    )!;

    Widget button = SizedBox(
      width: _fabSize,
      height: _fabSize,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: background,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(_fabRadius),
          ),
        ),
        child: Center(
          child: Transform.rotate(
            angle: rotation * _openTint * math.pi / 180,
            child: RaqimIcon(
              widget.iconName,
              size: _iconSize,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );

    if (!reduced) {
      button = AnimatedScale(
        scale: _pressed ? _pressScale : 1.0,
        duration: _pressDuration,
        curve: RaqimMotion.spring,
        child: button,
      );
    }

    return Semantics(
      button: true,
      label: widget.tooltip,
      expanded: hasActions ? _open : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: _handleTap,
        child: button,
      ),
    );
  }

  Widget _buildPill(RaqimFabAction action, {required double t, required double opacity}) {
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, _pillFromY * (1 - t)),
        child: Transform.scale(
          scale: _pillFromScale + (1 - _pillFromScale) * t,
          alignment: Alignment.bottomRight,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _handleAction(action),
            child: Container(
              height: _pillHeight,
              // Prototype: padding: 0 7px 1px 14px (physical) — 7 on the
              // label side (RTL right), 14 on the icon side (RTL left).
              padding: const EdgeInsetsDirectional.fromSTEB(7, 0, 14, 1),
              decoration: BoxDecoration(
                color: AppColors.paper,
                borderRadius: BorderRadius.circular(_pillRadius),
                border: Border.all(
                  color: AppColors.borderStructural,
                  width: _pillBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    action.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.buttonSm,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: _pillCircle,
                    height: _pillCircle,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: _pillIconBackground,
                      shape: BoxShape.circle,
                    ),
                    child: RaqimIcon(
                      action.iconName,
                      size: _pillIconSize,
                      color: AppColors.greenDeep,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
