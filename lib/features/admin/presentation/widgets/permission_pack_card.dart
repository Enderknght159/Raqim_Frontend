import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/permission_packs.dart';
import 'permission_level_selector.dart';

/// A single permission pack row: one switch, one three-icon level control, one
/// account-scope chip, and a short list of automatic prerequisites.
class PermissionPackCard extends StatelessWidget {
  const PermissionPackCard({
    super.key,
    required this.pack,
    required this.snapshot,
    required this.scopeLabel,
    required this.locked,
    required this.onToggle,
    required this.onLevel,
    required this.onScope,
  });

  final PermissionPack pack;
  final PermissionPackSnapshot snapshot;
  final String scopeLabel;
  final bool locked;
  final ValueChanged<bool> onToggle;
  final ValueChanged<PermissionLevel> onLevel;
  final VoidCallback onScope;

  static const _icons = {
    PermissionPackIcon.attendance: Icons.how_to_reg_outlined,
    PermissionPackIcon.points: Icons.stars_outlined,
    PermissionPackIcon.quran: Icons.auto_stories_outlined,
    PermissionPackIcon.matn: Icons.menu_book_outlined,
    PermissionPackIcon.students: Icons.groups_outlined,
    PermissionPackIcon.teams: Icons.hub_outlined,
    PermissionPackIcon.exams: Icons.workspace_premium_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final enabled = snapshot.enabled;
    final prerequisites = _prerequisiteLabels();
    return Container(
      decoration: ShapeDecoration(
        color: enabled ? tokens.brandTint : tokens.surfaceSubtle,
        shape: RaqimRadii.squircle(
          RaqimRadii.r1,
          side: BorderSide(
            color: enabled ? tokens.brandBorder : tokens.borderStructural,
          ),
        ),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: ShapeDecoration(
                  color: enabled ? tokens.brandTint : tokens.surfaceSubtle,
                  shape: RaqimRadii.squircle(RaqimRadii.r1),
                ),
                child: Icon(
                  _icons[pack.icon] ?? Icons.tune,
                  size: 20,
                  color: enabled ? tokens.brandText : tokens.textMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pack.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      pack.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: tokens.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Switch(
                key: ValueKey('pack-switch-${pack.id}'),
                value: enabled,
                onChanged: locked ? null : onToggle,
              ),
            ],
          ),
          AnimatedSize(
            duration: RaqimMotion.duration(context, RaqimMotion.t2),
            curve: RaqimMotion.soft,
            alignment: Alignment.topCenter,
            child: enabled
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            PermissionLevelSelector(
                              value: snapshot.level,
                              keyPrefix: 'pack-level-${pack.id}',
                              onChanged: locked ? null : onLevel,
                              compact: true,
                            ),
                            PermissionScopeChip(
                              key: ValueKey('pack-scope-${pack.id}'),
                              label: scopeLabel,
                              enabled: !locked,
                              onTap: onScope,
                            ),
                            if (snapshot.partial)
                              StatusBadge(
                                label: 'إعداد جزئي',
                                color: tokens.danger,
                              ),
                          ],
                        ),
                        if (prerequisites.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                Icons.link,
                                size: 13,
                                color: tokens.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'يتضمن تلقائيًا: ${prerequisites.join(' · ')}',
                                  style: RaqimType.styleOf(
                                    RaqimType.caption,
                                    color: tokens.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  List<String> _prerequisiteLabels() {
    if (!snapshot.enabled) return const [];
    final sessionManage =
        pack.fullManagesSessions && snapshot.level == PermissionLevel.full;
    return [
      for (final module in pack.prerequisiteModules)
        permissionPrerequisiteLabel(module, sessionManage: sessionManage),
    ];
  }
}

class PermissionScopeChip extends StatelessWidget {
  const PermissionScopeChip({
    super.key,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        customBorder: RaqimRadii.squircle(RaqimRadii.pill),
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(9, 5, 10, 5),
          decoration: ShapeDecoration(
            color: tokens.surfaceSubtle,
            shape: RaqimRadii.squircle(
              RaqimRadii.pill,
              side: BorderSide(color: tokens.borderStructural),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.filter_alt_outlined,
                size: 14,
                color: enabled ? tokens.brandText : tokens.textMuted,
              ),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: enabled ? tokens.textPrimary : tokens.textMuted,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
