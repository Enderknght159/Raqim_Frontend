import 'package:flutter/material.dart';

import '../../../../core/state/section_loader.dart';
import '../../../../core/storage/screen_cache.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_grid.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/permissions.dart';
import '../../data/admin_repository.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import 'admin_empty_hint.dart';

/// The content asset families edited from «المحتوى».
enum ContentAssetKind { matn, subject, levels }

/// Parses the `type` query parameter of `/admin/assets`.
///
/// Legacy `?type=distributable` links (and any unknown value) resolve to
/// `null`, and the caller falls back to matns.
ContentAssetKind? contentAssetKindFromType(String? value) => switch (value) {
  'matn' => ContentAssetKind.matn,
  'subject' => ContentAssetKind.subject,
  'levels' => ContentAssetKind.levels,
  _ => null,
};

extension ContentAssetKindX on ContentAssetKind {
  /// Query value accepted by `/admin/assets?type=…`.
  String get typeParam => switch (this) {
    ContentAssetKind.matn => 'matn',
    ContentAssetKind.subject => 'subject',
    ContentAssetKind.levels => 'levels',
  };

  String get label => switch (this) {
    ContentAssetKind.matn => 'المتون',
    ContentAssetKind.subject => 'المواد',
    ContentAssetKind.levels => 'المستويات',
  };

  String get module => switch (this) {
    ContentAssetKind.matn => 'matn',
    ContentAssetKind.subject => 'exams',
    ContentAssetKind.levels => 'exams',
  };

  IconData get icon => switch (this) {
    ContentAssetKind.matn => Icons.menu_book_outlined,
    ContentAssetKind.subject => Icons.book_outlined,
    ContentAssetKind.levels => Icons.layers_outlined,
  };

  String get addTitle => switch (this) {
    ContentAssetKind.matn => 'متن جديد',
    ContentAssetKind.subject => 'مادة جديدة',
    ContentAssetKind.levels => 'مستوى جديد',
  };

  String get editTitle => switch (this) {
    ContentAssetKind.matn => 'تعديل المتن',
    ContentAssetKind.subject => 'تعديل مادة',
    ContentAssetKind.levels => 'تعديل المستوى',
  };

  String get deleteNoun => switch (this) {
    ContentAssetKind.matn => 'المتن',
    ContentAssetKind.subject => 'المادة',
    ContentAssetKind.levels => 'المستوى',
  };

  String get emptyText => switch (this) {
    ContentAssetKind.matn => 'لا متون بعد',
    ContentAssetKind.subject => 'لا مواد بعد',
    ContentAssetKind.levels => 'لا مستويات بعد',
  };

  String get errorText => switch (this) {
    ContentAssetKind.matn => 'تعذر تحميل المتون',
    ContentAssetKind.subject => 'تعذر تحميل المواد',
    ContentAssetKind.levels => 'تعذر تحميل المستويات',
  };

  Future<List<AdminContentItem>> load(AdminRepository repo) => switch (this) {
    ContentAssetKind.matn => repo.matns(),
    ContentAssetKind.subject => repo.subjects(),
    ContentAssetKind.levels => throw UnsupportedError(
      'levels are loaded through AdminRepository.levels',
    ),
  };
}

/// Subjects together with the levels payload used for grouping.
typedef _SubjectBundle = ({
  List<AdminContentItem> subjects,
  List<AdminLevel> levels,
});

const int _filterAll = -1;
const int _filterUngrouped = -2;

/// Loads [kind] once and stores its payload in the shared [ScreenCache] under
/// the same keys [ContentAssetsSection] reads (15s TTL), returning the item
/// count.
///
/// The «المحتوى» cover calls this once per visible family so its chips show
/// real counts; the mounted section then paints straight from the cache
/// without issuing a second request.
Future<int> prefetchContentAssets(
  AdminRepository repo,
  ContentAssetKind kind,
) async {
  switch (kind) {
    case ContentAssetKind.matn:
      final items = await repo.matns();
      ScreenCache.instance.write('admin-assets-matn', items);
      return items.length;
    case ContentAssetKind.subject:
      final subjects = await repo.subjects();
      final levels = await repo.levels();
      ScreenCache.instance.write(
        'admin-assets-subject',
        (subjects: subjects, levels: levels),
      );
      ScreenCache.instance.write('admin-assets-levels', levels);
      return subjects.length;
    case ContentAssetKind.levels:
      final levels = await repo.levels();
      ScreenCache.instance.write('admin-assets-levels', levels);
      return levels.length;
  }
}

