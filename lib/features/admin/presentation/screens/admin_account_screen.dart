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
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/info_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../auth/domain/models/app_role.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../auth/presentation/cubits/auth_cubit.dart';
import '../../../auth/presentation/cubits/auth_state.dart';
import '../../../../shared/account_details_card.dart';
import '../../../../shared/account_switcher.dart';
import '../admin_navigation.dart';

/// Prototype `--green-l` (#E1F5ED): cover avatar fill for non-admin accounts.
const Color _kCoverGreenLight = Color(0xFFE1F5ED);

/// E18 (prototype `s10-account`) — Admin "حسابي": deep cover (240) with the
/// staff identity (avatar, name, username + role chips), then the sheet:
/// meta card, editable name/username + password (mosque admin) + switch
/// account + admin notifications + logout.
///
/// The profile and logout stay available even when the account holds no
/// permissions; only the password tile is restricted to the mosque admin.
class AdminAccountScreen extends StatefulWidget {
  const AdminAccountScreen({super.key});

  @override
  State<AdminAccountScreen> createState() => _AdminAccountScreenState();
}

class _AdminAccountScreenState extends State<AdminAccountScreen> {
  /// Pull-to-refresh re-reads `/me` (silent when offline or without a cubit).
  Future<void> _refresh() async {
    if (!mounted) return;
    try {
      await context.read<AuthCubit>().refreshProfile();
    } catch (_) {
      // Standalone tests mount the screen without an AuthCubit.
    }
  }

