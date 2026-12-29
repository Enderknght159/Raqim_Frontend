import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/storage/screen_cache.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_dock_scope.dart';
import '../../../../core/widgets/raqim_page_transitions.dart';
import '../../../../core/widgets/raqim_tabs.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../shared/mode_switcher.dart';
import '../../../../shared/permissions.dart';
import '../../domain/admin_models.dart';
import '../admin_navigation.dart';
import '../admin_shell.dart';
import '../widgets/admin_empty_hint.dart';
import '../widgets/content_assets_section.dart';

/// E6 — «المحتوى» root tab (prototype `d7-content`): green cover (306) with
/// the «المحتوى العلمي» greeting, one counts meta line and the `read-stand`
/// character (bob slow, 132 wide), then the rounded sheet with the sliding
/// family tabs and the shared [ContentAssetsSection] list (add/edit/delete
/// sheets unchanged).
class AdminContentScreen extends StatefulWidget {
  const AdminContentScreen({super.key});

  @override
  State<AdminContentScreen> createState() => _AdminContentScreenState();
}

class _AdminContentScreenState extends State<AdminContentScreen> {
  ContentAssetKind _selected = ContentAssetKind.matn;

  /// Per-family counts shown in the cover meta line; null until first load.
  Map<ContentAssetKind, int>? _counts;
  Object? _error;

  /// Bumped after pull-to-refresh so the mounted section re-reads the fresh
  /// prefetched cache instead of issuing duplicate requests.
  int _generation = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  List<ContentAssetKind> _visibleKinds(BuildContext context) => [
    for (final kind in ContentAssetKind.values)
      if (canViewModule(context, kind.module)) kind,
  ];

  Future<Map<ContentAssetKind, int>> _loadCounts() async {
    final repo = AdminRepositoryScope.of(context);
    final kinds = _visibleKinds(context);
    final counts = <ContentAssetKind, int>{};
    if (kinds.contains(ContentAssetKind.matn)) {
      counts[ContentAssetKind.matn] = await prefetchContentAssets(
        repo,
        ContentAssetKind.matn,
      );
    }
    if (kinds.contains(ContentAssetKind.subject)) {
      // Subjects + levels arrive together (one payload for the grouped list).
      counts[ContentAssetKind.subject] = await prefetchContentAssets(
        repo,
        ContentAssetKind.subject,
      );
      if (kinds.contains(ContentAssetKind.levels)) {
        counts[ContentAssetKind.levels] =
            ScreenCache.instance
                .read<List<AdminLevel>>('admin-assets-levels')
                ?.length ??
            0;
      }
    } else if (kinds.contains(ContentAssetKind.levels)) {
      counts[ContentAssetKind.levels] = await prefetchContentAssets(
        repo,
        ContentAssetKind.levels,
      );
    }
    return counts;
  }

