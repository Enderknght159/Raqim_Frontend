import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/icons/raqim_icons.dart';
import '../core/router/route_guards.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/raqim_contrast.dart';
import '../core/theme/raqim_radii.dart';
import '../core/theme/raqim_type.dart';
import '../core/widgets/app_button.dart';
import '../core/widgets/app_card.dart';
import '../core/widgets/raqim_character.dart';
import '../core/widgets/raqim_icon.dart';
import '../features/auth/domain/models/user_profile.dart';
import '../features/auth/presentation/cubits/auth_cubit.dart';
import '../features/auth/presentation/cubits/auth_state.dart';

/// Sends the user back to the previous page when possible; otherwise to their
/// role landing page. Never pops back to a guarded route in a loop.
void goBackOrHome(BuildContext context) {
  if (context.canPop()) {
    context.pop();
    return;
  }
  goHome(context);
}

/// Goes to the user's first available section (or the splash when signed out).
void goHome(BuildContext context) {
  var target = '/';
  try {
    final auth = context.read<AuthCubit>().state;
    if (auth is AuthAuthenticated) target = firstSectionPath(auth.profile);
  } catch (_) {
    // Widget tests may mount a page without an AuthCubit.
  }
  context.go(target);
}

/// Arabic, scaffolded "no permission" page with retry and a safe way back.
///
/// Identity «و»: flat deep-cta cover (access-guard pill, white title and
/// subtitle, sad character peeking above the sheet) over a cream sheet that
/// carries the paper status card and its actions. Every callback, route and
/// text is unchanged.
class NoAccessScreen extends StatelessWidget {
  const NoAccessScreen({super.key, this.onRetry, this.message});

  final Future<void> Function()? onRetry;
  final String? message;

  @override
  Widget build(BuildContext context) {
    UserProfile? profile;
    try {
      final auth = context.read<AuthCubit>().state;
      if (auth is AuthAuthenticated) profile = auth.profile;
    } catch (_) {
      // Widget tests may mount a page without an AuthCubit.
    }
    final accountPath = profile == null ? null : accountPathFor(profile);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        goHome(context);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: AppColors.surfacePage,
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _NoAccessCover(
                  onBack: () => goHome(context),
                  onProfile: accountPath == null
                      ? null
                      : () => context.go(accountPath),
                ),
                Transform.translate(
                  offset: const Offset(0, -24),
                  child: Container(
                    decoration: const ShapeDecoration(
                      color: AppColors.surfacePage,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(36),
                        ),
                      ),
                    ),
                    padding: EdgeInsetsDirectional.fromSTEB(
                      18,
                      20,
                      18,
                      24 + bottomInset,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: _NoAccessCard(
                          title: 'لا تملك الصلاحية',
                          message: message,
                          onRetry: onRetry == null
                              ? null
                              : () {
                                  onRetry!();
                                },
                          onBack: () => goHome(context),
                          backLabel: 'العودة للرئيسية',
                          onProfile: accountPath == null
                              ? null
                              : () => context.go(accountPath),
                          onLogout: profile == null
                              ? null
                              : () => _logout(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final next = await context.read<AuthCubit>().logout();
    if (!context.mounted) return;
    context.go(next == null ? '/welcome' : '/');
  }
}

/// Content-only variant reused by async error states (forbidden 403) inside
/// their own scaffold.
class NoAccessView extends StatelessWidget {
  const NoAccessView({
    super.key,
    this.message,
    this.onRetry,
    this.onBack,
    this.backLabel = 'رجوع',
    this.onProfile,
    this.onLogout,
  });

  final String? message;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;
  final String backLabel;

  /// Shown for whole-page denials: the owner can always reach their profile
  /// and sign out, even with zero permissions.
  final VoidCallback? onProfile;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: _NoAccessCard(
            title: 'لا تملك الصلاحية لعمل هذا الإجراء',
            message: message,
            onRetry: onRetry,
            onBack: onBack,
            backLabel: backLabel,
            onProfile: onProfile,
            onLogout: onLogout,
          ),
        ),
      ),
    );
  }
}

/// Flat deep-cta cover: white back + profile actions, the paper access-guard
/// pill, the white title and subtitle, and the sad character above the sheet.
class _NoAccessCover extends StatelessWidget {
  const _NoAccessCover({required this.onBack, required this.onProfile});

