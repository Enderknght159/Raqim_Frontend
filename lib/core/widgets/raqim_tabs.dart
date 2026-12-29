import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_contrast.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';

/// One tab of a [RaqimSlidingTabs] strip (prototype `.tabs-slide button`).
@immutable
class RaqimTabSpec {
  const RaqimTabSpec({
    required this.key,
    required this.label,
    this.iconName,
    this.semanticsLabel,
  });

  /// Key placed on the tab's tappable widget so existing tests that tap
  /// `find.byKey(ValueKey('course-tab-exams'))` keep working.
  final Key key;

  /// Visible label (short, one line; shrinks to fit on narrow screens).
  final String label;

  /// Optional Raqim icon name (`RaqimIcons.*`) shown at 15 px before the label.
  final String? iconName;

  /// Optional screen-reader label override (defaults to [label]).
  final String? semanticsLabel;
}

/// Sliding-indicator segmented tab strip matching the prototype
/// `.tabs-slide` / `.ts-ind`:
///
/// - track: `AppColors.soft` squircle [RaqimRadii.r3] (25.2), 4 px padding;
/// - indicator: `AppColors.cta` squircle [RaqimRadii.r2] (22.4) that slides
///   its position over 460 ms on [RaqimMotion.spring] and its width over
///   420 ms on [RaqimMotion.soft] (width only changes when `expanded: false`
///   and tabs differ in length);
/// - tabs: 38 px tall, 2 px gap, `RaqimType.buttonSm` (13 w800) with tabular
///   figures; white on the CTA indicator, `AppColors.textSecondary` otherwise;
///   15 px icon + 5 px gap; labels shrink via `FittedBox(scaleDown)` so 320 px
///   width at textScale 1.3 never overflows;
/// - under [RaqimMotion.reduced] position/width changes are instant
///   (`Duration.zero`), still with no indefinite ticker.
///
/// ```dart
/// RaqimSlidingTabs(
///   semanticsLabel: 'أقسام الدورة',
///   selectedIndex: _tab.index,
///   onChanged: (i) => setState(() => _tab = _CourseTab.values[i]),
///   tabs: const [
///     RaqimTabSpec(key: ValueKey('course-tab-overview'), label: 'نظرة عامة'),
///     RaqimTabSpec(
///       key: ValueKey('course-tab-students'),
///       label: 'الطلاب',
///       iconName: RaqimIcons.users,
///     ),
///   ],
/// )
/// ```
class RaqimSlidingTabs extends StatelessWidget {
  const RaqimSlidingTabs({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onChanged,
    this.expanded = true,
    this.dense = false,
    this.semanticsLabel,
    this.indicatorColor = AppColors.cta,
    this.backgroundColor = AppColors.soft,
    this.gap = 2,
    this.padding = const EdgeInsets.all(4),
  });

  /// Indicator slide duration (prototype `.46s var(--e-spring)`).
  static const Duration indicatorMove = Duration(milliseconds: 460);

  /// Indicator width duration (prototype `.42s var(--e-soft)`).
  static const Duration indicatorWidth = Duration(milliseconds: 420);

  /// Tabs in logical order (first tab at the start edge — right in RTL).
  final List<RaqimTabSpec> tabs;

  /// Index of the selected tab (clamped to `0..tabs.length - 1`).
  final int selectedIndex;

  /// Called with the tapped tab index.
  final ValueChanged<int> onChanged;

  /// When true (default) the strip fills its parent width and every tab gets
  /// an equal share. When false the strip shrink-wraps its tabs (measured
  /// from their labels) and aligns to the start edge; if the intrinsic width
  /// would overflow it falls back to equal shares.
  final bool expanded;

  /// Tighter variant: 34 px tabs and 4 px horizontal label padding.
  final bool dense;

  /// Optional semantics label for the tab list container.
  final String? semanticsLabel;

  /// Indicator fill; defaults to `AppColors.cta` (white label on top).
  final Color indicatorColor;

  /// Track fill; defaults to `AppColors.soft`.
  final Color backgroundColor;

  /// Gap between tabs (prototype 2 px).
  final double gap;

