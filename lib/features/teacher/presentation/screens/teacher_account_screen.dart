import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_confetti.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_dock_scope.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/account_details_card.dart';
import '../../../../shared/account_switcher.dart';
import '../../../../shared/mode_switcher.dart';
import '../../../../shared/permissions.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_shell.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../auth/presentation/cubits/auth_cubit.dart';
import '../../../auth/presentation/cubits/auth_state.dart';
import '../teacher_navigation.dart';

/// C4 — حسابي (المعلم), prototype `c4-account`.
///
/// Deep cover (292, no character) with the teacher identity — 68px avatar
/// letter, name and ONE meta line `@username · معلم` — then the rounded
/// sheet: editable account details, the «حلقاتي» card (count badge + team
/// rows), the four write keys derived from the team types, the account rows
/// (switch account + mosque) and the logout button. The teacher dock sits on
/// index 2 (حسابي) on compact windows.
class TeacherAccountScreen extends StatefulWidget {
  const TeacherAccountScreen({super.key});

  @override
  State<TeacherAccountScreen> createState() => _TeacherAccountScreenState();
}

class _TeacherAccountScreenState extends State<TeacherAccountScreen> {
  List<AdminTeamRow> _teams = const [];
  bool _loading = true;

  /// Bumped after a successful profile save so the details card replays its
  /// pop alongside the confetti burst.
  int _savedTick = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTeams());
  }

  Future<void> _loadTeams() async {
    final profile = currentProfile(context);
    final canView = profile == null || profile.teacherCanView('teams');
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

  Future<void> _refresh() => _loadTeams();

  void _onProfileSaved(UserProfile profile) {
    if (!mounted) return;
    setState(() => _savedTick++);
    unawaited(RaqimConfetti.show(context, y: 0.5));
  }

  /// The single prototype frame shared by loading and data states.
  Widget _frame({
    required UserProfile? profile,
    required List<Widget> slivers,
  }) {
    final compact = ResponsiveScope.of(context).isCompact;
    final hostedDock = compact && RaqimDockHost.isHosted(context);
    return RaqimCoverScaffold(
      coverHeight: 292,
      backdrop: RaqimBackdropVariant.deep,
      title: 'حسابي',
      subtitle: 'المعلم',
      actions: [
        const ModeSwitcher(),
        RaqimBarButton(
          iconName: RaqimIcons.calendarCheck,
          tooltip: 'اليوم',
          onTap: () => context.go('/teacher/today'),
        ),
      ],
      cover: _AccountCover(profile: profile),
      onRefresh: _refresh,
      bottomBar: hostedDock
          ? null
          : (compact ? const TeacherDock(selectedIndex: 2) : null),
      reserveDock: hostedDock,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        ...slivers,
      ],
    );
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

    if (_loading) {
      return _frame(
        profile: profile,
        slivers: const [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: AppLoadingView(compact: true)),
            ),
          ),
        ],
      );
    }

    return _frame(
      profile: profile,
      slivers: [
        const SliverToBoxAdapter(
          child: RaqimReveal(
            index: 0,
            child: SectionHeader(
              iconName: RaqimIcons.idCard,
              color: AppColors.teal,
              title: 'بيانات الحساب',
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 1,
            child: RaqimFadePop(
              key: ValueKey('account-saved-$_savedTick'),
              child: AccountDetailsCard(onSaved: _onProfileSaved),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
        SliverToBoxAdapter(child: RaqimReveal(index: 2, child: _teamsCard())),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
        const SliverToBoxAdapter(
          child: RaqimReveal(
            index: 3,
            child: SectionHeader(
              iconName: RaqimIcons.key,
              color: AppColors.teal,
              title: 'مفاتيح الكتابة',
              subtitle: 'مشتقة من نوع الحلقة',
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        SliverToBoxAdapter(
          child: RaqimReveal(index: 4, child: _writeKeysCard(permissions)),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
        const SliverToBoxAdapter(
          child: RaqimReveal(
            index: 5,
            child: SectionHeader(
              iconName: RaqimIcons.shield,
              color: AppColors.teal,
              title: 'الحساب',
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        SliverToBoxAdapter(
          child: RaqimReveal(index: 6, child: _accountCard(profile)),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 7,
            child: AppButton(
              label: 'تسجيل الخروج',
              iconName: RaqimIcons.logout,
              variant: AppButtonVariant.dangerOutline,
              onPressed: _confirmLogout,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
      ],
    );
  }

  /// «حلقاتي» card: tinted team tile, title + derived subtitle, count badge
  /// and one flat row per circle with its student count and write-key chips.
  Widget _teamsCard() {
    final count = _teams.length;
    final types = <String>[];
    for (final team in _teams) {
      final type = team.typeName.trim();
      if (type.isNotEmpty && !types.contains(type)) types.add(type);
    }
    final String subtitle;
    if (count == 0) {
      subtitle = 'لم تُسند إليك حلقات بعد';
    } else {
      final phrase = switch (count) {
        1 => 'معلّم لحلقة واحدة',
        2 => 'معلّم لحلقتين',
        _ when count <= 10 => 'معلّم لـ ${formatNumber(count)} حلقات',
        _ => 'معلّم لـ ${formatNumber(count)} حلقة',
      };
      subtitle = types.length == 1
          ? '$phrase من نوع «${types.single}»'
          : phrase;
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconTile(
                iconName: RaqimIcons.team,
                color: AppColors.greenDeep,
                size: 44,
                iconSize: 22,
                borderRadius: RaqimRadii.r1,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'حلقاتي',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.body,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.caption,
                        color: AppColors.textMuted,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _CountBadge(count: count),
            ],
          ),
          if (_teams.isEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'لا حلقات مرتبطة بحسابك حاليًا.',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            for (var i = 0; i < _teams.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _TeamRow(team: _teams[i]),
            ],
          ],
        ],
      ),
    );
  }

  /// Read-only 2×2 grid of the four write keys + the «لا CRUD» note.
  Widget _writeKeysCard(TeamTypePermissions permissions) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _WriteKeyTile(
                    key: const ValueKey('teacher-write-key-quranTasmi'),
                    title: 'حفظ وتسميع',
                    enabled: permissions.quranTasmi,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _WriteKeyTile(
                    key: const ValueKey('teacher-write-key-matn'),
                    title: 'متون',
                    enabled: permissions.matn,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _WriteKeyTile(
                    key: const ValueKey('teacher-write-key-attendance'),
                    title: 'حضور',
                    enabled: permissions.attendance,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _WriteKeyTile(
                    key: const ValueKey('teacher-write-key-points'),
                    title: 'نقاط',
                    enabled: permissions.points,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _NoCrudBanner(),
        ],
      ),
    );
  }

  /// «الحساب» list card: switch account row + mosque row.
  Widget _accountCard(UserProfile? profile) {
    final mosque = (profile?.mosqueName ?? '').trim();
    final code = (profile?.mosqueCode ?? '').trim();
    final titleStyle = RaqimType.styleOf(
      RaqimType.body,
      color: AppColors.textPrimary,
    ).copyWith(fontWeight: FontWeight.w800);
    final subStyle = RaqimType.styleOf(
      RaqimType.label,
      color: AppColors.textSecondary,
    ).copyWith(fontWeight: FontWeight.w500);

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => showAccountSwitcher(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    const _SoftIconTile(iconName: RaqimIcons.switchIcon),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تبديل الحساب',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: titleStyle,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'معلم آخر أو حساب طالب/إشراف محفوظ على الجهاز',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: subStyle,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    const RaqimIcon(
                      RaqimIcons.chevLeft,
                      size: 18,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1, thickness: 1, color: AppColors.line2),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                const _SoftIconTile(iconName: RaqimIcons.mosque),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mosque.isEmpty ? '—' : mosque,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle,
                      ),
                      if (code.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('رمز ', style: subStyle),
                            Flexible(
                              child: Text(
                                code,
                                textDirection: TextDirection.ltr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: subStyle,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showRaqimDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const RaqimIcon(
          RaqimIcons.logout,
          size: 24,
          color: AppColors.danger,
        ),
        title: const Text('تسجيل الخروج؟'),
        content: const Text('ستعود إلى شاشة الترحيب ويمكنك الدخول بحساب آخر.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('البقاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('تسجيل الخروج'),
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

/// Cover content for `c4-account`: teal avatar letter (68, white 50% ring),
/// name (h2) and ONE meta line `@username · معلم`. No mosque chip and no
/// cover character. On the teacher surface the role label is always the
/// masculine teacher «معلم» for any teacher-capable profile.
class _AccountCover extends StatelessWidget {
  const _AccountCover({required this.profile});

  final UserProfile? profile;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final rawName = profile?.name.trim() ?? '';
    final name = rawName.isEmpty ? 'معلم' : rawName;
    final letter = rawName.isEmpty ? '?' : rawName.characters.first;
    final username = profile?.username?.trim() ?? '';
    final p = profile;
    final roleName = p == null || p.isTeacher || p.supportsTeacherMode
        ? 'معلم'
        : p.role.arabicName;
    final subStyle = RaqimType.styleOf(
      RaqimType.bodySm,
      color: RaqimSurface.green.on,
    ).copyWith(fontWeight: FontWeight.w500);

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
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.teal,
                      shape: BoxShape.circle,
                      border: Border.all(color: RaqimSurface.teal.on, width: 3),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        letter,
                        style: RaqimType.styleOf(
                          RaqimType.h1,
                          color: RaqimSurface.teal.on,
                        ),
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
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            if (username.isNotEmpty) ...[
                              Flexible(
                                child: Text(
                                  '@$username',
                                  textDirection: TextDirection.ltr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: subStyle,
                                ),
                              ),
                              Text(' · ', style: subStyle),
                            ],
                            Flexible(
                              child: Text(
                                roleName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: subStyle,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// `.r-badge.teal`: 24-high teal-tint pill with a bold LTR tabular count.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 24),
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: ShapeDecoration(
        color: AppColors.tealTint,
        shape: RaqimRadii.squircle(RaqimRadii.pill),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          formatNumber(count),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          style: RaqimType.styleOf(RaqimType.label, color: AppColors.teal)
              .copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: RaqimType.tabularFigures,
              ),
        ),
      ),
    );
  }
}

/// One flat `.r-row` team card: green book tile, name, students · type and
/// the per-type write-key chips.
class _TeamRow extends StatelessWidget {
  const _TeamRow({required this.team});

  final AdminTeamRow team;

  @override
  Widget build(BuildContext context) {
    final typeLabel = team.typeName.trim().isEmpty
        ? 'نوع غير محدد'
        : team.typeName.trim();
    final students = team.studentsCount;
    final studentsLabel = students == 1
        ? 'طالب واحد'
        : '${formatNumber(students)} طالبًا';
    final p = team.typePermissions;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      radius: RaqimRadii.r2,
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconTile(
                iconName: RaqimIcons.book,
                color: AppColors.greenDeep,
                size: 38,
                iconSize: 18,
                borderRadius: RaqimRadii.r1,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      team.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.body,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '$studentsLabel · $typeLabel',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.label,
                        color: AppColors.textSecondary,
                      ).copyWith(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (p.quranTasmi)
                const AppChip(
                  label: 'تسميع',
                  iconName: RaqimIcons.book,
                  tone: ChipTone.green,
                ),
              if (p.matn)
                const AppChip(
                  label: 'متون',
                  iconName: RaqimIcons.scroll,
                  tone: ChipTone.teal,
                ),
              if (p.attendance)
                const AppChip(
                  label: 'حضور',
                  iconName: RaqimIcons.userCheck,
                  tone: ChipTone.teal,
                ),
              if (p.points)
                const AppChip(
                  label: 'نقاط',
                  iconName: RaqimIcons.star,
                  tone: ChipTone.amber,
                ),
              if (!p.any)
                const AppChip(label: 'قراءة فقط', tone: ChipTone.neutral),
            ],
          ),
        ],
      ),
    );
  }
}

/// `.r-banner` inside the write-keys card: white icon tile + bold title and
/// the «لا CRUD» explanation on a teal tint.
class _NoCrudBanner extends StatelessWidget {
  const _NoCrudBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: ShapeDecoration(
        color: AppColors.tealTint,
        shape: RaqimRadii.squircle(RaqimRadii.r2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.surfaceCard,
              shape: RaqimRadii.squircle(RaqimRadii.r1),
            ),
            child: const RaqimIcon(
              RaqimIcons.info,
              size: 16,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'لا CRUD على الكيانات',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  'تسجّل السجلات لطلابك فقط؛ لا تنشئ طلابًا أو دورات أو جلسات. '
                  'التلاوة والتجويد واختبار التلاوة قراءة فقط حاليًا.',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `t-soft` 38 squircle tile used by the plain account rows.
class _SoftIconTile extends StatelessWidget {
  const _SoftIconTile({required this.iconName});

  final String iconName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: AppColors.soft,
        shape: RaqimRadii.squircle(RaqimRadii.r1),
      ),
      child: RaqimIcon(iconName, size: 18, color: AppColors.textSecondary),
    );
  }
}

/// One read-only write-key tile (`.key-tile`): green tint + brand check disc
/// when enabled, page tint + muted minus disc when off. Squircle 18.
class _WriteKeyTile extends StatelessWidget {
  const _WriteKeyTile({super.key, required this.title, required this.enabled});

  final String title;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      decoration: ShapeDecoration(
        color: enabled ? AppColors.greenTint : AppColors.surfacePage,
        shape: RaqimRadii.squircle(RaqimRadii.r1),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: enabled ? AppColors.brand : AppColors.surfaceCard,
              shape: const CircleBorder(),
            ),
            child: RaqimIcon(
              enabled ? RaqimIcons.check : RaqimIcons.minus,
              size: 16,
              color: enabled ? RaqimSurface.green.on : AppColors.textMuted,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 1),
                Text(
                  enabled ? 'إضافة وتعديل وحذف' : 'قراءة فقط',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: enabled ? AppColors.greenDeep : AppColors.textMuted,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
