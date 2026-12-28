import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import 'responsive_scope.dart';

/// Adaptive replacement for [showModalBottomSheet].
///
/// - Compact portrait: a paper sheet with soft squircle top corners (28) and a
///   drag grip; lifts above the keyboard (`viewInsets`).
/// - Rail/expanded, or a short landscape window: a centred dialog card with
///   squircle corners (28).
///
/// The caller keeps building its content exactly as before; only the host
/// changes.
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

  if (!useDialog) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      showDragHandle: false,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.none,
      builder: (sheetContext) => _RaqimSheetFrame(
        showGrip: showDragHandle,
        useSafeArea: useSafeArea,
        maxWidth: maxWidth,
        child: builder(sheetContext),
      ),
    );
  }

  final size = MediaQuery.sizeOf(context);
  return showDialog<T>(
    context: context,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: size.height * 0.9,
        ),
        child: Material(
          color: AppColors.paper,
          clipBehavior: Clip.antiAlias,
          shape: RaqimRadii.squircle(
            RaqimRadii.xl,
            side: BorderSide(color: AppColors.borderStructural, width: 1.2),
          ),
          child: builder(dialogContext),
        ),
      ),
    ),
  );
}

class _RaqimSheetFrame extends StatelessWidget {
  const _RaqimSheetFrame({
    required this.child,
    required this.showGrip,
    required this.useSafeArea,
    required this.maxWidth,
  });

  final Widget child;
  final bool showGrip;
  final bool useSafeArea;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * 0.92;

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
      child: Material(
        color: AppColors.paper,
        clipBehavior: Clip.antiAlias,
        shape: RoundedSuperellipseBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(RaqimRadii.xl),
          ),
        ),
        child: body,
      ),
    );
  }
}
