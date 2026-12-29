import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_type.dart';
import 'package:raqim/core/utils/date_time_utils.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/app_chip.dart';
import 'package:raqim/core/widgets/app_loading.dart';
import 'package:raqim/core/widgets/connectivity_banner.dart';
import 'package:raqim/core/widgets/date_grouped_list.dart';
import 'package:raqim/core/widgets/empty_state.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';
import 'package:raqim/core/widgets/raqim_reveal.dart';
import 'package:raqim/core/widgets/status_badge.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';

typedef _StatusStyle = ({
  String label,
  String iconName,
  Color color,
  StatusBadgeTone tone,
});

_StatusStyle _statusStyle(String status) {
  return switch (status) {
    WhatsAppLogEntry.sent => (
      label: 'تم',
      iconName: RaqimIcons.checkCircle,
      color: AppColors.greenDeep,
      tone: StatusBadgeTone.green,
    ),
    WhatsAppLogEntry.skipped => (
      label: 'تخطي',
      iconName: RaqimIcons.clock,
      color: AppColors.rewardText,
      tone: StatusBadgeTone.amber,
    ),
    WhatsAppLogEntry.failed => (
      label: 'فشل',
      iconName: RaqimIcons.error,
      color: AppColors.danger,
      tone: StatusBadgeTone.danger,
    ),
    _ => (
      label: 'أخرى',
      iconName: RaqimIcons.whatsapp,
      color: AppColors.teal,
      tone: StatusBadgeTone.teal,
    ),
  };
}

/// Detail route of the prototype `d9-messages` hub: the final-state send log
/// under the shared 284 deep-green cover, with the status counts, filter
/// chips and day-grouped rows in the sheet.
class WhatsAppLogScreen extends StatefulWidget {
  const WhatsAppLogScreen({super.key});

  @override
  State<WhatsAppLogScreen> createState() => _WhatsAppLogScreenState();
}

class _WhatsAppLogScreenState extends State<WhatsAppLogScreen> {
  late Future<List<WhatsAppLogEntry>> _future = _load();
  String? _filter;

  Future<List<WhatsAppLogEntry>> _load() => WhatsAppStore.instance.loadLog();

  void _reload() => setState(() => _future = _load());

  Future<void> _clear() async {
    final confirmed = await showRaqimDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('مسح السجل'),
        content: const Text('سيُحذف السجل بالكامل.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('مسح'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await WhatsAppStore.instance.clearLog();
    if (!mounted) return;
    _reload();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('تم مسح السجل')));
  }

  /// Shared `d9-messages` cover frame: loading, empty and loaded states all
  /// render inside the same scaffold so the cover never flickers away.
  Widget _frame(List<Widget> slivers) {
    return RaqimCoverScaffold(
      coverHeight: 284,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: 'سجل واتساب',
      subtitle: 'إرسال يدوي عبر wa.me — لا إرسال تلقائي',
      actions: [
        RaqimBarButton(
          iconName: RaqimIcons.clock,
          tooltip: 'الطابور',
          onTap: () => context.push('/admin/whatsapp-queue'),
        ),
        RaqimBarButton(
          iconName: RaqimIcons.trash,
          tooltip: 'مسح السجل',
          onTap: _clear,
        ),
      ],
      cover: const _LogCover(),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        ...slivers,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<WhatsAppLogEntry>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _frame(const [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Center(child: AppLoadingView(compact: true)),
              ),
            ),
          ]);
        }
        final entries = snapshot.data ?? const <WhatsAppLogEntry>[];
        if (entries.isEmpty) {
          return _frame(const [
            SliverToBoxAdapter(
              child: EmptyState(
                title: 'السجل فارغ',
                message: 'ستظهر النتائج بعد الإرسال.',
                iconName: RaqimIcons.receipt,
              ),
            ),
          ]);
        }
        return _frame([
          SliverToBoxAdapter(
            child: _LogBody(
              entries: entries,
              filter: _filter,
              onFilter: (value) => setState(() => _filter = value),
            ),
          ),
        ]);
      },
    );
  }
}

