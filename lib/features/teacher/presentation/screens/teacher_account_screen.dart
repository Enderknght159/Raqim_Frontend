import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/account_details_card.dart';
import '../../../../shared/account_switcher.dart';
import '../../../../shared/permissions.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_shell.dart';
import '../../../auth/presentation/cubits/auth_cubit.dart';
import '../../../auth/presentation/cubits/auth_state.dart';

class TeacherAccountScreen extends StatefulWidget {
  const TeacherAccountScreen({super.key});

  @override
  State<TeacherAccountScreen> createState() => _TeacherAccountScreenState();
}

class _TeacherAccountScreenState extends State<TeacherAccountScreen> {
  List<AdminTeamRow> _teams = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTeams());
  }

  Future<void> _loadTeams() async {
    final profile = currentProfile(context);
    final canView =
        profile == null ||
        profile.isAdmin ||
        profile.teacherCanView('teams') ||
        profile.canView('teams');
    if (!canView) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final teams = await AdminRepositoryScope.of(context).teams();
      if (!mounted) return;
      setState(() {
        _teams = teams;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AuthState? auth;
    try {
      auth = context.watch<AuthCubit>().state;
    } catch (_) {
      // Standalone widget tests may mount the screen without an AuthCubit.
      auth = null;
    }
    final profile = auth is AuthAuthenticated ? auth.profile : null;
    final permissions = TeamTypePermissions(
      quranTasmi: _teams.any((team) => team.typePermissions.quranTasmi),
      matn: _teams.any((team) => team.typePermissions.matn),
      attendance: _teams.any((team) => team.typePermissions.attendance),
      points: _teams.any((team) => team.typePermissions.points),
    );

    return ResponsivePage(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          _hero(
            initial: (profile?.name.trim().isNotEmpty ?? false)
                ? profile!.name.characters.first
                : '?',
            name: profile?.name ?? 'معلم',
            mosque: profile?.mosqueName ?? '—',
            username: profile?.username ?? '',
            roleName: profile?.role.arabicName ?? 'معلم',
          ),
          const SizedBox(height: 16),
          const SectionHeader(
            iconName: RaqimIcons.idCard,
            color: AppColors.teal,
            title: 'بيانات الحساب',
          ),
          const SizedBox(height: 8),
          const AccountDetailsCard(),
          const SizedBox(height: 16),
          const SectionHeader(
            iconName: RaqimIcons.team,
            color: AppColors.teal,
            title: 'حلقاتي ونوعها',
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_teams.isEmpty)
            AppCard(
              borderColor: AppColors.line2,
              child: Text(
                'لا حلقات مرتبطة بحسابك حاليًا.',
                style: RaqimType.styleOf(
                  RaqimType.body,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            for (final team in _teams) ...[
              _teamCard(team),
              const SizedBox(height: 8),
            ],
          const SizedBox(height: 16),
          const SectionHeader(
            iconName: RaqimIcons.key,
            color: AppColors.teal,
            title: 'مفاتيح الكتابة الأربعة',
          ),
          const SizedBox(height: 8),
          _writeKeys(permissions),
          const SizedBox(height: 16),
          const SectionHeader(
            iconName: RaqimIcons.shield,
            color: AppColors.teal,
            title: 'الحساب',
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            borderColor: AppColors.line2,
            onTap: () => showAccountSwitcher(context),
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
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تبديل الحساب',
                          style: RaqimType.styleOf(
                            RaqimType.title,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'اختر حسابًا محفوظًا أو أضف حسابًا جديدًا دون تسجيل '
                          'الخروج.',
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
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
            iconName: RaqimIcons.logout,
            variant: AppButtonVariant.destructive,
            onPressed: _confirmLogout,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  /// Deep flat identity hero: cta fill, white content, squircle 26.
  Widget _hero({
    required String initial,
    required String name,
    required String mosque,
    required String username,
    required String roleName,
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
            backgroundColor: AppColors.greenTint,
            child: Text(
              initial,
              style: RaqimType.styleOf(RaqimType.h3, color: AppColors.greenDeep),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: RaqimType.styleOf(RaqimType.h2, color: Colors.white),
                ),
                const SizedBox(height: 2),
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
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                if (username.isNotEmpty)
                  Text(
                    '@$username',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: Colors.white,
                    ),
                  ),
                const SizedBox(height: 8),
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: Colors.white,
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

  /// One flat paper row per circle: tinted tile 36 + name + opaque chips.
  Widget _teamCard(AdminTeamRow team) {
    final typeLabel = team.typeName.isEmpty ? 'نوع غير محدد' : team.typeName;
    return AppCard(
      padding: const EdgeInsets.all(12),
      borderColor: AppColors.line2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconTile(
                iconName: RaqimIcons.team,
                color: AppColors.teal,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  team.name,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AppChip(
                label: typeLabel,
                iconName: RaqimIcons.layers,
                tone: ChipTone.teal,
              ),
              if (team.typePermissions.quranTasmi)
                const AppChip(
                  label: 'تسميع',
                  iconName: RaqimIcons.book,
                  tone: ChipTone.green,
                ),
              if (team.typePermissions.matn)
                const AppChip(
                  label: 'متون',
                  iconName: RaqimIcons.scroll,
                  tone: ChipTone.teal,
                ),
              if (team.typePermissions.attendance)
                const AppChip(
                  label: 'حضور',
                  iconName: RaqimIcons.userCheck,
                  tone: ChipTone.teal,
                ),
              if (team.typePermissions.points)
                const AppChip(
                  label: 'نقاط',
                  iconName: RaqimIcons.star,
                  tone: ChipTone.amber,
                ),
              if (!team.typePermissions.any)
                const AppChip(label: 'قراءة فقط', tone: ChipTone.neutral),
            ],
          ),
        ],
      ),
    );
  }

  /// Read-only 2×2 grid of the four write keys.
  Widget _writeKeys(TeamTypePermissions permissions) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              width: width,
              child: _WriteKeyTile(
                key: const ValueKey('teacher-write-key-quranTasmi'),
                title: 'حفظ وتسميع',
                enabled: permissions.quranTasmi,
              ),
            ),
            SizedBox(
              width: width,
              child: _WriteKeyTile(
                key: const ValueKey('teacher-write-key-matn'),
                title: 'متون',
                enabled: permissions.matn,
              ),
            ),
            SizedBox(
              width: width,
              child: _WriteKeyTile(
                key: const ValueKey('teacher-write-key-attendance'),
                title: 'حضور',
                enabled: permissions.attendance,
              ),
            ),
            SizedBox(
              width: width,
              child: _WriteKeyTile(
                key: const ValueKey('teacher-write-key-points'),
                title: 'نقاط',
                enabled: permissions.points,
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmLogout() async {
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
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final next = await context.read<AuthCubit>().logout();
    if (!mounted) return;
    context.go(next == null ? '/welcome' : '/');
  }
}

/// One read-only write-key tile: greenTint + greenDeep when enabled,
/// soft + ink2 when off. Squircle 16, check-circle glyph.
class _WriteKeyTile extends StatelessWidget {
  const _WriteKeyTile({
    super.key,
    required this.title,
    required this.enabled,
  });

  final String title;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final background = enabled ? AppColors.greenTint : AppColors.soft;
    final textColor = enabled ? AppColors.greenDeep : AppColors.textSecondary;
    final iconColor = enabled ? AppColors.greenDeep : AppColors.textMuted;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(16),
      ),
      child: Row(
        children: [
          RaqimIcon(RaqimIcons.checkCircle, size: 18, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: RaqimType.styleOf(RaqimType.label, color: textColor),
                ),
                const SizedBox(height: 2),
                Text(
                  enabled ? 'مفعّل' : 'متوقف',
                  style: RaqimType.styleOf(RaqimType.caption, color: textColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
