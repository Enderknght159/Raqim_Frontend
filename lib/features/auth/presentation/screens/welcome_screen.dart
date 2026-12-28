import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../domain/auth_failures.dart';
import '../cubits/auth_cubit.dart';

/// A2 — Welcome / username step (`/welcome`, prototype `a2-welcome`).
///
/// First step of the two-step auth: the user enters their (globally unique)
/// username; it is checked with `POST /auth/lookup` and only on success the
/// next screen asks for the password.
///
/// Prototype frame: green cover (508 high, no dock, no FAB) with the white
/// logo + «منصة إدارة الحلقات» badge, the headline with the sun «رقيم» word,
/// the prototype subtitle and the waving `wave-hi` character; the cream sheet
/// carries the «ابدأ رحلتك» header, the help chip, the username field and the
/// continue / status / add-mosque actions.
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
            const SizedBox(height: 4),
            Text(
              'اسم المستخدم يبدأ دائمًا بكود مسجدك',
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: AppColors.textMuted,
              ).copyWith(fontWeight: FontWeight.w600),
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
    return RaqimCoverScaffold(
      coverHeight: 508,
      backdrop: RaqimBackdropVariant.green,
      title: 'الترحيب واسم المستخدم',
      cover: const _WelcomeCover(),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(child: _buildSheet(context)),
      ],
    );
  }

  /// Cream sheet body: «ابدأ رحلتك» header + help chip, then the form.
  Widget _buildSheet(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'ابدأ رحلتك',
                        style: RaqimType.styleOf(
                          RaqimType.title,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'أدخل اسم المستخدم للمتابعة',
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: AppColors.textMuted,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 172),
                  child: _HelpChip(onTap: _showUsernameHelp),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildForm(context),
          ],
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
            prefixIcon: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: RaqimIcon(
                RaqimIcons.user,
                size: 18,
                color: AppColors.greenDeep,
              ),
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 0,
              minHeight: 0,
            ),
          ),
        ),
        // Prototype field hint (`.pa-help` under the control), hidden while
        // the error text takes its place. Kept out of InputDecoration so
        // clearing the error swaps it back instantly (no fade transition).
        if (fieldError == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
              'كود المسجد + رقمك',
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: AppColors.textMuted,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 12),
        AppButton(
          key: const Key('welcome-continue'),
          label: 'متابعة',
          iconName: RaqimIcons.arrowLeft,
          variant: AppButtonVariant.success,
          loading: _loading,
          onPressed: _loading ? null : _continue,
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(0, 14, 0, 12),
          child: _OrDivider(),
        ),
        Row(
          children: [
            Expanded(
              child: _SheetActionButton(
                key: const Key('welcome-status'),
                label: 'متابعة حالة الطلب',
                iconName: RaqimIcons.clipboard,
                tone: _SheetActionTone.ghost,
                onPressed: _loading
                    ? null
                    : () => context.push('/application-status'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SheetActionButton(
                key: const Key('welcome-add-mosque'),
                label: 'إضافة مسجدي',
                iconName: RaqimIcons.plus,
                tone: _SheetActionTone.outline,
                onPressed: _loading
                    ? null
                    : () => context.push('/register-mosque'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Cover content for `a2-welcome`: white logo + «منصة إدارة الحلقات» badge,
/// the 64%-wide headline/subtitle block (highlight «رقيم» in the sun colour)
/// and the waving `waveHi` character bobbing at the start slot.
class _WelcomeCover extends StatelessWidget {
  const _WelcomeCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        // Same padding as RaqimCoverBody (18, topInset + 74, 18, 30) inside a
        // never-scrolling view so large text scales clip instead of throwing.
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
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SvgPicture.asset(
                        'assets/logo/Raqim_Character_White.svg',
                        width: 44,
                        height: 44,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(width: 10),
                      const Flexible(
                        child: RaqimCoverBadge(
                          iconName: RaqimIcons.mosque,
                          label: 'منصة إدارة الحلقات',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * 0.64,
                        ),
                        child: const RaqimCoverHello(
                          title: 'أهلًا بك في رقيم',
                          highlight: 'رقيم',
                          subtitle:
                              'كل ما تحتاجه حلقتك: الحضور، التسميع، النقاط، '
                              'والقرآن — في مكان واحد هادئ.',
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.waveHi,
          width: 158,
          left: 2,
          bottom: 38,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم ترحب',
        ),
      ],
    );
  }
}

/// Prototype `.r-chip.line` help trigger in the sheet header
/// («من أين آتي به؟»): white pill, 34 high, line2 border, info icon.
class _HelpChip extends StatelessWidget {
  const _HelpChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(
      16.8,
      side: const BorderSide(color: AppColors.line2, width: 1.5),
    );
    return Material(
      color: AppColors.paper,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 34),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const RaqimIcon(
                  RaqimIcons.info,
                  size: 15,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'من أين آتي به؟',
                      maxLines: 1,
                      style: RaqimType.styleOf(
                        RaqimType.buttonSm,
                        color: AppColors.textSecondary,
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

/// Prototype `.rule-divider` («أو» between the continue action and the two
/// secondary routes).
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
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
            'أو',
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.textMuted,
            ).copyWith(fontWeight: FontWeight.w700),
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
}

enum _SheetActionTone { ghost, outline }

/// Prototype `.r-btn--sm` secondary actions: `ghost` (teal on white with a
/// `line3` border) and `outline` (greenDeep on white with a `brandBorder`).
class _SheetActionButton extends StatelessWidget {
  const _SheetActionButton({
    super.key,
    required this.label,
    required this.iconName,
    required this.tone,
    required this.onPressed,
  });

  final String label;
  final String iconName;
  final _SheetActionTone tone;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final (fg, border) = switch (tone) {
      _SheetActionTone.ghost => (AppColors.teal, AppColors.line3),
      _SheetActionTone.outline => (AppColors.greenDeep, AppColors.brandBorder),
    };
    final shape = RaqimRadii.squircle(
      22.4,
      side: BorderSide(color: border, width: 2),
    );
    return Opacity(
      opacity: onPressed == null ? 0.42 : 1,
      child: Material(
        color: AppColors.paper,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RaqimIcon(iconName, size: 16, color: fg),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