  /// Outer track padding (prototype 4 px).
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (tabs.isEmpty) return const SizedBox.shrink();
    final reduced = RaqimMotion.reduced(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final index = selectedIndex.clamp(0, tabs.length - 1);
    final tabHeight = dense ? 34.0 : 38.0;
    final moveDuration = reduced ? Duration.zero : indicatorMove;
    final widthDuration = reduced ? Duration.zero : indicatorWidth;
    final labelStyle = RaqimType.styleOf(
      RaqimType.buttonSm,
      color: AppColors.textSecondary,
    ).copyWith(fontFeatures: RaqimType.tabularFigures);

    Widget strip = LayoutBuilder(
      builder: (context, constraints) {
        // The LayoutBuilder sits inside the padded track, so its max width is
        // already the inner (content) width.
        final innerMax = constraints.hasBoundedWidth
            ? math.max(0.0, constraints.maxWidth)
            : double.infinity;

        List<double>? measuredWidths;
        if (!expanded && innerMax.isFinite) {
          measuredWidths = <double>[
            for (final tab in tabs) _measureTab(context, tab, labelStyle),
          ];
          final total =
              measuredWidths.fold<double>(0, (sum, w) => sum + w) +
              gap * (tabs.length - 1);
          if (total <= innerMax) {
            // Shrink-wrap: size the stack to the summed intrinsic widths.
            return _buildStack(
              context,
              rtl: rtl,
              index: index,
              tabHeight: tabHeight,
              moveDuration: moveDuration,
              widthDuration: widthDuration,
              widths: measuredWidths,
              totalWidth: total,
            );
          }
        }

        final width = innerMax.isFinite ? innerMax : tabs.length * 96.0;
        final tabWidth = tabs.length == 1
            ? width
            : (width - gap * (tabs.length - 1)) / tabs.length;
        return _buildStack(
          context,
          rtl: rtl,
          index: index,
          tabHeight: tabHeight,
          moveDuration: moveDuration,
          widthDuration: widthDuration,
          widths: List<double>.filled(tabs.length, tabWidth),
          totalWidth: width,
        );
      },
    );

    strip = Container(
      padding: padding,
      decoration: ShapeDecoration(
        color: backgroundColor,
        shape: RaqimRadii.squircle(RaqimRadii.r3),
      ),
      child: strip,
    );

    if (!expanded) {
      strip = Align(
        alignment: AlignmentDirectional.centerStart,
        child: strip,
      );
    }
    final label = semanticsLabel;
    if (label == null) return strip;
    return Semantics(
      label: label,
      container: true,
      explicitChildNodes: true,
      child: strip,
    );
  }

  Widget _buildStack(
    BuildContext context, {
    required bool rtl,
    required int index,
    required double tabHeight,
    required Duration moveDuration,
    required Duration widthDuration,
    required List<double> widths,
    required double totalWidth,
  }) {
    final offsets = <double>[];
    var acc = 0.0;
    for (final width in widths) {
      offsets.add(acc);
      acc += width + gap;
    }
    final indicatorOffset = offsets[index];
    return SizedBox(
      width: totalWidth,
      height: tabHeight,
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: moveDuration,
            curve: RaqimMotion.spring,
            top: 0,
            bottom: 0,
            left: rtl ? null : indicatorOffset,
            right: rtl ? indicatorOffset : null,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: widthDuration,
                curve: RaqimMotion.soft,
                width: widths[index],
                decoration: ShapeDecoration(
                  color: indicatorColor,
                  shape: RaqimRadii.squircle(RaqimRadii.r2),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                SizedBox(
                  width: widths[i],
                  child: _RaqimTabButton(
                    key: tabs[i].key,
                    spec: tabs[i],
                    selected: i == index,
                    height: tabHeight,
                    dense: dense,
                    onTap: () => onChanged(i),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  double _measureTab(BuildContext context, RaqimTabSpec tab, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: tab.label, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final icon = tab.iconName == null ? 0.0 : 15 + 5;
    final horizontal = (dense ? 4.0 : 6.0) * 2;
    return (painter.width + icon + horizontal + 2).ceilToDouble();
  }
}

class _RaqimTabButton extends StatelessWidget {
  const _RaqimTabButton({
    super.key,
    required this.spec,
    required this.selected,
    required this.height,
    required this.dense,
    required this.onTap,
  });

  final RaqimTabSpec spec;
  final bool selected;
  final double height;
  final bool dense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(RaqimRadii.r2);
    final foreground = selected
        ? RaqimSurface.cta.on
        : AppColors.textSecondary;
    final style = RaqimType.styleOf(
      RaqimType.buttonSm,
      color: foreground,
    ).copyWith(fontFeatures: RaqimType.tabularFigures);
    final iconName = spec.iconName;
    return Semantics(
      button: true,
      selected: selected,
      label: spec.semanticsLabel ?? spec.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: SizedBox(
            height: height,
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: dense ? 4 : 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (iconName != null) ...[
                        RaqimIcon(iconName, size: 15, color: foreground),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        spec.label,
                        maxLines: 1,
                        softWrap: false,
                        style: style,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
