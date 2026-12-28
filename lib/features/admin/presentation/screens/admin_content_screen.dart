import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/storage/screen_cache.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../shared/permissions.dart';
import '../../domain/admin_models.dart';
import '../admin_navigation.dart';
import '../admin_shell.dart';
import '../widgets/admin_empty_hint.dart';
import '../widgets/content_assets_section.dart';

/// E6 — «المحتوى» root tab (prototype `d7-content`): green cover (258) with
/// the «المحتوى العلمي» greeting, per-family count chips and the `read-stand`
/// character (bob slow), then the rounded sheet with the family tabs and the
/// shared [ContentAssetsSection] list (add/edit/delete sheets unchanged).
class AdminContentScreen extends StatefulWidget {
  const AdminContentScreen({super.key});

  @override
  State<AdminContentScreen> createState() => _AdminContentScreenState();
}

class _AdminContentScreenState extends State<AdminContentScreen> {
  ContentAssetKind _selected = ContentAssetKind.matn;

  /// Per-family counts shown in the cover chips; null until the first load.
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
            child: _ContentSegments(
              kinds: kinds,
              selected: current,
              onChanged: (kind) => setState(() => _selected = kind),
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: ContentAssetsSection(
          key: ValueKey<String>('admin-content-section-$_generation'),
          kind: current,
          padding: const EdgeInsets.only(top: 8),
          onCountChanged: (count) => _onCountChanged(current, count),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final kinds = _visibleKinds(context);
    final selected = kinds.contains(_selected)
        ? _selected
        : (kinds.isEmpty ? null : kinds.first);
    final compact = ResponsiveScope.of(context).isCompact;

    final profile = adminProfileOf(context);
    final rawName = profile?.name.trim() ?? '';
    final isAdmin = profile == null || profile.isAdmin;
    final avatarLetter = rawName.isEmpty
        ? (isAdmin ? 'ع' : 'س')
        : rawName.characters.first;

    return RaqimCoverScaffold(
      coverHeight: 258,
      backdrop: RaqimBackdropVariant.green,
      title: 'المحتوى',
      actions: [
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
      bottomBar: compact
          ? const AdminDock(selectedPath: '/admin/content')
          : null,
      slivers: _slivers(context, kinds, selected),
    );
  }
}

/// Cover content for `d7-content`: folder kicker, the «المحتوى العلمي» title
/// (highlight in sun), the curriculum subtitle, the three count chips and the
/// `read-stand` character (bob, slow).
class _ContentCover extends StatelessWidget {
  const _ContentCover({this.counts});

  final Map<ContentAssetKind, int>? counts;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final matnCount = counts?[ContentAssetKind.matn];
    final subjectCount = counts?[ContentAssetKind.subject];
    final levelsCount = counts?[ContentAssetKind.levels];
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const RaqimCoverHello(
                    kicker: 'متون · مواد · مستويات',
                    kickerIcon: RaqimIcons.folder,
                    title: 'المحتوى العلمي',
                    highlight: 'العلمي',
                    subtitle:
                        'ابنِ مناهج مسجدك: المتون بنقاط أبياتها، المواد '
                        'بكتبها ومستوياتها.',
                  ),
                  RaqimCoverChips(
                    children: [
                      RaqimCoverChip(
                        iconName: RaqimIcons.scroll,
                        label: matnCount == null
                            ? 'متون'
                            : '${formatNumber(matnCount)} متون',
                      ),
                      RaqimCoverChip(
                        iconName: RaqimIcons.book,
                        label: subjectCount == null
                            ? 'مواد'
                            : '${formatNumber(subjectCount)} مواد',
                      ),
                      RaqimCoverChip(
                        iconName: RaqimIcons.layers,
                        label: levelsCount == null
                            ? 'مستويات'
                            : '${formatNumber(levelsCount)} مستويات',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.readStand,
          width: 110,
          bottom: 30,
          motion: RaqimCharacterMotion.bob,
          slow: true,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

/// Prototype `.tabs-slide.sheet-tabs` pill row for the visible content
/// families: soft track, CTA indicator pill, 38 px tabs with 15 px icons.
class _ContentSegments extends StatelessWidget {
  const _ContentSegments({
    required this.kinds,
    required this.selected,
    required this.onChanged,
  });

  final List<ContentAssetKind> kinds;
  final ContentAssetKind selected;
  final ValueChanged<ContentAssetKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: tokens.surfaceSubtle,
        shape: RaqimRadii.squircle(25.2),
      ),
      child: Row(
        children: [
          for (var i = 0; i < kinds.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: _SegmentButton(
                kind: kinds[i],
                selected: kinds[i] == selected,
                onTap: () => onChanged(kinds[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.kind,
    required this.selected,
    required this.onTap,
  });

  final ContentAssetKind kind;
  final bool selected;
  final VoidCallback onTap;

  static String _iconName(ContentAssetKind kind) => switch (kind) {
    ContentAssetKind.matn => RaqimIcons.scroll,
    ContentAssetKind.subject => RaqimIcons.book,
    ContentAssetKind.levels => RaqimIcons.layers,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final foreground = selected ? AppColors.surfaceCard : tokens.textSecondary;
    return Material(
      color: Colors.transparent,
      shape: RaqimRadii.squircle(21),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: RaqimMotion.duration(context, RaqimMotion.t3),
          curve: RaqimMotion.out,
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: ShapeDecoration(
            color: selected ? AppColors.cta : Colors.transparent,
            shape: RaqimRadii.squircle(21),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RaqimIcon(_iconName(kind), size: 15, color: foreground),
              const SizedBox(width: 5),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    kind.label,
                    maxLines: 1,
                    softWrap: false,
                    style: RaqimType.styleOf(
                      RaqimType.buttonSm,
                      color: foreground,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
