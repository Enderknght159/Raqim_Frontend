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

// Motion timings for the dock. The slide (420ms) is the prototype `.dock-item`
// duration (`ui-lab/tajriba.css:297-302`); colour/label/icon windows run inside
// it so the content settles while the pill arrives.
const Duration _kDockSlideDuration = Duration(milliseconds: 420);
const Duration _kDockColorDuration = Duration(milliseconds: 250);
const Duration _kDockLabelDuration = Duration(milliseconds: 400);
const Duration _kDockIconPopDuration = Duration(milliseconds: 300);
const Duration _kDockIconSwitchDuration = Duration(milliseconds: 250);
const Duration _kDockPressDuration = Duration(milliseconds: 320);
const double _kDockIconSize = 22;
const double _kDockIconGap = 2;
const double _kDockPressedScale = 0.93;
const double _kDockIconPopScale = 0.92;
const double _kDockLabelSlide = 4;
const double _kDockInnerPadding = 6;
const double _kDockInnerHeight =
    RqDockSizes.height - _kDockInnerPadding * 2;

/// Stable key for the sliding active pill (tests locate its centre).
const Key _kDockIndicatorKey = ValueKey<String>('raqim-dock-indicator');

Color _dockMix(Color from, Color to, double t) {
  if (t <= 0) return from;
  if (t >= 1) return to;
  return Color.lerp(from, to, t)!;
}

/// Floating identity dock shown on compact windows.
///
/// A paper squircle ([RqDockSizes.radius] = [RaqimRadii.r7] = 39.2, 1.5px
/// line border) carrying the soft [RaqimShadows.dock] light shadow on an outer
/// [DecoratedBox] (never clipped). All destinations occupy equal-width slots
/// with the icon above its label (labels stay visible for every tab, white
/// `buttonSm` w800 on the active tab and secondary `caption` elsewhere).
///
/// A single static-shape [AppColors.greenDeep] pill
/// ([RqDockSizes.itemRadius] = [RaqimRadii.r4]) sits behind the tab content in
/// the active slot. On selection it slides to the new slot over 420ms with a
/// small [RaqimMotion.spring] bounce; its [RaqimShadows.dockOn] shadow only
/// appears once it is at rest (no shadow ever travels). Tab content colour
/// blends over 250ms, the newly selected label fades/slides up 4px over 400ms,
/// its icon pops 0.92→1 over 300ms and identity icons crossfade over 250ms
/// when `selectedIconName` differs from `iconName`. Press scales the tab to
/// 0.93 (320ms spring). Everything respects [RaqimMotion.reduced].
///
/// Because compact root screens each own a dock, the last selected index is
/// remembered per destination set so a freshly mounted dock slides from the
/// previous tab instead of snapping.
class RaqimDock extends StatefulWidget {
  const RaqimDock({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<ResponsiveDestination> destinations;
  final int? selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  /// Last selected index per destination-set key (joined paths).
  static final Map<String, int> _lastSelected = <String, int>{};

  /// Clears the cross-mount selection memory (tests only).
  @visibleForTesting
  static void debugResetSelectionMemory() => _lastSelected.clear();

  @override
  State<RaqimDock> createState() => _RaqimDockState();
}

class _RaqimDockState extends State<RaqimDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int? _fromIndex;
  bool _pendingMorph = false;
  bool _ready = false;

  static String _keyOf(List<ResponsiveDestination> destinations) =>
      destinations.map((d) => d.path).join('|');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _kDockSlideDuration,
      value: 1,
    );
    _prepareSelection(fresh: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    if (!_ready) {
      _ready = true;
      if (reduced || !_pendingMorph) {
        _settle();
      } else {
        _controller.forward(from: 0);
      }
      _pendingMorph = false;
    } else if (reduced) {
      _settle();
      _pendingMorph = false;
    }
  }

