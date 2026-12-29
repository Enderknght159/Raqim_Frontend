import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_contrast.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';

/// Key of the toast surface while a toast is on screen.
const Key raqimToastKey = Key('raqim-toast');

/// Floating toast / undo bar — the Flutter port of `.pa-toast` from
/// `ui-lab/tajriba.css` + the `toast` card in `ui-lab/haraka.html`.
///
/// Spec (literal prototype values):
/// - surface: `var(--ink)` (`RaqimSurface.dark.fill`) with white content,
///   squircle `RaqimRadii.r3` (25.2), padding 9 / 13 / 10 / 10;
/// - icon disc: 28×28 circle, 15 px icon (`AppColors.brandFlash` on a solid
///   stand-in for the prototype's white 14 % overlay);
/// - action: one optional button at most, sun coloured (`AppColors.sun`);
/// - enter: `translateY(18px) scale(.92) → none` over [enter] (480 ms,
///   [RaqimMotion.spring]) + opacity fade [fadeIn] (200 ms);
/// - life: stays [stay] (3.2 s; pauses while hovered), then fades out over
///   [exit] (200 ms).
///
/// [show] inserts a single [OverlayEntry] into the root [Overlay] (never
/// `ScaffoldMessenger` / `SnackBar`). Only one toast is alive at a time: a new
/// [show] immediately dismisses the previous toast. Under
/// [RaqimMotion.reduced] the toast appears and disappears with no animation
/// and no ticker. Only `Transform` + `Opacity` are animated.
///
/// The returned future completes when the toast leaves the screen (auto
/// dismiss, replacement, action tap, or overlay teardown).
class RaqimToast {
  RaqimToast._();

  /// Enter transform duration (`transform .48s var(--e-spring)`).
  static const Duration enter = Duration(milliseconds: 480);

  /// Enter opacity fade (`opacity .2s ease`).
  static const Duration fadeIn = Duration(milliseconds: 200);

  /// How long the toast stays before fading out (3.2 s).
  static const Duration stay = Duration(milliseconds: 3200);

  /// Fade-out duration (200 ms).
  static const Duration exit = Duration(milliseconds: 200);

  /// Starting vertical offset in logical px (prototype `18px`).
  static const double rise = 18;

  /// Starting scale (prototype `.92`).
  static const double fromScale = 0.92;

  /// Distance from the bottom edge (prototype `.pa-toasts { bottom: 88px }`,
  /// leaving room for the bottom dock) plus the safe-area bottom inset.
  static const double bottomGap = 88;

  /// Horizontal inset on both sides (prototype `left/right: 14px`).
  static const double sideGap = 14;

  static _RaqimToastHandle? _active;

  /// Shows [message] in a floating toast. At most one toast is on screen.
  ///
  /// [actionLabel] + [onAction] add the single optional action (for example
  /// «تراجع»); tapping it dismisses the toast first, then runs [onAction].
  /// [icon] overrides the default check glyph.
  static Future<void> show(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    IconData? icon,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final reduced = RaqimMotion.reduced(context);
    final bottomInset = MediaQuery.maybeOf(context)?.padding.bottom ?? 0;

    // A new toast always replaces the previous one.
    final previous = _active;
    _active = null;
    previous?.dismiss();

    if (overlay == null) return Future<void>.value();

    final handle = _RaqimToastHandle(
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      icon: icon,
      reduced: reduced,
      bottomInset: bottomInset,
    );
    _active = handle;
    handle.mount(overlay);
    return handle.done;
  }

  /// Dismisses the current toast immediately, if any.
  static void dismiss() {
    final active = _active;
    _active = null;
    active?.dismiss();
  }
}

