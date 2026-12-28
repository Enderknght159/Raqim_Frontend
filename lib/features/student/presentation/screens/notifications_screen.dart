import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/date_grouped_list.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/list_row.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../data/student_repository.dart';
import '../../domain/models/student_models.dart';
import '../../domain/transaction_type_style.dart';
import '../student_shell.dart';
import '../widgets/transaction_type_badge.dart';

/// B8 — Notifications feed (prototype `b8-notifications`): every record added
/// for the student, sorted chronologically (newest first) under a deep-green
/// cover and grouped by day in the sheet.
///
/// The feed is one request; «mark as read» is fired separately after it loads,
/// so the list paints without waiting for that write (and a failed write no
/// longer replaces the whole feed with an error page).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<StudentNotification>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Widget _framed(Widget sheetSliver) {
    return RaqimCoverScaffold(
      coverHeight: 220,
      backdrop: RaqimBackdropVariant.deep,
      title: 'الإشعارات',
      // Pushed detail route: keep an explicit way back like the old AppBar.
      showBack: true,
      cover: const _NotificationsCover(),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        sheetSliver,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<StudentNotification>>(
      future: _future,
      cacheKey: 'student-notifications',
      onRetry: () => setState(() => _future = _load()),
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) => _framed(
        SliverToBoxAdapter(
          child: Padding(padding: const EdgeInsets.all(24), child: child),
        ),
      ),
      builder: (context, items) {
        if (items.isEmpty) {
          return _framed(
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'لا إشعارات بعد',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return _framed(
          SliverToBoxAdapter(
            child: RaqimReveal(
              index: 0,
              child: DateGroupedList<StudentNotification>(
                items: items,
                dateOf: (n) => n.when,
                horizontalPadding: 0,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, n) => _NotificationRow(notification: n),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<List<StudentNotification>> _load() async {
    final repo = StudentRepositoryScope.of(context);
    final items = await repo.notifications();
    unawaited(_markRead(repo));
    return items;
  }

  /// Side effect only: a failure just keeps the badge until the next visit.
  static Future<void> _markRead(StudentRepository repo) async {
    try {
      await repo.markNotifRead();
    } catch (_) {
      // Ignored on purpose.
    }
  }
}

/// Cover content for `b8-notifications`.
class _NotificationsCover extends StatelessWidget {
  const _NotificationsCover();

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
            RaqimCoverBadge(iconName: RaqimIcons.bell, label: 'مركز النشاط'),
            SizedBox(height: 8),
            RaqimCoverTitle(text: 'الإشعارات', large: true, maxLines: 1),
            SizedBox(height: 3),
            RaqimCoverSub(text: 'كل ما جدّ على دوراتك وحلقاتك.', maxLines: 2),
          ],
        ),
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.notification});

  final StudentNotification notification;

  (IconData, Color) _style(AppTokens tokens) {
    final tx = notification.transactionType;
    if (tx != null) {
      final style = TransactionTypeStyle.of(tx, tokens);
      return (style.icon, style.color);
    }
    return switch (notification.kind) {
      NotificationKind.attendance => (Icons.schedule, tokens.infoLight),
      NotificationKind.memorization => (Icons.menu_book, tokens.brand),
      NotificationKind.transaction => (Icons.payments_outlined, tokens.reward),
      NotificationKind.exam => (
        Icons.assignment_turned_in_outlined,
        tokens.accentMatn,
      ),
      NotificationKind.certificate => (Icons.school_outlined, tokens.reward),
      NotificationKind.matn => (Icons.menu_book, tokens.accentMatn),
      NotificationKind.team => (Icons.groups_outlined, tokens.infoLight),
      NotificationKind.notice => (Icons.campaign_outlined, tokens.info),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final (icon, color) = _style(tokens);
    final tx = notification.transactionType;
    final points = notification.pointsValue;
    return ListRow(
      leading: IconTile(
        icon: icon,
        color: color,
        size: 40,
        iconSize: 20,
        borderRadius: 14,
      ),
      title: notification.title,
      subtitle: notification.body,
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatTime(notification.when),
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.textMuted,
            ).copyWith(fontFeatures: RaqimType.tabularFigures),
          ),
          if (tx != null) ...[
            const SizedBox(height: 4),
            TransactionTypeBadge(type: tx, compact: true),
            if (points != null)
              PointsValue(type: tx, value: points, fontSize: 12),
          ],
        ],
      ),
    );
  }
}
