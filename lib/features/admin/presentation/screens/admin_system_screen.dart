import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../shared/permissions.dart';
import '../../../excel/domain/excel_access.dart';
import '../../../excel/domain/excel_labels.dart' show excelScreenTitle;
import '../admin_navigation.dart';

typedef _Tool = ({
  String icon,
  String label,
  String subtitle,
  String path,
  Color? color,
  String? badge,
});

/// E10 — System tab (prototype `s1-system`): green cover with the clipboard
/// character, the staff floating bar (notifications bell + account avatar),
/// and the hub sheet with the الأدوات / الإدارة card grids filtered by the
/// signed-in account's capabilities.
class AdminSystemScreen extends StatelessWidget {
  const AdminSystemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = currentProfile(context);
    // Excel center: admins always; others only with `excelImportExport`.
    // Standalone tests without an AuthCubit (profile == null) stay permissive.
    final canExcel = profile == null || profileCanAccessExcel(profile);
    final canUsers =
        profile == null || hasAnyAbility(context, const ['userManagement']);
    final canAudit =
        profile == null || hasAnyAbility(context, const ['auditView']);
    final canRequests =
        profile == null || hasAnyAbility(context, const ['dataChangeApproval']);
    final canTeachers = canViewModule(context, 'teams');
    final isAdmin = profile == null || profile.isAdmin;
    // Sync/kiosk is an admin tool, or granted through the `kiosk` ability.
    final canSync = profile == null || profile.isAdmin || profile.hasKioskAbility;

    final tools = <_Tool>[
      if (canExcel)
        (
          icon: RaqimIcons.table,
          label: excelScreenTitle,
          subtitle: 'Excel · تصدير كيان أو نسخة شاملة',
          path: '/admin/excel',
          color: AppColors.greenDeep,
          badge: 'xlsx',
        ),
      if (canSync)
        (
          icon: RaqimIcons.syncIcon,
          label: 'المزامنة والكشك',
          subtitle: 'طابور بلا اتصال · وضع الكشك (تجريبي)',
          path: '/admin/sync-kiosk',
          color: AppColors.teal,
          badge: 'تجريبي',
        ),
    ];
    final management = <_Tool>[
      if (canUsers)
        (
          icon: RaqimIcons.users,
          label: 'المستخدمون والصلاحيات',
          subtitle: '7 حزم · 3 مستويات · صلاحيات خاصة',
          path: '/admin/users',
          color: AppColors.teal,
          badge: null,
        ),
      if (canTeachers)
        (
          icon: RaqimIcons.teacher,
          label: 'المدرسون',
          subtitle: 'إسناد الحلقات وصلاحيات التدريس',
          path: '/admin/teachers',
          color: AppColors.greenDeep,
          badge: null,
        ),
      if (canAudit)
        (
          icon: RaqimIcons.audit,
          label: 'سجل التدقيق',
          subtitle: 'كل كتابة: من · ماذا · متى · قبل ← بعد',
          path: '/admin/audit',
          color: null,
          badge: null,
        ),
      if (canRequests)
        (
          icon: RaqimIcons.userCheck,
          label: 'طلبات التغيير',
          subtitle: 'اعتماد أو رفض تعديلات بيانات الطلاب',
          path: '/admin/change-requests',
          color: AppColors.amber,
          badge: null,
        ),
      if (isAdmin)
        (
          icon: RaqimIcons.sliders,
          label: 'الإعدادات',
          subtitle: 'هوية المسجد · السياسة · التصدير · الحذف',
          path: '/admin/settings',
          color: AppColors.teal,
          badge: 'للمدير',
        ),
      if (canAudit)
        (
          icon: RaqimIcons.bell,
          label: 'الإشعارات الإدارية',
          subtitle: 'آخر الكتابات مع إمكانية التراجع',
          path: '/admin/notifications',
          color: AppColors.amber,
          badge: 'جديد',
        ),
    ];

    final rawName = profile?.name.trim() ?? '';
    final avatarLetter = rawName.isEmpty
        ? (isAdmin ? 'ع' : 'س')
        : rawName.characters.first;
    final roleLabel = isAdmin ? 'المدير' : 'المشرفة';
    final compact = ResponsiveScope.of(context).isCompact;

    return RaqimCoverScaffold(
      coverHeight: 260,
      backdrop: RaqimBackdropVariant.green,
      title: 'النظام',
      actions: [
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات الإدارية',
          onTap: () => context.push('/admin/notifications'),
        ),
        RaqimBarAvatar(
          label: avatarLetter,
          tooltip: 'حسابي',
          onTap: () => context.go('/admin/account'),
        ),
      ],
      cover: _SystemCover(roleLabel: roleLabel),
      bottomBar: compact
          ? const AdminDock(selectedPath: '/admin/system')
          : null,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        if (tools.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _HubSection(
              iconName: RaqimIcons.layers,
              title: 'الأدوات',
              note: '${tools.length} أدوات',
              first: true,
            ),
          ),
          _HubGrid(tools: tools, startIndex: 0),
        ],
        if (management.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _HubSection(
              iconName: RaqimIcons.shieldCheck,
              title: 'الإدارة',
              note: isAdmin ? 'كل بطاقات الإدارة' : 'بطاقاتك حسب المنح',
            ),
          ),
          _HubGrid(tools: management, startIndex: tools.length),
        ],
      ],
    );
  }
}