/// Lifecycle owner of one toast: owns the [OverlayEntry], the completion
/// future, and guards against double removal / overlay teardown.
class _RaqimToastHandle {
  _RaqimToastHandle({
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.icon,
    required this.reduced,
    required this.bottomInset,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;
  final bool reduced;
  final double bottomInset;

  final Completer<void> _done = Completer<void>();
  OverlayEntry? _entry;
  bool _removed = false;

  Future<void> get done => _done.future;

  void mount(OverlayState overlay) {
    final entry = OverlayEntry(
      builder: (_) => _RaqimToastView(handle: this),
    );
    _entry = entry;
    overlay.insert(entry);
  }

  /// Removes the toast immediately and completes [done] once.
  void dismiss() {
    if (_removed) return;
    _removed = true;
    final entry = _entry;
    _entry = null;
    if (identical(RaqimToast._active, this)) RaqimToast._active = null;
    // `mounted` is false when the overlay itself was disposed (app teardown).
    if (entry != null && entry.mounted) entry.remove();
    if (!_done.isCompleted) _done.complete();
  }

  /// Called from the view's `dispose` (including overlay/app teardown).
  void _onViewDisposed() {
    if (_removed) return;
    _removed = true;
    _entry = null;
    if (identical(RaqimToast._active, this)) RaqimToast._active = null;
    if (!_done.isCompleted) _done.complete();
  }
}

class _RaqimToastView extends StatefulWidget {
  const _RaqimToastView({required this.handle});

  final _RaqimToastHandle handle;

  @override
  State<_RaqimToastView> createState() => _RaqimToastViewState();
}

class _RaqimToastViewState extends State<_RaqimToastView>
    with TickerProviderStateMixin {
  AnimationController? _enterController;
  AnimationController? _exitController;
  Timer? _dismissTimer;
  Timer? _exitTimer;
  bool _exiting = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    final handle = widget.handle;
    if (handle.reduced) {
      // Reduced motion: final frame immediately, no ticker.
      _dismissTimer = Timer(RaqimToast.stay, _beginExit);
      return;
    }
    _enterController = AnimationController(
      vsync: this,
      duration: RaqimToast.enter,
    )..forward();
    _exitController = AnimationController(
      vsync: this,
      duration: RaqimToast.exit,
    );
    // Enter (480 ms) + stay (3.2 s), then the 200 ms fade-out starts.
    _dismissTimer = Timer(
      RaqimToast.enter + RaqimToast.stay,
      _beginExit,
    );
  }

  void _beginExit() {
    _dismissTimer = null;
    if (_exiting || !mounted || _hovered) return;
    _exiting = true;
    if (widget.handle.reduced) {
      widget.handle.dismiss();
      return;
    }
    _exitController?.forward();
    _exitTimer = Timer(RaqimToast.exit, widget.handle.dismiss);
  }

  void _onHoverEnter(PointerEnterEvent event) {
    _hovered = true;
    // Pause the dwell timer while the pointer rests on the toast.
    _dismissTimer?.cancel();
    _dismissTimer = null;
  }

  void _onHoverExit(PointerExitEvent event) {
    _hovered = false;
    if (_exiting || !mounted) return;
    // Resume with a full dwell once the pointer leaves.
    _dismissTimer?.cancel();
    _dismissTimer = Timer(RaqimToast.stay, _beginExit);
  }

  void _handleAction() {
    // Dismiss first, then run the callback (prototype: executes + restores).
    widget.handle.dismiss();
    widget.handle.onAction?.call();
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _exitTimer?.cancel();
    _exitTimer = null;
    _enterController?.dispose();
    _exitController?.dispose();
    widget.handle._onViewDisposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final handle = widget.handle;
    final surface = _RaqimToastSurface(
      handle: handle,
      onAction: _handleAction,
    );
    final enter = _enterController;
    final exit = _exitController;
    final Widget content;
    if (handle.reduced || enter == null || exit == null) {
      content = surface;
    } else {
      content = AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[enter, exit]),
        child: surface,
        builder: (context, child) {
          final raw = enter.value;
          final settle = RaqimMotion.spring.transform(raw);
          final fadeInRaw =
              (raw *
                      RaqimToast.enter.inMicroseconds /
                      RaqimToast.fadeIn.inMicroseconds)
                  .clamp(0.0, 1.0);
          final fadeIn = Curves.ease.transform(fadeInRaw);
          final fadeOut = Curves.ease.transform(exit.value);
          final opacity = (fadeIn * (1 - fadeOut)).clamp(0.0, 1.0);
          return Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(0, RaqimToast.rise * (1 - settle)),
              child: Transform.scale(
                scale: RaqimToast.fromScale +
                    (1 - RaqimToast.fromScale) * settle,
                child: child,
              ),
            ),
          );
        },
      );
    }
    return Positioned(
      left: RaqimToast.sideGap,
      right: RaqimToast.sideGap,
      bottom: RaqimToast.bottomGap + handle.bottomInset,
      child: Center(
        child: MouseRegion(
          onEnter: _onHoverEnter,
          onExit: _onHoverExit,
          child: content,
        ),
      ),
    );
  }
}

class _RaqimToastSurface extends StatelessWidget {
  const _RaqimToastSurface({required this.handle, required this.onAction});

  final _RaqimToastHandle handle;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final label = handle.actionLabel;
    final showAction =
        label != null && label.isNotEmpty && handle.onAction != null;
    const surface = RaqimSurface.dark;
    final messageStyle = RaqimType.styleOf(
      RaqimType.bodySm,
      color: surface.on,
    ).copyWith(fontWeight: FontWeight.w700);
    final actionStyle = RaqimType.styleOf(
      RaqimType.buttonSm,
      color: AppColors.sun,
    );
    return Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        key: raqimToastKey,
        decoration: ShapeDecoration(
          color: surface.fill,
          shape: RaqimRadii.squircle(RaqimRadii.r3),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 9, 13, 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: const ShapeDecoration(
                  color: AppColors.textSecondary,
                  shape: CircleBorder(),
                ),
                child: Icon(
                  handle.icon ?? Icons.check_rounded,
                  size: 15,
                  color: AppColors.brandFlash,
                ),
              ),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  handle.message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: messageStyle,
                ),
              ),
              if (showAction) ...<Widget>[
                const SizedBox(width: 2),
                Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onAction,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: actionStyle,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