  @override
  void didUpdateWidget(covariant RaqimDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sameDestinations =
        _keyOf(oldWidget.destinations) == _keyOf(widget.destinations);
    if (sameDestinations && oldWidget.selectedIndex == widget.selectedIndex) {
      return;
    }
    _prepareSelection(
      fresh: false,
      oldSameDestinations: sameDestinations,
      oldSelectedIndex: oldWidget.selectedIndex,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _prepareSelection({
    required bool fresh,
    bool oldSameDestinations = false,
    int? oldSelectedIndex,
  }) {
    final n = widget.destinations.length;
    final key = _keyOf(widget.destinations);
    final target = widget.selectedIndex;
    final validTarget = n > 0 && target != null && target >= 0 && target < n;
    int? prev;
    if (!fresh && oldSameDestinations) {
      final old = oldSelectedIndex;
      if (n > 0 && old != null && old >= 0 && old < n) prev = old;
    } else {
      final remembered = RaqimDock._lastSelected[key];
      if (n > 0 && remembered != null && remembered >= 0 && remembered < n) {
        prev = remembered;
      }
    }
    final morph = validTarget && prev != null && prev != target;
    _fromIndex = morph ? prev : target;
    if (validTarget) RaqimDock._lastSelected[key] = target;
    _startOrSettle(morph);
  }

  void _startOrSettle(bool morph) {
    if (!_ready) {
      if (morph) {
        _pendingMorph = true;
        _controller.value = 0;
      } else {
        _controller.value = 1;
      }
      return;
    }
    if (morph && !RaqimMotion.reduced(context)) {
      _controller.forward(from: 0);
    } else {
      _settle();
    }
  }

  void _settle() {
    if (_controller.isAnimating) _controller.stop();
    if (_controller.value != 1.0) _controller.value = 1.0;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>() ?? AppTokens.light;
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tight = constraints.maxWidth < 360;
          final outer = tight ? 8.0 : 12.0;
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
                    padding: const EdgeInsets.all(_kDockInnerPadding),
                    child: LayoutBuilder(
                      builder: (context, inner) => AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) => _buildStack(
                          context,
                          inner.maxWidth.isFinite ? inner.maxWidth : 0.0,
                        ),
                      ),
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

  Widget _buildStack(BuildContext context, double innerWidth) {
    final destinations = widget.destinations;
    final n = destinations.length;
    if (n == 0) return const SizedBox.shrink();

    final selected = widget.selectedIndex;
    final newIndex = (selected != null && selected >= 0 && selected < n)
        ? selected
        : null;
    final from = _fromIndex;
    final oldIndex = (from != null && from >= 0 && from < n) ? from : null;

    final reduced = RaqimMotion.reduced(context);
    final rawT = reduced ? 1.0 : _controller.value.clamp(0.0, 1.0);
    final flying = !reduced && _controller.isAnimating;
    final settled = !flying;

    final double position;
    if (newIndex == null || oldIndex == null || oldIndex == newIndex) {
      position = (newIndex ?? oldIndex ?? 0).toDouble();
    } else if (settled) {
      position = newIndex.toDouble();
    } else {
      // Small spring bounce: the pill glides slightly past the target centre
      // before settling back; edge overshoot past ±1 is clipped by the dock
      // Material.
      final eased = RaqimMotion.spring.transform(rawT);
      position = oldIndex + (newIndex - oldIndex) * eased;
    }
    final x = n > 1 ? -1.0 + 2.0 * position / (n - 1) : 0.0;
    final slotWidth = innerWidth / n;

    final slideMs = _kDockSlideDuration.inMilliseconds;
    final colorWindow = rawT * (slideMs / _kDockColorDuration.inMilliseconds);
    final colorT = settled
        ? 1.0
        : Curves.ease.transform(colorWindow.clamp(0.0, 1.0));
    final labelWindow = rawT * (slideMs / _kDockLabelDuration.inMilliseconds);
    final labelT = settled
        ? 1.0
        : RaqimMotion.out.transform(labelWindow.clamp(0.0, 1.0));
    final popWindow = rawT * (slideMs / _kDockIconPopDuration.inMilliseconds);
    final popT = settled
        ? 1.0
        : RaqimMotion.spring.transform(popWindow.clamp(0.0, 1.0));

    final showIndicator = newIndex != null;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (showIndicator)
          Align(
            // Directional alignment: x = -1 is the start edge (right in RTL,
            // left in LTR) so slot 0 is always the first tab.
            alignment: AlignmentDirectional(x, 0),
            child: SizedBox(
              key: _kDockIndicatorKey,
              width: slotWidth,
              height: _kDockInnerHeight,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: AppColors.greenDeep,
                  shape: RaqimRadii.squircle(RqDockSizes.itemRadius),
                  // The pill shadow snaps with selection and never travels:
                  // flat while sliding, dockOn only once settled at rest.
                  shadows: settled
                      ? RaqimShadows.dockOn
                      : const <BoxShadow>[],
                ),
              ),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < n; i++)
              Expanded(
                child: _buildItem(
                  i,
                  newIndex,
                  oldIndex,
                  colorT,
                  labelT,
                  popT,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildItem(
    int index,
    int? newIndex,
    int? oldIndex,
    double colorT,
    double labelT,
    double popT,
  ) {
    final selected = newIndex == index;
    final wasSelected = oldIndex == index;
    final double amount;
    if (selected == wasSelected) {
      amount = selected ? 1.0 : 0.0;
    } else if (selected) {
      amount = colorT;
    } else {
      amount = 1.0 - colorT;
    }
    final entering = selected && !wasSelected;
    final destination = widget.destinations[index];
    return _DockItem(
      key: ValueKey<String>('raqim-dock-item-${destination.path}'),
      destination: destination,
      selected: selected,
      activeAmount: amount.clamp(0.0, 1.0),
      labelProgress: entering ? labelT.clamp(0.0, 1.0) : 1.0,
      iconPop: entering ? popT.clamp(0.0, 1.2) : 1.0,
      onTap: () => widget.onDestinationSelected(index),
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

class _DockItem extends StatefulWidget {
  const _DockItem({
    super.key,
    required this.destination,
    required this.selected,
    required this.activeAmount,
    required this.labelProgress,
    required this.iconPop,
    required this.onTap,
  });

  final ResponsiveDestination destination;
  final bool selected;

  /// 0 = inactive colours, 1 = white content over the greenDeep pill.
  final double activeAmount;

  /// 0..1 entrance progress of the newly selected label (fade + 4px slide).
  final double labelProgress;

  /// 0.92..1 spring entrance scale of the newly selected icon.
  final double iconPop;
  final VoidCallback onTap;

  @override
  State<_DockItem> createState() => _DockItemState();
}

class _DockItemState extends State<_DockItem> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>() ?? AppTokens.light;
    final reduced = RaqimMotion.reduced(context);
    final destination = widget.destination;
    final label = destination.label;
    final selected = widget.selected;
    final amount = widget.activeAmount.clamp(0.0, 1.0);
    final contentColor = _dockMix(
      tokens.textSecondary,
      RaqimSurface.greenDeep.on,
      amount,
    );
    final labelStyle = selected
        ? RaqimType.styleOf(RaqimType.buttonSm, color: contentColor)
        : RaqimType.styleOf(RaqimType.caption, color: contentColor);
    final labelProgress = widget.labelProgress.clamp(0.0, 1.0);
    final labelWidget = Opacity(
      opacity: labelProgress,
      child: Transform.translate(
        offset: Offset(0, _kDockLabelSlide * (1.0 - labelProgress)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: labelStyle,
          ),
        ),
      ),
    );
    final icon = _buildIcon(destination, selected, contentColor, reduced);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Transform.scale(
          key: ValueKey<String>('raqim-dock-icon-${destination.path}'),
          scale:
              _kDockIconPopScale +
              (1.0 - _kDockIconPopScale) * widget.iconPop.clamp(0.0, 1.2),
          child: icon,
        ),
        const SizedBox(height: _kDockIconGap),
        Flexible(child: labelWidget),
      ],
    );
    final scale = (!reduced && _pressed) ? _kDockPressedScale : 1.0;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => _setPressed(true),
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: AnimatedScale(
            key: ValueKey<String>('raqim-dock-press-${destination.path}'),
            scale: scale,
            duration: reduced ? Duration.zero : _kDockPressDuration,
            curve: RaqimMotion.spring,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                customBorder: RaqimRadii.squircle(RqDockSizes.itemRadius),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 2,
                    horizontal: 2,
                  ),
                  child: Center(child: content),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIcon(
    ResponsiveDestination destination,
    bool selected,
    Color color,
    bool reduced,
  ) {
    final name = selected
        ? (destination.selectedIconName ?? destination.iconName)
        : destination.iconName;
    final Widget glyph;
    final String iconKey;
    if (name != null) {
      glyph = RaqimIcon(name, size: _kDockIconSize, color: color);
      iconKey = 'name:$name';
    } else {
      final data = selected
          ? (destination.selectedIcon ?? destination.icon)
          : destination.icon;
      glyph = Icon(data, size: _kDockIconSize, color: color);
      iconKey = 'code:${data.codePoint}';
    }
    // Same icon name (or same Material glyph) updates in place; a different
    // selected glyph crossfades + scales over 250ms (zero under reduced).
    return AnimatedSwitcher(
      duration: reduced ? Duration.zero : _kDockIconSwitchDuration,
      switchInCurve: RaqimMotion.out,
      switchOutCurve: RaqimMotion.out,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.82, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey<String>(iconKey), child: glyph),
    );
  }
}
