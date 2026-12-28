import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_grid.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/permissions.dart';
import '../../data/admin_refresh.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import '../widgets/course_metrics_panel.dart';
import '../widgets/team_manager_sheet.dart';

/// E8 — Teams & teachers (unified card): teams · teachers · team types.
/// Tapping a team opens its student preview with bulk add/remove
/// (multi-select like messaging apps, or search/barcode).
///
/// Pushed from the «الطلاب والحلقات» destination (prototype `d5-students`
/// teams segment), so it wears the `RaqimCoverScaffold` frame: green cover
/// 260 with the prototype hello text, chips and the waving character, a back
/// bar, and the rounded sheet holding the three sections.
class AdminTeamsScreen extends StatefulWidget {
  const AdminTeamsScreen({super.key});

  @override
  State<AdminTeamsScreen> createState() => _AdminTeamsScreenState();
}

class _AdminTeamsScreenState extends State<AdminTeamsScreen> {
  /// Bumped after every write and by [AdminRefresh] so all sections reload.
  int _revision = 0;
  bool _addingTeam = false;

  @override
  void initState() {
    super.initState();
    AdminRefresh.instance.addListener(_onOrgChanged);
  }

  @override
  void dispose() {
    AdminRefresh.instance.removeListener(_onOrgChanged);
    super.dispose();
  }