/// Cover content for `s1-system`: kicker, title, role-aware subtitle, the two
/// capability chips and the `clipboard` character.
class _SystemCover extends StatelessWidget {
  const _SystemCover({required this.roleLabel});

  final String roleLabel;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RaqimCoverHello(
                    kicker: 'الأدوات والإدارة',
                    kickerIcon: RaqimIcons.sliders,
                    title: 'النظام',
                    subtitle:
                        'كل أدوات التشغيل والرقابة في مكان واحد — البطاقات '
                        'تُفلتر حسب صلاحيات $roleLabel.',
                  ),
                  const RaqimCoverChips(
                    children: [
                      RaqimCoverChip(
                        iconName: RaqimIcons.shieldCheck,
                        label: 'Deny by default',
                      ),
                      RaqimCoverChip(
                        iconName: RaqimIcons.audit,
                        label: 'كل كتابة مُدقّقة',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.clipboard,
          width: 108,
          bottom: 30,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

/// Prototype `.sect`: 18px green glyph + 15.5 w800 title + optional
/// `.chip-note`, with an 18px top margin (2px for the first section after the
/// grip) and a 10px bottom margin.
class _HubSection extends StatelessWidget {
  const _HubSection({
    required this.iconName,
    required this.title,
    this.note,
    this.first = false,
  });

  final String iconName;
  final String title;
  final String? note;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final noteText = note;
    return Padding(
      padding: EdgeInsets.only(top: first ? 2 : 18, bottom: 10),
      child: Row(
        children: [
          RaqimIcon(iconName, size: 18, color: AppColors.greenDeep),
          const SizedBox(width: 7),
          Flexible(
            flex: 2,
            child: Text(
              title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.button,
                color: AppColors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
            ),
          ),
          if (noteText != null) ...[
            const SizedBox(width: 8),
            Flexible(
              flex: 3,
              child: Text(
                noteText,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.textSecondary,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Lazy 2–3 column `.hub-grid` of [ _HubCard ]s, equal height per row.
class _HubGrid extends StatelessWidget {
  const _HubGrid({required this.tools, required this.startIndex});

  final List<_Tool> tools;
  final int startIndex;

  static const double _spacing = 9;
  static const double _minCardWidth = 128;
  static const int _maxColumns = 3;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final gridWidth = constraints.crossAxisExtent;
        final columns = ((gridWidth + _spacing) / (_minCardWidth + _spacing))
            .floor()
            .clamp(1, _maxColumns)
            .toInt();
        final rows = (tools.length / columns).ceil();
        return SliverList.builder(
          itemCount: rows,
          itemBuilder: (context, rowIndex) {
            final start = rowIndex * columns;
            final end = math.min(start + columns, tools.length);
            return Padding(
              padding: EdgeInsets.only(
                bottom: rowIndex == rows - 1 ? 0 : _spacing,
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = start; i < end; i++) ...[
                      if (i > start) const SizedBox(width: _spacing),
                      Expanded(
                        child: RaqimReveal(
                          index: startIndex + i,
                          child: _HubCard(tool: tools[i]),
                        ),
                      ),
                    ],
                    // Keep the column track width on an incomplete last row.
                    for (var i = end; i < start + columns; i++) ...[
                      const SizedBox(width: _spacing),
                      const Expanded(child: SizedBox.shrink()),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// `.hub-card`: paper card with the tile + chevron top row, title, subtitle
/// and an optional green pill badge pinned to the bottom.
class _HubCard extends StatelessWidget {
  const _HubCard({required this.tool});

  final _Tool tool;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final shape = RaqimRadii.squircle(
      RaqimRadii.xl,
      side: BorderSide(color: tokens.borderStructural, width: 1.5),
    );
    final badge = tool.badge;
    return Material(
      color: tokens.surfaceCard,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(tool.path),
        customBorder: shape,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 148),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconTile(
                      iconName: tool.icon,
                      color: tool.color,
                      size: 42,
                      iconSize: 21,
                      borderRadius: 16,
                    ),
                    const Spacer(),
                    const RaqimIcon(
                      RaqimIcons.chevLeft,
                      size: 17,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  tool.label,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                ),
                const SizedBox(height: 2),
                Text(
                  tool.subtitle,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.micro,
                    color: AppColors.textMuted,
                  ).copyWith(fontWeight: FontWeight.w600, height: 1.55),
                ),
                if (badge != null)
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.bottomStart,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(8, 3, 8, 4),
                          decoration: ShapeDecoration(
                            color: AppColors.greenTint,
                            shape: RaqimRadii.squircle(RaqimRadii.pill),
                          ),
                          child: Text(
                            badge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.micro,
                              color: AppColors.greenDeep,
                            ).copyWith(fontWeight: FontWeight.w800),
                          ),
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
