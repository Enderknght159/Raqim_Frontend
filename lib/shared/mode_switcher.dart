import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/raqim_radii.dart';
import '../core/theme/raqim_type.dart';
import '../core/widgets/raqim_cover_scaffold.dart';
import '../features/auth/domain/models/app_mode.dart';
import '../features/auth/domain/models/user_profile.dart';
import '../features/auth/presentation/cubits/auth_cubit.dart';
import '../features/auth/presentation/cubits/auth_state.dart';

/// Active-surface switcher mounted on every root screen's app bar.
///
/// Reads the available modes and the active mode from [AuthCubit], renders a
/// compact segmented pill with the masculine labels «الطالب» / «المشرف» /
/// «المدرس», and on tap switches the real client-side mode through
/// [AuthCubit.switchMode] before routing to that mode's landing path.
///
/// Hidden when the account supports one surface or fewer. Inside a
/// [RaqimCoverScaffold] app bar it follows the cover ↔ solid flip (same
/// `solid` factor as [RaqimBarPill]); outside one it renders the solid style.
///
/// Usage: `const ModeSwitcher()` inside `RaqimCoverScaffold.actions`.
class ModeSwitcher extends StatelessWidget {
  const ModeSwitcher({super.key});

  // Prototype `.ab-pill` cover colours: white 16% fill, white 28% border.
  static const Color _coverFill = Color(0x29FFFFFF);
  static const Color _coverBorder = Color(0x47FFFFFF);

  @override
  Widget build(BuildContext context) {
    AuthCubit? cubit;
    try {
      cubit = context.watch<AuthCubit>();
    } catch (_) {
      // Standalone widget tests may mount the switcher without an AuthCubit.
      return const SizedBox.shrink();
    }
    final auth = cubit.state;
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final profile = auth.profile;
    final modes = profile.availableModes;
    if (modes.length <= 1) return const SizedBox.shrink();

    final active = auth.activeMode;
    final surface = _surfaceModeOf(context);
    final selected = surface != null && modes.contains(surface)
        ? surface
        : active;

    // 0 = floating over the green cover, 1 = solid page bar. Outside a
    // RaqimCoverScaffold the switcher renders the solid page style.
    final solid = (RaqimCoverBarState.maybeOf(context)?.solid ?? 1.0).clamp(
      0.0,
      1.0,
    );
    final track = Color.lerp(_coverFill, AppColors.soft, solid)!;
    final border = Color.lerp(_coverBorder, AppColors.line2, solid)!;
    final idleText = Color.lerp(Colors.white, AppColors.textSecondary, solid)!;
    final selectedFill = Color.lerp(Colors.white, AppColors.greenDeep, solid)!;
    final selectedText = Color.lerp(AppColors.greenDeep, Colors.white, solid)!;

    final maxWidth = (MediaQuery.sizeOf(context).width * 0.40).clamp(
      120.0,
      200.0,
    );

    final pill = Container(
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: ShapeDecoration(
        color: track,
        shape: RaqimRadii.squircle(
          RaqimRadii.pill,
          side: BorderSide(color: border, width: 1.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < modes.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            _ModeSegment(
              mode: modes[i],
              selected: modes[i] == selected,
              selectedFill: selectedFill,
              selectedText: selectedText,
              idleText: idleText,
              onTap: (modes[i] == selected && modes[i] == active)
                  ? null
                  : () => _select(context, cubit!, profile, modes[i], selected),
            ),
          ],
        ],
      ),
    );

    // Never overflow the app bar at 320 px / text scale 1.3: cap the width and
    // scale the pill down uniformly when the labels need more room.
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.center,
        child: pill,
      ),
    );
  }

  void _select(
    BuildContext context,
    AuthCubit cubit,
    UserProfile profile,
    AppMode mode,
    AppMode selected,
  ) {
    final current = cubit.state;
    if (current is! AuthAuthenticated) return;
    if (!current.profile.supportsMode(mode)) return;
    // Navigate first, then select the mode: the router refresh triggered by
    // `switchMode` must re-evaluate the *new* location, never the old one
    // (its surface guard would otherwise sync the mode back).
    if (mode != selected) {
      // Standalone widget tests may mount the switcher without a GoRouter.
      GoRouter.maybeOf(context)?.go(profile.landingPathForMode(mode));
    }
    if (current.activeMode != mode) {
      cubit.switchMode(mode);
    }
  }

  AppMode? _surfaceModeOf(BuildContext context) {
    try {
      return AppMode.modeForPath(GoRouterState.of(context).uri.path);
    } catch (_) {
      return null;
    }
  }
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({
    required this.mode,
    required this.selected,
    required this.selectedFill,
    required this.selectedText,
    required this.idleText,
    required this.onTap,
  });

  final AppMode mode;
  final bool selected;
  final Color selectedFill;
  final Color selectedText;
  final Color idleText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? selectedText : idleText;
    final semanticLabel = selected
        ? '${mode.label} — الوضع الحالي'
        : 'التبديل إلى وضع ${mode.label}';
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: Tooltip(
        message: semanticLabel,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 28,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: ShapeDecoration(
              color: selected ? selectedFill : Colors.transparent,
              shape: RaqimRadii.squircle(RaqimRadii.pill),
            ),
            child: Text(
              mode.label,
              maxLines: 1,
              softWrap: false,
              style: RaqimType.caption
                  .style(color: foreground)
                  .copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }
}
