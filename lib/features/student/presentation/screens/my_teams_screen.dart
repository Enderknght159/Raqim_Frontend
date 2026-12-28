import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/list_row.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_grid.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/mode_switcher.dart';
import '../../domain/models/student_models.dart';
import '../student_navigation.dart';
import '../student_shell.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

/// B6 ? حلقاتي (prototype `b6-teams`): green cover with the waving character,
/// then the rounded sheet of team cards (teacher + peers) that open the team
/// detail sheet / side pane.
///
/// The team list is a single request (page-level `AsyncView`), while each
/// card's peers row loads on its own: it shows a slim skeleton instead of
/// flashing ?لا أصدقاء? before the peers arrive.
class MyTeamsScreen extends StatefulWidget {
  const MyTeamsScreen({super.key});

  @override
  State<MyTeamsScreen> createState() => _MyTeamsScreenState();
}

class _MyTeamsScreenState extends State<MyTeamsScreen> {
  Future<List<Team>>? _teams;
  Future<List<Team>?>? _cached;
  Future<StudentProfileModel>? _profile;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_teams != null) return;
    final repo = StudentRepositoryScope.of(context);
    _teams = repo.teams();
    _cached = repo.cachedTeams();
    _profile = repo.profile();
  }

  Future<void> _refresh() async {
    final future = StudentRepositoryScope.of(context).teams();
    if (!mounted) return;
    setState(() => _teams = future);
    await future;
  }

  Widget _frame({required Widget sheet, bool sheetIsSliver = false}) {
    final compact = ResponsiveScope.of(context).isCompact;
    return RaqimCoverScaffold(
      coverHeight: 258,
      backdrop: RaqimBackdropVariant.green,
      title: 'حلقاتي',
      actions: [
        const ModeSwitcher(),
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات',
          onTap: () => context.push('/my-progress/notifications'),
        ),
        FutureBuilder<StudentProfileModel>(
          future: _profile,
          builder: (context, snapshot) {
            final name = snapshot.data?.name.trim() ?? '';
            return RaqimBarAvatar(
              label: name.isEmpty ? 'ع' : name.characters.first,
              tooltip: 'الملف الشخصي',
              onTap: () => context.go('/my-progress/profile'),
            );
          },
        ),
      ],
      cover: _TeamsCover(teams: _teams!),
      onRefresh: _refresh,
      bottomBar: compact ? const StudentDock(selectedIndex: 3) : null,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        if (sheetIsSliver) sheet else SliverToBoxAdapter(child: sheet),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Team>>(
      future: _teams!,
      cacheKey: 'student-teams',
      cached: _cached,
      onRetry: _refresh,
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) => _frame(
        sheet: Padding(padding: const EdgeInsets.all(24), child: child),
      ),
      builder: (context, teams) {
        if (teams.isEmpty) {
          return _frame(
            sheetIsSliver: true,
            sheet: const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                title: 'لم تُسجّل في حلقة بعد',
                icon: Icons.groups_outlined,
                message: 'تواصل مع إدارة المسجد',
              ),
            ),
          );
        }
        return _frame(
          sheetIsSliver: true,
          sheet: SliverToBoxAdapter(
            child: ResponsiveGrid(
              minItemWidth: 280,
              maxColumns: 3,
              children: [
                for (var i = 0; i < teams.length; i++)
                  RaqimReveal(
                    index: i,
                    child: _TeamCard(team: teams[i]),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Cover content for `b6-teams`: team kicker, title, the unique team types as
/// chips (falling back to the prototype pair before data arrives) and the
/// waving `wave` character.
class _TeamsCover extends StatelessWidget {
  const _TeamsCover({required this.teams});

  final Future<List<Team>> teams;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final narrow = MediaQuery.sizeOf(context).width < 360;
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
              child: FutureBuilder<List<Team>>(
                future: teams,
                builder: (context, snapshot) {
                  final list = snapshot.data;
                  final types = <String>[];
                  if (list != null) {
                    for (final team in list) {
                      final name = team.typeName.trim();
                      if (name.isNotEmpty && !types.contains(name)) {
                        types.add(name);
                      }
                    }
                  }
                  final chips = list == null
                      ? const <String>['القرآن الكريم', 'العلوم الشرعية']
                      : types;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RaqimCoverHello(
                        kicker: 'حلقاتك ومعلموك',
                        kickerIcon: RaqimIcons.team,
                        title: 'حلقاتي',
                        subtitle: narrow
                            ? null
                            : 'حلقاتك مع معلميك وأقرانك — ولكل نوع حلقة واحدة على الأكثر.',
                      ),
                      if (chips.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (var i = 0; i < chips.length && i < 2; i++)
                              RaqimCoverChip(
                                iconName: i == 0
                                    ? RaqimIcons.book
                                    : RaqimIcons.scroll,
                                label: chips[i],
                              ),
                          ],
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.wave,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

class _TeamCard extends StatefulWidget {
  const _TeamCard({required this.team});

  final Team team;

  @override
  State<_TeamCard> createState() => _TeamCardState();
}

class _TeamCardState extends State<_TeamCard> {
  late Future<List<StudentBrief>> _peers;

  @override
  void initState() {
    super.initState();
    _peers = Future.value(widget.team.peers);
  }

  @override
  void didUpdateWidget(covariant _TeamCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.team.id != widget.team.id) {
      _peers = Future.value(widget.team.peers);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final team = widget.team;
    return FutureBuilder<List<StudentBrief>>(
      future: _peers,
      builder: (context, snapshot) {
        final peers = snapshot.data ?? const <StudentBrief>[];
        final loading = snapshot.connectionState != ConnectionState.done;
        return AppCard(
          onTap: loading ? null : () => _showDetail(context, peers),
          borderColor: tokens.borderStructural,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconTile(
                    icon: _typeIcon(),
                    color: _typeColor(tokens),
                    size: 40,
                    iconSize: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          team.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RaqimType.styleOf(
                            RaqimType.h3,
                            color: tokens.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Type name is shown as text (not icon-only): mosques
                        // add their own team types (BR-601).
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: StatusBadge(
                            label: team.typeName,
                            color: _typeColor(tokens),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_left,
                    size: 22,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const RaqimIcon(
                    RaqimIcons.teacher,
                    size: 18,
                    color: AppColors.teal,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      team.teacherDisplayName.isEmpty
                          ? 'لا معلم بعد'
                          : team.teacherDisplayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (loading) ...[
                    const Skeleton(width: 64, height: 24, radius: 12),
                    const SizedBox(width: 10),
                    const Skeleton(width: 56, height: 12),
                  ] else ...[
                    _avatarStack(peers),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        peers.isEmpty ? 'لا أصدقاء' : '${peers.length} أصدقاء',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: tokens.textMuted,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _avatarStack(List<StudentBrief> peers) {
    const size = 24.0;
    const overlap = 14.0;
    final shown = peers.take(3).length;
    return SizedBox(
      height: size,
      width: (size * shown) - (shown == 0 ? 0 : overlap * (shown - 1)),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < shown; i++)
            Positioned(
              left: i * overlap,
              child: _PeerAvatar(
                name: peers[i].name,
                index: i,
                size: size,
                radius: 8,
                textToken: RaqimType.micro,
              ),
            ),
        ],
      ),
    );
  }

  IconData _typeIcon() => widget.team.typeName == 'قرآن'
      ? Icons.menu_book
      : widget.team.typeName == 'عام'
      ? Icons.groups_outlined
      : Icons.school_outlined;

  Color _typeColor(AppTokens tokens) => widget.team.typeName == 'قرآن'
      ? tokens.brand
      : widget.team.typeName == 'عام'
      ? tokens.infoLight
      : tokens.accentMatn;

  void _showDetail(BuildContext context, List<StudentBrief> peers) {
    final team = widget.team;
    final tokens = Theme.of(context).extension<AppTokens>()!;
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              team.name,
              style: RaqimType.styleOf(RaqimType.h3, color: tokens.textPrimary),
            ),
            const SizedBox(height: 12),
            ListRow(
              leading: const IconTile(
                iconName: RaqimIcons.teacher,
                color: AppColors.tealLight,
                size: 40,
                iconSize: 20,
              ),
              title: team.teacherDisplayName.isEmpty
                  ? 'المعلم غير محدد'
                  : team.teacherDisplayName,
              subtitle: 'معلم الحلقة',
            ),
            const SizedBox(height: 8),
            Text(
              'الأصدقاء (${peers.length})',
              style: RaqimType.styleOf(
                RaqimType.title,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            for (var i = 0; i < peers.length; i++)
              ListRow(
                leading: _PeerAvatar(
                  name: peers[i].name,
                  index: i,
                  size: 36,
                  radius: 12,
                  textToken: RaqimType.label,
                ),
                title: peers[i].name,
              ),
          ],
        ),
      ),
    );
  }
}

/// Tinted squircle avatar with the peer's initial — opaque tint fill and
/// dark-hue letter (no alpha, never white on a tint).
class _PeerAvatar extends StatelessWidget {
  const _PeerAvatar({
    required this.name,
    required this.index,
    required this.size,
    required this.radius,
    required this.textToken,
  });

  final String name;
  final int index;
  final double size;
  final double radius;
  final RaqimTextToken textToken;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = AppColorsForPeer.tone(index);
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(radius),
      ),
      child: Text(
        initial,
        maxLines: 1,
        style: RaqimType.styleOf(textToken, color: fg),
      ),
    );
  }
}

/// Small helper for deterministic opaque peer avatar tints (no extra dep).
class AppColorsForPeer {
  static const _pairs = [
    (AppColors.greenTint, AppColors.greenDeep),
    (AppColors.tealTint, AppColors.teal),
    (AppColors.amberTint, AppColors.rewardText),
    (AppColors.soft, AppColors.textSecondary),
  ];

  static (Color bg, Color fg) tone(int index) => _pairs[index % _pairs.length];
}
