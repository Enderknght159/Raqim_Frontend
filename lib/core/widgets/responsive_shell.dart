import 'package:flutter/material.dart';

import '../config/app_breakpoints.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/raqim_contrast.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_shadows.dart';
import '../theme/raqim_type.dart';
import 'raqim_icon.dart';
import 'responsive_scope.dart';

/// One navigation destination for [ResponsiveShell].
@immutable
class ResponsiveDestination {
  const ResponsiveDestination({
    required this.icon,
    required this.label,
    required this.path,
    this.selectedIcon,
    this.iconName,
    this.selectedIconName,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final String path;

  /// Optional Raqim identity icon ([RaqimIcons] name). When set it is used
  /// instead of the Material [icon] so restyled screens show the 101-icon set.
  final String? iconName;
  final String? selectedIconName;
}

/// Shared shell: floating pill dock on compact windows, a RTL-aware
/// [NavigationRail] on landscape/tablet/web, and a centred content column
/// capped at [AppBreakpoints.maxContentWidth].
///
/// The rail is the **first child of the row**, so it lands on the right in
/// RTL automatically (never hard-code left/right).
class ResponsiveShell extends StatelessWidget {
  const ResponsiveShell({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.banner,
    this.showNavigation = true,
    this.contentMaxWidth = AppBreakpoints.maxContentWidth,
    this.centerContent = true,
    this.resizeToAvoidBottomInset = true,
  });

  final List<ResponsiveDestination> destinations;
  final int? selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;
  final Widget? banner;
  final bool showNavigation;
  final double contentMaxWidth;
  final bool centerContent;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final data = ResponsiveScope.of(context);
    final tokens = Theme.of(context).extension<AppTokens>() ?? AppTokens.light;
    final theme = Theme.of(context);

    Widget content = body;
    if (banner != null) {
      content = Column(
        children: [
          banner!,
          Expanded(child: content),
        ],
      );
    }

    if (centerContent) {
      content = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: contentMaxWidth),
          child: content,
        ),
      );
    }

    final isRail = !data.isCompact;
    final dense = data.dense;

    final scaffold = Scaffold(
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: isRail
          ? Row(
              children: [
                _rail(context, data, tokens),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: tokens.borderStructural,
                ),
                Expanded(child: content),
              ],
            )
          : content,
      bottomNavigationBar: !isRail && showNavigation
          ? RaqimDock(
              destinations: destinations,
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
            )
          : null,
    );

    // Dense landscape also trims screen-level AppBars.
    if (dense) {
      return Theme(
        data: theme.copyWith(
          appBarTheme: theme.appBarTheme.copyWith(toolbarHeight: 48),
        ),
        child: scaffold,
      );
    }
    return scaffold;
  }

  Widget _rail(BuildContext context, ResponsiveData data, AppTokens tokens) {
    final extended = data.extendedRail;
    final labelType = extended
        ? null
        : data.dense
        ? NavigationRailLabelType.none
        : NavigationRailLabelType.all;

    Widget railIcon(ResponsiveDestination d, {required bool selected}) {
      final name = selected
          ? (d.selectedIconName ?? d.iconName)
          : d.iconName;
      if (name != null) {
        return RaqimIcon(
          name,
          size: 22,
          color: selected ? AppColors.greenDeep : tokens.textSecondary,
        );
      }
      return Icon(
        selected ? (d.selectedIcon ?? d.icon) : d.icon,
        color: selected ? AppColors.greenDeep : tokens.textSecondary,
      );
    }

    return NavigationRail(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      extended: extended,
      minWidth: data.dense ? 64 : 80,
      minExtendedWidth: 220,
      labelType: labelType,
      scrollable: true,
      groupAlignment: -1,
      backgroundColor: tokens.surfacePage,
      useIndicator: true,
      indicatorColor: AppColors.greenTint,
      indicatorShape: RaqimRadii.squircle(RaqimRadii.r1),
      selectedIconTheme: const IconThemeData(color: AppColors.greenDeep, size: 22),
      unselectedIconTheme: IconThemeData(color: tokens.textSecondary, size: 22),
      selectedLabelTextStyle: RaqimType.styleOf(
        RaqimType.label,
        color: AppColors.greenDeep,
      ).copyWith(fontWeight: FontWeight.w800),
      unselectedLabelTextStyle: RaqimType.styleOf(
        RaqimType.label,
        color: tokens.textSecondary,
      ),
      destinations: [
        for (final d in destinations)
          NavigationRailDestination(
            icon: railIcon(d, selected: false),
            selectedIcon: railIcon(d, selected: true),
            label: Text(d.label),
            padding: EdgeInsets.symmetric(vertical: data.dense ? 2 : 4),
          ),
      ],
    );
  }
}

