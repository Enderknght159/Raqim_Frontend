import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';

/// Cover content top gap below the status bar: `.pa-cover-inner` pads 94px in
/// the prototype, which includes the ~20px faux status bar — the app adds
/// `MediaQuery.padding.top` on top of this.
const double kRaqimCoverTopGap = 74;

/// Cover content wrapper (`.pa-cover-inner`): pads by (18, topInset + 74, 18,
/// 30) and lays [children] out in a top-aligned column.
class RaqimCoverBody extends StatelessWidget {
  const RaqimCoverBody({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.padding,
  });

  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding:
          padding ??
          EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: children,
      ),
    );
  }
}

/// Greeting block (`.cv-hello`): optional kicker row, title with an optional
/// [highlight] substring in [AppColors.sun], and an optional subtitle.
///
/// Title is capped at 3 lines and the meta line at 2 lines, both with
/// ellipsis. [endReserve] keeps the text clear of a start-anchored cover
/// character: pass the character slot width (`charWidth`) when a character
/// sits on the logical end side (physical left in RTL); right-side (`atEnd`)
/// characters need no reserve.
class RaqimCoverHello extends StatelessWidget {
  const RaqimCoverHello({
    super.key,
    required this.title,
    this.highlight,
    this.subtitle,
    this.kicker,
    this.kickerIcon,
    this.endReserve = 0,
  });

  final String title;
  final String? highlight;
  final String? subtitle;
  final String? kicker;
  final String? kickerIcon;

  /// Width reserved on the logical end edge (left in RTL) for a cover
  /// character lane. Defaults to 0 (no reserve).
  final double endReserve;

  @override
  Widget build(BuildContext context) {
    final kickerColor = Colors.white.withValues(alpha: 0.82);
    final kickerStyle = RaqimType.styleOf(RaqimType.label, color: kickerColor);
    final titleStyle = RaqimType.styleOf(
      RaqimType.h1,
      color: Colors.white,
    ).copyWith(fontWeight: FontWeight.w800);
    final subtitleStyle = RaqimType.styleOf(
      RaqimType.bodySm,
      color: Colors.white.withValues(alpha: 0.88),
    ).copyWith(fontWeight: FontWeight.w500);

    final hl = highlight ?? '';
    final start = hl.isEmpty ? -1 : title.indexOf(hl);
    final Widget titleWidget = start < 0
        ? Text(
            title,
            style: titleStyle,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          )
        : Text.rich(
            TextSpan(
              style: titleStyle,
              children: [
                if (start > 0) TextSpan(text: title.substring(0, start)),
                TextSpan(
                  text: hl,
                  style: titleStyle.copyWith(color: AppColors.sun),
                ),
                if (start + hl.length < title.length)
                  TextSpan(text: title.substring(start + hl.length)),
              ],
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          );

    return Padding(
      padding: EdgeInsetsDirectional.only(end: endReserve),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (kicker != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (kickerIcon != null) ...[
                  RaqimIcon(kickerIcon!, size: 14, color: kickerColor),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    kicker!,
                    style: kickerStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 2),
          titleWidget,
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                subtitle!,
                style: subtitleStyle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Pill badge (`.cv-badge`): 30 high, white 16% fill with a 1.5 white 25%
/// border. [amber] swaps to the sun fill with ink text and no border.
class RaqimCoverBadge extends StatelessWidget {
  const RaqimCoverBadge({
    super.key,
    required this.label,
    this.iconName,
    this.amber = false,
  });

  final String label;
  final String? iconName;
  final bool amber;

  @override
  Widget build(BuildContext context) {
    final fg = amber ? AppColors.textPrimary : Colors.white;
    return Container(
      height: 30,
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 1),
      decoration: ShapeDecoration(
        color: amber ? AppColors.sun : Colors.white.withValues(alpha: 0.16),
        shape: RaqimRadii.squircle(
          RaqimRadii.pill,
          side: amber
              ? BorderSide.none
              : BorderSide(
                  color: Colors.white.withValues(alpha: 0.25),
                  width: 1.5,
                ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconName != null) ...[
            RaqimIcon(iconName!, size: 14, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: fg,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pill chip (`.cv-chip`): 30 high, white 15% fill, no border, 13px icon.
class RaqimCoverChip extends StatelessWidget {
  const RaqimCoverChip({super.key, required this.label, this.iconName});

  final String label;
  final String? iconName;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 1),
      decoration: ShapeDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        shape: RaqimRadii.squircle(RaqimRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconName != null) ...[
            RaqimIcon(iconName!, size: 13, color: Colors.white),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: Colors.white,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// Wrapping row of chips (`.cv-chips`): gap 6, top margin 10.
class RaqimCoverChips extends StatelessWidget {
  const RaqimCoverChips({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(spacing: 6, runSpacing: 6, children: children),
    );
  }
}

/// Cover heading (`.cv-title`): h2 (or h1 when [large]), white, max 3 lines.
class RaqimCoverTitle extends StatelessWidget {
  const RaqimCoverTitle({
    super.key,
    required this.text,
    this.large = false,
    this.maxLines = 3,
  });

  final String text;
  final bool large;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: RaqimType.styleOf(
        large ? RaqimType.h1 : RaqimType.h2,
        color: Colors.white,
      ).copyWith(fontWeight: FontWeight.w800),
    );
  }
}

/// Cover meta line (`.cv-sub`): bodySm w500 white 88%, top margin 3, capped
/// at 2 lines with ellipsis.
class RaqimCoverSub extends StatelessWidget {
  const RaqimCoverSub({
    super.key,
    required this.text,
    this.ltr = false,
    this.maxLines = 2,
  });

  final String text;
  final bool ltr;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text(
        text,
        textDirection: ltr ? TextDirection.ltr : null,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: RaqimType.styleOf(
          RaqimType.bodySm,
          color: Colors.white.withValues(alpha: 0.88),
        ).copyWith(fontWeight: FontWeight.w500),
      ),
    );
  }
}

/// Translucent cover card (`.cv-card`): white 15% fill, 1.5 white 22% border,
/// squircle radius 25.2, padding 11/12.
class RaqimCoverCard extends StatelessWidget {
  const RaqimCoverCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: ShapeDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        shape: RaqimRadii.squircle(
          25.2,
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1.5,
          ),
        ),
      ),
      child: child,
    );
  }
}

/// Metric row (`.cv-metrics`): gap 8, top margin 12, at most 68% of the
/// available width. Every child gets an equal flex share.
class RaqimCoverMetrics extends StatelessWidget {
  const RaqimCoverMetrics({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.68),
            child: Row(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: children[i]),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Single translucent metric tile (`.cv-metric`): squircle radius 22.4,
/// padding 8/9/9, LTR tabular value in h3 w800 and a micro label.
/// [amber] fills with sun and switches both texts to ink.
class RaqimCoverMetric extends StatelessWidget {
  const RaqimCoverMetric({
    super.key,
    required this.value,
    required this.label,
    this.amber = false,
  });

  final String value;
  final String label;
  final bool amber;

  @override
  Widget build(BuildContext context) {
    final valueColor = amber ? AppColors.textPrimary : Colors.white;
    final labelColor = amber
        ? AppColors.textPrimary.withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.82);
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 9),
      decoration: ShapeDecoration(
        color: amber ? AppColors.sun : Colors.white.withValues(alpha: 0.16),
        shape: RaqimRadii.squircle(22.4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            style: RaqimType.styleOf(RaqimType.h3, color: valueColor).copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: RaqimType.tabularFigures,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: RaqimType.styleOf(RaqimType.micro, color: labelColor),
          ),
        ],
      ),
    );
  }
}