  void _onOrgChanged() {
    if (!mounted) return;
    _reload();
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _revision++);
  }

  /// Shared `d5-students` frame: green cover 260, back bar with the add-team
  /// action, waving `wave-hi` bob character and the page slivers.
  Widget _frame({
    required List<Widget> slivers,
    required bool canEdit,
  }) {
    return RaqimCoverScaffold(
      coverHeight: 260,
      backdrop: RaqimBackdropVariant.green,
      showBack: true,
      title: 'الحلقات والمعلمون',
      actions: [
        if (canEdit)
          _AddTeamBarButton(
            key: const Key('legacy-add-team'),
            tooltip: _addingTeam ? 'جارٍ تجهيز النموذج…' : 'إضافة حلقة',
            onTap: _addingTeam ? null : _addTeam,
          ),
      ],
      onRefresh: _refresh,
      cover: const _TeamsCover(),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        ...slivers,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = canEditModule(context, 'teams');
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return _frame(
      canEdit: canEdit,
      slivers: _sectionSlivers(context, tokens, canEdit),
    );
  }

  List<Widget> _sectionSlivers(
    BuildContext context,
    AppTokens tokens,
    bool canEdit,
  ) {
    return [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!canEdit)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  key: const Key('legacy-teams-readonly'),
                  children: [
                    Icon(Icons.lock_outline, size: 16, color: tokens.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'وضع العرض فقط — لا صلاحية لتعديل الحلقات.',
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: tokens.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SectionHeader(icon: Icons.hub_outlined, title: 'الحلقات'),
            const SizedBox(height: 8),
            RaqimReveal(
              index: 0,
              child: AsyncSection<List<AdminTeamRow>>(
                cacheKey: 'admin-teams',
                cacheTtl: const Duration(seconds: 15),
                revision: _revision,
                skeleton: const SectionSkeleton(height: 44, lines: 1),
                errorBuilder: (context, retry) =>
                    SectionError(onRetry: retry, message: 'تعذر تحميل الحلقات'),
                load: () => AdminRepositoryScope.of(context).teams(),
                builder: (context, teams) => ResponsiveGrid(
                  minItemWidth: 340,
                  maxColumns: 2,
                  children: [for (final t in teams) _teamTile(context, t)],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SectionHeader(icon: Icons.school_outlined, title: 'المعلمون'),
            const SizedBox(height: 8),
            RaqimReveal(
              index: 1,
              child: AsyncSection<List<AdminTeacherRow>>(
                cacheKey: 'admin-teams-teachers',
                cacheTtl: const Duration(seconds: 15),
                revision: _revision,
                delay: const Duration(milliseconds: 60),
                skeleton: const SectionSkeleton(height: 44, lines: 1),
                errorBuilder: (context, retry) =>
                    SectionError(onRetry: retry, message: 'تعذر تحميل المعلمين'),
                load: () => AdminRepositoryScope.of(context).teachers(),
                builder: (context, teachers) => teachers.isEmpty
                    ? Text(
                        'لا معلمون',
                        style: RaqimType.styleOf(
                          RaqimType.body,
                          color: tokens.textSecondary,
                        ),
                      )
                    : ResponsiveGrid(
                        minItemWidth: 340,
                        maxColumns: 2,
                        children: [
                          for (final t in teachers) _teacherTile(context, t),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            RaqimReveal(
              index: 2,
              child: SectionHeader(
                icon: Icons.category_outlined,
                title: 'أنواع الحلقات',
                trailing: canEdit
                    ? TextButton.icon(
                        key: const Key('legacy-add-type'),
                        onPressed: _addType,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('إضافة'),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            RaqimReveal(
              index: 3,
              child: AsyncSection<List<AdminContentItem>>(
                cacheKey: 'admin-teams-types',
                cacheTtl: const Duration(seconds: 15),
                revision: _revision,
                delay: const Duration(milliseconds: 120),
                skeleton: const SectionSkeleton(height: 40, lines: 1),
                errorBuilder: (context, retry) => SectionError(
                  onRetry: retry,
                  message: 'تعذر تحميل أنواع الحلقات',
                ),
                load: () => AdminRepositoryScope.of(context).teamTypes(),
                builder: (context, types) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final ty in types)
                      _typeChip(context, ty, canEdit: canEdit),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ];
  }

  /// Team-type chip. Deletion is a teams write and is never offered for a
  /// system type; non-editors get a plain read-only chip.
  Widget _typeChip(
    BuildContext context,
    AdminContentItem ty, {
    required bool canEdit,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final deletable = canEdit && !ty.teamTypeIsSystem;
    final chip = Container(
      alignment: Alignment.center,
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: tokens.infoTint,
        shape: RaqimRadii.squircle(
          RaqimRadii.sm,
          side: BorderSide(color: tokens.infoLight),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            ty.name,
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: tokens.info,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
          if (deletable) ...[
            const SizedBox(width: 6),
            Icon(Icons.close, size: 14, color: tokens.info),
          ] else if (ty.teamTypeIsSystem) ...[
            const SizedBox(width: 6),
            Icon(Icons.lock_outline, size: 13, color: tokens.info),
          ],
        ],
      ),
    );
    if (!deletable) {
      return Tooltip(
        message: ty.teamTypeIsSystem ? 'نوع أساسي — لا يُحذف' : 'عرض فقط',
        child: chip,
      );
    }
    return Tooltip(
      message: 'حذف نوع الحلقة',
      triggerMode: TooltipTriggerMode.longPress,
      child: InkWell(
        key: Key('legacy-type-delete-${ty.id}'),
        borderRadius: BorderRadius.circular(RaqimRadii.sm),
        onTap: () => _deleteType(ty),
        child: chip,
      ),
    );
  }

  Future<void> _deleteType(AdminContentItem ty) async {
    // The legacy route can be opened directly, so re-check the write guard.
    if (!canEditModule(context, 'teams')) return;
    if (ty.teamTypeIsSystem) return;
    final repo = AdminRepositoryScope.of(context);
    // The teams list loads in its own section; re-read it to know whether the
    // type is still in use before deleting.
    final List<AdminTeamRow> teams;
    try {
      teams = await repo.teams();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('تعذّر التحقق من استخدام النوع: $error')),
        );
      return;
    }
    if (!mounted) return;
    final inUse = teams.where((t) => t.typeName == ty.name).length;
    if (inUse > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'النوع «${ty.name}» مستخدم في $inUse حلقة — انقله أولًا',
          ),
        ),
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف نوع الحلقة'),
        content: Text('حذف النوع «${ty.name}»؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    if (!mounted) return;
    await AdminRepositoryScope.of(context).deleteTeamType(ty.id);
    if (!mounted) return;
    _reload();
  }

  Widget _teacherTile(BuildContext context, AdminTeacherRow t) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () =>
          context.push('/admin/teachers/${Uri.encodeComponent(t.name)}'),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: tokens.infoTint,
            child: Text(
              t.name.characters.first,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: tokens.info,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              t.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.bodyLg,
                color: tokens.textPrimary,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconCount(
            icon: Icons.hub_outlined,
            value: t.teamsCount,
            tooltip: 'عدد الحلقات',
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_left, color: tokens.borderStructural),
        ],
      ),
    );
  }

  Widget _teamTile(BuildContext context, AdminTeamRow t) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final teacher = t.teacherName.isEmpty ? 'بلا معلم' : t.teacherName;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => _openTeam(context, t),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: tokens.brandTint,
            child: Icon(Icons.hub, size: 18, color: tokens.brandText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodyLg,
                    color: tokens.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${t.typeName} · $teacher',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: tokens.textMuted,
                  ),
                ),
              ],
            ),
          ),
          IconCount(
            icon: Icons.groups_outlined,
            value: t.studentsCount,
            tooltip: 'عدد الطلاب',
            color: tokens.infoLight,
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_left, color: tokens.borderStructural),
        ],
      ),
    );
  }

  /// Team page (replaces the old bottom sheet): summary, teacher, members.
  Future<void> _openTeam(BuildContext context, AdminTeamRow team) async {
    await context.push('/admin/teams/${team.id}');
    if (!mounted) return;
    _reload();
  }

  Future<void> _addTeam() async {
    if (!canEditModule(context, 'teams')) return;
    if (_addingTeam) return;
    setState(() => _addingTeam = true);
    final repo = AdminRepositoryScope.of(context);
    final name = TextEditingController();
    try {
      final types = await repo.teamTypes();
      final candidates = await repo.teacherCandidates();
      if (!mounted) return;
      var typeId = types.isEmpty ? null : types.first.id;
      var typeName = types.isEmpty ? '' : types.first.name;
      var teacherName = '';
      var submitting = false;
      var error = '';
      await showAppSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => StatefulBuilder(
          builder: (context, setSheetState) => Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 0,
              bottom: 28 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'حلقة جديدة',
                    style: RaqimType.styleOf(
                      RaqimType.h3,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'اسم الحلقة'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: typeName.isEmpty ? null : typeName,
                    decoration: const InputDecoration(
                      labelText: 'النوع (إلزامي)',
                    ),
                    items: [
                      for (final t in types)
                        DropdownMenuItem(value: t.name, child: Text(t.name)),
                    ],
                    onChanged: (v) => setSheetState(() {
                      final picked = types
                          .where((t) => t.name == v)
                          .firstOrNull;
                      typeName = picked?.name ?? typeName;
                      typeId = picked?.id ?? typeId;
                    }),
                  ),
                  if (types.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'أضف نوع حلقة أولًا — لا تُنشأ حلقة بلا نوع.',
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  // Teacher: same searchable picker as the team page, including
                  // the «حساب مدرس جديد» shortcut.
                  InkWell(
                    onTap: () async {
                      final result = await showTeamTeacherPicker(
                        context,
                        repository: repo,
                        candidates: candidates,
                        selected: teacherName,
                      );
                      if (result == null || !context.mounted) return;
                      if (result is TeacherCandidate) {
                        setSheetState(() => teacherName = result.name);
                      } else if (result is String) {
                        setSheetState(() => teacherName = '');
                      }
                    },
                    borderRadius: BorderRadius.circular(RaqimRadii.md),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(RaqimRadii.md),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.school_outlined,
                            size: 20,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              teacherName.isEmpty ? 'اختر المعلم' : teacherName,
                              style: teacherName.isEmpty
                                  ? TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    )
                                  : const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                            ),
                          ),
                          const Icon(Icons.expand_more),
                        ],
                      ),
                    ),
                  ),
                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      error,
                      style: RaqimType.styleOf(
                        RaqimType.label,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  AppButton(
                    label: submitting ? 'جارٍ الإضافة…' : 'إضافة',
                    loading: submitting,
                    onPressed: types.isEmpty || typeId == null || submitting
                        ? null
                        : () async {
                            final trimmed = name.text.trim();
                            if (trimmed.isEmpty) {
                              setSheetState(
                                () => error = 'أدخل اسم الحلقة أولًا.',
                              );
                              return;
                            }
                            setSheetState(() {
                              submitting = true;
                              error = '';
                            });
                            try {
                              await repo.addTeam(
                                name: trimmed,
                                teamTypeId: typeId,
                                typeName: typeName,
                                teacherName: teacherName,
                              );
                              if (context.mounted) Navigator.of(context).pop();
                            } catch (e) {
                              if (!context.mounted) return;
                              setSheetState(() {
                                submitting = false;
                                error = 'تعذّرت إضافة الحلقة: $e';
                              });
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (!mounted) return;
      _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('تعذّر فتح نموذج الحلقة: $error')),
        );
    } finally {
      if (mounted) setState(() => _addingTeam = false);
    }
  }

  Future<void> _addType() async {
    if (!canEditModule(context, 'teams')) return;
    final repo = AdminRepositoryScope.of(context);
    final name = TextEditingController();
    var submitting = false;
    var error = '';
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 0,
            bottom: 28 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'نوع حلقة جديد',
                style: RaqimType.styleOf(
                  RaqimType.h3,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'الاسم'),
              ),
              if (error.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  error,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AppButton(
                label: submitting ? 'جارٍ الإضافة…' : 'إضافة',
                loading: submitting,
                onPressed: submitting
                    ? null
                    : () async {
                        final trimmed = name.text.trim();
                        if (trimmed.isEmpty) {
                          setSheetState(
                            () => error = 'أدخل اسم نوع الحلقة أولًا.',
                          );
                          return;
                        }
                        setSheetState(() {
                          submitting = true;
                          error = '';
                        });
                        try {
                          await repo.addTeamType(trimmed);
                          if (context.mounted) Navigator.of(context).pop();
                        } catch (e) {
                          if (!context.mounted) return;
                          setSheetState(() {
                            submitting = false;
                            error = 'تعذّرت الإضافة: $e';
                          });
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    _reload();
  }
}

/// Cover for `/admin/teams` following the prototype `d5-students` teams
/// visual: kicker + title, the two chips and the waving `wave-hi` character
/// bobbing at the bottom start. Scrolls internally so nothing overflows on
/// 320 px / 1.3 text scale.
class _TeamsCover extends StatelessWidget {
  const _TeamsCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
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
                    kicker: 'إدارة الحلقات',
                    kickerIcon: RaqimIcons.users,
                    title: 'الحلقات',
                    subtitle: 'إدارة كاملة للحلقات وأنواعها ومعلميها.',
                  ),
                  const RaqimCoverChips(
                    children: [
                      RaqimCoverChip(
                        iconName: RaqimIcons.layers,
                        label: 'نوع الحلقة إلزامي',
                      ),
                      RaqimCoverChip(
                        iconName: RaqimIcons.teacher,
                        label: 'المعلم اختياري',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.waveHi,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

/// `.ab-btn` add-team action that keeps the legacy `add_home_outlined` icon
/// and key expected by the existing admin tests while wearing the cover bar
/// button styling (40×40 squircle, white on cover → paper/ink when solid).
class _AddTeamBarButton extends StatelessWidget {
  const _AddTeamBarButton({
    super.key,
    required this.tooltip,
    this.onTap,
  });

  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = (RaqimCoverBarState.maybeOf(context)?.solid ?? 0).clamp(
      0.0,
      1.0,
    );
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
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.55 : 1,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Stack(
              alignment: Alignment.center,
              children: [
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
                Icon(Icons.add_home_outlined, size: 20, color: foreground),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