  final VoidCallback onBack;
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) {
    final white = RaqimSurface.cta.on;
    return ColoredBox(
      color: AppColors.cta,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 142),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'العودة',
                        onPressed: onBack,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 44,
                          height: 44,
                        ),
                        icon: RaqimIcon(
                          RaqimIcons.arrowRight,
                          size: 22,
                          color: white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _CoverBadge(),
                        ),
                      ),
                      if (onProfile != null)
                        IconButton(
                          tooltip: 'ملفي الشخصي',
                          onPressed: onProfile,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 44,
                            height: 44,
                          ),
                          icon: RaqimIcon(
                            RaqimIcons.user,
                            size: 22,
                            color: white,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'نصل إلى ما يخصّك فقط',
                    style: RaqimType.styleOf(RaqimType.h2, color: white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'الوصول يُمنح فقط لمن يملك ارتباطًا أو صلاحية — لا قوائم فارغة.',
                    style: RaqimType.styleOf(RaqimType.bodySm, color: white),
                  ),
                ],
              ),
            ),
            const PositionedDirectional(
              start: 18,
              bottom: 26,
              child: RaqimCharacter(pose: RaqimPose.sad, size: 108),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paper pill on the cover: shield glyph + «حارس الوصول» in teal.
class _CoverBadge extends StatelessWidget {
  const _CoverBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shape: RaqimRadii.squircle(RaqimRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const RaqimIcon(RaqimIcons.shield, size: 14, color: AppColors.teal),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'حارس الوصول',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.buttonSm,
                color: AppColors.teal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Flat paper status card (squircle 22): danger-tinted shield tile, ink title,
/// the existing explanation and the recovery actions. The first available
/// recovery action leads as the full-width cta button; the rest stay
/// secondary pills, and sign-out keeps its destructive tone.
class _NoAccessCard extends StatelessWidget {
  const _NoAccessCard({
    required this.title,
    this.message,
    this.onRetry,
    this.onBack,
    this.backLabel = 'رجوع',
    this.onProfile,
    this.onLogout,
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;
  final String backLabel;
  final VoidCallback? onProfile;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final retryPrimary = onRetry != null;
    final backPrimary = !retryPrimary && onBack != null;
    final profilePrimary = !retryPrimary && !backPrimary && onProfile != null;
    final logoutPrimary =
        !retryPrimary && !backPrimary && !profilePrimary && onLogout != null;

    Widget button({
      required String label,
      required String iconName,
      required VoidCallback onPressed,
      required bool primary,
      AppButtonVariant variant = AppButtonVariant.secondary,
    }) {
      return AppButton(
        label: label,
        iconName: iconName,
        variant: primary && variant != AppButtonVariant.destructive
            ? AppButtonVariant.primary
            : variant,
        expand: primary,
        onPressed: onPressed,
      );
    }

    final primaryButtons = <Widget>[
      if (retryPrimary)
        button(
          label: 'إعادة المحاولة',
          iconName: RaqimIcons.refresh,
          onPressed: onRetry!,
          primary: true,
        ),
      if (backPrimary)
        button(
          label: backLabel,
          iconName: RaqimIcons.arrowRight,
          onPressed: onBack!,
          primary: true,
        ),
      if (profilePrimary)
        button(
          label: 'ملفي الشخصي',
          iconName: RaqimIcons.user,
          onPressed: onProfile!,
          primary: true,
        ),
      if (logoutPrimary)
        button(
          label: 'تسجيل الخروج',
          iconName: RaqimIcons.logout,
          onPressed: onLogout!,
          primary: true,
          variant: AppButtonVariant.destructive,
        ),
    ];
    final secondaryButtons = <Widget>[
      if (onProfile != null && !profilePrimary)
        button(
          label: 'ملفي الشخصي',
          iconName: RaqimIcons.user,
          onPressed: onProfile!,
          primary: false,
        ),
      if (onBack != null && !backPrimary)
        button(
          label: backLabel,
          iconName: RaqimIcons.arrowRight,
          onPressed: onBack!,
          primary: false,
        ),
      if (onLogout != null && !logoutPrimary)
        button(
          label: 'تسجيل الخروج',
          iconName: RaqimIcons.logout,
          onPressed: onLogout!,
          primary: false,
          variant: AppButtonVariant.destructive,
        ),
    ];

    return AppCard(
      color: AppColors.paper,
      borderColor: AppColors.borderStructural,
      radius: RaqimRadii.lg,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: ShapeDecoration(
                color: AppColors.dangerTint,
                shape: RaqimRadii.squircle(RaqimRadii.md),
              ),
              child: const Center(
                child: RaqimIcon(
                  RaqimIcons.shield,
                  size: 30,
                  color: AppColors.danger,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.h3,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message ??
                'هذا الإجراء غير متاح لحسابك. راجع المشرف العام إذا كنت '
                    'تعتقد أن لديك الصلاحية.',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: AppColors.textSecondary,
            ),
          ),
          if (primaryButtons.isNotEmpty) ...[
            const SizedBox(height: 20),
            ...primaryButtons,
          ],
          if (secondaryButtons.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: secondaryButtons,
            ),
          ],
        ],
      ),
    );
  }
}
