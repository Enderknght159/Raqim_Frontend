import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/icons/raqim_icons.dart';
import '../core/router/route_guards.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/raqim_radii.dart';
import '../core/theme/raqim_type.dart';
import '../core/widgets/app_button.dart';
import '../core/widgets/app_card.dart';
import '../core/widgets/raqim_backdrop.dart';
import '../core/widgets/raqim_character.dart';
import '../core/widgets/raqim_cover.dart';
import '../core/widgets/raqim_cover_character.dart';
import '../core/widgets/raqim_cover_scaffold.dart';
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

/// Rejects the action with the prototype `a7-no-access` heading and paragraph.
const String _forbiddenTitle = 'لا تملك الصلاحية لعمل هذا الإجراء';
const String _forbiddenMessage =
    'هذا الإجراء غير متاح لحسابك الحالي. إن كنت تعتقد أن ذلك خطأ فتواصل مع '
    'مشرف المسجد لمراجعة حزم صلاحياتك.';

/// Arabic, scaffolded "no permission" page with retry and a safe way back.
///
/// Prototype `a7-no-access`: ink cover (`coverH` 260) with the access-guard
/// badge, the white title and subtitle, and the sad character breathing slowly
/// at the start edge; the cream sheet carries the status card and its actions.
/// Every callback, route and text is unchanged.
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
        child: RaqimCoverScaffold(
          coverHeight: 260,
          backdrop: RaqimBackdropVariant.ink,
          title: 'حالة الوصول',
          showBack: true,
          onBack: () => goHome(context),
          cover: const _NoAccessCover(),
          slivers: [
            SliverToBoxAdapter(
              child: _NoAccessSheet(
                title: _forbiddenTitle,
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
                onLogout: profile == null ? null : () => _logout(context),
              ),
            ),
          ],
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

/// Content variant reused by async error states (forbidden 403). Renders the
/// same `a7-no-access` cover frame with the caller's own callbacks.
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
    return RaqimCoverScaffold(
      coverHeight: 260,
      backdrop: RaqimBackdropVariant.ink,
      title: 'حالة الوصول',
      showBack: true,
      onBack: onBack,
      cover: const _NoAccessCover(),
      slivers: [
        SliverToBoxAdapter(
          child: _NoAccessSheet(
            title: _forbiddenTitle,
            message: message,
            onRetry: onRetry,
            onBack: onBack,
            backLabel: backLabel,
            onProfile: onProfile,
            onLogout: onLogout,
          ),
        ),
      ],
    );
  }
}

/// Cover content for `a7-no-access`: access-guard badge, white title and
/// subtitle, and the sad character anchored at the bottom-start slot with the
/// slow idle sway (`sad`, `idle slow`).
class _NoAccessCover extends StatelessWidget {
  const _NoAccessCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        // Same padding as RaqimCoverBody (18, topInset + 74, 18, 30) stretched
        // to the cover; the inner view never scrolls and only clips when the
        // system text scale outgrows the cover.
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              topInset + kRaqimCoverTopGap,
              18,
              30,
            ),
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  RaqimCoverBadge(
                    iconName: RaqimIcons.shield,
                    label: 'حارس الوصول',
                  ),
                  SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: RaqimCoverTitle(
                      text: 'لنصل إلى ما يخصّك فقط',
                      large: true,
                      maxLines: 1,
                    ),
                  ),
                  RaqimCoverSub(
                    text: 'Deny by default — لا وصول بلا ارتباط أو منحة',
                  ),
                ],
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.sad,
          width: 108,
          bottom: 26,
          motion: RaqimCharacterMotion.sway,
          slow: true,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

/// Sheet wrapper: centers the status card with the old 520 px cap.
class _NoAccessSheet extends StatelessWidget {
  const _NoAccessSheet({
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
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: _NoAccessCard(
          title: title,
          message: message,
          onRetry: onRetry,
          onBack: onBack,
          backLabel: backLabel,
          onProfile: onProfile,
          onLogout: onLogout,
        ),
      ),
    );
  }
}

/// Flat paper status card (squircle 22): danger-tinted shield tile, ink title,
/// the explanation, the prototype 403 example strip, and the recovery actions.
/// The first available recovery action leads as the full-width cta button; the
/// rest stay secondary pills, and sign-out keeps its destructive tone.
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
            message ?? _forbiddenMessage,
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          const _ForbiddenExampleCard(),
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

/// Prototype `.pa-card.tint-teal` 403 example: white "403" tile, bold example
/// title and the mosque-settings explanation.
class _ForbiddenExampleCard extends StatelessWidget {
  const _ForbiddenExampleCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: AppColors.tealTint,
        shape: RaqimRadii.squircle(RaqimRadii.lg),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.paper,
              shape: RaqimRadii.squircle(14),
            ),
            child: Text(
              '403',
              maxLines: 1,
              textDirection: TextDirection.ltr,
              style: RaqimType.styleOf(
                RaqimType.label,
                color: AppColors.teal,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مثال: فتح الإعدادات بصلاحية مشرف',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  'إعدادات المسجد متاحة للمشرف العام فقط.',
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
