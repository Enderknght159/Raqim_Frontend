import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/raqim_grow.dart';

enum ExcelTone { neutral, info, success, warning, danger }

/// Status/state pill: always icon + Arabic label (never colour alone).
class ExcelStatusBadge extends StatelessWidget {
  const ExcelStatusBadge({
    super.key,
    required this.icon,
    required this.label,
    this.tone = ExcelTone.neutral,
  });

  final IconData icon;
  final String label;
  final ExcelTone tone;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final (fg, bg) = switch (tone) {
      ExcelTone.info => (tokens.info, tokens.infoTint),
      ExcelTone.success => (tokens.rewardText, AppColors.amberTint),
      ExcelTone.warning => (tokens.accentMatnText, AppColors.tealTint),
      ExcelTone.danger => (tokens.dangerText, AppColors.dangerTint),
      ExcelTone.neutral => (tokens.textSecondary, tokens.surfaceSubtle),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(RaqimRadii.r1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Inline Arabic error card with an optional retry button.
class ExcelInlineError extends StatelessWidget {
  const ExcelInlineError({
    super.key,
    required this.message,
    this.onRetry,
    this.retryKey,
    this.retryLabel = 'إعادة المحاولة',
  });

  final String message;
  final VoidCallback? onRetry;
  final Key? retryKey;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      borderColor: AppColors.dangerOutlineBorder,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 18, color: tokens.dangerText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.dangerText),
            ),
          ),
          if (onRetry != null)
            TextButton(
              key: retryKey,
              onPressed: onRetry,
              child: Text(retryLabel),
            ),
        ],
      ),
    );
  }
}

/// Small neutral hint used for empty history lists.
class ExcelEmptyHint extends StatelessWidget {
  const ExcelEmptyHint({
    super.key,
    required this.text,
    this.icon = Icons.inbox_outlined,
  });

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: tokens.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Labeled progress line (determinate when [value] is given).
class ExcelProgressLine extends StatelessWidget {
  const ExcelProgressLine({super.key, this.value, this.label});

  final double? value;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final shape = RaqimRadii.squircle(RaqimRadii.pill);
    final bar = Material(
      color: tokens.surfaceSubtle,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: LinearProgressIndicator(
        value: value,
        minHeight: 6,
        color: tokens.brand,
        backgroundColor: tokens.surfaceSubtle,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
          ),
          const SizedBox(height: 6),
        ],
        RaqimGrow(child: bar),
      ],
    );
  }
}

/// Compact number + label tile used for validation/commit summaries.
class ExcelCountCard extends StatelessWidget {
  const ExcelCountCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.tone = ExcelTone.neutral,
    this.valueKey,
  });

  final String label;
  final int value;
  final IconData icon;
  final ExcelTone tone;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final fg = switch (tone) {
      ExcelTone.info => tokens.info,
      ExcelTone.success => tokens.rewardText,
      ExcelTone.warning => tokens.accentMatnText,
      ExcelTone.danger => tokens.dangerText,
      ExcelTone.neutral => tokens.textSecondary,
    };
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$value',
                key: valueKey,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: tokens.textPrimary,
                ),
              ),
              Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Selectable chip-like tile (scope and filter choices).
class ExcelChoiceTile extends StatelessWidget {
  const ExcelChoiceTile({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final enabled = onTap != null;
    return AppCard(
      onTap: onTap,
      color: selected ? tokens.brandTint : null,
      borderColor: selected ? tokens.brand : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            selected
                ? Icons.check_circle
                : (icon ?? Icons.radio_button_unchecked),
            size: 18,
            color: selected
                ? tokens.brandText
                : (enabled ? tokens.textSecondary : tokens.textMuted),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
