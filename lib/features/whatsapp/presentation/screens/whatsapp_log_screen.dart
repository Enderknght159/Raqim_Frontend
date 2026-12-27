import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_type.dart';
import 'package:raqim/core/utils/date_time_utils.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/app_chip.dart';
import 'package:raqim/core/widgets/date_grouped_list.dart';
import 'package:raqim/core/widgets/empty_state.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';
import 'package:raqim/core/widgets/responsive_page.dart';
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
    final confirmed = await showDialog<bool>(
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
            style: TextButton.styleFrom(
              foregroundColor: AppColors.danger,
            ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل واتساب'),
        actions: [
          IconButton(
            tooltip: 'الطابور',
            onPressed: () => context.push('/admin/whatsapp-queue'),
            icon: const RaqimIcon(RaqimIcons.clock),
          ),
          IconButton(
            tooltip: 'مسح السجل',
            onPressed: _clear,
            icon: const RaqimIcon(RaqimIcons.trash),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: FutureBuilder<List<WhatsAppLogEntry>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final entries = snapshot.data ?? const <WhatsAppLogEntry>[];
          if (entries.isEmpty) {
            return const EmptyState(
              title: 'السجل فارغ',
              message: 'ستظهر النتائج بعد الإرسال.',
              iconName: RaqimIcons.receipt,
            );
          }
          return _LogBody(
            entries: entries,
            filter: _filter,
            onFilter: (value) => setState(() => _filter = value),
          );
        },
      ),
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
      children: [
        ResponsivePage(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _filterChip(label: 'الكل', value: null),
                  for (final status in statuses)
                    _filterChip(
                      label: _statusStyle(status).label,
                      value: status,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Text(
                    'لا نتائج',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              : ResponsivePage(
                  maxWidth: 1200,
                  child: DateGroupedList<WhatsAppLogEntry>(
                    items: visible,
                    dateOf: (entry) => entry.at,
                    itemBuilder: (context, entry) => _LogRow(entry: entry),
                  ),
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
      radius: RaqimRadii.sm,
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
        radius: RaqimRadii.sm,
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
