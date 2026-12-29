import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../domain/admin_models.dart';

/// Compact student row shared by every list that shows a student.
///
/// Visual rhythm (RTL): avatar + name/meta at the start (right), then the
/// barcode/WhatsApp pair at the far end (left). Both actions are 40px targets
/// with subdued colour, barcode slightly stronger than WhatsApp.
///
/// Selection is an overlay on the avatar slot, so entering or leaving it never
/// changes the row height or shifts the list. While [selecting], the action
/// pair keeps its space but fades out.
class AdminStudentTile extends StatelessWidget {
  const AdminStudentTile({
    super.key,
    required this.student,
    this.meta,
    this.metaWidget,
    this.leading,
    this.trailing,
    this.selected,
    this.selecting = false,
    this.onTap,
    this.onLongPress,
    this.onBarcode,
    this.onWhatsApp,
    this.hasWhatsApp = true,
  });

  final AdminStudentRow student;

  /// Overrides the default barcode + birth-year line (course/session rows).
  final String? meta;

  /// Rich replacement for [meta]: lets a caller draw a compact icon + value
  /// line (e.g. only the active filter's metric) instead of a text sentence.
  final Widget? metaWidget;

  /// Optional start slot (rank medal, attendance dot…), placed before the
  /// avatar.
  final Widget? leading;

  /// Optional end slot shown before the action pair.
  final Widget? trailing;

  final bool? selected;
  final bool selecting;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onBarcode;
  final VoidCallback? onWhatsApp;

  /// Hide the WhatsApp action when the caller knows no eligible number exists.
  final bool hasWhatsApp;

  static Key barcodeKey(int id) => ValueKey('student-tile-barcode-$id');
  static Key whatsAppKey(int id) => ValueKey('student-tile-whatsapp-$id');
  static Key checkboxKey(int id) => ValueKey('student-tile-check-$id');

