import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/rating_bar.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/permissions.dart';
import '../../../student/domain/models/student_models.dart';
import '../../../student/presentation/widgets/transaction_type_badge.dart';
import '../../domain/admin_models.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'session_record_actions.dart';

/// E3 «سجلات الجلسة»: the records written in this session grouped into
/// memorization · recitation · matn · transactions, with a short preview and
/// «عرض الكل».
///
/// Rows are icon-first and read the structured fields (`editable`,
/// `transactionType`, `pointsValue`) instead of parsing the backend titles.
/// Edit/delete actions are shown per record only when the caller passes the
/// matching callback AND the profile holds `update`/`delete` for the kind's
/// module (memorization · recitation · matn · points).
class SessionRecordsSection extends StatelessWidget {
  const SessionRecordsSection({
    super.key,
    required this.records,
    this.onEdit,
    this.onDelete,
    this.emptyText = 'لا سجلات في هذه الجلسة',
  });

  final List<AdminSessionRecord> records;
  final ValueChanged<AdminSessionRecord>? onEdit;
  final ValueChanged<AdminSessionRecord>? onDelete;
  final String emptyText;

  static const int _groupPreview = 2;

  bool _canEdit(BuildContext context, AdminSessionRecord r) {
    final module = sessionRecordModule(r.kind);
    if (module == null || onEdit == null) return false;
    return canEditModule(context, module);
  }

