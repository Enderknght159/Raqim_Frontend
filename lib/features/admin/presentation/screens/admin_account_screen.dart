import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/info_banner.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../auth/presentation/cubits/auth_cubit.dart';
import '../../../auth/presentation/cubits/auth_state.dart';
import '../../../../shared/account_details_card.dart';
import '../../../../shared/account_switcher.dart';

/// E18 — Admin "حسابي": profile card + editable name/username + password
/// (mosque admin) + switch account + filled-red logout.
///
/// The profile and logout stay available even when the account holds no
/// permissions; only the password tile is restricted to the mosque admin.
class AdminAccountScreen extends StatefulWidget {
  const AdminAccountScreen({super.key});

  @override
  State<AdminAccountScreen> createState() => _AdminAccountScreenState();
}

class _AdminAccountScreenState extends State<AdminAccountScreen> {
  @override
  Widget build(BuildContext context) {
    AuthState? auth;
    try {
      auth = context.watch<AuthCubit>().state;
    } catch (_) {
      auth = null;
    }
    final profile = auth is AuthAuthenticated ? auth.profile : null;
    // Account identity (phone/password) is exclusive to the general supervisor
    // (mosque admin). Everyone else manages student phones through the
    // students module when they hold `students.update`.
    final isGeneralSupervisor = profile?.isAdmin == true;
    final name = profile?.name ?? 'مدير المسجد';
    final trimmedName = name.trim();
    return Scaffold(
      body: ResponsivePage(
        maxWidth: 720,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (profile?.hasNoAccess == true)
              InfoBanner(
                key: ValueKey('no-access-${profile!.id}'),
                iconName: RaqimIcons.lock,
                color: AppColors.teal,
                message:
                    'لا توجد صلاحيات مرتبطة بحسابك حاليًا. '
                    'يمكنك تعديل ملفك الشخصي أو تسجيل الخروج.',
              ),
            _hero(
              initial: trimmedName.isEmpty ? '?' : trimmedName.characters.first,
              name: name,
              username: profile?.username ?? '',
              roleName: profile?.hasNoAccess == true
                  ? 'بدون صلاحيات'
                  : profile?.role.arabicName ?? 'أدمن',
              mosque: [profile?.mosqueName, profile?.mosqueCode]
                  .whereType<String>()
                  .where((e) => e.isNotEmpty)
                  .join(' · '),
            ),
            const SizedBox(height: 16),
            const SectionHeader(
              iconName: RaqimIcons.idCard,
              color: AppColors.teal,
              title: 'بيانات الحساب',
            ),
            const SizedBox(height: 8),
            AccountDetailsCard(showPhone: isGeneralSupervisor),
            const SizedBox(height: 16),
            const SectionHeader(
              iconName: RaqimIcons.shield,
              color: AppColors.teal,
              title: 'الأمان والحساب',
            ),
            const SizedBox(height: 8),
            if (isGeneralSupervisor) ...[
              _tile(
                RaqimIcons.lock,
                'تغيير كلمة المرور',
                () => _changePassword(context),
              ),
              const SizedBox(height: 8),
            ],
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              borderColor: AppColors.line2,
              onTap: () => _switchAccount(context),
              child: Row(
                children: [
                  const IconTile(
                    iconName: RaqimIcons.switchIcon,
                    color: AppColors.teal,
                    size: 36,
                    iconSize: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        'تبديل الحساب',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.title,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const RaqimIcon(
                    RaqimIcons.chevLeft,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            AppButton(
              label: 'خروج',
              variant: AppButtonVariant.destructive,
              iconName: RaqimIcons.logout,
              onPressed: () => _confirmLogout(context),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  /// Deep flat identity hero: cta fill, white content, squircle 26.
  Widget _hero({
    required String initial,
    required String name,
    required String username,
    required String roleName,
    required String mosque,
  }) {
    return AppCard(
      color: AppColors.cta,
      borderColor: AppColors.cta,
      radius: 26,
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.surfaceCard,
            child: Text(
              initial,
              style: RaqimType.styleOf(RaqimType.h3, color: AppColors.cta),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(RaqimType.h2, color: Colors.white),
                ),
                if (username.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '@$username',
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: Colors.white,
                    ),
                  ),
                ],
                if (mosque.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const RaqimIcon(
                        RaqimIcons.mosque,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          mosque,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: AppColors.surfaceCard,
                    shape: RaqimRadii.squircle(RaqimRadii.pill),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      roleName,
                      style: RaqimType.styleOf(
                        RaqimType.label,
                        color: AppColors.cta,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Confirms before ending the session (admin side).
  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل تريد تسجيل الخروج من حسابك؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final next = await context.read<AuthCubit>().logout();
    if (!context.mounted) return;
    context.go(next == null ? '/welcome' : '/');
  }

  void _switchAccount(BuildContext context) {
    showAccountSwitcher(context);
  }

  Widget _tile(String iconName, String label, VoidCallback onTap) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      borderColor: AppColors.line2,
      onTap: onTap,
      child: Row(
        children: [
          IconTile(
            iconName: iconName,
            color: AppColors.teal,
            size: 36,
            iconSize: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.title,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const RaqimIcon(
            RaqimIcons.chevLeft,
            size: 20,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }

  void _notice(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _changePassword(BuildContext context) {
    final oldPw = TextEditingController();
    final newPw = TextEditingController();
    final confirm = TextEditingController();
    var error = '';
    var busy = false;
    showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 0,
            bottom: 28 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تغيير كلمة المرور',
                style: RaqimType.styleOf(
                  RaqimType.h3,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: oldPw,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'الحالية'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newPw,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'الجديدة'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirm,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'التأكيد',
                  errorText: error.isEmpty ? null : error,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: busy ? 'جارٍ الحفظ…' : 'حفظ',
                loading: busy,
                onPressed: busy
                    ? null
                    : () async {
                        final oldValue = oldPw.text;
                        final newValue = newPw.text;
                        final confirmValue = confirm.text;
                        if (oldValue.isEmpty) {
                          setSheetState(
                            () => error = 'أدخل كلمة المرور الحالية',
                          );
                          return;
                        }
                        if (newValue.length < 6) {
                          setSheetState(
                            () =>
                                error = 'كلمة المرور الجديدة 6 أحرف على الأقل',
                          );
                          return;
                        }
                        if (newValue != confirmValue) {
                          setSheetState(
                            () => error = 'كلمتا المرور غير متطابقتين',
                          );
                          return;
                        }
                        if (newValue == oldValue) {
                          setSheetState(
                            () => error = 'اختر كلمة مرور مختلفة عن الحالية',
                          );
                          return;
                        }
                        setSheetState(() {
                          busy = true;
                          error = '';
                        });
                        try {
                          await context.read<AuthCubit>().changePassword(
                            oldPassword: oldValue,
                            newPassword: newValue,
                            newPasswordConfirmation: confirmValue,
                          );
                          if (!context.mounted) return;
                          Navigator.of(context).pop();
                          _notice(context, 'تم تغيير كلمة المرور');
                        } catch (e) {
                          if (!context.mounted) return;
                          setSheetState(() {
                            busy = false;
                            error = 'تعذّر التغيير: $e';
                          });
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