/// One content family rendered as a header + grid, shared by the «المحتوى»
/// segments and the standalone `/admin/assets` screen.
///
/// Owns its add/edit/delete sheets, the 15s cache key, pull-to-refresh and the
/// per-module view/edit/delete guards, so both surfaces stay identical.
class ContentAssetsSection extends StatefulWidget {
  const ContentAssetsSection({
    super.key,
    required this.kind,
    this.revision = 0,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 32),
    this.onCountChanged,
  });

  final ContentAssetKind kind;

  /// Bumped by a parent that needs to force a reload.
  final int revision;

  final EdgeInsetsGeometry padding;

  /// Called with the loaded item count whenever it changes (used by the
  /// «المحتوى» cover to keep its per-family chips in sync after edits).
  final ValueChanged<int>? onCountChanged;

  @override
  State<ContentAssetsSection> createState() => _ContentAssetsSectionState();
}

class _ContentAssetsSectionState extends State<ContentAssetsSection> {
  /// Bumped after every write so the list refetches.
  int _revision = 0;

  /// Subject level filter: [_filterAll], [_filterUngrouped] or a level id.
  int _filter = _filterAll;

  /// Last count reported per family so listeners only see real changes.
  final Map<ContentAssetKind, int> _reportedCounts = {};

  @override
  void didUpdateWidget(covariant ContentAssetsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind) _filter = _filterAll;
  }

  void _reportCount(ContentAssetKind kind, int count) {
    if (_reportedCounts[kind] == count) return;
    _reportedCounts[kind] = count;
    final callback = widget.onCountChanged;
    if (callback == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback(count);
    });
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  /// After an add/edit/delete the reloaded result pops in ([RaqimFadePop]);
  /// the first load relies on the per-card [RaqimReveal] stagger instead.
  Widget _resultPop(Widget child) {
    if (_revision == 0) return child;
    return RaqimFadePop(
      key: ValueKey('content-result-${widget.kind.typeParam}-$_revision'),
      child: child,
    );
  }

  Future<void> _refresh() async => _reload();

  void _invalidateOtherCaches() {
    final cache = ScreenCache.instance;
    cache.remove('admin-assets-matn');
    cache.remove('admin-assets-subject');
    cache.remove('admin-assets-levels');
    cache.remove('admin-exam-subjects');
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    if (!canViewModule(context, kind.module)) {
      return AdminEmptyHint(
        icon: Icons.lock_outline,
        message: 'لا صلاحية لعرض ${kind.label}',
      );
    }
    final canEdit = canEditModule(context, kind.module);
    final canDelete = canDeleteModule(context, kind.module);
    final repo = AdminRepositoryScope.of(context);
    // Inside a parent vertical scroll view (the «المحتوى» cover scaffold
    // slivers) lay out flat: no nested vertical scrollable or refresh
    // indicator. Standalone surfaces keep their own pull-to-refresh list.
    final embedded = Scrollable.maybeOf(context, axis: Axis.vertical) != null;
    final children = <Widget>[
      SectionHeader(
        icon: kind.icon,
        title: kind.label,
        trailing: TextButton.icon(
          onPressed: canEdit ? _add : null,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('إضافة'),
        ),
      ),
      const SizedBox(height: 8),
      switch (kind) {
        ContentAssetKind.matn => _matnsBody(
          repo,
          canEdit: canEdit,
          canDelete: canDelete,
        ),
        ContentAssetKind.subject => _subjectsBody(
          repo,
          canEdit: canEdit,
          canDelete: canDelete,
        ),
        ContentAssetKind.levels => _levelsBody(
          repo,
          canEdit: canEdit,
          canDelete: canDelete,
        ),
      },
    ];
    if (embedded) {
      return Padding(
        padding: widget.padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        children: children,
      ),
    );
  }

  Widget _matnsBody(
    AdminRepository repo, {
    required bool canEdit,
    required bool canDelete,
  }) {
    final kind = ContentAssetKind.matn;
    return AsyncSection<List<AdminContentItem>>(
      key: const ValueKey(ContentAssetKind.matn),
      cacheKey: 'admin-assets-${kind.typeParam}',
      cacheTtl: const Duration(seconds: 15),
      revision: widget.revision + _revision,
      skeleton: const SectionSkeleton(height: 44, lines: 1),
      errorBuilder: (context, retry) =>
          SectionError(onRetry: retry, message: kind.errorText),
      load: () => kind.load(repo),
      builder: (context, items) {
        _reportCount(kind, items.length);
        return _resultPop(
          items.isEmpty
              ? AdminEmptyHint(icon: kind.icon, message: kind.emptyText)
              : _itemsGrid(
                  items,
                  onEdit: canEdit ? _edit : null,
                  onDelete: canDelete ? _delete : null,
                ),
        );
      },
    );
  }

  Widget _subjectsBody(
    AdminRepository repo, {
    required bool canEdit,
    required bool canDelete,
  }) {
    final kind = ContentAssetKind.subject;
    return AsyncSection<_SubjectBundle>(
      key: const ValueKey(ContentAssetKind.subject),
      cacheKey: 'admin-assets-${kind.typeParam}',
      cacheTtl: const Duration(seconds: 15),
      revision: widget.revision + _revision,
      skeleton: const SectionSkeleton(height: 44, lines: 1),
      errorBuilder: (context, retry) =>
          SectionError(onRetry: retry, message: kind.errorText),
      load: () async {
        final subjects = await repo.subjects();
        final levels = await repo.levels();
        return (subjects: subjects, levels: levels);
      },
      builder: (context, data) {
        _reportCount(kind, data.subjects.length);
        final levels = _sortLevels(data.levels);
        // No levels yet: keep the original flat list untouched.
        if (levels.isEmpty) {
          return _resultPop(
            data.subjects.isEmpty
                ? AdminEmptyHint(icon: kind.icon, message: kind.emptyText)
                : _itemsGrid(
                    data.subjects,
                    onEdit: canEdit ? _edit : null,
                    onDelete: canDelete ? _delete : null,
                  ),
          );
        }
        return _resultPop(
          _groupedSubjects(
            data.subjects,
            levels,
            canEdit: canEdit,
            canDelete: canDelete,
          ),
        );
      },
    );
  }

  Widget _levelsBody(
    AdminRepository repo, {
    required bool canEdit,
    required bool canDelete,
  }) {
    final kind = ContentAssetKind.levels;
    return AsyncSection<List<AdminLevel>>(
      key: const ValueKey(ContentAssetKind.levels),
      cacheKey: 'admin-assets-levels',
      cacheTtl: const Duration(seconds: 15),
      revision: widget.revision + _revision,
      skeleton: const SectionSkeleton(height: 44, lines: 1),
      errorBuilder: (context, retry) =>
          SectionError(onRetry: retry, message: kind.errorText),
      load: () => repo.levels(),
      builder: (context, levels) {
        _reportCount(kind, levels.length);
        if (levels.isEmpty) {
          return _resultPop(
            AdminEmptyHint(icon: kind.icon, message: kind.emptyText),
          );
        }
        final sorted = _sortLevels(levels);
        return _resultPop(
          ResponsiveGrid(
            minItemWidth: 280,
            maxColumns: 3,
            children: [
              for (var i = 0; i < sorted.length; i++)
                RaqimReveal(
                  index: i,
                  child: _levelCard(
                    sorted[i],
                    canEdit: canEdit,
                    canDelete: canDelete,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  List<AdminLevel> _sortLevels(List<AdminLevel> levels) {
    final sorted = [...levels];
    sorted.sort((a, b) {
      final byOrder = a.order.compareTo(b.order);
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });
    return sorted;
  }

  Widget _levelCard(
    AdminLevel level, {
    required bool canEdit,
    required bool canDelete,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      key: ValueKey('level-card-${level.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      onTap: canEdit ? () => _editLevel(level) : null,
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    level.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'المواد: ${level.subjectsCount}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                  if ((level.note ?? '').isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      level.note!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'حذف',
            icon: const Icon(Icons.delete_outline, size: 20),
            color: tokens.dangerText,
            onPressed: canDelete ? () => _deleteLevel(level) : null,
          ),
          Icon(Icons.chevron_left, color: tokens.borderStructural),
        ],
      ),
    );
  }

  Widget _groupedSubjects(
    List<AdminContentItem> subjects,
    List<AdminLevel> levels, {
    required bool canEdit,
    required bool canDelete,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final levelIds = {for (final l in levels) l.id};
    final groups = <({int key, String title, List<AdminContentItem> items})>[
      for (final level in levels)
        (
          key: level.id,
          title: level.name,
          items: [
            for (final s in subjects)
              if (s.levelId == level.id) s,
          ],
        ),
      (
        key: _filterUngrouped,
        title: 'بدون مستوى',
        items: [
          for (final s in subjects)
            if (s.levelId == null || !levelIds.contains(s.levelId)) s,
        ],
      ),
    ];
    final filter =
        _filter == _filterAll ||
            _filter == _filterUngrouped ||
            levelIds.contains(_filter)
        ? _filter
        : _filterAll;
    final visible = filter == _filterAll
        ? groups
        : [
            for (final g in groups)
              if (g.key == filter) g,
          ];
    final onEdit = canEdit ? _edit : null;
    final onDelete = canDelete ? _delete : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filterChips(levels, filter),
        const SizedBox(height: 12),
        for (final group in visible) ...[
          Text(
            '${group.title} · ${group.items.length}',
            key: ValueKey('level-group-${group.key}'),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (group.items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'لا مواد في هذه المجموعة',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _itemsGrid(
                group.items,
                onEdit: onEdit,
                onDelete: onDelete,
              ),
            ),
        ],
      ],
    );
  }

  Widget _filterChips(List<AdminLevel> levels, int filter) {
    Widget chip(int key, String label) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: ChoiceChip(
          key: ValueKey('level-filter-$key'),
          label: Text(label),
          selected: filter == key,
          onSelected: (_) => setState(() => _filter = key),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(_filterAll, 'الكل'),
          for (final level in levels) chip(level.id, level.name),
          chip(_filterUngrouped, 'بدون مستوى'),
        ],
      ),
    );
  }

  Widget _itemsGrid(
    List<AdminContentItem> items, {
    ValueChanged<AdminContentItem>? onEdit,
    Future<void> Function(AdminContentItem)? onDelete,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return ResponsiveGrid(
      minItemWidth: 280,
      maxColumns: 3,
      children: [
        for (var i = 0; i < items.length; i++)
          RaqimReveal(
            index: i,
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              onTap: onEdit == null ? null : () => onEdit(items[i]),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            items[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if ((items[i].subtitle ?? '').isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              items[i].subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: tokens.textMuted),
                            ),
                          ],
                          if ((items[i].levelName ?? '').isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'المستوى: ${items[i].levelName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: tokens.textMuted),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'حذف',
                    icon: const Icon(Icons.delete_outline, size: 20),
                    color: tokens.dangerText,
                    onPressed: onDelete == null
                        ? null
                        : () => onDelete(items[i]),
                  ),
                  Icon(Icons.chevron_left, color: tokens.borderStructural),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _add() async {
    switch (widget.kind) {
      case ContentAssetKind.matn:
        await _matnSheet();
      case ContentAssetKind.subject:
        await _simpleSheet();
      case ContentAssetKind.levels:
        await _levelSheet();
    }
    _invalidateOtherCaches();
    _reload();
  }

  Future<void> _edit(AdminContentItem item) async {
    switch (widget.kind) {
      case ContentAssetKind.matn:
        await _matnSheet(item: item);
      case ContentAssetKind.subject:
        await _simpleSheet(item: item);
      case ContentAssetKind.levels:
        await _levelSheet();
    }
    _invalidateOtherCaches();
    _reload();
  }

  Future<void> _delete(AdminContentItem item) async {
    final kind = widget.kind;
    final confirmed = await showRaqimDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حذف ${kind.deleteNoun} «${item.name}»'),
        content: const Text('لا يمكن التراجع عن الحذف. متابعة؟'),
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
    if (confirmed != true || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    switch (kind) {
      case ContentAssetKind.matn:
        await repo.deleteMatn(item.id);
      case ContentAssetKind.subject:
        await repo.deleteSubject(item.id);
      case ContentAssetKind.levels:
        await repo.deleteLevel(item.id);
    }
    _invalidateOtherCaches();
    _reload();
  }

  Future<void> _deleteLevel(AdminLevel level) async {
    final confirmed = await showRaqimDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حذف المستوى «${level.name}»'),
        content: const Text(
          'ستصبح مواد هذا المستوى بدون مستوى. لا يمكن التراجع عن الحذف. متابعة؟',
        ),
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
    if (confirmed != true || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    await repo.deleteLevel(level.id);
    _invalidateOtherCaches();
    _reload();
  }

  Future<void> _editLevel(AdminLevel level) async {
    await _levelSheet(level: level);
    _invalidateOtherCaches();
    _reload();
  }

  Future<void> _levelSheet({AdminLevel? level}) async {
    final repo = AdminRepositoryScope.of(context);
    final name = TextEditingController(text: level?.name ?? '');
    final order = TextEditingController(
      text: level == null ? '' : '${level.order}',
    );
    final note = TextEditingController(text: level?.note ?? '');
    var error = '';
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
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
                level == null ? 'مستوى جديد' : 'تعديل المستوى',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'الاسم'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: order,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'الترتيب (اختياري)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                ),
              ),
              if (error.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  error,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(
                      context,
                    ).extension<AppTokens>()!.dangerText,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AppButton(
                label: level == null ? 'إضافة' : 'حفظ',
                onPressed: () async {
                  final trimmedName = name.text.trim();
                  if (trimmedName.isEmpty) {
                    setSheetState(() => error = 'اسم المستوى مطلوب');
                    return;
                  }
                  final orderText = order.text.trim();
                  int? orderValue;
                  if (orderText.isNotEmpty) {
                    orderValue = int.tryParse(orderText);
                    if (orderValue == null || orderValue < 0) {
                      setSheetState(
                        () => error =
                            'الترتيب يجب أن يكون رقمًا صحيحًا 0 أو أكثر',
                      );
                      return;
                    }
                  }
                  final noteText = note.text.trim();
                  final noteValue = noteText.isEmpty ? null : noteText;
                  try {
                    if (level == null) {
                      await repo.addLevel(
                        trimmedName,
                        order: orderValue,
                        note: noteValue,
                      );
                    } else {
                      await repo.updateLevel(
                        level.id,
                        trimmedName,
                        order: orderValue,
                        note: noteValue,
                      );
                    }
                  } catch (_) {
                    setSheetState(() => error = 'تعذر حفظ المستوى');
                    return;
                  }
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _matnSheet({AdminContentItem? item}) async {
    final repo = AdminRepositoryScope.of(context);
    final name = TextEditingController(text: item?.name ?? '');
    var pointsPerVerse = 1;
    var totalVerses = 10;
    if (item != null) {
      final match = RegExp(
        r'(\d+) نقطة/بيت · (\d+) بيت',
      ).firstMatch(item.subtitle ?? '');
      if (match != null) {
        pointsPerVerse = int.tryParse(match.group(1)!) ?? 1;
        totalVerses = int.tryParse(match.group(2)!) ?? 10;
      }
    }
    final points = TextEditingController(text: '$pointsPerVerse');
    final verses = TextEditingController(text: '$totalVerses');
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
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
              item == null ? 'متن جديد' : 'تعديل المتن',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'الاسم'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: points,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'نقاط/بيت'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: verses,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'عدد الأبيات'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppButton(
              label: item == null ? 'إضافة' : 'حفظ',
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                if (item == null) {
                  await repo.addMatn(
                    name.text.trim(),
                    int.tryParse(points.text) ?? 1,
                    int.tryParse(verses.text) ?? 10,
                  );
                } else {
                  await repo.updateMatn(
                    item.id,
                    name.text.trim(),
                    int.tryParse(points.text) ?? 1,
                    int.tryParse(verses.text) ?? 10,
                  );
                }
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _simpleSheet({AdminContentItem? item}) async {
    final repo = AdminRepositoryScope.of(context);
    final kind = widget.kind;
    final name = TextEditingController(text: item?.name ?? '');
    final note = TextEditingController(text: item?.subtitle ?? '');
    var levels = const <AdminLevel>[];
    try {
      levels = _sortLevels(await repo.levels());
    } catch (_) {
      levels = const [];
    }
    if (!mounted) return;
    var selectedLevel =
        item?.levelId != null && levels.any((l) => l.id == item!.levelId)
        ? item!.levelId!
        : 0;
    var error = '';
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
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
                item == null ? kind.addTitle : kind.editTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'الاسم'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'الكتاب'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                key: const Key('subject-level-field'),
                initialValue: selectedLevel,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'المستوى (اختياري)',
                ),
                items: [
                  const DropdownMenuItem<int>(
                    value: 0,
                    child: Text('بدون مستوى'),
                  ),
                  for (final level in levels)
                    DropdownMenuItem<int>(
                      value: level.id,
                      child: Text(
                        level.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) =>
                    setSheetState(() => selectedLevel = value ?? 0),
              ),
              if (error.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  error,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(
                      context,
                    ).extension<AppTokens>()!.dangerText,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AppButton(
                label: item == null ? 'إضافة' : 'حفظ',
                onPressed: () async {
                  if (name.text.trim().isEmpty) {
                    setSheetState(() => error = 'اسم المادة مطلوب');
                    return;
                  }
                  final noteValue = note.text.trim().isEmpty
                      ? null
                      : note.text.trim();
                  final levelId = selectedLevel == 0 ? null : selectedLevel;
                  try {
                    if (item == null) {
                      await repo.addSubject(
                        name.text.trim(),
                        noteValue,
                        levelId: levelId,
                      );
                    } else {
                      await repo.updateSubject(
                        item.id,
                        name.text.trim(),
                        noteValue,
                        levelId: levelId,
                      );
                    }
                  } catch (_) {
                    setSheetState(() => error = 'تعذر حفظ المادة');
                    return;
                  }
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