  bool _canDelete(BuildContext context, AdminSessionRecord r) {
    final module = sessionRecordModule(r.kind);
    if (module == null || onDelete == null) return false;
    return canDeleteModule(context, module);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final groups = _groups(tokens).where((g) => g.items.isNotEmpty).toList();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: SectionHeader(
                  icon: Icons.receipt_long_outlined,
                  title: 'سجلات الجلسة',
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: '${records.length}',
                color: records.isEmpty ? tokens.textMuted : tokens.info,
              ),
            ],
          ),
          if (records.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                emptyText,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            )
          else ...[
            for (var i = 0; i < groups.length; i++)
              _group(context, groups[i], divider: i > 0),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () => _showAll(context, groups),
                child: const Text('عرض الكل'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<_RecordGroup> _groups(AppTokens tokens) {
    const known = {'memorization', 'recitation', 'matn', 'transaction'};
    return [
      _RecordGroup(
        title: 'الحفظ',
        icon: Icons.menu_book,
        color: tokens.brand,
        items: _itemsOf('memorization'),
      ),
      _RecordGroup(
        title: 'التلاوات',
        icon: Icons.record_voice_over_outlined,
        color: tokens.info,
        items: _itemsOf('recitation'),
      ),
      _RecordGroup(
        title: 'المتون',
        icon: Icons.format_quote_outlined,
        color: tokens.accentMatn,
        items: _itemsOf('matn'),
      ),
      _RecordGroup(
        title: 'المعاملات',
        icon: Icons.payments_outlined,
        color: tokens.reward,
        items: _itemsOf('transaction'),
      ),
      _RecordGroup(
        title: 'سجلات أخرى',
        icon: Icons.receipt_long_outlined,
        color: tokens.info,
        items: records.where((r) => !known.contains(r.kind)).toList(),
      ),
    ];
  }

  List<AdminSessionRecord> _itemsOf(String kind) =>
      records.where((r) => r.kind == kind).toList();

  Widget _group(
    BuildContext context,
    _RecordGroup group, {
    required bool divider,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    if (group.items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: divider ? 12 : 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (divider) ...[
            Divider(height: 1, thickness: 1, color: tokens.borderStructural),
            const SizedBox(height: 10),
          ],
          _GroupHeader(group: group),
          const SizedBox(height: 4),
          for (final r in group.items.take(_groupPreview)) _row(context, r),
        ],
      ),
    );
  }

  /// Single-line record row: student name first, then icon + value metrics,
  /// plus a ⋮ menu only when edit/delete is allowed for this record.
  Widget _row(
    BuildContext context,
    AdminSessionRecord r, {
    bool showDetail = false,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final metrics = _metrics(context, r, tokens);
    final canEdit = _canEdit(context, r);
    final canDelete = _canDelete(context, r);
    final detail = showDetail ? _detailOf(r) : null;
    final row = Row(
      children: [
        Expanded(
          child: Text(
            r.studentName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: tokens.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        ...metrics,
        if (canEdit || canDelete) ...[
          const SizedBox(width: 2),
          _actionsMenu(context, r, canEdit: canEdit, canDelete: canDelete),
        ],
      ],
    );
    if (detail == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: row,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row,
          const SizedBox(height: 2),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _actionsMenu(
    BuildContext context,
    AdminSessionRecord r, {
    required bool canEdit,
    required bool canDelete,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return SizedBox(
      width: 28,
      height: 28,
      child: PopupMenuButton<_RecordAction>(
        key: ValueKey('record-menu-${r.kind}-${r.id ?? 0}'),
        tooltip: 'إجراءات السجل',
        padding: EdgeInsets.zero,
        iconSize: 18,
        icon: Icon(Icons.more_vert, size: 18, color: tokens.textMuted),
        onSelected: (action) {
          switch (action) {
            case _RecordAction.edit:
              onEdit?.call(r);
            case _RecordAction.delete:
              onDelete?.call(r);
          }
        },
        itemBuilder: (context) => [
          if (canEdit)
            const PopupMenuItem(
              value: _RecordAction.edit,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.edit_outlined, size: 18),
                title: Text('تعديل'),
              ),
            ),
          if (canDelete)
            PopupMenuItem(
              value: _RecordAction.delete,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_outline, size: 18, color: tokens.danger),
                title: Text(
                  'حذف',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.danger,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Builds the compact icon + value pairs for one record from the structured
  /// fields. Title/subtitle parsing is only a fallback for legacy rows that
  /// carry no `editable`.
  List<Widget> _metrics(
    BuildContext context,
    AdminSessionRecord r,
    AppTokens tokens,
  ) {
    final e = r.editable;
    switch (r.kind) {
      case 'memorization':
        final page = e?.page ?? (e == null ? _firstNumber(r.title) : null);
        final rating = e?.rating ?? (e == null ? _firstNumber(r.subtitle) : null);
        final level = rating == null ? null : _ratingLevel(rating);
        return [
          _metric(
            context,
            icon: Icons.menu_book_outlined,
            color: tokens.brand,
            text: page == null ? 'حفظ' : formatNumber(page),
            tooltip: page == null ? 'حفظ' : 'صفحة ${formatNumber(page)}',
            maxWidth: page == null ? 40 : 46,
          ),
          if (level != null) ...[
            const SizedBox(width: 10),
            _metric(
              context,
              icon: level.icon,
              color: tokens.reward,
              text: level.label,
              tooltip: 'التقييم: ${level.label}',
              maxWidth: 68,
            ),
          ] else if (rating != null) ...[
            const SizedBox(width: 10),
            _metric(
              context,
              icon: Icons.star_outline,
              color: tokens.reward,
              text: formatNumber(rating),
              tooltip: 'التقييم ${formatNumber(rating)}',
              maxWidth: 46,
            ),
          ],
        ];
      case 'recitation':
        final page = e?.page ?? (e == null ? _firstNumber(r.title) : null);
        return [
          _metric(
            context,
            icon: Icons.record_voice_over_outlined,
            color: tokens.info,
            text: page == null ? 'تلاوة' : formatNumber(page),
            tooltip: page == null ? 'تلاوة' : 'تلاوة صفحة ${formatNumber(page)}',
            maxWidth: page == null ? 52 : 46,
          ),
        ];
      case 'matn':
        final name = _matnName(r);
        final parts = r.title.split('—');
        final legacyVerse = e == null
            ? (_firstNumber(r.subtitle) ??
                  _firstNumber(
                    parts.length > 1 ? parts.sublist(1).join('—') : r.title,
                  ))
            : null;
        final verse = e?.lastVerse ?? legacyVerse;
        return [
          _metric(
            context,
            icon: Icons.format_quote_outlined,
            color: tokens.accentMatn,
            text: name,
            tooltip: 'المتن: $name',
            maxWidth: 118,
          ),
          if (verse != null) ...[
            const SizedBox(width: 10),
            _metric(
              context,
              icon: Icons.format_list_numbered,
              color: tokens.accentMatnText,
              text: formatNumber(verse),
              tooltip: 'آخر بيت: ${formatNumber(verse)}',
              maxWidth: 46,
            ),
          ],
        ];
      case 'transaction':
        final legacy = _legacyTransaction(r);
        final type = r.transactionType ?? e?.transactionType ?? legacy.type;
        final points = r.pointsValue ?? e?.pointsValue ?? legacy.points;
        if (type == null) {
          return [
            _metric(
              context,
              icon: Icons.payments_outlined,
              color: tokens.reward,
              text: points == null ? r.title : formatNumber(points),
              tooltip: r.title,
              maxWidth: points == null ? 120 : 52,
            ),
          ];
        }
        return [
          TransactionTypeBadge(type: type, compact: true),
          if (points != null) ...[
            const SizedBox(width: 10),
            PointsValue(type: type, value: points, fontSize: 12),
          ],
        ];
      default:
        final number = _firstNumber(r.title);
        return [
          _metric(
            context,
            icon: _kindIcon(r.kind),
            color: tokens.info,
            text: number == null ? r.title : formatNumber(number),
            tooltip: r.title,
            maxWidth: number == null ? 140 : 52,
          ),
        ];
    }
  }

  Widget _metric(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String text,
    required String tooltip,
    double maxWidth = 120,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Tooltip(
      message: tooltip,
      triggerMode: TooltipTriggerMode.longPress,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Non-repeated extra line used only in the «عرض الكل» sheet (note,
  /// description …).
  String? _detailOf(AdminSessionRecord r) {
    final e = r.editable;
    final subtitle = r.subtitle.trim();
    switch (r.kind) {
      case 'memorization':
        final note = e?.note?.trim();
        if (note != null && note.isNotEmpty) return note;
        if (e != null) return null;
        final parts = subtitle
            .split('·')
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty && !p.startsWith('تقييم'))
            .toList();
        return parts.isEmpty ? null : parts.join(' · ');
      case 'recitation':
        final note = e?.note?.trim();
        if (note != null && note.isNotEmpty) return note;
        if (e != null) return null;
        return subtitle.isEmpty ? null : subtitle;
      case 'transaction':
        final description = e?.description?.trim();
        if (description != null && description.isNotEmpty) return description;
        if (e != null) return null;
        if (subtitle.isEmpty || subtitle == 'بدون وصف') return null;
        final typeLabel = r.title.split('·').first.trim();
        return subtitle == typeLabel ? null : subtitle;
      default:
        return subtitle.isEmpty ? null : subtitle;
    }
  }

  void _showAll(BuildContext context, List<_RecordGroup> groups) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    showAppSheet<void>(
      context: context,
      maxWidth: 720,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'سجلات الجلسة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(label: '${records.length}', color: tokens.info),
              ],
            ),
            const SizedBox(height: 4),
            if (records.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  emptyText,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
                ),
              ),
            for (var i = 0; i < groups.length; i++)
              _fullGroup(context, groups[i], divider: i > 0),
          ],
        ),
      ),
    );
  }

  Widget _fullGroup(
    BuildContext context,
    _RecordGroup group, {
    required bool divider,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: EdgeInsets.only(top: divider ? 12 : 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (divider) ...[
            Divider(height: 1, thickness: 1, color: tokens.borderStructural),
            const SizedBox(height: 10),
          ],
          _GroupHeader(group: group),
          const SizedBox(height: 4),
          for (final r in group.items) _row(context, r, showDetail: true),
        ],
      ),
    );
  }

  static String _matnName(AdminSessionRecord r) {
    final title = r.title.trim();
    final dash = title.split('—');
    var name = dash.first.trim();
    if (name.startsWith('متن ')) name = name.substring(4).trim();
    if (name == 'متن') name = '';
    return name.isEmpty ? 'متن' : name;
  }

  static RatingLevel? _ratingLevel(int rating) {
    for (final level in kMemorizationRatingLevels) {
      if (level.value == rating) return level;
    }
    return null;
  }

  static IconData _kindIcon(String kind) => switch (kind) {
    'recitation' => Icons.record_voice_over_outlined,
    'tajweed' => Icons.graphic_eq,
    'exam' || 'test' => Icons.quiz_outlined,
    'certificate' => Icons.workspace_premium_outlined,
    _ => Icons.receipt_long_outlined,
  };

  static final RegExp _digits = RegExp(r'\d+');

  static int? _firstNumber(String text) {
    final match = _digits.firstMatch(text);
    if (match == null) return null;
    return int.tryParse(match.group(0)!);
  }

  static TransactionType? _transactionTypeOf(String label) {
    for (final type in TransactionType.values) {
      if (type.arabic == label) return type;
    }
    return null;
  }

  /// Fallback for legacy records that predate the structured
  /// `transactionType` / `pointsValue` fields.
  static ({TransactionType? type, int? points}) _legacyTransaction(
    AdminSessionRecord r,
  ) {
    final parts = r.title.split('·');
    final typeLabel = parts.length > 1 ? parts.first.trim() : '';
    final points = _firstNumber(
      parts.length > 1 ? parts.sublist(1).join('·') : r.title,
    );
    return (
      type: typeLabel.isEmpty ? null : _transactionTypeOf(typeLabel),
      points: points,
    );
  }
}

enum _RecordAction { edit, delete }

/// Icon + count group header (the group name lives in a Tooltip only).
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});

  final _RecordGroup group;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Tooltip(
        message: group.title,
        triggerMode: TooltipTriggerMode.longPress,
        child: Semantics(
          label: group.title,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(group.icon, size: 16, color: group.color),
                const SizedBox(width: 4),
                Text(
                  formatNumber(group.items.length),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textMuted,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecordGroup {
  const _RecordGroup({
    required this.title,
    required this.icon,
    required this.color,
    required this.items,
  });

  final String title;
  final IconData icon;
  final Color color;
  final List<AdminSessionRecord> items;
}
