import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/responsive_grid.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/permissions.dart';
import '../../../excel/domain/excel_access.dart';
import '../../../excel/domain/excel_labels.dart' show excelScreenTitle;

typedef _Tool = ({
  String icon,
  String label,
  String subtitle,
  String path,
  Color color,
});

/// E10 — System tab: tools + admin groups.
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

    final tools = <_Tool>[
      if (canExcel)
        (
          icon: RaqimIcons.table,
          label: excelScreenTitle,
          subtitle: 'استيراد وتصدير الملفات',
          path: '/admin/excel',
          color: AppColors.teal,
        ),
    ];
    final management = <_Tool>[
      if (canTeachers)
        (
          icon: RaqimIcons.teacher,
          label: 'المدرسون',
          subtitle: 'أعضاء هيئة التدريس',
          path: '/admin/teachers',
          color: AppColors.greenDeep,
        ),
      if (canUsers)
        (
          icon: RaqimIcons.shieldCheck,
          label: 'المستخدمون والصلاحيات',
          subtitle: 'الحسابات والأدوار',
          path: '/admin/users',
          color: AppColors.teal,
        ),
      if (canAudit)
        (
          icon: RaqimIcons.bell,
          label: 'الإشعارات',
          subtitle: 'التنبيهات المرسلة',
          path: '/admin/notifications',
          color: AppColors.amber,
        ),
      if (canAudit)
        (
          icon: RaqimIcons.history,
          label: 'التدقيق',
          subtitle: 'سجل العمليات الأخيرة',
          path: '/admin/audit',
          color: AppColors.greenDeep,
        ),
      if (canRequests)
        (
          icon: RaqimIcons.change,
          label: 'طلبات التغيير',
          subtitle: 'مراجعة تعديلات الطلاب',
          path: '/admin/change-requests',
          color: AppColors.amber,
        ),
      if (isAdmin)
        (
          icon: RaqimIcons.sliders,
          label: 'الإعدادات',
          subtitle: 'ضبط النظام وسياساته',
          path: '/admin/settings',
          color: AppColors.teal,
        ),
    ];

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (tools.isNotEmpty) ...[
            const SectionHeader(
              iconName: RaqimIcons.layers,
              title: 'الأدوات',
            ),
            const SizedBox(height: 8),
            ResponsiveGrid(
              minItemWidth: 320,
              maxColumns: 3,
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final tile in tools) _tile(context, tile),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (management.isNotEmpty) ...[
            const SectionHeader(
              iconName: RaqimIcons.shieldCheck,
              title: 'الإدارة',
            ),
            const SizedBox(height: 8),
            ResponsiveGrid(
              minItemWidth: 320,
              maxColumns: 3,
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final tile in management) _tile(context, tile),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, _Tool tile) {
    return AppCard(
      radius: 20,
      borderColor: AppColors.line2,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => context.push(tile.path),
      child: Row(
        children: [
          IconTile(
            iconName: tile.icon,
            color: tile.color,
            size: 40,
            iconSize: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tile.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  tile.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: AppColors.textSecondary,
                  ),
                ),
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
    );
  }
}
