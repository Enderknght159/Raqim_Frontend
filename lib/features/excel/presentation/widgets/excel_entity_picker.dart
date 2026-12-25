import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/excel_labels.dart';
import '../../domain/excel_models.dart';

enum ExcelEntityPickerMode { export, import }

/// Grid of catalog entities as selectable tiles. Entities that do not support
/// the requested operation (e.g. phase-2 keys) are shown disabled with an
/// Arabic note and never call [onSelected].
class ExcelEntityPicker extends StatelessWidget {
  const ExcelEntityPicker({
    super.key,
    required this.entities,
    required this.mode,
    required this.selectedKey,
    required this.onSelected,
    required this.keyPrefix,
  });

  final List<ExcelEntity> entities;
  final ExcelEntityPickerMode mode;
  final String? selectedKey;
  final ValueChanged<ExcelEntity> onSelected;
  final String keyPrefix;

  bool _enabled(ExcelEntity entity) => mode == ExcelEntityPickerMode.export
      ? entity.supportsExport
      : entity.supportsImport;

  @override
  Widget build(BuildContext context) {
    if (entities.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entity in entities)
          _EntityTile(
            key: ValueKey('$keyPrefix-entity-${entity.key}'),
            entity: entity,
            enabled: _enabled(entity),
            selected: entity.key == selectedKey,
            onTap: () => onSelected(entity),
          ),
      ],
    );
  }
}

class _EntityTile extends StatelessWidget {
  const _EntityTile({
    super.key,
    required this.entity,
    required this.enabled,
    required this.selected,
    required this.onTap,
  });

  final ExcelEntity entity;
  final bool enabled;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final IconData icon;
    if (!enabled) {
      icon = Icons.lock_outline;
    } else if (selected) {
      icon = Icons.check_circle;
    } else {
      icon = Icons.table_chart_outlined;
    }
    final iconColor = selected && enabled
        ? tokens.brandText
        : (enabled ? tokens.textSecondary : tokens.textMuted);
    return AppCard(
      onTap: enabled ? onTap : null,
      color: !enabled
          ? tokens.surfaceSubtle
          : (selected ? tokens.brandTint : null),
      borderColor: selected && enabled ? tokens.brand : null,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 250),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entity.labelAr,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: selected && enabled
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: enabled ? tokens.textPrimary : tokens.textMuted,
                    ),
                  ),
                  if (!enabled) ...[
                    const SizedBox(height: 2),
                    Text(
                      excelEntityUnavailableNote(entity),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