/// Floating identity dock shown on compact windows.
///
/// A paper squircle ([RqDockSizes.radius] = [RaqimRadii.r7] = 39.2, 1.5px
/// line border) carrying the soft [RaqimShadows.dock] light shadow on an outer
/// [DecoratedBox] (never clipped), with the active destination as a filled
/// [AppColors.greenDeep] pill ([RqDockSizes.itemRadius] = [RaqimRadii.r4])
/// carrying a white icon + label (5.09:1) and the [RaqimShadows.dockOn]
/// shadow; inactive destinations show their icon only (tooltip + semantics
/// carry the label) in [AppColors.textSecondary] (7.27:1 on paper).
class RaqimDock extends StatelessWidget {
  const RaqimDock({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<ResponsiveDestination> destinations;
  final int? selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>() ?? AppTokens.light;
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tight = constraints.maxWidth < 360;
          final outer = tight ? 8.0 : 12.0;
          final gap = tight ? 2.0 : 4.0;
          final activePad = tight ? 10.0 : 14.0;
          return Padding(
            padding: EdgeInsets.fromLTRB(outer, 0, outer, 10),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: AppColors.paper,
                shape: RaqimRadii.squircle(
                  RqDockSizes.radius,
                  side: BorderSide(
                    color: tokens.borderStructural,
                    width: 1.5,
                  ),
                ),
                shadows: RaqimShadows.dock,
              ),
              child: Material(
                type: MaterialType.transparency,
                clipBehavior: Clip.antiAlias,
                shape: RaqimRadii.squircle(RqDockSizes.radius),
                child: SizedBox(
                  height: RqDockSizes.height,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < destinations.length; i++) ...[
                          if (i > 0) SizedBox(width: gap),
                          Flexible(
                            flex: i == selectedIndex ? 0 : 1,
                            fit: i == selectedIndex
                                ? FlexFit.loose
                                : FlexFit.tight,
                            child: _DockItem(
                              destination: destinations[i],
                              selected: i == selectedIndex,
                              activePadding: activePad,
                              onTap: () => onDestinationSelected(i),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

abstract final class RqDockSizes {
  static const double height = 64;

  /// Outer dock squircle radius — identity `r7` (39.2: dock/popups).
  static const double radius = RaqimRadii.r7;

  /// Active dock item squircle radius — identity `r4` (28: inner tiles).
  static const double itemRadius = RaqimRadii.r4;
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.destination,
    required this.selected,
    required this.activePadding,
    required this.onTap,
  });

  final ResponsiveDestination destination;
  final bool selected;
  final double activePadding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>() ?? AppTokens.light;
    final label = destination.label;
    final iconName = selected
        ? (destination.selectedIconName ?? destination.iconName)
        : destination.iconName;

    final Widget icon = iconName != null
        ? RaqimIcon(
            iconName,
            size: 22,
            color: selected
                ? RaqimSurface.greenDeep.on
                : tokens.textSecondary,
          )
        : Icon(
            selected
                ? (destination.selectedIcon ?? destination.icon)
                : destination.icon,
            size: 22,
            color: selected
                ? RaqimSurface.greenDeep.on
                : tokens.textSecondary,
          );

    final content = AnimatedContainer(
      duration: RaqimMotion.duration(context, RaqimMotion.t2),
      // Padding cannot overshoot (negative padding asserts), and the prototype
      // animates the dock pill with flex-grow, not an overshoot curve.
      curve: RaqimMotion.out,
      constraints: const BoxConstraints(minHeight: 48),
      padding: EdgeInsets.symmetric(horizontal: selected ? activePadding : 0),
      decoration: ShapeDecoration(
        color: selected ? AppColors.greenDeep : Colors.transparent,
        shape: RaqimRadii.squircle(RqDockSizes.itemRadius),
        shadows: selected ? RaqimShadows.dockOn : const <BoxShadow>[],
      ),
      child: selected
          ? Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      style: RaqimType.styleOf(
                        RaqimType.buttonSm,
                        color: RaqimSurface.greenDeep.on,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                const SizedBox(height: 1),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      style: RaqimType.styleOf(
                        RaqimType.caption,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            customBorder: RaqimRadii.squircle(RqDockSizes.itemRadius),
            child: Center(child: content),
          ),
        ),
      ),
    );
  }
}
