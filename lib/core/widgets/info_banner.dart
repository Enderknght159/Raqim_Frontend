import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';

/// Dismissible, tinted inline notification banner (non-blocking).
/// Used for gentle reminders (e.g. default-password warning).
/// Flat tint (no alpha, no border, no shadow) with dark-hue icon, ink
/// message, identity squircle radius [RaqimRadii.r3] (25.2).
///
/// The default [margin] keeps 8px below the banner as well as above it so
/// stacked banners never stick together.
class InfoBanner extends StatefulWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
    this.iconName,
    this.color,
    this.dismissible = true,
    this.margin = const EdgeInsets.fromLTRB(12, 8, 12, 8),
  });

  final String message;
  final IconData icon;
  final String? iconName;
  final Color? color;
  final bool dismissible;
  final EdgeInsetsGeometry margin;

  @override
  State<InfoBanner> createState() => _InfoBannerState();
}

class _InfoBannerState extends State<InfoBanner> {
  bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final (bg, fg) = _pair(widget.color);
    return Container(
      margin: widget.margin,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(RaqimRadii.r3),
      ),
      child: Row(
        children: [
          if (widget.iconName != null)
            RaqimIcon(widget.iconName!, size: 20, color: fg)
          else
            Icon(widget.icon, size: 20, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.message,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: tokens.textPrimary,
              ),
            ),
          ),
          if (widget.dismissible)
            IconButton(
              onPressed: () => setState(() => _dismissed = true),
              visualDensity: VisualDensity.compact,
              tooltip: 'إغلاق',
              icon: Icon(Icons.close, size: 18, color: tokens.textSecondary),
            ),
        ],
      ),
    );
  }

  static (Color bg, Color fg) _pair(Color? color) {
    if (color == null) return (AppColors.tealTint, AppColors.teal);
    if (color == AppColors.danger || color == AppColors.dangerText) {
      return (AppColors.dangerTint, AppColors.danger);
    }
    if (color == AppColors.reward ||
        color == AppColors.amber ||
        color == AppColors.rewardText ||
        color == AppColors.sun) {
      return (AppColors.amberTint, AppColors.rewardText);
    }
    if (color == AppColors.brand ||
        color == AppColors.greenDeep ||
        color == AppColors.greenFab ||
        color == AppColors.brandPressed) {
      return (AppColors.greenTint, AppColors.greenDeep);
    }
    return (AppColors.tealTint, AppColors.teal);
  }
}
