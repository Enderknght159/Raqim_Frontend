import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_breakpoints.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/character_art.dart';
import '../../../../core/widgets/raqim_logo.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import '../../domain/auth_failures.dart';
import '../cubits/auth_cubit.dart';

/// A2 — Welcome / username step (`/welcome`).
///
/// First step of the two-step auth: the user enters their (globally unique)
/// username; it is checked with `POST /auth/lookup` and only on success the
/// next screen asks for the password.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _usernameController = TextEditingController();
  bool _submitted = false;
  bool _loading = false;
  String? _lookupError;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_loading) return;
    final username = _usernameController.text.trim().toLowerCase();
    if (username.isEmpty) {
      setState(() {
        _submitted = true;
        _lookupError = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _lookupError = null;
    });
    try {
      final lookup = await context.read<AuthCubit>().lookup(username);
      if (!mounted) return;
      setState(() => _loading = false);
      context.push(
        '/login?username=${Uri.encodeComponent(username)}',
        extra: lookup,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _lookupError = lookupErrorMessage(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _lookupError = 'تعذر التحقق من اسم المستخدم، حاول مرة أخرى.';
      });
    }
  }

  void _showUsernameHelp() {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'من أين آتي باسم المستخدم؟',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            _helpLine(
              context,
              tokens,
              'اسم المستخدم تصدره إدارة المسجد لجميع الأعضاء.',
            ),
            _helpLine(
              context,
              tokens,
              'إن نسيت بياناتك فاطلبها من مشرف المسجد أو إدارته.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _helpLine(BuildContext context, AppTokens tokens, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Icon(Icons.circle, size: 6, color: tokens.brand),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: tokens.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= AppBreakpoints.expandedMin;
            final form = _buildForm(tokens);
            final art = const CharacterArt(
              state: CharacterState.welcome,
              size: 200,
            );
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: wide
                        ? Row(
                            children: [
                              Expanded(child: Center(child: art)),
                              const SizedBox(width: 48),
                              Expanded(child: Center(child: form)),
                            ],
                          )
                        : Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: form,
                            ),
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm(AppTokens tokens) {
    final fieldError = _submitted && _usernameController.text.trim().isEmpty
        ? 'أدخل اسم المستخدم'
        : _lookupError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Center(child: RaqimLogo(size: 160)),
        const SizedBox(height: 16),
        Text(
          'منصة إدارة الحلقات والمدارس القرآنية',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 28),
        TextField(
          controller: _usernameController,
          autofocus: true,
          enabled: !_loading,
          textInputAction: TextInputAction.go,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.right,
          onChanged: (_) {
            if (_submitted || _lookupError != null) {
              setState(() {
                _submitted = false;
                _lookupError = null;
              });
            }
          },
          onSubmitted: (_) => _continue(),
          decoration: InputDecoration(
            labelText: 'اسم المستخدم',
            hintText: 'frq-532',
            errorMaxLines: 3,
            errorText: fieldError,
          ),
        ),
        const SizedBox(height: 20),
        AppButton(
          key: const Key('welcome-continue'),
          label: 'متابعة',
          trailingIcon: Icons.arrow_forward,
          loading: _loading,
          onPressed: _loading ? null : _continue,
        ),
        const SizedBox(height: 12),
        AppButton(
          key: const Key('welcome-status'),
          label: 'متابعة حالة الطلب',
          icon: Icons.receipt_long_outlined,
          variant: AppButtonVariant.secondary,
          onPressed: _loading ? null : () => context.push('/application-status'),
        ),
        const SizedBox(height: 16),
        // Wrap so the secondary links stack instead of being squeezed
        // into two narrow halves on a 390px phone.
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 44),
              ),
              onPressed: _showUsernameHelp,
              child: Text(
                'من أين آتي باسم المستخدم؟',
                textAlign: TextAlign.center,
                style: TextStyle(color: tokens.brandText),
              ),
            ),
            TextButton(
              key: const Key('welcome-add-mosque'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 44),
              ),
              onPressed: () => context.push('/register-mosque'),
              child: Text(
                'إضافة مسجدي',
                style: TextStyle(color: tokens.textMuted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
