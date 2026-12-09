import 'package:flutter/material.dart';

import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/responsive_grid.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/permissions.dart';
import '../../data/admin_repository.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import 'admin_empty_hint.dart';

/// The content asset families edited from «المحتوى».
enum ContentAssetKind { matn, subject }

/// Parses the `type` query parameter of `/admin/assets`.
///
/// Legacy `?type=distributable` links (and any unknown value) resolve to
/// `null`, and the caller falls back to matns.
ContentAssetKind? contentAssetKindFromType(String? value) => switch (value) {
  'matn' => ContentAssetKind.matn,
  'subject' => ContentAssetKind.subject,
  _ => null,
};

extension ContentAssetKindX on ContentAssetKind {
  /// Query value accepted by `/admin/assets?type=…`.
  String get typeParam => switch (this) {
    ContentAssetKind.matn => 'matn',
    ContentAssetKind.subject => 'subject',
  };

  String get label => switch (this) {
    ContentAssetKind.matn => 'المتون',
    ContentAssetKind.subject => 'المواد',
  };

  String get module => switch (this) {
    ContentAssetKind.matn => 'matn',
    ContentAssetKind.subject => 'exams',
  };

  IconData get icon => switch (this) {
    ContentAssetKind.matn => Icons.menu_book_outlined,
    ContentAssetKind.subject => Icons.book_outlined,
  };

  String get addTitle => switch (this) {
    ContentAssetKind.matn => 'متن جديد',
    ContentAssetKind.subject => 'مادة جديدة',
  };

  String get editTitle => switch (this) {
    ContentAssetKind.matn => 'تعديل المتن',
    ContentAssetKind.subject => 'تعديل مادة',
  };

  String get deleteNoun => switch (this) {
    ContentAssetKind.matn => 'المتن',
    ContentAssetKind.subject => 'المادة',
  };

  String get emptyText => switch (this) {
    ContentAssetKind.matn => 'لا متون بعد',
    ContentAssetKind.subject => 'لا مواد بعد',
  };

  String get errorText => switch (this) {
    ContentAssetKind.matn => 'تعذر تحميل المتون',
    ContentAssetKind.subject => 'تعذر تحميل المواد',
  };

  Future<List<AdminContentItem>> load(AdminRepository repo) => switch (this) {
    ContentAssetKind.matn => repo.matns(),
    ContentAssetKind.subject => repo.subjects(),
  };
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
  });

  final ContentAssetKind kind;

  /// Bumped by a parent that needs to force a reload.
  final int revision;

  final EdgeInsetsGeometry padding;

  @override
  State<ContentAssetsSection> createState() => _ContentAssetsSectionState();
}

class _ContentAssetsSectionState extends State<ContentAssetsSection> {
  /// Bumped after every write so the list refetches.
  int _revision = 0;

  void _reload() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  Future<void> _refresh() async => _reload();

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
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        children: [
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
          AsyncSection<List<AdminContentItem>>(
            key: ValueKey(kind),
            cacheKey: 'admin-assets-${kind.typeParam}',
            cacheTtl: const Duration(seconds: 15),
            revision: widget.revision + _revision,
            skeleton: const SectionSkeleton(height: 44, lines: 1),
            errorBuilder: (context, retry) =>
                SectionError(onRetry: retry, message: kind.errorText),
            load: () => kind.load(repo),
            builder: (context, items) => items.isEmpty
                ? AdminEmptyHint(icon: kind.icon, message: kind.emptyText)
                : _itemsGrid(
                    items,
                    onEdit: canEdit ? _edit : null,
                    onDelete: canDelete ? _delete : null,
                  ),
          ),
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
        for (final it in items)
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            onTap: onEdit == null ? null : () => onEdit(it),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          it.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if ((it.subtitle ?? '').isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            it.subtitle!,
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
                  onPressed: onDelete == null ? null : () => onDelete(it),
                ),
                Icon(Icons.chevron_left, color: tokens.borderStructural),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _add() async {
    if (widget.kind == ContentAssetKind.matn) {
      await _matnSheet();
    } else {
      await _simpleSheet();
    }
    _reload();
  }

  Future<void> _edit(AdminContentItem item) async {
    if (widget.kind == ContentAssetKind.matn) {
      await _matnSheet(item: item);
    } else {
      await _simpleSheet(item: item);
    }
    _reload();
  }

  Future<void> _delete(AdminContentItem item) async {
    final kind = widget.kind;
    final confirmed = await showDialog<bool>(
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
    }
    _reload();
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
            const SizedBox(height: 16),
            AppButton(
              label: item == null ? 'إضافة' : 'حفظ',
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                final noteValue = note.text.trim().isEmpty
                    ? null
                    : note.text.trim();
                if (item == null) {
                  await repo.addSubject(name.text.trim(), noteValue);
                } else {
                  await repo.updateSubject(
                    item.id,
                    name.text.trim(),
                    noteValue,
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
}
