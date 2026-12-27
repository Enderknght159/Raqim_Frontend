import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/list_row.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/responsive_grid.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/models/student_models.dart';
import '../student_shell.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

/// B4 — حلقاتي: team cards → details (teacher + peers).
///
/// The team list is a single request (page-level `AsyncView`), while each
/// card's peers row loads on its own: it shows a slim skeleton instead of
/// flashing «لا أصدقاء» before the peers arrive.
class MyTeamsScreen extends StatelessWidget {
  const MyTeamsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = StudentRepositoryScope.of(context);
    return Scaffold(
      body: AsyncView<List<Team>>(
        future: repo.teams(),
        cacheKey: 'student-teams',
        cached: repo.cachedTeams(),
        builder: (context, teams) {
          if (teams.isEmpty) {
            return const EmptyState(
              title: 'لم تُسجّل في حلقة بعد',
              icon: Icons.groups_outlined,
              message: 'تواصل مع إدارة المسجد',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ResponsiveGrid(
                minItemWidth: 280,
                maxColumns: 3,
                children: [for (final team in teams) _TeamCard(team: team)],
              ),
            ],
          );
        },
      ),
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
              style: RaqimType.styleOf(
                RaqimType.h3,
                color: tokens.textPrimary,
              ),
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

  static (Color bg, Color fg) tone(int index) =>
      _pairs[index % _pairs.length];
}
