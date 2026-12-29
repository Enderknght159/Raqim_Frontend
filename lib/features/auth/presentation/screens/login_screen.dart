import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_shadows.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_confetti.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/auth_failures.dart';
import '../../domain/models/username_lookup.dart';
import '../cubits/auth_cubit.dart';
import '../cubits/auth_state.dart';

/// A3 — Password step (`/login?username=...`, prototype `a3-login`).
///
/// Second step of the two-step auth: the username (which resolved the mosque)
/// is looked up (`POST /auth/lookup`) when not already passed by the welcome
/// screen, its real mosque/account card is shown, and the field focus is on
/// the password.
///
/// Visual identity «ز»: a 356 px `deep` cover (h1 «كلمة المرور», the plain
/// step meta line and the `waveBook` character bobbing slow) overlapped by
/// a cream (`surfacePage`) sheet carrying the account card (fade-pop), the
/// password field (shakes on error), the error banner, the submit action and
/// a return-to-welcome button. A successful login fires a calm confetti burst
/// over the transition.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.username, this.initialLookup});

  final String username;

  /// Lookup result already fetched by the welcome screen. When null and
  /// [username] is set (direct deep link), the screen runs the lookup itself.
  final UsernameLookup? initialLookup;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _obscure = true;
  bool _submitted = false;
  bool _inFlight = false;

  /// Incremented on every validation / login failure to replay [RaqimShake].
  int _shakeTick = 0;

  UsernameLookup? _lookup;
  bool _lookupLoading = false;
  String? _lookupError;

  bool get _hasUsername => widget.username.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _lookup = widget.initialLookup;
    _passwordFocus.addListener(_onPasswordFocusChanged);
    if (_lookup == null && _hasUsername) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runLookup();
      });
    }
  }

  @override
  void dispose() {
    _passwordFocus.removeListener(_onPasswordFocusChanged);
    _passwordFocus.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onPasswordFocusChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _runLookup() async {
    if (_lookupLoading) return;
    setState(() {
      _lookupLoading = true;
      _lookupError = null;
    });
    try {
      final result = await context.read<AuthCubit>().lookup(
        widget.username.trim().toLowerCase(),
      );
      if (!mounted) return;
      setState(() {
        _lookup = result;
        _lookupLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _lookupLoading = false;
        _lookupError = lookupErrorMessage(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _lookupLoading = false;
        _lookupError = 'تعذر التحقق من اسم المستخدم، حاول مرة أخرى.';
      });
    }
  }

  void _changeUsername() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    try {
      context.go('/welcome');
    } catch (_) {
      // Standalone widget tests may mount this screen without a GoRouter.
    }
  }

  void _submit() {
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() {
        _submitted = true;
        _shakeTick++;
      });
      return;
    }
    if (_inFlight) return;
    _inFlight = true;
    context.read<AuthCubit>().login(widget.username, password).whenComplete(() {
      if (mounted) setState(() => _inFlight = false);
    });
  }

  /// Cubit reactions: a failed login replays the field shake; a successful
  /// login fires the calm confetti burst over the navigation transition.
  void _onAuthState(BuildContext context, AuthState state) {
    if (state is AuthLoginFailure) {
      if (mounted) setState(() => _shakeTick++);
    } else if (state is AuthAuthenticated) {
      RaqimConfetti.show(context, y: 0.5);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listener: _onAuthState,
      child: RaqimCoverScaffold(
        coverHeight: 356,
        backdrop: RaqimBackdropVariant.deep,
        title: 'تسجيل الدخول',
        showBack: true,
        onBack: _changeUsername,
        cover: const _LoginCover(),
        slivers: [
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: BlocBuilder<AuthCubit, AuthState>(
                  builder: (context, state) {
                    final loading = state is AuthLoginLoading;
                    final error = state is AuthLoginFailure
                        ? state.error
                        : null;
                    final lookup = _lookup;
                    final lookupPending =
                        lookup == null &&
                        _lookupError == null &&
                        (_lookupLoading || _hasUsername);
                    if (lookup != null) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RaqimFadePop(
                            key: ValueKey<String>(
                              'login-account-card-'
                              '${lookup.mosqueCode}-${widget.username}',
                            ),
                            child: _identityCard(lookup),
                          ),
                          const SizedBox(height: 14),
                          RaqimShake(
                            trigger: _shakeTick,
                            child: _passwordField(),
                          ),
                          if (error != null) ...[
                            const SizedBox(height: 10),
                            _errorBanner(error),
                          ],
                          const SizedBox(height: 14),
                          AppButton(
                            label: 'دخول',
                            iconName: RaqimIcons.arrowLeft,
                            variant: AppButtonVariant.primary,
                            loading: loading,
                            onPressed: _submit,
                          ),
                          const SizedBox(height: 14),
                          _ruleDivider(),
                          const SizedBox(height: 12),
                          _GhostButton(
                            label: 'العودة إلى الترحيب',
                            iconName: RaqimIcons.switchIcon,
                            onPressed: _changeUsername,
                          ),
                        ],
                      );
                    }
                    if (lookupPending) return _lookupSkeleton();
                    return _lookupFailure();
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ruleDivider() {
    return Row(
      children: [
        const Expanded(
          child: SizedBox(
            height: 1.5,
            child: ColoredBox(color: AppColors.borderStructural),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'لست أنت؟',
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.textMuted,
            ),
          ),
        ),
        const Expanded(
          child: SizedBox(
            height: 1.5,
            child: ColoredBox(color: AppColors.borderStructural),
          ),
        ),
      ],
    );
  }

  Widget _lookupSkeleton() {
    return Semantics(
      label: 'جارٍ التعرف على المسجد',
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
        decoration: ShapeDecoration(
          color: AppColors.paper,
          shape: RaqimRadii.squircle(
            RaqimRadii.r5,
            side: const BorderSide(
              color: AppColors.borderStructural,
              width: 1.5,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Skeleton(height: 62, width: 62, radius: 31),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Skeleton(height: 16, width: 140),
                      SizedBox(height: 8),
                      Skeleton(height: 12, width: 110),
                      SizedBox(height: 8),
                      Skeleton(height: 26, width: 120, radius: 12),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const _DashedDivider(),
            const SizedBox(height: 10),
            Row(
              children: [
                const Skeleton(height: 38, width: 38, radius: 14),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Skeleton(height: 13, width: 120),
                      SizedBox(height: 6),
                      Skeleton(height: 11, width: 150),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'جارٍ التعرف على المسجد…',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const AppLoadingView(compact: true),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _lookupFailure() {
    final message = _lookupError ?? 'لم يتم تحديد اسم المستخدم.';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: AppColors.dangerTint,
        shape: RaqimRadii.squircle(RaqimRadii.r2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, color: AppColors.danger, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _hasUsername
                      ? message
                      : 'لم يتم تحديد اسم المستخدم. ابدأ من شاشة البداية.',
                  style: RaqimType.styleOf(
                    RaqimType.body,
                    color: AppColors.danger,
                  ).copyWith(height: 1.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (_hasUsername)
                AppButton(
                  key: const Key('login-retry-lookup'),
                  label: 'إعادة المحاولة',
                  icon: Icons.refresh,
                  variant: AppButtonVariant.secondary,
                  expand: false,
                  onPressed: _runLookup,
                ),
              AppButton(
                key: const Key('login-change-username'),
                label: 'تغيير اسم المستخدم',
                icon: Icons.edit_outlined,
                variant: AppButtonVariant.secondary,
                expand: false,
                onPressed: _changeUsername,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _identityCard(UsernameLookup lookup) {
    final roleLabel = lookup.roleLabelAr;
    final isStudent = roleLabel.contains('طالب');
    final isTeacher = roleLabel.contains('معلم');
    final isAdmin = roleLabel.contains('مدير');
    final hasName = lookup.displayName.trim().isNotEmpty;
    final displayName = hasName ? lookup.displayName : widget.username;
    final trimmed = displayName.trim();
    final letter = trimmed.isEmpty ? '?' : trimmed.characters.first;
    final avatarBg = isAdmin
        ? AppColors.amber
        : isStudent
        ? AppColors.greenDeep
        : AppColors.teal;
    final avatarFg = isAdmin
        ? AppColors.textPrimary
        : RaqimSurface.greenDeep.on;
    final badgeTone = isAdmin
        ? StatusBadgeTone.amber
        : isTeacher
        ? StatusBadgeTone.teal
        : StatusBadgeTone.green;
    final xsStyle = RaqimType.styleOf(
      RaqimType.micro,
      color: AppColors.textMuted,
    ).copyWith(fontWeight: FontWeight.w600);

    return Container(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shadows: RaqimShadows.card,
        shape: RaqimRadii.squircle(
          RaqimRadii.r5,
          side: const BorderSide(color: AppColors.borderStructural, width: 1.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 62,
                height: 62,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: avatarBg,
                  shape: BoxShape.circle,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    letter,
                    maxLines: 1,
                    style: RaqimType.styleOf(
                      RaqimType.h2,
                      color: avatarFg,
                    ).copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      key: const Key('login-display-name'),
                      style: RaqimType.styleOf(
                        RaqimType.bodyLg,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge(
                          label: roleLabel,
                          color: AppColors.brand,
                          iconName: RaqimIcons.user,
                          tone: badgeTone,
                        ),
                        if (hasName)
                          Text(
                            widget.username,
                            textDirection: TextDirection.ltr,
                            style: RaqimType.styleOf(
                              RaqimType.micro,
                              color: AppColors.textSecondary,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          const _DashedDivider(),
          const SizedBox(height: 10),
          Row(
            children: [
              _mosqueLogo(lookup),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lookup.mosqueName,
                      key: const Key('login-mosque-name'),
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 1),
                    Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (lookup.hasCity) ...[
                          Text(lookup.mosqueCity!, style: xsStyle),
                          Text('·', style: xsStyle),
                        ],
                        Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(text: 'رمز المسجد: '),
                              TextSpan(
                                text: lookup.mosqueCode,
                                style: xsStyle.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          style: xsStyle,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mosqueLogo(UsernameLookup lookup) {
    final shape = RaqimRadii.squircle(RaqimRadii.r1);
    final fallback = Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: ShapeDecoration(color: AppColors.greenTint, shape: shape),
      child: RaqimIcon(RaqimIcons.mosque, size: 19, color: AppColors.greenDeep),
    );
    if (!lookup.hasLogo) return fallback;
    return Material(
      color: Colors.transparent,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        lookup.mosqueLogoUrl!,
        width: 38,
        height: 38,
        fit: BoxFit.cover,
        semanticLabel: 'شعار ${lookup.mosqueName}',
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }

  Widget _passwordField() {
    final hasError = _submitted && _passwordController.text.isEmpty;
    final focused = _passwordFocus.hasFocus;
    final borderColor = hasError
        ? AppColors.danger
        : focused
        ? AppColors.brand
        : AppColors.line2;
    final tileBg = hasError
        ? AppColors.dangerTint
        : focused
        ? AppColors.brand
        : AppColors.greenTint;
    final tileFg = hasError
        ? AppColors.danger
        : focused
        ? RaqimSurface.green.on
        : AppColors.greenDeep;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'كلمة المرور',
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                'مطلوب',
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.danger,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          decoration: ShapeDecoration(
            color: hasError ? AppColors.dangerSurface : AppColors.paper,
            shape: RaqimRadii.squircle(
              RaqimRadii.r3,
              side: BorderSide(color: borderColor, width: 2),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: tileBg,
                  shape: RaqimRadii.squircle(RaqimRadii.r1),
                ),
                child: RaqimIcon(RaqimIcons.key, size: 18, color: tileFg),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _passwordController,
                  focusNode: _passwordFocus,
                  autofocus: true,
                  obscureText: _obscure,
                  style: RaqimType.styleOf(
                    RaqimType.body,
                    color: AppColors.textPrimary,
                  ),
                  onChanged: (_) {
                    if (_submitted) setState(() => _submitted = false);
                  },
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    hintText: '••••••',
                    hintStyle: RaqimType.styleOf(
                      RaqimType.body,
                      color: AppColors.textMuted,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: _obscure ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
                onPressed: () => setState(() => _obscure = !_obscure),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 38,
                  height: 38,
                ),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: RaqimIcon(
                  _obscure ? RaqimIcons.eye : RaqimIcons.eyeOff,
                  size: 19,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: hasError
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: RaqimIcon(
                        RaqimIcons.error,
                        size: 13,
                        color: AppColors.danger,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'أدخل كلمة المرور',
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: AppColors.danger,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                )
              : Text(
                  'كلمة المرور الافتراضية = رقم الهاتف، ويمكن للمدير تغييرها.',
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: AppColors.textMuted,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
        ),
      ],
    );
  }

  Widget _errorBanner(ApiException error) {
    final code = (error.code ?? '').toUpperCase();
    final throttled =
        error.statusCode == 429 ||
        code.contains('THROTTLE') ||
        code.contains('RATE') ||
        code.contains('429');
    final background = throttled ? AppColors.amberTint : AppColors.dangerTint;
    final foreground = throttled ? AppColors.rewardText : AppColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(RaqimRadii.r1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            throttled ? Icons.hourglass_bottom_rounded : Icons.error_outline,
            color: foreground,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              error.message(arabic: true),
              style: RaqimType.styleOf(RaqimType.bodySm, color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cover content for `a3-login`: dark-green `deep` cover, h1 «كلمة المرور»,
/// the plain step meta line (reserving the start character lane) and the
/// `waveBook` character (110) bob-slow at the start slot.
class _LoginCover extends StatelessWidget {
  const _LoginCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              topInset + kRaqimCoverTopGap,
              18,
              30,
            ),
            child: const SingleChildScrollView(
              physics: NeverScrollableScrollPhysics(),
              child: RaqimCoverHello(
                title: 'كلمة المرور',
                subtitle: 'خطوة 2 من 2',
                endReserve: 110,
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.waveBook,
          width: 110,
          left: 4,
          bottom: 34,
          motion: RaqimCharacterMotion.bob,
          slow: true,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

/// Prototype `.pa-card` dashed inner divider (`1.5px dashed var(--line2)`).
class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 1.5,
      width: double.infinity,
      child: CustomPaint(painter: _DashedLinePainter()),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.line2
      ..strokeWidth = size.height;
    const dash = 4.0;
    const gap = 3.0;
    final y = size.height / 2;
    var x = 0.0;
    while (x < size.width) {
      final end = x + dash > size.width ? size.width : x + dash;
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) => false;
}

/// Prototype `.r-btn--ghost.r-btn--sm.block` (return to welcome).
class _GhostButton extends StatelessWidget {
  const _GhostButton({
    required this.label,
    required this.iconName,
    required this.onPressed,
  });

  final String label;
  final String iconName;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(
      RaqimRadii.r2,
      side: const BorderSide(color: AppColors.line3, width: 2),
    );
    return Material(
      color: AppColors.paper,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        customBorder: shape,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                RaqimIcon(iconName, size: 16, color: AppColors.teal),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: RaqimType.styleOf(
                        RaqimType.buttonSm,
                        color: AppColors.teal,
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
}
