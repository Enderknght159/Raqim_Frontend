import 'package:flutter/material.dart';

import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/section_header.dart';
import '../../data/excel_repository.dart';
import '../../domain/excel_labels.dart';
import '../../domain/excel_models.dart';
import 'excel_common.dart';

/// Import history with undo (DELETE /imports/{id}) and Arabic E12 handling.
class ExcelImportHistory extends StatefulWidget {
  const ExcelImportHistory({
    super.key,
    required this.repository,
    this.revision = 0,
  });

  final ExcelRepository repository;
  final int revision;

  @override
  State<ExcelImportHistory> createState() => _ExcelImportHistoryState();
}

class _ExcelImportHistoryState extends State<ExcelImportHistory> {
  List<ImportLogEntry> _items = const [];
  int _count = 0;
  int _page = 1;
  String? _next;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String? _actionError;
  int? _undoingId;

  @override
  void initState() {
    super.initState();
    _fetch(1);
  }

  @override
  void didUpdateWidget(covariant ExcelImportHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) {
      _reload();
    }
  }

  Future<void> _fetch(int page) async {
    try {
      final result = await widget.repository.importHistory(page: page);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _items = page == 1 ? result.items : [..._items, ...result.items];
        _count = result.count;
        _page = page;
        _next = result.next;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (page == 1) {
          _error = excelErrorMessage(error);
        } else {
          _actionError = excelErrorMessage(error);
        }
      });
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _actionError = null;
    });
    _fetch(1);
  }

  void _loadMore() {
    if (_loadingMore || _next == null) return;
    setState(() {
      _loadingMore = true;
      _actionError = null;
    });
    _fetch(_page + 1);
  }

  Future<void> _undo(ImportLogEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('undo-confirm-dialog'),
        title: const Text('التراجع عن الاستيراد'),
        content: SingleChildScrollView(
          child: Text(
            'سيتم التراجع عن استيراد الملف «${entry.filename}» وحذف السجلات التي أُنشئت واستعادة القيم السابقة. هل تريد المتابعة؟',
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('undo-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            key: const ValueKey('undo-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('تراجع'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _undoingId = entry.id;
      _actionError = null;
    });
    try {
      await widget.repository.undoImport(entry.id);
      if (!mounted) return;
      setState(() => _undoingId = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم التراجع عن الاستيراد')));
      _reload();
    } catch (error) {
      if (!mounted) return;
      setState(() => _undoingId = null);
      await _showUndoError(excelErrorMessage(error));
    }
  }

  Future<void> _showUndoError(String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('import-undo-error-dialog'),
        title: const Text('تعذر التراجع عن الاستيراد'),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          TextButton(
            key: const ValueKey('import-undo-error-ok'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('حسنًا'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          icon: Icons.history,
          title: 'سجل الاستيرادات',
          trailing: IconButton(
            key: const ValueKey('import-history-refresh'),
            tooltip: 'تحديث',
            onPressed: _loading ? null : _reload,
            icon: const Icon(Icons.refresh),
          ),
        ),
        if (_count > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'الإجمالي: $_count',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
            ),
          ),
        const SizedBox(height: 8),
        if (_actionError != null) ...[
          ExcelInlineError(
            key: const ValueKey('import-history-action-error'),
            message: _actionError!,
            retryKey: const ValueKey('import-history-action-retry'),
            onRetry: _reload,
          ),
          const SizedBox(height: 8),
        ],
        if (_error != null) ...[
          ExcelInlineError(
            key: const ValueKey('import-history-error'),
            message: 'تعذر تحميل سجل الاستيرادات. $_error',
            retryKey: const ValueKey('import-history-retry'),
            onRetry: _reload,
          ),
          const SizedBox(height: 8),
        ],
        if (_loading && _items.isEmpty)
          const SectionSkeleton(height: 26, lines: 2)
        else if (_items.isEmpty && _error == null)
          const ExcelEmptyHint(
            key: ValueKey('import-history-empty'),
            text: 'لا توجد عمليات استيراد سابقة.',
          )
        else
          for (final entry in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildTile(context, entry),
            ),
        if (_next != null)
          AppButton(
            key: const ValueKey('import-history-more'),
            label: _loadingMore ? 'جارٍ التحميل…' : 'تحميل المزيد',
            variant: AppButtonVariant.secondary,
            loading: _loadingMore,
            onPressed: _loadingMore ? null : _loadMore,
          ),
      ],
    );
  }

  Widget _buildTile(BuildContext context, ImportLogEntry entry) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final badge = _badge(entry);
    final undoing = _undoingId == entry.id;
    return AppCard(
      key: ValueKey('import-history-${entry.id}'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.insert_drive_file_outlined,
                          size: 18,
                          color: tokens.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            entry.filename,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ExcelStatusBadge(
                      icon: badge.$1,
                      label: badge.$2,
                      tone: badge.$3,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'السجلات: ${entry.mappedRows} · الأخطاء: ${entry.errors}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 14,
                          color: tokens.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            excelDateTimeLabel(entry.timestamp),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (entry.canUndo) ...[
                const SizedBox(width: 8),
                AppButton(
                  key: ValueKey('import-undo-${entry.id}'),
                  label: undoing ? 'جارٍ التراجع…' : 'تراجع',
                  variant: AppButtonVariant.dangerOutline,
                  icon: Icons.undo,
                  expand: false,
                  loading: undoing,
                  onPressed: _undoingId != null ? null : () => _undo(entry),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  (IconData, String, ExcelTone) _badge(ImportLogEntry entry) {
    return switch (entry.status) {
      ImportLogEntry.statusImported => (
        Icons.check_circle_outline,
        importStatusAr(entry.status),
        ExcelTone.success,
      ),
      ImportLogEntry.statusValidated => (
        Icons.fact_check_outlined,
        importStatusAr(entry.status),
        ExcelTone.info,
      ),
      ImportLogEntry.statusPending => (
        Icons.hourglass_empty,
        importStatusAr(entry.status),
        ExcelTone.warning,
      ),
      ImportLogEntry.statusFailed => (
        Icons.error_outline,
        importStatusAr(entry.status),
        ExcelTone.danger,
      ),
      _ => (
        Icons.info_outline,
        importStatusAr(entry.status),
        ExcelTone.neutral,
      ),
    };
  }
}