/// Cover content for `d9-messages` (shared with the queue/settings detail
/// routes): «مركز الرسائل» title, one meta line and the pointing character
/// (`point` · `bob slow`, 100 px slot reserved on the end edge).
class _LogCover extends StatelessWidget {
  const _LogCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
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
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 100),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    RaqimCoverTitle(text: 'مركز الرسائل', large: true),
                    RaqimCoverSub(
                      text: 'إرسال يدوي عبر wa.me — لا إرسال تلقائي',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.point,
          size: RaqimCoverCharSize.xs,
          width: 100,
          bottom: 32,
          motion: RaqimCharacterMotion.bob,
          slow: true,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

class _LogBody extends StatelessWidget {
  const _LogBody({
    required this.entries,
    required this.filter,
    required this.onFilter,
  });

  final List<WhatsAppLogEntry> entries;
  final String? filter;
  final ValueChanged<String?> onFilter;

  @override
  Widget build(BuildContext context) {
    const statuses = [
      WhatsAppLogEntry.sent,
      WhatsAppLogEntry.skipped,
      WhatsAppLogEntry.failed,
    ];
    final counts = <String, int>{for (final status in statuses) status: 0};
    for (final entry in entries) {
      if (counts.containsKey(entry.status)) {
        counts[entry.status] = counts[entry.status]! + 1;
      }
    }
    final visible = filter == null
        ? entries
        : entries.where((entry) => entry.status == filter).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RaqimReveal(
          index: 0,
          child: Text(
            'سجل الإرسال — الحالات النهائية فقط',
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        RaqimReveal(
          index: 1,
          child: Row(
            children: [
              for (final status in statuses) ...[
                if (status != statuses.first) const SizedBox(width: 8),
                Expanded(
                  child: _CountTile(
                    status: status,
                    count: counts[status] ?? 0,
                    selected: filter == status,
                    onTap: () => onFilter(filter == status ? null : status),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        RaqimReveal(
          index: 2,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _filterChip(label: 'الكل', value: null),
              for (final status in statuses)
                _filterChip(label: _statusStyle(status).label, value: status),
            ],
          ),
        ),
        const SizedBox(height: 4),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'لا نتائج',
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          )
        else
          RaqimReveal(
            index: 3,
            child: DateGroupedList<WhatsAppLogEntry>(
              items: visible,
              dateOf: (entry) => entry.at,
              horizontalPadding: 0,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, entry) => _LogRow(entry: entry),
            ),
          ),
      ],
    );
  }

  Widget _filterChip({required String label, required String? value}) {
    final style = value == null ? null : _statusStyle(value);
    return AppChip(
      label: label,
      iconName: style?.iconName,
      selected: filter == value,
      onTap: () => onFilter(value),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({
    required this.status,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String status;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = _statusStyle(status);
    return AppCard(
      radius: RaqimRadii.r4,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      color: selected ? AppColors.greenTint : AppColors.surfaceCard,
      borderColor: selected ? AppColors.brandBorder : AppColors.line2,
      onTap: onTap,
      child: Row(
        children: [
          RaqimIcon(style.iconName, size: 18, color: style.color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$count',
                  maxLines: 1,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ).copyWith(fontFeatures: RaqimType.tabularFigures),
                ),
                const SizedBox(height: 2),
                Text(
                  style.label,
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
        ],
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry});

  final WhatsAppLogEntry entry;

  String get _last4 {
    final digits = entry.phoneE164.replaceAll(RegExp(r'\D'), '');
    return digits.length <= 4 ? digits : digits.substring(digits.length - 4);
  }

  @override
  Widget build(BuildContext context) {
    final style = _statusStyle(entry.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        radius: RaqimRadii.r5,
        borderColor: AppColors.line2,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            IconTile(
              iconName: style.iconName,
              color: style.color,
              size: 36,
              iconSize: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    entry.name.isEmpty ? 'بدون اسم' : entry.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '…$_last4 · ${formatTime(entry.at)}',
                    maxLines: 1,
                    softWrap: false,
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
              label: style.label,
              color: style.color,
              tone: style.tone,
            ),
          ],
        ),
      ),
    );
  }
}
