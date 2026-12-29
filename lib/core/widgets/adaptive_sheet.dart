import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_shadows.dart';
import 'responsive_scope.dart';

/// Adaptive replacement for [showModalBottomSheet].
///
/// - Compact portrait: a paper sheet with soft squircle top corners
///   ([RaqimRadii.r8] = 56) and a
///   drag grip; lifts above the keyboard (`viewInsets`). Slides up from below
///   over [RaqimMotion.sheetIn] (560 ms, [RaqimMotion.soft]) and down over
///   [RaqimMotion.sheetOut] (280 ms, [RaqimMotion.inCurve]); the barrier fades
///   over [RaqimMotion.backdropIn] (300 ms). Still draggable down to dismiss.
/// - Rail/expanded, or a short landscape window: a centred dialog card with
///   squircle corners ([RaqimRadii.r7] = 39.2), scaling .86 → 1 over
///   [RaqimMotion.dialogIn]
///   (460 ms, [RaqimMotion.spring]) with a [RaqimMotion.dialogFade] (220 ms)
///   fade; reverse over 220 ms.
/// - Under [RaqimMotion.reduced] both hosts appear and disappear instantly
///   (zero-duration transitions, no ticker).
///
/// The caller keeps building its content exactly as before; only the host
/// changes. Both surfaces carry the light [RaqimShadows.sheet] shadow on an
/// outer decoration so the shape clips content without clipping the shadow.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double maxWidth = 560,
  bool isScrollControlled = true,
  bool showDragHandle = true,
  bool useSafeArea = true,
  bool forceDialog = false,
}) {
  final data = ResponsiveScope.of(context);
  final useDialog = forceDialog || !data.isCompact || data.dense;
  final reduced = RaqimMotion.reduced(context);
  final barrierLabel =
      MaterialLocalizations.of(context).modalBarrierDismissLabel;

  if (!useDialog) {
    return Navigator.of(context).push<T>(
      _RaqimSheetRoute<T>(
        reduced: reduced,
        barrierLabel: barrierLabel,
        barrierColor: AppColors.scrimSheet,
        builder: (sheetContext) => _RaqimSheetFrame(
          showGrip: showDragHandle,
          useSafeArea: useSafeArea,
          maxWidth: maxWidth,
          maxHeightFactor: isScrollControlled ? 0.92 : 9 / 16,
          child: Builder(builder: builder),
        ),
      ),
    );
  }

  final size = MediaQuery.sizeOf(context);
  return Navigator.of(context, rootNavigator: true).push<T>(
    _RaqimDialogRoute<T>(
      reduced: reduced,
      barrierLabel: barrierLabel,
      barrierColor: AppColors.scrimDialog,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        backgroundColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.none,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: size.height * 0.9,
          ),
          child: _RaqimDialogSurface(child: Builder(builder: builder)),
        ),
      ),
    ),
  );
}

/// Shows [builder] in Raqim's animated modal bottom-sheet route, without the
/// [_RaqimSheetFrame] wrapper: the builder owns the whole surface. Use it to
/// replace raw `showModalBottomSheet` calls (for example the full-height
/// `record_entry_sheet`) so they get the same [RaqimMotion.sheetIn] /
/// [RaqimMotion.sheetOut] slide and [RaqimMotion.backdropIn] barrier.
///
/// The builder is placed at the bottom of the screen with full width; wrap
/// full-height content in `SizedBox.expand`. Reduced motion is instant.
Future<T?> showRaqimSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color barrierColor = AppColors.scrimSheet,
  String? barrierLabel,
  bool useRootNavigator = false,
}) {
  final reduced = RaqimMotion.reduced(context);
  final label =
      barrierLabel ??
      MaterialLocalizations.of(context).modalBarrierDismissLabel;
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    _RaqimSheetRoute<T>(
      reduced: reduced,
      barrierLabel: label,
      barrierColor: barrierColor,
      barrierDismissible: barrierDismissible,
      builder: builder,
    ),
  );
}

