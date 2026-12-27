import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/responsive_grid.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';

/// E14 — Change requests: approve/reject student edit requests.
class AdminChangeRequestsScreen extends StatefulWidget {
  const AdminChangeRequestsScreen({super.key});

  @override
  State<AdminChangeRequestsScreen> createState() =>
      _AdminChangeRequestsScreenState();
}

class _AdminChangeRequestsScreenState extends State<AdminChangeRequestsScreen> {
  /// Bumped after every approve/reject so the list refetches.
  int _revision = 0;

  void _reload() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('طلبات التغيير')),
      body: AsyncSection<List<AdminChangeRequest>>(
        cacheKey: 'admin-change-requests',
        cacheTtl: const Duration(seconds: 15),
        revision: _revision,
        skeleton: const _RequestsSkeleton(),
        errorBuilder: (context, retry) => Padding(
          padding: const EdgeInsets.all(16),
          child: SectionError(
            onRetry: retry,
            message: 'تعذر تحميل طلبات التغيير',
          ),
        ),
        load: () => AdminRepositoryScope.of(context).changeRequests(),
        builder: (context, requests) {
          if (requests.isEmpty) {
            return const EmptyState(
              title: 'لا طلبات',
              icon: Icons.rule_folder_outlined,
              message: 'لا توجد طلبات تعديل حالياً',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ResponsiveGrid(
                minItemWidth: 360,
                maxColumns: 2,
                children: [
                  for (final request in requests)
                    _RequestCard(request: request, onResolved: _reload),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RequestsSkeleton extends StatelessWidget {
  const _RequestsSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionSkeleton(height: 64, lines: 2),
          SizedBox(height: 10),
          SectionSkeleton(height: 64, lines: 2),
        ],
      ),
    );
  }
}

typedef _StatusVisual = ({Color color, StatusBadgeTone tone, String icon});

_StatusVisual _statusVisual(String status) => switch (status) {
  'approved' => (
    color: AppColors.greenDeep,
    tone: StatusBadgeTone.green,
    icon: RaqimIcons.checkCircle,
  ),
  'rejected' => (
    color: AppColors.danger,
    tone: StatusBadgeTone.danger,
    icon: RaqimIcons.close,
  ),
  _ => (
    color: AppColors.amber,
    tone: StatusBadgeTone.amber,
    icon: RaqimIcons.clock,
  ),
};

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.onResolved});

  final AdminChangeRequest request;
  final VoidCallback onResolved;

  @override
  Widget build(BuildContext context) {
    final status = _statusVisual(request.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        radius: 20,
        borderColor: AppColors.line2,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconTile(
                  iconName: status.icon,
                  color: status.color,
                  size: 40,
                  iconSize: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.studentName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: AppColors.textPrimary,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatDate(request.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: AppColors.textSecondary,
                        ).copyWith(fontFeatures: RaqimType.tabularFigures),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(
                  label: _statusLabel(request.status),
                  color: status.color,
                  tone: status.tone,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              request.fieldLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.label,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            _ValueChange(
              from: request.currentValue ?? '—',
              to: request.requestedValue,
            ),
            if (request.status == 'pending') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'اعتماد',
                      iconName: RaqimIcons.check,
                      variant: AppButtonVariant.success,
                      onPressed: () async {
                        await AdminRepositoryScope.of(
                          context,
                        ).resolveChangeRequest(request.id, approve: true);
                        onResolved();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppButton(
                      label: 'رفض',
                      iconName: RaqimIcons.close,
                      variant: AppButtonVariant.dangerOutline,
                      onPressed: () async {
                        await AdminRepositoryScope.of(
                          context,
                        ).resolveChangeRequest(request.id, approve: false);
                        onResolved();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _statusLabel(String status) => switch (status) {
    'approved' => 'مقبول',
    'rejected' => 'مرفوض',
    _ => 'معلّق',
  };
}

/// Old value (danger tint) → requested value (green tint).
class _ValueChange extends StatelessWidget {
  const _ValueChange({required this.from, required this.to});

  final String from;
  final String to;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ValuePill(
            value: from,
            background: AppColors.dangerTint,
            foreground: AppColors.danger,
            strikethrough: true,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: RaqimIcon(
            RaqimIcons.arrowLeft,
            size: 16,
            color: AppColors.textMuted,
          ),
        ),
        Expanded(
          child: _ValuePill(
            value: to,
            background: AppColors.greenTint,
            foreground: AppColors.greenDeep,
          ),
        ),
      ],
    );
  }
}

class _ValuePill extends StatelessWidget {
  const _ValuePill({
    required this.value,
    required this.background,
    required this.foreground,
    this.strikethrough = false,
  });

  final String value;
  final Color background;
  final Color foreground;
  final bool strikethrough;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(12),
      ),
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: RaqimType.styleOf(RaqimType.bodySm, color: foreground).copyWith(
          fontWeight: FontWeight.w700,
          decoration: strikethrough ? TextDecoration.lineThrough : null,
          decorationColor: foreground,
        ),
      ),
    );
  }
}