  @override
  Widget build(BuildContext context) {
    final isSelected = selected ?? false;
    // The action follows the row's own code, not the mere presence of a
    // callback: a phone-search fallback row has no barcode to show.
    final hasBarcode = student.hasBarcode && onBarcode != null;
    final hasWhatsAppAction = onWhatsApp != null && hasWhatsApp;
    final hasActions = hasBarcode || hasWhatsAppAction;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        color: isSelected ? AppColors.greenTint : null,
        borderColor: isSelected ? AppColors.brandBorder : null,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            _AvatarSlot(
              student: student,
              selecting: selecting,
              selected: isSelected,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          student.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: AppColors.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (_teamLabel.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: _MiniBadge(
                            label: _teamLabel,
                            color: AppColors.teal,
                            background: AppColors.tealTint,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  metaWidget ?? _MetaLine(student: student, meta: meta),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 6), trailing!],
            if (hasActions) ...[
              const SizedBox(width: 6),
              // Keep the cluster in the tree while selecting so the name
              // column (and every tile below) keeps its exact size.
              IgnorePointer(
                ignoring: selecting,
                child: Opacity(
                  opacity: selecting ? 0 : 1,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasBarcode)
                        _TileAction(
                          key: barcodeKey(student.id),
                          icon: Icons.qr_code_2,
                          color: AppColors.textSecondary,
                          tooltip: 'عرض الباركود',
                          onTap: onBarcode!,
                        ),
                      if (hasWhatsAppAction) ...[
                        const SizedBox(width: 2),
                        _TileAction(
                          key: whatsAppKey(student.id),
                          icon: Icons.chat,
                          color: AppColors.infoLight,
                          tooltip: 'واتساب',
                          onTap: onWhatsApp!,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String get _teamLabel {
    if (student.teamList.isEmpty) return student.teamNames.trim();
    final first = student.teamList.first.trim();
    if (first.isEmpty) return '';
    final extra = student.teamList.length - 1;
    return extra > 0 ? '$first +$extra' : first;
  }
}

/// Avatar at a fixed 40px slot; the selection check overlays it instead of
/// taking its own row/slot, so selection never changes the tile height.
class _AvatarSlot extends StatelessWidget {
  const _AvatarSlot({
    required this.student,
    required this.selecting,
    required this.selected,
  });

  final AdminStudentRow student;
  final bool selecting;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _InitialsAvatar(name: student.name, seed: student.id),
          if (selecting)
            PositionedDirectional(
              start: -3,
              bottom: -3,
              child: Container(
                key: AdminStudentTile.checkboxKey(student.id),
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: selected ? AppColors.greenDeep : AppColors.surfaceCard,
                  shape: RaqimRadii.squircle(
                    RaqimRadii.pill,
                    side: BorderSide(
                      color: selected ? AppColors.greenDeep : AppColors.line3,
                      width: 1.5,
                    ),
                  ),
                ),
                child: selected
                    ? RaqimIcon(
                        RaqimIcons.check,
                        size: 11,
                        color: RaqimSurface.greenDeep.on,
                      )
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// Barcode (with a small icon) then the birth year (calendar icon), at the
/// start of the line. No «رقم»/«ميلاد» words; overridden by [meta] when
/// supplied.
///
/// Counter minima are not shown here; pages/sessions appear only when the row
/// carries them **and** the line has room (>= 220px), so 320px phones keep the
/// same minimal rhythm instead of crowding the barcode.
class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.student, this.meta});

  final AdminStudentRow student;
  final String? meta;

  @override
  Widget build(BuildContext context) {
    final style = RaqimType.styleOf(
      RaqimType.caption,
      color: AppColors.textSecondary,
    );
    if (meta != null) {
      return Text(
        meta!,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    final counters = student.counters;
    final pages = counters?.memorizedPages;
    final sessions = counters?.attendedSessions;
    final hasLeading = student.hasBarcode || student.yearOfBirth != null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final roomForCounters =
            constraints.maxWidth >= 220 && (pages != null || sessions != null);
        final pieces = <Widget>[
          if (student.hasBarcode) ...[
            const Icon(
              Icons.qr_code_2,
              size: 13,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                student.barcode,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: style,
              ),
            ),
          ],
          if (student.yearOfBirth != null) ...[
            if (student.hasBarcode) const SizedBox(width: 8),
            const Icon(
              Icons.cake_outlined,
              size: 13,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 3),
            Text('${student.yearOfBirth}', style: style),
          ],
          if (roomForCounters) ...[
            if (pages != null) ...[
              if (hasLeading) const SizedBox(width: 8),
              _MetricCell(
                icon: Icons.menu_book_outlined,
                value: '$pages',
                background: AppColors.greenTint,
                foreground: AppColors.greenDeep,
              ),
            ],
            if (sessions != null) ...[
              if (hasLeading || pages != null) const SizedBox(width: 6),
              _MetricCell(
                icon: Icons.event_available_outlined,
                value: '$sessions',
                background: AppColors.tealTint,
                foreground: AppColors.teal,
              ),
            ],
          ],
          if (!student.active)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: _MiniBadge(
                label: 'معطّل',
                color: AppColors.danger,
                background: AppColors.dangerTint,
              ),
            ),
        ];
        if (pieces.isEmpty) return const SizedBox.shrink();
        return Row(children: pieces);
      },
    );
  }
}

/// Compact tinted squircle cell for one counter (pages / sessions): dark-hue
/// glyph + tabular value that scales down instead of wrapping.
class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.icon,
    required this.value,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String value;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(RaqimRadii.r1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 3),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: foreground,
                  ).copyWith(fontFeatures: RaqimType.tabularFigures),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 40px squircle avatar: first letter only (privacy), tint pair picked by the
/// student's id so neighbouring rows vary yet stay deterministic.
class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.name, required this.seed});

  final String name;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _pair(seed);
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '؟' : trimmed.characters.first;
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(RaqimRadii.r1),
      ),
      child: Text(
        initial,
        maxLines: 1,
        style: RaqimType.styleOf(
          RaqimType.bodyLg,
          color: fg,
        ).copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }

  static (Color bg, Color fg) _pair(int seed) {
    switch (seed.abs() % 4) {
      case 0:
        return (AppColors.greenTint, AppColors.greenDeep);
      case 1:
        return (AppColors.tealTint, AppColors.teal);
      case 2:
        return (AppColors.amberTint, AppColors.rewardText);
      default:
        return (AppColors.soft, AppColors.textSecondary);
    }
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(RaqimRadii.r1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: RaqimType.styleOf(RaqimType.caption, color: color),
        ),
      ),
    );
  }
}

class _TileAction extends StatelessWidget {
  const _TileAction({
    super.key,
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(child: Icon(icon, size: 19, color: color)),
        ),
      ),
    );
  }
}
