import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_icon.dart';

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
    final hasButtons = barcode != null || message != null;
    if (!hasButtons && more.isEmpty) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surfaceCard,
          border: Border(top: BorderSide(color: AppColors.borderStructural)),
        ),
        child: Padding(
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
                _MoreButton(onTap: () => _openActions(context)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 44px overflow trigger: ink2 glyph on a soft paper squircle.
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(RaqimRadii.sm);
    return Tooltip(
      message: 'المزيد',
      child: Material(
        color: AppColors.soft,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: SelectionActionBar.moreKey,
          onTap: onTap,
          customBorder: shape,
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: RaqimIcon(
                RaqimIcons.more,
                size: 22,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Styled action sheet: tinted icon tile + title (+ optional subtitle) per
/// row, destructive actions grouped and marked with a danger tile.
class _SelectionActionsSheet extends StatelessWidget {
  const _SelectionActionsSheet({required this.actions});

  final List<SelectionAction> actions;

  @override
  Widget build(BuildContext context) {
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.h3,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    key: SelectionActionBar.sheetCloseKey,
                    tooltip: 'إغلاق',
                    icon: const Icon(Icons.close, size: 20),
                    color: AppColors.textSecondary,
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
                const Divider(height: 16, color: AppColors.line2),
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

/// Flat paper row (squircle 16): 40px tinted icon tile, title + subtitle,
/// trailing chevron. No alpha fills.
class _ActionRow extends StatelessWidget {
  const _ActionRow({super.key, required this.action});

  final SelectionAction action;

  @override
  Widget build(BuildContext context) {
    final destructive = action.isDestructive;

    return AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () {
        Navigator.of(context).pop();
        action.onPressed();
      },
      child: Row(
        children: [
          IconTile(
            icon: action.icon,
            color: destructive ? AppColors.danger : AppColors.info,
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
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: destructive
                        ? AppColors.danger
                        : AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                if (action.subtitle != null &&
                    action.subtitle!.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    action.subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          RaqimIcon(
            RaqimIcons.chevLeft,
            size: 18,
            color: destructive ? AppColors.danger : AppColors.textMuted,
          ),
        ],
      ),
    );
  }
}
