import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../icons/raqim_icons.dart';
import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_shadows.dart';
import '../theme/raqim_type.dart';
import 'raqim_backdrop.dart';
import 'raqim_icon.dart';

/// Prototype-exact screen frame (`docs/COVER_SYSTEM.md` §1, §2, §3.3):
///
/// 1. [RaqimBackdrop] fills the screen behind everything and parallaxes with
///    the scroll offset.
/// 2. A single [CustomScrollView]: the cover ([cover], height [coverHeight])
///    scrolls, lifts and fades out; the sheet (rounded top 39.2, page colour,
///    soft `RaqimShadows.sheet` shadow) overlaps its bottom 24 px and carries
///    the [slivers].
/// 3. A floating app bar overlays the top: transparent over the cover and
///    flipping to solid (280 ms) once the scroll passes `solidAt`; the title
///    fades in with the flip unless [showBack] or [barAlways].
/// 4. [bottomBar] (dock) and [floatingActionButton] enter once on mount and
///    hide while scrolling down (shown again on scroll up or near the end).
///
/// Scroll offsets never call `setState`: only the backdrop, cover wrapper, app
/// bar and dock/FAB hide transforms listen through value notifiers.
class RaqimCoverScaffold extends StatefulWidget {
  const RaqimCoverScaffold({
    super.key,
    this.coverHeight = 260,
    this.backdrop = RaqimBackdropVariant.green,
    this.title = '',
    this.subtitle,
    this.showBack = false,
    this.onBack,
    this.leading,
    this.actions = const <Widget>[],
    this.barAlways = false,
    this.cover = const SizedBox.shrink(),
    this.slivers = const <Widget>[],
    this.noGrip = false,
    this.flush = false,
    this.sheetPadding,
    this.onRefresh,
    this.bottomBar,
    this.reserveDock = false,
    this.floatingActionButton,
    this.background = AppColors.surfacePage,
    this.resizeToAvoidBottomInset = true,
  });

  /// Height of the cover in logical pixels (prototype `--cover-h`). Defaults
  /// to the new-identity 260; each screen passes its own scaled height.
  final double coverHeight;

  /// Backdrop style behind the cover and sheet.
  final RaqimBackdropVariant backdrop;

  /// App bar title (right-aligned, one line, ellipsis).
  final String title;

  /// Optional app bar subtitle under [title].
  final String? subtitle;

  /// Shows the back button and keeps the title visible at all times.
  final bool showBack;

  /// Overrides the back button action (defaults to `Navigator.maybePop`).
  final VoidCallback? onBack;

  /// Leading widget used when [showBack] is false.
  final Widget? leading;

  /// Trailing app bar widgets (e.g. [RaqimBarButton], [RaqimBarPill]).
  final List<Widget> actions;

  /// Keeps the title visible even when the bar is not solid.
  final bool barAlways;

  /// Cover content painted inside the [coverHeight] tall cover.
  final Widget cover;

  /// Sheet content slivers placed after the optional grip.
  final List<Widget> slivers;

  /// Hides the sheet grip when true.
  final bool noGrip;

  /// Uses the flush bottom padding (40) instead of the dock/FAB padding.
  final bool flush;

  /// Overrides the sheet padding verbatim when given.
  final EdgeInsetsGeometry? sheetPadding;

  /// Enables pull-to-refresh when non-null.
  final RefreshCallback? onRefresh;

  /// Dock pinned to the bottom; hides while scrolling down.
  final Widget? bottomBar;

  /// True when a root shell hosts the compact dock as an overlay above this
  /// page (`RaqimDockHost.isHosted`) instead of this scaffold's [bottomBar].
  ///
  /// Keeps the 118 px dock lane in the sheet's bottom padding and, when a
  /// local [bottomBar] exists (the bulk selection bar), lifts it above the
  /// external dock lane so the two never overlap.
  final bool reserveDock;

  /// Floating button pinned above the dock; hides while scrolling down.
  final Widget? floatingActionButton;

