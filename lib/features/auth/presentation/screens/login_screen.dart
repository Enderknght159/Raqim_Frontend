import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/raqim_logo.dart';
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
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 8,
            bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: BlocBuilder<AuthCubit, AuthState>(
                builder: (context, state) {
                  final loading = state is AuthLoginLoading;
                  final error = state is AuthLoginFailure ? state.error : null;
                  final lookup = _lookup;
                  final lookupPending =
                      lookup == null &&
                      _lookupError == null &&
                      (_lookupLoading || _hasUsername);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: IconButton(
                          tooltip: 'رجوع',
                          onPressed: _changeUsername,
                          icon: const Icon(Icons.arrow_back),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(child: RaqimLogo(size: 120)),
                      const SizedBox(height: 16),
                      if (lookup != null)
                        _identityCard(tokens, lookup)
                      else if (lookupPending)
                        _lookupSkeleton(tokens)
                      else
                        _lookupFailure(tokens),
                      if (lookup != null) ...[
                        const SizedBox(height: 24),
                        Text(
                          'تسجيل الدخول',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: tokens.info,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'أدخل كلمة المرور للمتابعة',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: tokens.textMuted),
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _passwordController,
                          autofocus: true,
                          obscureText: _obscure,
                          onChanged: (_) {
                            if (_submitted) setState(() => _submitted = false);
                          },
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'كلمة المرور',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: _obscure ? 'إظهار' : 'إخفاء',
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                            errorText:
                                _submitted &&
                                    _passwordController.text.isEmpty
                                ? 'أدخل كلمة المرور'
                                : null,
                          ),
                        ),
                        if (error != null) ...[
                          const SizedBox(height: 16),
                          _errorBanner(tokens, error),
                        ],
                        const SizedBox(height: 24),
                        AppButton(
                          label: 'دخول',
                          trailingIcon: Icons.arrow_forward,
                          loading: loading,
                          onPressed: _submit,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _lookupSkeleton(AppTokens tokens) {
    return Semantics(
      label: 'جارٍ التعرف على المسجد',
      child: AppCard(
        color: tokens.brandTint,
        borderColor: tokens.brandBorder,
        borderWidth: 2,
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
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lookupFailure(AppTokens tokens) {
    final message = _lookupError ?? 'لم يتم تحديد اسم المستخدم.';
    return AppCard(
      color: tokens.danger.withValues(alpha: 0.06),
      borderColor: tokens.danger.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, color: tokens.danger, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _hasUsername ? message : 'لم يتم تحديد اسم المستخدم. ابدأ من شاشة البداية.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.dangerText,
                    height: 1.5,
                  ),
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

  Widget _identityCard(AppTokens tokens, UsernameLookup lookup) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.brandTint,
        borderRadius: BorderRadius.circular(tokens.radiusMedium),
        border: Border.all(color: tokens.brandBorder, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _mosqueLogo(tokens, lookup),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lookup.mosqueName,
                      key: const Key('login-mosque-name'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tokens.info,
                      ),
                    ),
                    if (lookup.hasCity) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: tokens.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              lookup.mosqueCity!,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: tokens.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.surfaceCard,
                        borderRadius: BorderRadius.circular(tokens.radiusSmall),
                        border: Border.all(color: tokens.borderStructural),
                      ),
                      child: Text(
                        'رمز المسجد: ${lookup.mosqueCode}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: tokens.brandBorder),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.person_outline, size: 22, color: tokens.brandText),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lookup.displayName.isEmpty ? widget.username : lookup.displayName,
                      key: const Key('login-display-name'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${lookup.roleLabelAr} · ${widget.username}',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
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

  Widget _mosqueLogo(AppTokens tokens, UsernameLookup lookup) {
    final fallback = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: tokens.surfaceCard,
        borderRadius: BorderRadius.circular(tokens.radiusSmall),
        border: Border.all(color: tokens.brandBorder),
      ),
      child: Icon(Icons.mosque_outlined, size: 30, color: tokens.brandText),
    );
    if (!lookup.hasLogo) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(tokens.radiusSmall),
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

  Widget _errorBanner(AppTokens tokens, ApiException error) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(tokens.radiusSmall),
        border: Border.all(color: tokens.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: tokens.danger, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              error.message(arabic: true),
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: tokens.dangerText),
            ),
          ),
        ],
      ),
    );
  }
}
