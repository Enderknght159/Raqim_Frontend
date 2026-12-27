import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../domain/auth_failures.dart';
import '../../domain/models/username_lookup.dart';
import '../cubits/auth_cubit.dart';
import '../cubits/auth_state.dart';

/// A3 — Password step (`/login?username=...`).
///
/// Second step of the two-step auth: the username (which resolved the mosque)
/// is looked up (`POST /auth/lookup`) when not already passed by the welcome
/// screen, its real mosque/account card is shown, and the field focus is on
/// the password.
///
/// Visual identity «و»: a flat deep-cover (`cta`) with the step badge, title
/// and reader character, overlapped by a cream (`surfacePage`) sheet carrying
/// the account card, the password field and the submit action.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.username = '', this.initialLookup});

  final String username;

  /// Lookup result already fetched by the welcome screen. When null and
  /// [username] is set (direct deep link), the screen runs the lookup itself.
  final UsernameLookup? initialLookup;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _submitted = false;
  bool _inFlight = false;

  UsernameLookup? _lookup;
  bool _lookupLoading = false;
  String? _lookupError;

  bool get _hasUsername => widget.username.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _lookup = widget.initialLookup;
    if (_lookup == null && _hasUsername) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runLookup();
      });
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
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
      setState(() => _submitted = true);
      return;
    }
    if (_inFlight) return;
    _inFlight = true;
    context.read<AuthCubit>().login(widget.username, password).whenComplete(() {
      if (mounted) setState(() => _inFlight = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      backgroundColor: AppColors.surfacePage,
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _cover(context),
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
                padding: EdgeInsets.fromLTRB(
                  20,
                  30,
                  20,
                  32 + viewInsetsBottom,
                ),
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
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (lookup != null) ...[
                              _identityCard(lookup),
                              const SizedBox(height: 22),
                              Text(
                                'تسجيل الدخول',
                                style: RaqimType.styleOf(
                                  RaqimType.h2,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'أدخل كلمة المرور للمتابعة',
                                style: RaqimType.styleOf(
                                  RaqimType.bodySm,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              _passwordField(),
                              if (error != null) ...[
                                const SizedBox(height: 14),
                                _errorBanner(error),
                              ],
                              const SizedBox(height: 20),
                              AppButton(
                                label: 'دخول',
                                trailingIcon: Icons.arrow_forward,
                                variant: AppButtonVariant.success,
                                loading: loading,
                                onPressed: _submit,
                              ),
                            ] else if (lookupPending)
                              _lookupSkeleton()
                            else
                              _lookupFailure(),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cover(BuildContext context) {
    return Container(
      color: AppColors.cta,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _backControl(),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: ShapeDecoration(
                      color: AppColors.paper,
                      shape: RaqimRadii.squircle(999),
                    ),
                    child: Text(
                      'خطوة 2 من 2',
                      style: RaqimType.styleOf(
                        RaqimType.caption,
                        color: AppColors.cta,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تسجيل الدخول',
                          style: RaqimType.styleOf(
                            RaqimType.h1,
                            color: AppColors.paper,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'أدخل بياناتك للمتابعة إلى مسجدك',
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: AppColors.paper,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  RaqimCharacter(pose: RaqimPose.readStand, size: 96),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _backControl() {
    return IconButton(
      tooltip: 'رجوع',
      onPressed: _changeUsername,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: AppColors.paper,
      ),
      icon: RaqimIcon(RaqimIcons.arrowRight, size: 24, color: AppColors.paper),
    );
  }

  Widget _lookupSkeleton() {
    return Semantics(
      label: 'جارٍ التعرف على المسجد',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: ShapeDecoration(
          color: AppColors.paper,
          shape: RaqimRadii.squircle(
            22,
            side: const BorderSide(color: AppColors.line2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Skeleton(height: 48, width: 48, radius: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Skeleton(height: 16, width: 160),
                      SizedBox(height: 8),
                      Skeleton(height: 12, width: 110),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Skeleton(height: 12, width: double.infinity),
            const SizedBox(height: 8),
            const Skeleton(height: 12, width: 180),
            const SizedBox(height: 12),
            Text(
              'جارٍ التعرف على المسجد…',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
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
        shape: RaqimRadii.squircle(22),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shape: RaqimRadii.squircle(
          22,
          side: const BorderSide(color: AppColors.line2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _mosqueLogo(lookup),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lookup.mosqueName,
                      key: const Key('login-mosque-name'),
                      style: RaqimType.styleOf(
                        RaqimType.h3,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (lookup.hasCity) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              lookup.mosqueCity!,
                              style: RaqimType.styleOf(
                                RaqimType.bodySm,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: ShapeDecoration(
                        color: AppColors.tealTint,
                        shape: RaqimRadii.squircle(999),
                      ),
                      child: Text(
                        'رمز المسجد: ${lookup.mosqueCode}',
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: AppColors.teal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: AppColors.line2),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: AppColors.tealTint,
                  shape: RaqimRadii.squircle(999),
                ),
                child: RaqimIcon(RaqimIcons.user, size: 20, color: AppColors.cta),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lookup.displayName.isEmpty
                          ? widget.username
                          : lookup.displayName,
                      key: const Key('login-display-name'),
                      style: RaqimType.styleOf(
                        RaqimType.title,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (lookup.displayName.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.username,
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    AppChip(label: lookup.roleLabelAr),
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
    final fallback = Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: AppColors.tealTint,
        shape: RaqimRadii.squircle(16),
      ),
      child: RaqimIcon(RaqimIcons.mosque, size: 28, color: AppColors.cta),
    );
    if (!lookup.hasLogo) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(
        lookup.mosqueLogoUrl!,
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        semanticLabel: 'شعار ${lookup.mosqueName}',
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }

  Widget _passwordField() {
    final errorText = _submitted && _passwordController.text.isEmpty
        ? 'أدخل كلمة المرور'
        : null;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.line2),
    );
    return TextField(
      controller: _passwordController,
      autofocus: true,
      obscureText: _obscure,
      style: RaqimType.styleOf(RaqimType.body, color: AppColors.textPrimary),
      onChanged: (_) {
        if (_submitted) setState(() => _submitted = false);
      },
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: 'كلمة المرور',
        labelStyle: RaqimType.styleOf(
          RaqimType.body,
          color: AppColors.textSecondary,
        ),
        floatingLabelStyle: RaqimType.styleOf(
          RaqimType.bodySm,
          color: AppColors.cta,
        ),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: AppColors.paper,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.all(14),
          child: RaqimIcon(RaqimIcons.lock, size: 20, color: AppColors.textMuted),
        ),
        suffixIcon: IconButton(
          tooltip: _obscure ? 'إظهار' : 'إخفاء',
          icon: RaqimIcon(
            _obscure ? RaqimIcons.eye : RaqimIcons.eyeOff,
            size: 20,
            color: AppColors.textMuted,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
        errorText: errorText,
        errorStyle: RaqimType.styleOf(RaqimType.caption, color: AppColors.danger),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.cta, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
      ),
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
        shape: RaqimRadii.squircle(16),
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