/// Shows [builder] in Raqim's animated dialog route (scale .86 → 1,
/// [RaqimMotion.dialogIn], fade [RaqimMotion.dialogFade], reverse 220 ms).
/// Use it to replace raw `showDialog` calls in screens; the builder returns
/// the dialog widget itself (usually a `Dialog`).
Future<T?> showRaqimDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color barrierColor = AppColors.scrimDialog,
  String? barrierLabel,
  bool useRootNavigator = true,
}) {
  final reduced = RaqimMotion.reduced(context);
  final label =
      barrierLabel ??
      MaterialLocalizations.of(context).modalBarrierDismissLabel;
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    _RaqimDialogRoute<T>(
      reduced: reduced,
      barrierLabel: label,
      barrierColor: barrierColor,
      barrierDismissible: barrierDismissible,
      builder: builder,
    ),
  );
}

/// Modal sheet route: slides the sheet from 106 % below to 0 on
/// [RaqimMotion.soft] in [RaqimMotion.sheetIn], and back down on
/// [RaqimMotion.inCurve] in [RaqimMotion.sheetOut]. The barrier fades in over
/// [RaqimMotion.backdropIn] and out over the reverse duration on
/// [RaqimMotion.inCurve].
class _RaqimSheetRoute<T> extends PopupRoute<T> {
  _RaqimSheetRoute({
    required this.builder,
    required this.reduced,
    required Color barrierColor,
    this.barrierDismissible = true,
    this.barrierLabel,
  }) : _barrierColor = barrierColor;

  final WidgetBuilder builder;
  final bool reduced;
  final Color _barrierColor;

  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  @override
  Color? get barrierColor => _barrierColor;

  @override
  Curve get barrierCurve => Curves.ease;

  @override
  Duration get transitionDuration =>
      reduced ? Duration.zero : RaqimMotion.sheetIn;

  @override
  Duration get reverseTransitionDuration =>
      reduced ? Duration.zero : RaqimMotion.sheetOut;

  @override
  AnimationController createAnimationController() {
    final controller = BottomSheet.createAnimationController(navigator!);
    controller.duration = transitionDuration;
    controller.reverseDuration = reverseTransitionDuration;
    return controller;
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        width: double.infinity,
        child: Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          child: BottomSheet(
            animationController: controller,
            enableDrag: true,
            showDragHandle: false,
            backgroundColor: Colors.transparent,
            elevation: 0,
            clipBehavior: Clip.none,
            onClosing: () {
              if (isCurrent) Navigator.of(context).pop();
            },
            builder: builder,
          ),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduced) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final curved = animation.status == AnimationStatus.reverse
            ? RaqimMotion.inCurve.transform(animation.value)
            : RaqimMotion.soft.transform(animation.value);
        return FractionalTranslation(
          translation: Offset(0, (1 - curved) * 1.06),
          child: child,
        );
      },
    );
  }

  @override
  Widget buildModalBarrier() {
    final animation = this.animation;
    if (reduced || animation == null) {
      return ModalBarrier(
        dismissible: barrierDismissible,
        color: _barrierColor,
        semanticsLabel: barrierLabel,
      );
    }
    final enterUs = transitionDuration.inMicroseconds;
    final fadeUs = RaqimMotion.backdropIn.inMicroseconds;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final raw = animation.value;
        double t;
        if (animation.status == AnimationStatus.reverse) {
          t = RaqimMotion.inCurve.transform(raw).clamp(0.0, 1.0).toDouble();
        } else {
          final span = enterUs <= 0 ? 1.0 : fadeUs / enterUs;
          t = Curves.ease
              .transform((raw / span).clamp(0.0, 1.0).toDouble())
              .clamp(0.0, 1.0)
              .toDouble();
        }
        return IgnorePointer(
          ignoring: !animation.isForwardOrCompleted,
          child: ModalBarrier(
            dismissible: barrierDismissible,
            color: _barrierColor.withValues(alpha: _barrierColor.a * t),
            semanticsLabel: barrierLabel,
          ),
        );
      },
    );
  }
}

/// Modal dialog route: scale .86 → 1 on [RaqimMotion.spring] over
/// [RaqimMotion.dialogIn] (460 ms) plus an opacity fade over
/// [RaqimMotion.dialogFade] (220 ms); reverse over 220 ms. Barrier fades over
/// [RaqimMotion.dialogFade].
class _RaqimDialogRoute<T> extends PopupRoute<T> {
  _RaqimDialogRoute({
    required this.builder,
    required this.reduced,
    required Color barrierColor,
    this.barrierDismissible = true,
    this.barrierLabel,
  }) : _barrierColor = barrierColor;

