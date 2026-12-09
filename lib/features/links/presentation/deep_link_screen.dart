import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/raqim_logo.dart';

class DeepLinkScreen extends StatelessWidget {
  const DeepLinkScreen({super.key, required this.token});

  final String token;

  String get maskedToken {
    final value = token.trim();
    if (value.length <= 8) return '•' * value.length;
    return '${value.substring(0, 4)}••••${value.substring(value.length - 4)}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final textTheme = Theme.of(context).textTheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const RaqimLogo(size: 88),
                    const SizedBox(height: 20),
                    Text(
                      'افتح ملخصك في رقيم',
                      textAlign: TextAlign.center,
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'سجّل الدخول لعرض ملخصك، أو تابع إلى الصفحة الرئيسية.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: tokens.textSecondary,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 20),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      color: tokens.surfaceSubtle,
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: tokens.brandTint,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.link,
                              size: 20,
                              color: tokens.brandText,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'رمز الرابط',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: tokens.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    maskedToken,
                                    textAlign: TextAlign.start,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: tokens.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 15,
                          color: tokens.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'لا تظهر أي بيانات قبل تسجيل الدخول.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: tokens.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      label: 'متابعة',
                      icon: Icons.arrow_forward,
                      onPressed: () => context.go('/'),
                    ),
                    const SizedBox(height: 10),
                    AppButton(
                      label: 'تسجيل الدخول',
                      icon: Icons.login,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => context.go('/login'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