  /// Scaffold background behind the backdrop.
  final Color background;

  /// Forwarded to [Scaffold.resizeToAvoidBottomInset].
  final bool resizeToAvoidBottomInset;

  @override
  State<RaqimCoverScaffold> createState() => _RaqimCoverScaffoldState();
}

class _RaqimCoverScaffoldState extends State<RaqimCoverScaffold>
    with TickerProviderStateMixin {
  static const Duration _solidDuration = RaqimMotion.appBarSolid;
  static const Duration _dockInDuration = Duration(milliseconds: 620);
  static const Duration _fabInDuration = Duration(milliseconds: 720);
  static const Duration _dockHideDuration = Duration(milliseconds: 480);
  static const Duration _dockFadeDuration = Duration(milliseconds: 280);
  static const Duration _fabHideDuration = Duration(milliseconds: 460);
  static const Duration _fabFadeDuration = Duration(milliseconds: 260);
  static const double _dockTravel = 1.18;
  static const double _fabHideTravel = 146;
  static const double _sheetRadius = RaqimRadii.r7;

  final ScrollController _scroll = ScrollController();
  final ValueNotifier<double> _offset = ValueNotifier<double>(0);
  final ValueNotifier<double> _solid = ValueNotifier<double>(0);
  final ValueNotifier<bool> _hidden = ValueNotifier<bool>(false);

  AnimationController? _solidCtl;
  AnimationController? _dockCtl;
  AnimationController? _fabCtl;
  bool? _reduced;
  bool _entrancePlayed = false;
  bool _isSolid = false;
  double _lastOffset = 0;

  double get _solidAt => math.max(56, widget.coverHeight - 108).toDouble();

  bool get _hidesOnScroll =>
      widget.bottomBar != null || widget.floatingActionButton != null;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RaqimMotion.reduced(context);
    if (_reduced == reduced) return;
    _reduced = reduced;
    if (reduced) {
      _solidCtl?.dispose();
      _dockCtl?.dispose();
      _fabCtl?.dispose();
      _solidCtl = null;
      _dockCtl = null;
      _fabCtl = null;
      _solid.value = _isSolid ? 1 : 0;
      return;
    }
    _solidCtl = AnimationController(
      vsync: this,
      duration: _solidDuration,
      value: _isSolid ? 1 : 0,
    )..addListener(_onSolidTick);
    if (_entrancePlayed) {
      _dockCtl = AnimationController(
        vsync: this,
        duration: _dockInDuration,
        value: 1,
      );
      _fabCtl = AnimationController(
        vsync: this,
        duration: _fabInDuration,
        value: 1,
      );
    } else {
      _entrancePlayed = true;
      _dockCtl = AnimationController(vsync: this, duration: _dockInDuration)
        ..forward();
      _fabCtl = AnimationController(vsync: this, duration: _fabInDuration)
        ..forward();
    }
  }

  @override
  void didUpdateWidget(covariant RaqimCoverScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_hidesOnScroll && _hidden.value) _hidden.value = false;
    if (oldWidget.coverHeight != widget.coverHeight) {
      _applySolid(_offset.value);
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _solidCtl?.dispose();
    _dockCtl?.dispose();
    _fabCtl?.dispose();
    _offset.dispose();
    _solid.dispose();
    _hidden.dispose();
    super.dispose();
  }

  void _onSolidTick() {
    _solid.value = _solidCtl?.value ?? _solid.value;
  }

  void _applySolid(double sy) {
    final solid = sy >= _solidAt;
    if (solid == _isSolid) return;
    _isSolid = solid;
    final ctl = _solidCtl;
    if (ctl != null) {
      ctl.animateTo(
        solid ? 1 : 0,
        duration: _solidDuration,
        curve: Curves.ease,
      );
    } else {
      _solid.value = solid ? 1 : 0;
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final raw = _scroll.offset;
    final sy = raw < 0 ? 0.0 : raw;
    _offset.value = sy;
    _applySolid(sy);

    final delta = sy - _lastOffset;
    _lastOffset = sy;
    if (!_hidesOnScroll) return;

    var hidden = _hidden.value;
    if (delta > 4 && sy > 118) {
      hidden = true;
    } else if (delta < -4) {
      hidden = false;
    }
    if (sy >= position.maxScrollExtent - 24) hidden = false;
    if (hidden != _hidden.value) _hidden.value = hidden;
  }

  @override
  Widget build(BuildContext context) {
    final reduced = RaqimMotion.reduced(context);
    final media = MediaQuery.paddingOf(context);
    final bottomPad =
        (widget.flush
            ? 40.0
            : (widget.reserveDock ||
                      widget.bottomBar != null ||
                      widget.floatingActionButton != null
                  ? 118.0
                  : 44.0)) +
        media.bottom;

    Widget scrollView = CustomScrollView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: <Widget>[_buildCoverSliver(), _buildSheetSliver(bottomPad)],
    );
    final onRefresh = widget.onRefresh;
    if (onRefresh != null) {
      scrollView = RefreshIndicator(onRefresh: onRefresh, child: scrollView);
    }

    final bottomBar = widget.bottomBar;
    final fab = widget.floatingActionButton;

    return Scaffold(
      backgroundColor: widget.background,
      resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _offset,
                builder: (context, sy, _) => RaqimBackdrop(
                  variant: widget.backdrop,
                  coverHeight: widget.coverHeight,
                  scrollOffset: sy,
                ),
              ),
            ),
          ),
          Positioned.fill(child: scrollView),
          _buildAppBar(context),
          if (bottomBar != null)
            Positioned(
              left: 0,
              right: 0,
              // A hosted external dock occupies the bottom lane; a local bar
              // (bulk selection) sits above it instead of overlapping.
              bottom: widget.reserveDock ? 86 + media.bottom : 0,
              // Flush: the bottom bar brings its own insets (`RaqimDock` pads
              // itself 12 / 10 + safe area, matching `.pa-dockwrap`).
              child: _buildHiding(
                reduced: reduced,
                child: _BarEntrance(
                  controller: _dockCtl,
                  durationMs: 620,
                  offsetY: 34,
                  scaleFrom: 0.94,
                  child: bottomBar,
                ),
                hiddenFraction: _dockTravel,
                slideDuration: _dockHideDuration,
                fadeDuration: _dockFadeDuration,
              ),
            ),
          if (fab != null)
            Positioned(
              right: 14,
              // 86 px above the dock lane plus the bottom safe-area inset: the
              // dock sits inside `SafeArea` (+ its own insets), so without the
              // inset the FAB would overlap it on gesture-nav devices.
              bottom: 86 + media.bottom,
              child: _buildHiding(
                reduced: reduced,
                child: _BarEntrance(
                  controller: _fabCtl,
                  durationMs: 600,
                  delayMs: 120,
                  offsetY: 22,
                  scaleFrom: 0.6,
                  child: fab,
                ),
                // Prototype hides the FAB with a fixed translateY(146px); a
                // fraction of its own height would vary with the pill menu.
                hiddenPixels: _fabHideTravel,
                slideDuration: _fabHideDuration,
                fadeDuration: _fabFadeDuration,
              ),
            ),
        ],
      ),
    );
  }

  /// Hide-on-scroll wrapper shared by the dock and the FAB (§2.6).
  ///
  /// Supply either [hiddenFraction] (slide by a fraction of the child's own
  /// height, e.g. the dock's 118%) or [hiddenPixels] (a fixed pixel travel,
  /// e.g. the FAB's 146px).
  Widget _buildHiding({
    required bool reduced,
    required Widget child,
    double? hiddenFraction,
    double? hiddenPixels,
    required Duration slideDuration,
    required Duration fadeDuration,
  }) {
    return ValueListenableBuilder<bool>(
      valueListenable: _hidden,
      child: child,
      builder: (context, hidden, child) {
        final fade = AnimatedOpacity(
          opacity: hidden ? 0 : 1,
          duration: reduced ? Duration.zero : fadeDuration,
          curve: Curves.ease,
          child: child,
        );
        if (hiddenPixels != null) {
          return IgnorePointer(
            ignoring: hidden,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: hidden ? 1 : 0),
              duration: reduced ? Duration.zero : slideDuration,
              curve: RaqimMotion.soft,
              child: fade,
              builder: (context, t, child) => Transform.translate(
                offset: Offset(0, hiddenPixels * t),
                child: child,
              ),
            ),
          );
        }
        return IgnorePointer(
          ignoring: hidden,
          child: AnimatedSlide(
            offset: Offset(0, hidden ? (hiddenFraction ?? 1.0) : 0),
            duration: reduced ? Duration.zero : slideDuration,
            curve: RaqimMotion.soft,
            child: fade,
          ),
        );
      },
    );
  }

  /// Cover sliver: the box is `coverHeight - 24` tall so the sheet overlaps
  /// the cover's bottom 24 px, while the cover itself stays [coverHeight]
  /// tall and scrolls, lifts (`sy * 0.16`) and fades out with progress.
  Widget _buildCoverSliver() {
    final coverHeight = widget.coverHeight;
    final solidAt = _solidAt;
    return SliverToBoxAdapter(
      child: SizedBox(
        height: coverHeight - 24,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: coverHeight,
          maxHeight: coverHeight,
          child: ValueListenableBuilder<double>(
            valueListenable: _offset,
            child: widget.cover,
            builder: (context, sy, child) {
              final p = (sy / solidAt).clamp(0.0, 1.0);
              return Transform.translate(
                offset: Offset(0, sy * 0.16),
                child: Opacity(
                  opacity: (1 - p * 1.08).clamp(0.0, 1.0),
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Sheet surface: page colour, top 39.2 superellipse corners and the soft
  /// [RaqimShadows.sheet] lift.
  ///
  /// The shadow lives on the sliver's own [ShapeDecoration] (not on an outer
  /// box) so the shape, clip behaviour and layout are unchanged.
  /// `RenderDecoratedSliver` paints the decoration over the full sheet rect
  /// before its child, and the viewport only clips to the screen bounds — the
  /// upward `-10` / 16.5 blur shadow is therefore visible over the cover and
  /// is not cut by the sheet sliver or the cover's `OverflowBox`.
  Widget _buildSheetSliver(double bottomPad) {
    return DecoratedSliver(
      decoration: const ShapeDecoration(
        color: AppColors.surfacePage,
        shadows: RaqimShadows.sheet,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(_sheetRadius),
          ),
        ),
      ),
      sliver: SliverPadding(
        padding:
            widget.sheetPadding ?? EdgeInsets.fromLTRB(16, 12, 16, bottomPad),
        sliver: SliverMainAxisGroup(
          slivers: <Widget>[
            if (!widget.noGrip) const SliverToBoxAdapter(child: _SheetGrip()),
            ...widget.slivers,
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final always = widget.showBack || widget.barAlways;
    final leading = widget.showBack
        ? RaqimBarButton(
            iconName: RaqimIcons.arrowRight,
            tooltip: 'رجوع',
            onTap: widget.onBack ?? () => Navigator.of(context).maybePop(),
          )
        : widget.leading;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: ValueListenableBuilder<double>(
        valueListenable: _solid,
        builder: (context, solid, _) {
          final s = solid.clamp(0.0, 1.0);
          // Fade the target colour's own alpha rather than lerping from
          // transparent (which interpolates unpremultiplied black and turns
          // the bar murky mid-transition).
          final background = AppColors.surfacePage.withValues(alpha: s);
          final borderColor = AppColors.borderStructural.withValues(alpha: s);
          final foreground = Color.lerp(
            Colors.white,
            AppColors.textPrimary,
            s,
          )!;
          final titleOpacity = always
              ? 1.0
              : Curves.easeOut.transform(s).clamp(0.0, 1.0);
          final titleY = always ? 0.0 : 6 * (1 - RaqimMotion.soft.transform(s));

          return RaqimCoverBarState(
            solid: s,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: background,
                border: Border(
                  bottom: BorderSide(color: borderColor, width: 1.5),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, topInset + 5, 12, 8),
                child: Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 46),
                    child: Row(
                      children: <Widget>[
                        if (leading != null) ...<Widget>[
                          leading,
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          // Titles are decorative overlays: never let them
                          // intercept taps aimed at content scrolled beneath
                          // the floating bar.
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: titleOpacity,
                              child: Transform.translate(
                                offset: Offset(0, titleY),
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: 4,
                                  ),
                                  child: _buildTitles(foreground),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (widget.actions.isNotEmpty) ...<Widget>[
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              for (
                                var i = 0;
                                i < widget.actions.length;
                                i++
                              ) ...<Widget>[
                                if (i > 0) const SizedBox(width: 6),
                                widget.actions[i],
                              ],
                            ],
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

  Widget _buildTitles(Color foreground) {
    final subtitle = widget.subtitle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: RaqimType.title.style(color: foreground),
        ),
        if (subtitle != null && subtitle.isNotEmpty)
          Transform.translate(
            offset: const Offset(0, -2),
            child: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: RaqimType.micro
                  .style(color: foreground.withValues(alpha: 0.74))
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

/// Sheet grip: 42×5 pill in `line3` with 2 px top / 14 px bottom margin.
class _SheetGrip extends StatelessWidget {
  const _SheetGrip();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 14),
      child: Center(
        child: Container(
          key: const ValueKey<String>('raqim-cover-grip'),
          width: 42,
          height: 5,
          decoration: const ShapeDecoration(
            color: AppColors.line3,
            shape: StadiumBorder(),
          ),
        ),
      ),
    );
  }
}

/// One-shot entrance transform (dockIn / fabIn): translate + scale + opacity,
/// all on the prototype's soft curve. A null [controller] means reduced
/// motion: the child is shown immediately with no ticker.
class _BarEntrance extends StatelessWidget {
  const _BarEntrance({
    required this.controller,
    required this.durationMs,
    required this.offsetY,
    required this.scaleFrom,
    required this.child,
    this.delayMs = 0,
  });

  final Animation<double>? controller;
  final int durationMs;
  final int delayMs;
  final double offsetY;
  final double scaleFrom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = controller;
    if (animation == null) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final total = durationMs + delayMs;
        final local = ((animation.value * total - delayMs) / durationMs).clamp(
          0.0,
          1.0,
        );
        // The soft curve overshoots above 1 (y1 = 1.25): keep the overshoot for
        // the transform, clamp it for opacity as CSS does.
        final eased = RaqimMotion.soft.transform(local);
        final t = eased.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, offsetY * (1 - eased)),
            child: Transform.scale(
              scale: scaleFrom + (1 - scaleFrom) * eased,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// The solid value (0..1) of the enclosing [RaqimCoverScaffold] app bar,
/// provided to [RaqimBarButton], [RaqimBarAvatar] and [RaqimBarPill].
class RaqimCoverBarState extends InheritedWidget {
  const RaqimCoverBarState({
    super.key,
    required this.solid,
    required super.child,
  });

  /// 0 = floating over the cover (white on green), 1 = solid page bar.
  final double solid;

  static RaqimCoverBarState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RaqimCoverBarState>();

  @override
  bool updateShouldNotify(RaqimCoverBarState oldWidget) =>
      solid != oldWidget.solid;
}

/// App bar button (`.ab-btn`): 40×40 squircle, optional amber notification dot.
class RaqimBarButton extends StatefulWidget {
  const RaqimBarButton({
    super.key,
    required this.iconName,
    this.onTap,
    this.dot = false,
    this.tooltip,
  });

  /// One of the constants in [RaqimIcons].
  final String iconName;
  final VoidCallback? onTap;

  /// Shows the amber dot with the cover-coloured ring at the top-left.
  final bool dot;
  final String? tooltip;

  @override
  State<RaqimBarButton> createState() => _RaqimBarButtonState();
}

class _RaqimBarButtonState extends State<RaqimBarButton> {
  static const Duration _pressDuration = Duration(milliseconds: 350);

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final s = (RaqimCoverBarState.maybeOf(context)?.solid ?? 0).clamp(0.0, 1.0);
    final background = Color.lerp(
      Colors.white.withValues(alpha: 0.16),
      AppColors.paper,
      s,
    )!;
    final border = Color.lerp(
      Colors.white.withValues(alpha: 0.28),
      AppColors.line2,
      s,
    )!;
    final foreground = Color.lerp(Colors.white, AppColors.textPrimary, s)!;
    final dotRing = Color.lerp(AppColors.brand, AppColors.paper, s)!;

    Widget button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.88 : 1,
        duration: RaqimMotion.duration(context, _pressDuration),
        curve: RaqimMotion.spring,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned.fill(
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: background,
                    shape: RaqimRadii.squircle(
                      16.8,
                      side: BorderSide(color: border, width: 1.5),
                    ),
                  ),
                ),
              ),
              RaqimIcon(widget.iconName, size: 20, color: foreground),
              if (widget.dot)
                Positioned(
                  top: 8,
                  left: 9,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.amber,
                      shape: BoxShape.circle,
                      border: Border.all(color: dotRing, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final tooltip = widget.tooltip;
    if (tooltip != null && tooltip.isNotEmpty) {
      button = Tooltip(message: tooltip, child: button);
    }
    return button;
  }
}

/// App bar avatar (`.ab-avatar`): 40 px sun circle with the user's initials.
class RaqimBarAvatar extends StatefulWidget {
  const RaqimBarAvatar({
    super.key,
    required this.label,
    this.onTap,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  State<RaqimBarAvatar> createState() => _RaqimBarAvatarState();
}

class _RaqimBarAvatarState extends State<RaqimBarAvatar> {
  static const Duration _pressDuration = Duration(milliseconds: 350);

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final s = (RaqimCoverBarState.maybeOf(context)?.solid ?? 0).clamp(0.0, 1.0);
    final border = Color.lerp(
      Colors.white.withValues(alpha: 0.6),
      AppColors.line2,
      s,
    )!;

    Widget avatar = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.9 : 1,
        duration: RaqimMotion.duration(context, _pressDuration),
        curve: RaqimMotion.spring,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: AppColors.sun,
            shape: BoxShape.circle,
            border: Border.all(color: border, width: 2),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: RaqimType.bodySm
                  .style(color: AppColors.textPrimary)
                  .copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
    final tooltip = widget.tooltip;
    if (tooltip != null && tooltip.isNotEmpty) {
      avatar = Tooltip(message: tooltip, child: avatar);
    }
    return avatar;
  }
}

/// App bar pill (`.ab-pill`): 34 px tall capsule with an optional 14 px icon.
class RaqimBarPill extends StatelessWidget {
  const RaqimBarPill({super.key, required this.label, this.iconName});

  final String label;
  final String? iconName;

  @override
  Widget build(BuildContext context) {
    final s = (RaqimCoverBarState.maybeOf(context)?.solid ?? 0).clamp(0.0, 1.0);
    // Prototype `--green-l` (#E1F5ED) is the solid pill fill.
    final background = Color.lerp(
      Colors.white.withValues(alpha: 0.17),
      const Color(0xFFE1F5ED),
      s,
    )!;
    // Fade the white border's own alpha instead of lerping to transparent.
    final border = Colors.white.withValues(alpha: 0.25 * (1 - s));
    final foreground = Color.lerp(Colors.white, AppColors.greenDeep, s)!;
    final icon = iconName;

    return Container(
      height: 34,
      padding: const EdgeInsets.fromLTRB(11, 0, 11, 1),
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(
          RaqimRadii.pill,
          side: BorderSide(color: border, width: 1.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            RaqimIcon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: RaqimType.label
                .style(color: foreground)
                .copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
