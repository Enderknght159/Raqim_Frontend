import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/utils/date_time_utils.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/date_grouped_list.dart';
import 'package:raqim/core/widgets/empty_state.dart';
import 'package:raqim/core/widgets/responsive_page.dart';
import 'package:raqim/core/widgets/status_badge.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_colors.dart';

typedef _StatusStyle = ({String label, IconData icon, Color color});

_StatusStyle _statusStyle(String status, AppTokens tokens) {
  return switch (status) {
    WhatsAppLogEntry.sent => (
      label: 'تم',
      icon: Icons.check_rounded,
      color: WhatsAppColors.dark,
    ),
    WhatsAppLogEntry.skipped => (
      label: 'تخطي',
      icon: Icons.redo_rounded,
      color: tokens.textMuted,
    ),
    WhatsAppLogEntry.failed => (
      label: 'فشل',
      icon: Icons.close_rounded,
      color: tokens.dangerText,
    ),
    _ => (
      label: 'أخرى',
      icon: Icons.circle_outlined,
      color: tokens.textSecondary,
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
    final tokens = Theme.of(context).extension<AppTokens>()!;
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
            style: TextButton.styleFrom(foregroundColor: tokens.dangerText),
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
            icon: const Icon(Icons.pending_actions_outlined),
          ),
          IconButton(
            tooltip: 'مسح السجل',
            onPressed: _clear,
            icon: const Icon(Icons.delete_outline),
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
              icon: Icons.receipt_long_outlined,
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
    final tokens = Theme.of(context).extension<AppTokens>()!;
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
                  _filterChip(context, tokens, label: 'الكل', value: null),
                  for (final status in statuses)
                    _filterChip(
                      context,
                      tokens,
                      label: _statusStyle(status, tokens).label,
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
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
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

  Widget _filterChip(
    BuildContext context,
    AppTokens tokens, {
    required String label,
    required String? value,
  }) {
    final style = value == null ? null : _statusStyle(value, tokens);
    return ChoiceChip(
      label: Text(label),
      selected: filter == value,
      showCheckmark: false,
      avatar: style == null
          ? null
          : Icon(style.icon, size: 15, color: style.color),
      onSelected: (_) => onFilter(value),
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
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final style = _statusStyle(status, tokens);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      color: selected ? style.color.withValues(alpha: 0.06) : null,
      borderColor: selected ? style.color.withValues(alpha: 0.5) : null,
      onTap: onTap,
      child: Row(
        children: [
          Icon(style.icon, size: 18, color: style.color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$count',
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  style.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: tokens.textMuted),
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
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final style = _statusStyle(entry.status, tokens);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: style.color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(style.icon, size: 18, color: style.color),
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
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '…$_last4 · ${formatTime(entry.at)}',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(label: style.label, color: style.color),
          ],
        ),
      ),
    );
  }
}