  final WidgetBuilder builder;
  final bool reduced;
  final Color _barrierColor;

  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  @override
  Color? get barrierColor => _barrierColor;

  @override
  Curve get barrierCurve => Curves.ease;

  @override
  Duration get transitionDuration =>
      reduced ? Duration.zero : RaqimMotion.dialogIn;

  @override
  Duration get reverseTransitionDuration =>
      reduced ? Duration.zero : RaqimMotion.dialogFade;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return SafeArea(
      child: DisplayFeatureSubScreen(
        child: Builder(builder: builder),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduced) return child;
    final fadeUs = RaqimMotion.dialogFade.inMicroseconds;
    final enterUs = RaqimMotion.dialogIn.inMicroseconds;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final raw = animation.value;
        final reversing = animation.status == AnimationStatus.reverse;
        final scaleT = reversing
            ? RaqimMotion.inCurve.transform(raw)
            : RaqimMotion.spring.transform(raw);
        final fadeT = reversing
            ? RaqimMotion.inCurve.transform(raw).clamp(0.0, 1.0)
            : Curves.easeOut
                  .transform((raw * enterUs / fadeUs).clamp(0.0, 1.0))
                  .clamp(0.0, 1.0);
        return Opacity(
          opacity: fadeT.toDouble(),
          child: Transform.scale(
            scale: 0.86 + 0.14 * scaleT,
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget buildModalBarrier() {
    final animation = this.animation;
    if (reduced || animation == null) {
      return ModalBarrier(
        dismissible: barrierDismissible,
        color: _barrierColor,
        semanticsLabel: barrierLabel,
      );
    }
    final fadeUs = RaqimMotion.dialogFade.inMicroseconds;
    final enterUs = transitionDuration.inMicroseconds;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final raw = animation.value;
        double t;
        if (animation.status == AnimationStatus.reverse) {
          t = RaqimMotion.inCurve.transform(raw).clamp(0.0, 1.0).toDouble();
        } else {
          final span = enterUs <= 0 ? 1.0 : fadeUs / enterUs;
          t = Curves.easeOut
              .transform((raw / span).clamp(0.0, 1.0).toDouble())
              .clamp(0.0, 1.0)
              .toDouble();
        }
        return IgnorePointer(
          ignoring: !animation.isForwardOrCompleted,
          child: ModalBarrier(
            dismissible: barrierDismissible,
            color: _barrierColor.withValues(alpha: _barrierColor.a * t),
            semanticsLabel: barrierLabel,
          ),
        );
      },
    );
  }
}

class _RaqimDialogSurface extends StatelessWidget {
  const _RaqimDialogSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(
      RaqimRadii.r7,
      side: BorderSide(color: AppColors.borderStructural, width: 1.2),
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shape: shape,
        shadows: RaqimShadows.sheet,
      ),
      child: Material(
        color: AppColors.paper,
        clipBehavior: Clip.antiAlias,
        shape: shape,
        child: child,
      ),
    );
  }
}

class _RaqimSheetFrame extends StatelessWidget {
  const _RaqimSheetFrame({
    required this.child,
    required this.showGrip,
    required this.useSafeArea,
    required this.maxWidth,
    required this.maxHeightFactor,
  });

  final Widget child;
  final bool showGrip;
  final bool useSafeArea;
  final double maxWidth;
  final double maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * maxHeightFactor;
    final shape = RaqimRadii.squircleTop(RaqimRadii.r8);

    Widget body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showGrip)
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 6),
            child: Container(
              width: 36,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.line3,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: maxHeight,
              maxWidth: maxWidth,
            ),
            child: child,
          ),
        ),
      ],
    );

    if (useSafeArea) {
      body = SafeArea(top: false, child: body);
    }

    return AnimatedPadding(
      duration: RaqimMotion.duration(context, RaqimMotion.t2),
      // Bottom padding must never overshoot below zero (keyboard insets).
      curve: RaqimMotion.out,
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: AppColors.paper,
          shape: shape,
          shadows: RaqimShadows.sheet,
        ),
        child: Material(
          color: AppColors.paper,
          clipBehavior: Clip.antiAlias,
          shape: shape,
          child: body,
        ),
      ),
    );
  }
}
