import 'package:flutter/material.dart';

import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_grid.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shared/permissions.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import 'admin_empty_hint.dart';
import 'admin_team_form_sheet.dart';
import 'course_metrics_panel.dart';
import 'team_types_sheet.dart';

/// People groups grouped under the «الطلاب» destination.
enum AdminPeopleSegment { students, teams }

IconData adminPeopleSegmentIcon(AdminPeopleSegment segment) =>
    switch (segment) {
      AdminPeopleSegment.students => Icons.groups_outlined,
      AdminPeopleSegment.teams => Icons.hub_outlined,
    };

String adminPeopleSegmentLabel(AdminPeopleSegment segment) => switch (segment) {
  AdminPeopleSegment.students => 'الطلاب',
  AdminPeopleSegment.teams => 'الحلقات',
};

/// Compact two-way switcher (segmented chips, one row). Rendered only for
/// the segments the account may view; labels ellipsize instead of overflowing.
class AdminPeopleSwitcher extends StatelessWidget {
  const AdminPeopleSwitcher({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<AdminPeopleSegment> segments;
  final AdminPeopleSegment selected;
  final ValueChanged<AdminPeopleSegment> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _SegmentButton(
              icon: adminPeopleSegmentIcon(segments[i]),
              label: adminPeopleSegmentLabel(segments[i]),
              selected: segments[i] == selected,
              onTap: () => onChanged(segments[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final foreground = selected ? tokens.brandText : tokens.textSecondary;
    final shape = RaqimRadii.squircle(
      RaqimRadii.r2,
      side: BorderSide(
        color: selected ? tokens.brandBorder : tokens.borderStructural,
      ),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: ShapeDecoration(
            color: selected ? tokens.brandTint : tokens.surfaceCard,
            shape: shape,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: foreground,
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

// ── Teams ──────────────────────────────────────────────────────────────────

/// Teams with the horizontal team-type filter kept at the very top, so a type
/// is always one tap away instead of being buried under the list.
class AdminPeopleTeamsPane extends StatefulWidget {
  const AdminPeopleTeamsPane({
    super.key,
    required this.revision,
    required this.openRoute,
  });

  final int revision;
  final Future<void> Function(String path) openRoute;

  @override
  State<AdminPeopleTeamsPane> createState() => _AdminPeopleTeamsPaneState();
}

class _AdminPeopleTeamsPaneState extends State<AdminPeopleTeamsPane> {
  /// Selected team-type id, `null` means «الكل».
  int? _typeId;

  /// Local reload counter after a create/edit/type change.
  int _bump = 0;

  int get _revision => widget.revision + _bump;

  bool get _canEdit => canEditModule(context, 'teams');

  Future<void> _createTeam() async {
    if (!_canEdit) return;
    final result = await showAdminTeamFormSheet(
      context,
      repository: AdminRepositoryScope.of(context),
    );
    if (!mounted || result == null) return;
    setState(() => _bump++);
    if (result.openAfterSave && result.teamId > 0) {
      await widget.openRoute('/admin/teams/${result.teamId}');
    }
  }

  Future<void> _editTeam(AdminTeamRow team) async {
    if (!_canEdit) return;
    final result = await showAdminTeamFormSheet(
      context,
      repository: AdminRepositoryScope.of(context),
      team: team,
    );
    if (!mounted || result == null) return;
    setState(() => _bump++);
  }

  Future<void> _manageTypes() async {
    if (!_canEdit) return;
    await showTeamTypesSheet(
      context,
      repository: AdminRepositoryScope.of(context),
    );
    if (!mounted) return;
    setState(() => _bump++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = AdminRepositoryScope.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 0),
          child: _TeamsHeader(
            canEdit: _canEdit,
            onCreate: _createTeam,
            onManageTypes: _manageTypes,
          ),
        ),
        AsyncSection<List<AdminContentItem>>(
          cacheKey: 'admin-people-types',
          revision: _revision,
          delay: const Duration(milliseconds: 40),
          load: repo.teamTypes,
          skeleton: const _ChipsSkeleton(),
          builder: (context, types) => _typeFilter(types),
        ),
        Expanded(
          child: AsyncSection<List<AdminTeamRow>>(
            cacheKey: 'admin-people-teams',
            revision: _revision,
            load: repo.teams,
            skeleton: const _ListSkeleton(),
            builder: (context, teams) => _list(teams),
          ),
        ),
      ],
    );
  }

  /// Horizontal «الكل» + team types selector (scrolls sideways, never wraps
  /// into a tall block).
  Widget _typeFilter(List<AdminContentItem> types) {
    if (types.isEmpty) return const SizedBox(height: 4);
    return SizedBox(
      height: 56,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            _TypeChip(
              icon: Icons.apps_outlined,
              label: 'الكل',
              selected: _typeId == null,
              onTap: () => setState(() => _typeId = null),
            ),
            for (final type in types) ...[
              const SizedBox(width: 8),
              _TypeChip(
                icon: _typeIcon(type.teamTypeKind, type.teamTypePermissions),
                label: type.name,
                selected: _typeId == type.id,
                onTap: () => setState(
                  () => _typeId = _typeId == type.id ? null : type.id,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _list(List<AdminTeamRow> teams) {
    final filtered = _typeId == null
        ? teams
        : [
            for (final team in teams)
              if (team.typeId == _typeId) team,
          ];
    if (filtered.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: AdminEmptyHint(
              icon: Icons.hub_outlined,
              message: teams.isEmpty ? 'لا حلقات بعد' : 'لا حلقات في هذا النوع',
              actionLabel: teams.isEmpty
                  ? (_canEdit ? 'حلقة جديدة' : 'إدارة الحلقات')
                  : 'عرض الكل',
              onAction: teams.isEmpty
                  ? (_canEdit
                        ? _createTeam
                        : () => widget.openRoute('/admin/teams'))
                  : () => setState(() => _typeId = null),
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        ResponsiveGrid(
          minItemWidth: 320,
          maxColumns: 2,
          children: [
            for (var i = 0; i < filtered.length; i++)
              RaqimReveal(
                index: i,
                child: _TeamTile(
                  team: filtered[i],
                  onTap: () => widget.openRoute('/admin/teams/${filtered[i].id}'),
                  onEdit: _canEdit ? () => _editTeam(filtered[i]) : null,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Teams header: same look as `SectionHeader` (icon tile + title + trailing)
/// but the trailing actions switch to icon-only buttons below 380 px or at
/// large text scales, so the row never overflows at 320 px / 1.3 text scale.
/// Keys, tooltips, texts and callbacks are unchanged.
class _TeamsHeader extends StatelessWidget {
  const _TeamsHeader({
    required this.canEdit,
    required this.onCreate,
    required this.onManageTypes,
  });

  final bool canEdit;
  final VoidCallback onCreate;
  final VoidCallback onManageTypes;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final compact =
            constraints.maxWidth < 380 || scaler.scale(14) > 14 * 1.15;
        return Row(
          children: [
            const IconTile(icon: Icons.hub_outlined, size: 36, iconSize: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'الحلقات',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.title,
                  color: tokens.textPrimary,
                ),
              ),
            ),
            if (canEdit)
              if (compact) ...[
                IconButton(
                  key: const Key('teams-create'),
                  tooltip: 'حلقة جديدة',
                  onPressed: onCreate,
                  icon: const Icon(Icons.add, size: 20),
                ),
                IconButton(
                  key: const Key('teams-types'),
                  tooltip: 'أنواع الحلقات',
                  onPressed: onManageTypes,
                  icon: const Icon(Icons.category_outlined, size: 20),
                ),
              ] else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      key: const Key('teams-create'),
                      onPressed: onCreate,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('حلقة جديدة'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                    IconButton(
                      key: const Key('teams-types'),
                      tooltip: 'أنواع الحلقات',
                      onPressed: onManageTypes,
                      icon: const Icon(Icons.category_outlined, size: 20),
                    ),
                  ],
                ),
          ],
        );
      },
    );
  }
}

/// Icon mapping for a team type. The server `kind` is free-form, so unknown
/// kinds fall back to the type's write switches before the generic hub icon.
IconData _typeIcon(String? kind, TeamTypePermissions permissions) {
  return switch ((kind ?? '').trim().toLowerCase()) {
    'quran' ||
    'qurantasmi' ||
    'memorization' ||
    'hifz' => Icons.menu_book_outlined,
    'matn' => Icons.auto_stories_outlined,
    'tajweed' || 'recitation' => Icons.record_voice_over_outlined,
    'points' || 'rewards' => Icons.stars_outlined,
    'attendance' => Icons.how_to_reg_outlined,
    _ when permissions.quranTasmi => Icons.menu_book_outlined,
    _ when permissions.matn => Icons.auto_stories_outlined,
    _ when permissions.attendance => Icons.how_to_reg_outlined,
    _ when permissions.points => Icons.stars_outlined,
    _ => Icons.hub_outlined,
  };
}

/// Horizontal team-type filter chip.
class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final foreground = selected ? tokens.brandText : tokens.textSecondary;
    final shape = RaqimRadii.squircle(
      RaqimRadii.r1,
      side: BorderSide(
        color: selected ? tokens.brandBorder : tokens.borderStructural,
      ),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44, maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: ShapeDecoration(
            color: selected ? tokens.brandTint : tokens.surfaceCard,
            shape: shape,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: foreground,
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

class _TeamTile extends StatelessWidget {
  const _TeamTile({required this.team, required this.onTap, this.onEdit});

  final AdminTeamRow team;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final teacher = team.teacherName.trim().isEmpty
        ? 'بلا معلم'
        : team.teacherName;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: tokens.brandTint,
            child: Icon(
              _typeIcon(team.typeKind, team.typePermissions),
              size: 18,
              color: tokens.brandText,
            ),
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
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${team.typeName} · $teacher',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconCount(
                      icon: Icons.groups_outlined,
                      value: team.studentsCount,
                      tooltip: 'الطلاب',
                      color: tokens.infoLight,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (onEdit != null)
            IconButton(
              key: Key('team-edit-${team.id}'),
              tooltip: 'تعديل الحلقة',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              visualDensity: VisualDensity.compact,
            ),
          Icon(Icons.chevron_left, color: tokens.borderStructural),
        ],
      ),
    );
  }
}

// ── Teachers ───────────────────────────────────────────────────────────────

class AdminPeopleTeachersPane extends StatelessWidget {
  const AdminPeopleTeachersPane({
    super.key,
    required this.revision,
    required this.openRoute,
  });

  final int revision;
  final Future<void> Function(String path) openRoute;

  @override
  Widget build(BuildContext context) {
    final repo = AdminRepositoryScope.of(context);
    return AsyncSection<List<AdminTeacherRow>>(
      cacheKey: 'admin-people-teachers',
      revision: revision,
      load: repo.teachers,
      skeleton: const _ListSkeleton(),
      builder: (context, teachers) {
        if (teachers.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: const [
              Padding(
                padding: EdgeInsets.only(top: 40),
                child: AdminEmptyHint(
                  icon: Icons.school_outlined,
                  message: 'لا مدرسون بعد',
                ),
              ),
            ],
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            ResponsiveGrid(
              minItemWidth: 320,
              maxColumns: 2,
              children: [
                for (final teacher in teachers)
                  TeacherTile(
                    teacher: teacher,
                    onTap: () => openRoute(
                      '/admin/teachers/${Uri.encodeComponent(teacher.name)}',
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Teacher row design kept public so the teachers screen can reuse it.
class TeacherTile extends StatelessWidget {
  const TeacherTile({super.key, required this.teacher, required this.onTap});

  final AdminTeacherRow teacher;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final name = teacher.name.trim();
    final initial = name.isEmpty ? '؟' : name.characters.first;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: tokens.infoTint,
            child: Text(
              initial,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.accentMatn,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name.isEmpty ? 'مدرس بدون اسم' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconCount(
                icon: Icons.hub_outlined,
                value: teacher.teamsCount,
                tooltip: 'الحلقات',
                color: tokens.brandText,
              ),
            ],
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_left, color: tokens.borderStructural),
        ],
      ),
    );
  }
}

// ── Shared bits ────────────────────────────────────────────────────────────

/// Row list placeholder shaped like a compact person/team card.
class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        for (var i = 0; i < 5; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Skeleton(width: 36, height: 36, radius: 18),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Skeleton(height: 14),
                        const SizedBox(height: 8),
                        const Skeleton(height: 11, width: 120),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Skeleton(width: 18, height: 18, radius: 4),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Placeholder for the horizontal team-type strip.
class _ChipsSkeleton extends StatelessWidget {
  const _ChipsSkeleton();

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Skeleton(
                width: 88,
                height: 44,
                radius: tokens.radiusSmall,
              ),
            ),
        ],
      ),
    );
  }
}
