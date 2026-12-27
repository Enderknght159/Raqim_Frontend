import 'package:flutter/material.dart';

import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/date_grouped_list.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../student/domain/models/student_models.dart';
import '../../../student/domain/transaction_type_style.dart';
import '../../../student/presentation/widgets/transaction_type_badge.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';

/// Admin notifications: mosque-wide writes aggregated per day and per kind
/// («تسجيل حضور لفلان و54 آخرين») with editable wording (trial-local).
class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  /// Bumped after every undo so the list refetches.
  int _revision = 0;
  String? _kindFilter;

  Future<List<AdminNotification>> _load() async {
    final repo = AdminRepositoryScope.of(context);
    final items = await repo.notifications();
    await repo.markAdminNotifRead();
    return items;
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإشعارات')),
      body: AsyncSection<List<AdminNotification>>(
        cacheKey: 'admin-notifications',
        revision: _revision,
        skeleton: const _NotificationsSkeleton(),
        errorBuilder: (context, retry) => Padding(
          padding: const EdgeInsets.all(16),
          child: SectionError(onRetry: retry, message: 'تعذر تحميل الإشعارات'),
        ),
        load: _load,
        builder: (context, items) {
          if (items.isEmpty) {
            return const EmptyState(
              title: 'لا إشعارات',
              icon: Icons.notifications_off_outlined,
              message: 'ستظهر الكتابات الأخيرة هنا',
            );
          }
          final kinds = items.map((n) => n.kind).toSet().toList();
          final visible = _kindFilter == null
              ? items
              : items.where((n) => n.kind == _kindFilter).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: AppCard(
                  radius: 20,
                  color: AppColors.surfaceCard,
                  borderColor: AppColors.borderStructural,
                  padding: EdgeInsets.zero,
                  child: SizedBox(
                    height: 52,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      children: [
                        AppChip(
                          label: 'الكل',
                          selected: _kindFilter == null,
                          onTap: () => setState(() => _kindFilter = null),
                        ),
                        const SizedBox(width: 8),
                        for (final k in kinds) ...[
                          AppChip(
                            label: adminNotificationKindLabel(k),
                            selected: _kindFilter == k,
                            onTap: () => setState(() => _kindFilter = k),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ResponsivePage(
                  maxWidth: 800,
                  child: DateGroupedList<AdminNotification>(
                    items: visible,
                    dateOf: (n) => n.when,
                    itemBuilder: (context, n) => _row(context, n),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, AdminNotification n) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final tx = n.transactionType;
    final (icon, color) = tx != null ? _txStyle(tx, tokens) : _style(n.kind);
    final kind = _kindLabel(n);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: AppCard(
        radius: 20,
        color: AppColors.surfaceCard,
        borderColor: AppColors.borderStructural,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Tooltip(
              message: kind,
              triggerMode: TooltipTriggerMode.longPress,
              child: IconTile(icon: icon, color: color, size: 36, iconSize: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title(n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatTime(n.when),
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.end,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: AppColors.textSecondary,
                    ).copyWith(fontFeatures: RaqimType.tabularFigures),
                  ),
                  if (tx != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: TransactionTypeBadge(type: tx, compact: true),
                        ),
                        if (n.pointsValue != null) ...[
                          const SizedBox(width: 8),
                          PointsValue(
                            type: tx,
                            value: n.pointsValue!,
                            fontSize: 12,
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (n.recordId != null)
              IconButton(
                tooltip: 'تراجع عن السجل',
                icon: const Icon(Icons.undo, size: 20),
                color: AppColors.danger,
                onPressed: () => _revert(n),
              ),
          ],
        ),
      ),
    );
  }

  /// The kind is already carried by the leading icon (and its tooltip), so the
  /// row itself only names the person and how many others share the write.
  String _title(AdminNotification n) {
    if (n.extraCount == 0) return n.firstName;
    return '${n.firstName} و${n.extraCount} آخرين';
  }

  /// Identity accent per kind; [IconTile] maps each to its opaque tint pair
  /// (greenDeep → greenTint, amber → amberTint/rewardText, teal → tealTint).
  (IconData, Color) _style(String kind) => switch (kind) {
    'Attendance' => (Icons.schedule, AppColors.amber),
    'Memorization' => (Icons.menu_book, AppColors.greenDeep),
    'Transaction' => (Icons.payments_outlined, AppColors.amber),
    _ => (Icons.edit_note, AppColors.teal),
  };

  (IconData, Color) _txStyle(TransactionType type, AppTokens tokens) {
    final style = TransactionTypeStyle.of(type, tokens);
    return (style.icon, style.color);
  }

  /// Prefers the Arabic record-type label sent by the backend.
  String _kindLabel(AdminNotification n) =>
      n.recordTypeLabelAr ?? adminNotificationKindLabel(n.kind);

  /// Reverts the underlying record (not the notification text).
  Future<void> _revert(AdminNotification n) async {
    final kind = _kindLabel(n);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('تراجع عن $kind'),
        content: Text('سيُحذف السجل «${n.firstName}» نهائيًا. متابعة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تراجع'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    final ok = await repo.undoRecord(n.kind, n.recordId!);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(ok ? 'تم التراجع وحُذف السجل' : 'تعذّر التراجع'),
        ),
      );
    _reload();
  }
}

/// Rough shape of the kind chips and the first notification rows.
class _NotificationsSkeleton extends StatelessWidget {
  const _NotificationsSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionSkeleton(height: 40, lines: 1, showCard: false),
          SizedBox(height: 12),
          SectionSkeleton(height: 44, lines: 1),
          SizedBox(height: 8),
          SectionSkeleton(height: 44, lines: 1),
          SizedBox(height: 8),
          SectionSkeleton(height: 44, lines: 1),
        ],
      ),
    );
  }
}