  Future<void> _load({bool isRefresh = false}) async {
    try {
      final counts = await _loadCounts();
      if (!mounted) return;
      setState(() {
        _counts = counts;
        _error = null;
        if (isRefresh) _generation++;
      });
    } catch (error) {
      if (!mounted) return;
      // A failed refresh keeps the previously loaded content visible.
      if (_counts != null) return;
      setState(() => _error = error);
    }
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  void _onCountChanged(ContentAssetKind kind, int count) {
    if (!mounted) return;
    final current = _counts;
    if (current == null || current[kind] == count) return;
    setState(() => _counts = {...current, kind: count});
  }

  List<Widget> _slivers(
    BuildContext context,
    List<ContentAssetKind> kinds,
    ContentAssetKind? selected,
  ) {
    if (kinds.isEmpty) {
      return const [
        SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverFillRemaining(
          hasScrollBody: false,
          child: AdminEmptyHint(
            icon: Icons.lock_outline,
            message: 'لا صلاحية لعرض المتون والمواد',
          ),
        ),
      ];
    }
    if (_counts == null && _error != null) {
      return [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: AdminEmptyHint(
            icon: Icons.cloud_off_outlined,
            message: 'تعذر تحميل المحتوى',
            actionLabel: 'إعادة المحاولة',
            onAction: _retry,
          ),
        ),
      ];
    }
    if (_counts == null) {
      return const [
        SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: AppLoadingView(compact: true)),
          ),
        ),
      ];
    }
    final current = selected!;
    return [
      const SliverToBoxAdapter(child: ConnectivityBanner()),
      if (kinds.length > 1)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: RaqimSlidingTabs(
              semanticsLabel: 'أقسام المحتوى',
              selectedIndex: kinds.indexOf(current),
              onChanged: (i) => setState(() => _selected = kinds[i]),
              tabs: [
                for (final kind in kinds)
                  RaqimTabSpec(
                    key: ValueKey('content-tab-${kind.typeParam}'),
                    label: kind.label,
                    iconName: _kindIconName(kind),
                  ),
              ],
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: RaqimTabEntrance(
          key: ValueKey<String>('admin-content-tab-${current.typeParam}'),
          child: ContentAssetsSection(
            key: ValueKey<String>('admin-content-section-$_generation'),
            kind: current,
            padding: const EdgeInsets.only(top: 8),
            onCountChanged: (count) => _onCountChanged(current, count),
          ),
        ),
      ),
    ];
  }

  static String _kindIconName(ContentAssetKind kind) => switch (kind) {
    ContentAssetKind.matn => RaqimIcons.scroll,
    ContentAssetKind.subject => RaqimIcons.book,
    ContentAssetKind.levels => RaqimIcons.layers,
  };

  @override
  Widget build(BuildContext context) {
    final kinds = _visibleKinds(context);
    final selected = kinds.contains(_selected)
        ? _selected
        : (kinds.isEmpty ? null : kinds.first);
    final compact = ResponsiveScope.of(context).isCompact;
    final hostedDock = compact && RaqimDockHost.isHosted(context);

    final profile = adminProfileOf(context);
    final rawName = profile?.name.trim() ?? '';
    final isAdmin = profile == null || profile.isAdmin;
    final avatarLetter = rawName.isEmpty
        ? (isAdmin ? 'ع' : 'س')
        : rawName.characters.first;

    return RaqimCoverScaffold(
      coverHeight: 306,
      backdrop: RaqimBackdropVariant.green,
      title: 'المحتوى',
      actions: [
        const ModeSwitcher(),
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات الإدارية',
          onTap: () => context.push('/admin/notifications'),
        ),
        RaqimBarAvatar(
          label: avatarLetter,
          tooltip: 'حسابي',
          onTap: () => context.go('/admin/account'),
        ),
      ],
      cover: _ContentCover(counts: _counts),
      onRefresh: kinds.isEmpty ? null : () => _load(isRefresh: true),
      bottomBar: hostedDock
          ? null
          : (compact ? const AdminDock(selectedPath: '/admin/content') : null),
      reserveDock: hostedDock,
      slivers: _slivers(context, kinds, selected),
    );
  }
}

/// Width of the `read-stand` cover character (and the text lane it reserves
/// at the start/left side of the RTL cover).
const double _kContentCharWidth = 132;

/// Cover content for `d7-content`: the «المحتوى العلمي» title (highlight in
/// sun), ONE meta line with the per-family counts (`N متون · N مواد ·
/// N مستويات`) and the 132 wide `read-stand` character (bob, slow). The
/// character sits on the physical left, so the text reserves its lane via
/// [RaqimCoverHello.endReserve].
class _ContentCover extends StatelessWidget {
  const _ContentCover({this.counts});

  final Map<ContentAssetKind, int>? counts;

  String? _meta() {
    final data = counts;
    if (data == null) return null;
    final parts = <String>[
      if (data[ContentAssetKind.matn] != null)
        '${formatNumber(data[ContentAssetKind.matn]!)} متون',
      if (data[ContentAssetKind.subject] != null)
        '${formatNumber(data[ContentAssetKind.subject]!)} مواد',
      if (data[ContentAssetKind.levels] != null)
        '${formatNumber(data[ContentAssetKind.levels]!)} مستويات',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final meta = _meta();
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              topInset + kRaqimCoverTopGap,
              18,
              30,
            ),
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: RaqimCoverHello(
                endReserve: _kContentCharWidth,
                title: 'المحتوى العلمي',
                highlight: 'العلمي',
                subtitle: meta,
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.readStand,
          width: _kContentCharWidth,
          bottom: 30,
          motion: RaqimCharacterMotion.bob,
          slow: true,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}
