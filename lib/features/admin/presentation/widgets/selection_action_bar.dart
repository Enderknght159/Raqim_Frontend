import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/icon_tile.dart';

/// One action of [SelectionActionBar]; the caller owns labels and callbacks.
///
/// [danger] is kept for existing call sites; prefer [destructive].
class SelectionAction {
  const SelectionAction({
    required this.label,
    this.icon = Icons.circle_outlined,
    required this.onPressed,
    this.subtitle,
    this.destructive = false,
    this.danger = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final String? subtitle;
  final bool destructive;

  /// Legacy flag; treated exactly like [destructive].
  final bool danger;

  bool get isDestructive => destructive || danger;
}

/// Bottom bar for multi-select: primary + secondary buttons plus an optional
/// overflow menu. Renders nothing when no action is supplied.
class SelectionActionBar extends StatelessWidget {
  const SelectionActionBar({
    super.key,
    this.barcode,
    this.message,
    this.more = const [],
  });

  final SelectionAction? barcode;
  final SelectionAction? message;
  final List<SelectionAction> more;

  static const moreKey = Key('selection-action-more');
  static const sheetKey = Key('selection-actions-sheet');
  static const sheetCloseKey = Key('selection-actions-close');

  static Key actionKey(int index) => ValueKey('selection-action-$index');

  void _openActions(BuildContext context) {
    showAppSheet<void>(
      context: context,
      maxWidth: 480,
      builder: (context) => _SelectionActionsSheet(actions: more),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final hasButtons = barcode != null || message != null;
    if (!hasButtons && more.isEmpty) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: tokens.surfaceCard,
          border: Border(top: BorderSide(color: tokens.borderStructural)),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
        child: Row(
          children: [
            if (barcode != null)
              Expanded(
                child: AppButton(
                  label: barcode!.label,
                  icon: barcode!.icon,
                  onPressed: barcode!.onPressed,
                ),
              ),
            if (barcode != null && message != null) const SizedBox(width: 8),
            if (message != null)
              Expanded(
                child: AppButton(
                  label: message!.label,
                  icon: message!.icon,
                  variant: AppButtonVariant.secondary,
                  onPressed: message!.onPressed,
                ),
              ),
            if (more.isNotEmpty) ...[
              if (hasButtons) const SizedBox(width: 8),
              SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  key: moreKey,
                  tooltip: 'المزيد',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  icon: Icon(
                    Icons.more_horiz,
                    size: 22,
                    color: tokens.textMuted,
                  ),
                  onPressed: () => _openActions(context),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Styled action sheet: icon tile + title (+ optional subtitle) per row,
/// destructive actions grouped and tinted red.
class _SelectionActionsSheet extends StatelessWidget {
  const _SelectionActionsSheet({required this.actions});

  final List<SelectionAction> actions;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final normal = <MapEntry<int, SelectionAction>>[];
    final destructive = <MapEntry<int, SelectionAction>>[];
    for (var i = 0; i < actions.length; i++) {
      final entry = MapEntry(i, actions[i]);
      (actions[i].isDestructive ? destructive : normal).add(entry);
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
          child: Column(
            key: SelectionActionBar.sheetKey,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'خيارات',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: SelectionActionBar.sheetCloseKey,
                    tooltip: 'إغلاق',
                    icon: const Icon(Icons.close, size: 20),
                    color: tokens.textMuted,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final entry in normal) ...[
                _ActionRow(
                  key: SelectionActionBar.actionKey(entry.key),
                  action: entry.value,
                ),
                const SizedBox(height: 8),
              ],
              if (normal.isNotEmpty && destructive.isNotEmpty)
                Divider(height: 16, color: tokens.borderStructural),
              for (final entry in destructive) ...[
                _ActionRow(
                  key: SelectionActionBar.actionKey(entry.key),
                  action: entry.value,
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({super.key, required this.action});

  final SelectionAction action;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final destructive = action.isDestructive;
    final accent = destructive ? tokens.dangerText : tokens.brand;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(tokens.radiusSmall),
        onTap: () {
          Navigator.of(context).pop();
          action.onPressed();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: destructive
                ? tokens.danger.withValues(alpha: 0.06)
                : tokens.surfaceSubtle,
            borderRadius: BorderRadius.circular(tokens.radiusSmall),
            border: Border.all(
              color: destructive
                  ? tokens.danger.withValues(alpha: 0.25)
                  : tokens.borderStructural,
            ),
          ),
          child: Row(
            children: [
              IconTile(
                icon: action.icon,
                color: accent,
                size: 38,
                iconSize: 19,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: destructive
                            ? tokens.dangerText
                            : tokens.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (action.subtitle != null &&
                        action.subtitle!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        action.subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: destructive
                              ? tokens.dangerText.withValues(alpha: 0.8)
                              : tokens.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
