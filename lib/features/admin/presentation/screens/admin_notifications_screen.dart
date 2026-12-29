import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/date_grouped_list.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../student/domain/models/student_models.dart';
import '../../../student/domain/transaction_type_style.dart';
import '../../../student/presentation/widgets/transaction_type_badge.dart';
import '../../domain/admin_models.dart';
import '../admin_navigation.dart';
import '../admin_shell.dart';

/// S11 — Admin notifications (prototype `s11-notifs`): mosque-wide writes
/// aggregated per day and per kind («تسجيل حضور لـ فلان و54 آخرين») under the
/// deep-green 286 cover, with kind filter chips and an undo for revertible
/// records.
class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  /// Bumped after every undo or pull-to-refresh so the list refetches.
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

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final profile = adminProfileOf(context);
    final name = profile?.name.trim() ?? '';
    return RaqimCoverScaffold(
      coverHeight: 286,
      backdrop: RaqimBackdropVariant.deep,
      title: 'الإشعارات الإدارية',
      subtitle: 'آخر الكتابات · تجميع يومي',
      // Pushed detail route: keep the prototype floating bar with a back
      // button, the staff bell and the account avatar.
      showBack: true,
      actions: [
        const RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات الإدارية',
        ),
        RaqimBarAvatar(
          label: name.isEmpty ? 'م' : name.substring(0, 1),
          tooltip: 'حسابي',
          onTap: () => context.go('/admin/account'),
        ),
      ],
      cover: const _AdminNotifsCover(),
      onRefresh: _refresh,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: AsyncSection<List<AdminNotification>>(
            cacheKey: 'admin-notifications',
            revision: _revision,
            skeleton: const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: AppLoadingView(compact: true)),
            ),
            errorBuilder: (context, retry) => Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SectionError(
                onRetry: retry,
                message: 'تعذر تحميل الإشعارات',
              ),
            ),
            load: _load,
            builder: (context, items) => _NotificationsBody(
              items: items,
              kindFilter: _kindFilter,
              onFilter: (kind) => setState(() => _kindFilter = kind),
              rowBuilder: _row,
              revealKey: ValueKey('notifs-${_kindFilter ?? 'all'}'),
            ),
          ),
        ),
      ],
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
        radius: RaqimRadii.r5,
        color: AppColors.surfaceCard,
        borderColor: AppColors.borderStructural,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Tooltip(
              message: kind,
              triggerMode: TooltipTriggerMode.longPress,
              child: IconTile(
                icon: icon,
                color: color,
                size: 42,
                iconSize: 20,
                borderRadius: RaqimRadii.r1,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title(n),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatTime(n.when),
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.end,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: AppColors.textMuted,
                    ).copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: RaqimType.tabularFigures,
                    ),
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
            if (n.recordId != null) ...[
              const SizedBox(width: 8),
              _UndoButton(onTap: () => _revert(n)),
            ],
          ],
        ),
      ),
    );
  }

  /// Prototype wording: «تسجيل حضور لـ أحمد و4 آخرين» — the kind, the first
  /// person and how many others share the write on the same day.
  String _title(AdminNotification n) {
    final kind = _kindLabel(n);
    if (n.extraCount == 0) return '$kind لـ ${n.firstName}';
    return '$kind لـ ${n.firstName} و${n.extraCount} آخرين';
  }

  /// Identity accent per kind; [IconTile] maps each to its opaque tint pair
  /// (greenDeep → greenTint, amber → amberTint/rewardText, teal → tealTint).
  (IconData, Color) _style(String kind) => switch (kind) {
    'Attendance' => (Icons.schedule, AppColors.amber),
    'Memorization' || 'QuranMemorization' => (
      Icons.menu_book,
      AppColors.greenDeep,
    ),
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
    final confirm = await showRaqimDialog<bool>(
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

/// Cover content for `s11-notifs` (286 tall, `deep`, no character): title (h1)
/// and the single grouping/undo meta line.
class _AdminNotifsCover extends StatelessWidget {
  const _AdminNotifsCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            RaqimCoverTitle(
              text: 'آخر ما كُتب اليوم',
              large: true,
              maxLines: 2,
            ),
            RaqimCoverSub(
              text:
                  'كتابات متشابهة في اليوم نفسه تُجمع في إشعار واحد — ويمكن التراجع عن السجلات القابلة للحذف.',
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}

/// Kind filter chips (prototype `pa-chip-row`) + the day-grouped rows or the
/// empty state.
class _NotificationsBody extends StatelessWidget {
  const _NotificationsBody({
    required this.items,
    required this.kindFilter,
    required this.onFilter,
    required this.rowBuilder,
    required this.revealKey,
  });

  final List<AdminNotification> items;
  final String? kindFilter;
  final ValueChanged<String?> onFilter;
  final Widget Function(BuildContext context, AdminNotification item)
  rowBuilder;
  final Key revealKey;

  /// Short prototype chip labels; unknown kinds keep the backend label.
  static String _filterLabel(String kind) => switch (kind) {
    'Attendance' => 'حضور',
    'Memorization' || 'QuranMemorization' => 'حفظ',
    'Transaction' => 'معاملات',
    'Recitation' => 'تلاوة',
    'MatnRecitation' || 'Matn' => 'متون',
    'TajweedRating' => 'تجويد',
    'RecitationTest' => 'اختبار تلاوة',
    'ExamSubmission' || 'Exam' => 'امتحانات',
    'Certificate' || 'QuranCertificate' => 'شهادات',
    'Level' => 'مستويات',
    'Subject' => 'مواد',
    _ => adminNotificationKindLabel(kind),
  };

  @override
  Widget build(BuildContext context) {
    final kinds = items.map((n) => n.kind).toSet().toList();
    final active = kindFilter != null && kinds.contains(kindFilter)
        ? kindFilter
        : null;
    final visible = active == null
        ? items
        : items.where((n) => n.kind == active).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            AppChip(
              label: 'الكل',
              selected: active == null,
              tone: active == null ? ChipTone.teal : ChipTone.neutral,
              onTap: () => onFilter(null),
            ),
            for (final k in kinds)
              AppChip(
                label: _filterLabel(k),
                selected: active == k,
                tone: active == k ? ChipTone.teal : ChipTone.neutral,
                onTap: () => onFilter(k),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          const EmptyState(
            title: 'لا إشعارات — ستظهر الكتابات الأخيرة هنا',
            icon: Icons.notifications_off_outlined,
            message:
                'كلما أضاف المعلمون أو المشرفون سجلات جديدة، تُجمع هنا لتتمكن من متابعةها والتراجع عنها.',
          )
        else
          KeyedSubtree(
            key: revealKey,
            child: Builder(
              builder: (context) {
                var i = 0;
                return DateGroupedList<AdminNotification>(
                  items: visible,
                  dateOf: (n) => n.when,
                  horizontalPadding: 0,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemBuilder: (context, item) {
                    final index = i++;
                    return RaqimReveal(
                      index: index,
                      child: rowBuilder(context, item),
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

/// Ghost undo button (`.r-btn--sm.r-btn--ghost`): paper fill, 2px line3
/// border, teal icon + label «تراجع».
class _UndoButton extends StatelessWidget {
  const _UndoButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(
      RaqimRadii.r2,
      side: const BorderSide(color: AppColors.line3, width: 2),
    );
    return Tooltip(
      message: 'تراجع عن السجل',
      child: Material(
        color: AppColors.paper,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const RaqimIcon(
                    RaqimIcons.undo,
                    size: 16,
                    color: AppColors.teal,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'تراجع',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.buttonSm,
                      color: AppColors.teal,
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
