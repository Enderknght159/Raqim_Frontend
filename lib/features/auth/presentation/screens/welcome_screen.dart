import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_icon.dart';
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
    return Scaffold(
      backgroundColor: AppColors.surfacePage,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildCover(context),
            // The cream sheet rides 24px up over the green cover so the
            // character peeks out behind its rounded top edge.
            Transform.translate(
              offset: const Offset(0, -24),
              child: _buildSheet(context),
            ),
          ],
        ),
      ),
    );
  }

  /// Green cover: white mark + paper badge, headline with the sun «رقيم»
  /// word, and the waving character anchored at the bottom-start corner.
  Widget _buildCover(BuildContext context) {
    final onGreen = RaqimSurface.greenDeep.on;
    return ColoredBox(
      color: AppColors.greenDeep,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  // Bottom reserve = 30 (character dip) + 24 (sheet overlap)
                  // + 80 (visible character) keeps text clear of the art.
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 134),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          SvgPicture.asset(
                            'assets/logo/Raqim_Character_White.svg',
                            width: 44,
                            height: 44,
                            excludeFromSemantics: true,
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: ShapeDecoration(
                                color: AppColors.paper,
                                shape: RaqimRadii.squircle(RaqimRadii.pill),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const RaqimIcon(
                                    RaqimIcons.mosque,
                                    size: 14,
                                    color: AppColors.greenDeep,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'منصة إدارة الحلقات',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: RaqimType.styleOf(
                                        RaqimType.caption,
                                        color: AppColors.greenDeep,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text.rich(
                        TextSpan(
                          style: RaqimType.styleOf(RaqimType.h1, color: onGreen),
                          children: [
                            const TextSpan(text: 'أهلًا بك في '),
                            TextSpan(
                              text: 'رقيم',
                              style: RaqimType.styleOf(
                                RaqimType.h1,
                                color: AppColors.sun,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'منصة إدارة الحلقات والمدارس القرآنية',
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: onGreen,
                        ),
                      ),
                    ],
                  ),
                ),
                const PositionedDirectional(
                  bottom: 30,
                  start: 18,
                  child: RaqimCharacter(pose: RaqimPose.waveHi, size: 140),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Cream sheet with the welcome form.
  Widget _buildSheet(BuildContext context) {
    return Container(
      decoration: const ShapeDecoration(
        color: AppColors.surfacePage,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 30, 20, 24),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: _buildForm(context),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final fieldError = _submitted && _usernameController.text.trim().isEmpty
        ? 'أدخل اسم المستخدم'
        : _lookupError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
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
        const SizedBox(height: 12),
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
                style: RaqimType.styleOf(
                  RaqimType.buttonSm,
                  color: AppColors.greenDeep,
                ),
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
                style: RaqimType.styleOf(
                  RaqimType.buttonSm,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