  @override
  Widget build(BuildContext context) {
    AuthState? auth;
    try {
      auth = context.watch<AuthCubit>().state;
    } catch (_) {
      auth = null;
    }
    final restoring = auth is AuthRestoring;
    final profile = auth is AuthAuthenticated ? auth.profile : null;
    // Account identity (phone/password) is exclusive to the general supervisor
    // (mosque admin). Everyone else manages student phones through the
    // students module when they hold `students.update`.
    final isGeneralSupervisor = profile?.isAdmin == true;
    final name = profile?.name ?? 'مدير المسجد';
    final trimmedName = name.trim();
    final initial = trimmedName.isEmpty ? '?' : trimmedName.characters.first;
    final roleName = profile?.hasNoAccess == true
        ? 'بدون صلاحيات'
        : profile?.role.arabicName ?? 'أدمن';
    final badges = _accountBadges(profile, roleName);
    final username = profile?.username?.trim() ?? '';
    final mosqueName = profile?.mosqueName?.trim() ?? '';
    final compact = ResponsiveScope.of(context).isCompact;

    return RaqimCoverScaffold(
      coverHeight: 240,
      backdrop: RaqimBackdropVariant.deep,
      title: 'حسابي',
      subtitle: [
        badges.join(' + '),
        if (mosqueName.isNotEmpty) mosqueName,
      ].join(' · '),
      actions: [
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات',
          onTap: () => context.push('/admin/notifications'),
        ),
      ],
      cover: _AccountCover(
        letter: initial,
        name: name,
        username: username,
        badges: badges,
        isAdmin: isGeneralSupervisor,
      ),
      onRefresh: _refresh,
      bottomBar: compact
          ? const AdminDock(selectedPath: '/admin/account')
          : null,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: restoring
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(child: AppLoadingView(compact: true)),
                )
              : _content(
                  context,
                  profile: profile,
                  isGeneralSupervisor: isGeneralSupervisor,
                  badges: badges,
                ),
        ),
      ],
    );
  }

  /// Role chips shown in the cover and the meta card (prototype `me.badges`).
  /// The general supervisor carries the supervisor role too, matching the
  /// prototype's «مدير + مشرف» pair.
  List<String> _accountBadges(UserProfile? profile, String roleName) {
    if (profile == null) return [roleName];
    if (profile.hasNoAccess) return const ['بدون صلاحيات'];
    if (profile.isAdmin) {
      return [profile.role.arabicName, AppRole.supervisor.arabicName];
    }
    return [profile.role.arabicName];
  }

  Widget _content(
    BuildContext context, {
    required UserProfile? profile,
    required bool isGeneralSupervisor,
    required List<String> badges,
  }) {
    const dash = '—';
    final mosque = profile?.mosqueName?.trim() ?? '';
    final mosqueCode = profile?.mosqueCode?.trim() ?? '';
    final username = profile?.username?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (profile?.hasNoAccess == true) ...[
          InfoBanner(
            key: ValueKey('no-access-${profile!.id}'),
            iconName: RaqimIcons.lock,
            color: AppColors.teal,
            message:
                'لا توجد صلاحيات مرتبطة بحسابك حاليًا. '
                'يمكنك تعديل ملفك الشخصي أو تسجيل الخروج.',
          ),
          const SizedBox(height: 10),
        ],
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 2),
          borderColor: AppColors.line2,
          child: Column(
            children: [
              _MetaRow(
                iconName: RaqimIcons.mosque,
                label: 'المسجد',
                value: mosque.isEmpty ? dash : mosque,
              ),
              const _MetaDivider(),
              _MetaRow(
                iconName: RaqimIcons.idCard,
                label: 'رمز المسجد',
                value: mosqueCode.isEmpty ? dash : mosqueCode,
                ltr: true,
              ),
              const _MetaDivider(),
              _MetaRow(
                iconName: RaqimIcons.shieldCheck,
                label: 'الأدوار',
                value: badges.join(' · '),
              ),
              const _MetaDivider(),
              _MetaRow(
                iconName: RaqimIcons.user,
                label: 'اسم المستخدم',
                value: username.isEmpty ? dash : username,
                ltr: true,
              ),
            ],
          ),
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
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          borderColor: AppColors.line2,
          child: Column(
            children: [
              if (isGeneralSupervisor) ...[
                _AccountLinkRow(
                  iconName: RaqimIcons.lock,
                  title: 'تغيير كلمة المرور',
                  onTap: () => _changePassword(context),
                ),
                const _MetaDivider(),
              ],
              _AccountLinkRow(
                iconName: RaqimIcons.switchIcon,
                title: 'تبديل الحساب',
                subtitle:
                    'الحسابات محفوظة على الجهاز مع كاش وقاعدة معزولة لكل حساب',
                onTap: () => _switchAccount(context),
              ),
              const _MetaDivider(),
              _AccountLinkRow(
                iconName: RaqimIcons.bell,
                title: 'الإشعارات الإدارية',
                subtitle: 'آخر الكتابات مع إمكانية التراجع',
                onTap: () => context.push('/admin/notifications'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppButton(
          label: 'خروج',
          variant: AppButtonVariant.dangerOutline,
          iconName: RaqimIcons.logout,
          onPressed: () => _confirmLogout(context),
        ),
        const SizedBox(height: 8),
        const _PermissionsNote(),
        const SizedBox(height: 8),
      ],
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

/// Cover content for `s10-account`: 68 px avatar (sun/ink for the general
/// supervisor, green-l/green-d otherwise), name, LTR username and role chips
/// (first chip is the amber/sun one). No character on this screen.
///
/// The content sits in a non-scrollable [SingleChildScrollView] so tall text
/// scales at 320 px clip instead of overflowing the 240 px cover.
class _AccountCover extends StatelessWidget {
  const _AccountCover({
    required this.letter,
    required this.name,
    required this.username,
    required this.badges,
    required this.isAdmin,
  });

  final String letter;
  final String name;
  final String username;
  final List<String> badges;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final avatarBg = isAdmin ? AppColors.sun : _kCoverGreenLight;
    final avatarFg = isAdmin ? AppColors.textPrimary : AppColors.greenDeep;
    final subColor = Colors.white.withValues(alpha: 0.88);
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 68,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: avatarBg,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.5),
                  width: 3,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  letter,
                  maxLines: 1,
                  style: RaqimType.styleOf(
                    RaqimType.h1,
                    color: avatarFg,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RaqimCoverTitle(text: name, maxLines: 2),
                  if (username.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      username,
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: subColor,
                      ).copyWith(fontWeight: FontWeight.w500),
                    ),
                  ],
                  if (badges.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var i = 0; i < badges.length; i++)
                            if (i == 0)
                              RaqimCoverBadge(label: badges[i], amber: true)
                            else
                              RaqimCoverChip(label: badges[i]),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One `.meta-row` of the identity card: 32 px soft icon tile, label and a
/// bold value capped at 62% of the row width (LTR for usernames/codes).
class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.iconName,
    required this.label,
    required this.value,
    this.ltr = false,
  });

  final String iconName;
  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: AppColors.soft,
                  shape: RaqimRadii.squircle(12),
                ),
                child: RaqimIcon(iconName, size: 16, color: AppColors.teal),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.6,
                ),
                child: Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.left,
                  textDirection: ltr ? TextDirection.ltr : null,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Hairline between rows inside the identity/list cards.
class _MetaDivider extends StatelessWidget {
  const _MetaDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      color: AppColors.line2,
      indent: 0,
      endIndent: 0,
    );
  }
}

/// One `.list-card > .r-row.plain` link: 38 px icon tile, title (+ optional
/// subtitle) and a trailing chevron, with an ink ripple on the paper card.
class _AccountLinkRow extends StatelessWidget {
  const _AccountLinkRow({
    required this.iconName,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final String iconName;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              IconTile(
                iconName: iconName,
                color: AppColors.teal,
                size: 38,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.title,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: AppColors.textSecondary,
                        ).copyWith(fontWeight: FontWeight.w500),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const RaqimIcon(
                RaqimIcons.chevLeft,
                size: 18,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Centered prototype footnote: `صلاحياتك تُشتق من الخادم (sections + capabilities)`.
class _PermissionsNote extends StatelessWidget {
  const _PermissionsNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const RaqimIcon(
          RaqimIcons.shieldCheck,
          size: 12,
          color: AppColors.textMuted,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            'صلاحياتك تُشتق من الخادم (sections + capabilities)',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.textMuted,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
