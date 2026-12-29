import 'package:flutter/material.dart';

import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_page_transitions.dart';
import '../../../../core/widgets/section_header.dart';
import '../../data/excel_file_io.dart';
import '../../data/excel_repository.dart';
import '../../domain/excel_labels.dart';
import '../../domain/excel_models.dart';
import 'excel_common.dart';
import 'excel_entity_picker.dart';

/// Export tab: scope/entity/filters → create → poll → download + history.
class ExcelExportTab extends StatefulWidget {
  const ExcelExportTab({
    super.key,
    required this.repository,
    required this.saver,
    required this.entities,
    this.pollInterval = const Duration(milliseconds: 800),
    this.pollTimeout = const Duration(seconds: 60),
    this.sliver = false,
    this.entranceKey,
  });

  final ExcelRepository repository;
  final ExcelFileSaver saver;
  final List<ExcelEntity> entities;
  final Duration pollInterval;
  final Duration pollTimeout;

  /// When true, renders a sliver for [RaqimCoverScaffold]'s CustomScrollView
  /// instead of an independent [ListView].
  final bool sliver;

  /// Replays the [RaqimTabEntrance] body entrance when the key changes.
  final Key? entranceKey;

  @override
  State<ExcelExportTab> createState() => _ExcelExportTabState();
}

class _ExcelExportTabState extends State<ExcelExportTab> {
  final TextEditingController _courseId = TextEditingController();

  String _scope = ExportJob.scopeFull;
  String? _entityKey;
  int? _activeFilter; // null = all, 1 = active, 0 = inactive

  bool _busy = false;
  String? _busyLabel;
  ExportJob? _lastJob;
  String? _exportError;
  bool _downloading = false;
  String? _downloadError;
  String? _downloadSuccess;
  int _pollGeneration = 0;

  List<ExportJob> _historyItems = const [];
  int _historyCount = 0;
  int _historyPage = 1;
  String? _historyNext;
  bool _historyLoading = true;
  bool _historyLoadingMore = false;
  String? _historyError;
  String? _historyActionError;
  int? _historyDownloadingId;

  @override
  void initState() {
    super.initState();
    _fetchHistory(1);
  }

  @override
  void dispose() {
    _pollGeneration++;
    _courseId.dispose();
    super.dispose();
  }

  Future<void> _fetchHistory(int page) async {
    try {
      final result = await widget.repository.exportHistory(page: page);
      if (!mounted) return;
      setState(() {
        _historyLoading = false;
        _historyLoadingMore = false;
        _historyItems = page == 1
            ? result.items
            : [..._historyItems, ...result.items];
        _historyCount = result.count;
        _historyPage = page;
        _historyNext = result.next;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _historyLoading = false;
        _historyLoadingMore = false;
        if (page == 1) {
          _historyError = excelErrorMessage(error);
        } else {
          _historyActionError = excelErrorMessage(error);
        }
      });
    }
  }

  void _reloadHistory() {
    if (!mounted) return;
    setState(() {
      _historyLoading = true;
      _historyError = null;
      _historyActionError = null;
    });
    _fetchHistory(1);
  }

  void _loadMoreHistory() {
    if (_historyLoadingMore || _historyNext == null) return;
    setState(() {
      _historyLoadingMore = true;
      _historyActionError = null;
    });
    _fetchHistory(_historyPage + 1);
  }

  void _selectScope(String scope) {
    if (_busy) return;
    setState(() {
      _scope = scope;
      _exportError = null;
      _lastJob = null;
      _downloadError = null;
      _downloadSuccess = null;
    });
  }

  void _selectEntity(ExcelEntity entity) {
    if (!entity.supportsExport || _busy) return;
    setState(() {
      _entityKey = entity.key;
      _exportError = null;
      _lastJob = null;
      _downloadError = null;
      _downloadSuccess = null;
      if (entity.key != 'students') _activeFilter = null;
      if (entity.key != 'sessions') _courseId.clear();
    });
  }

  Map<String, dynamic>? _buildFilters() {
    if (_scope != ExportJob.scopeEntity) return null;
    if (_entityKey == 'students' && _activeFilter != null) {
      return {'active': _activeFilter == 1};
    }
    if (_entityKey == 'sessions') {
      final text = _courseId.text.trim();
      if (text.isEmpty) return null;
      final id = int.tryParse(text);
      if (id == null || id <= 0) {
        setState(() {
          _exportError =
              'أدخل معرّف دورة صحيحًا (رقم موجب) أو اترك الحقل فارغًا.';
        });
        return null;
      }
      return {'courseId': id};
    }
    return null;
  }

  Future<void> _runExport() async {
    if (_busy) return;
    if (_scope == ExportJob.scopeEntity && _entityKey == null) {
      setState(() {
        _exportError = 'اختر الكيان المطلوب تصديره أولًا.';
      });
      return;
    }
    setState(() {
      _exportError = null;
      _downloadError = null;
      _downloadSuccess = null;
    });
    final filters = _buildFilters();
    if (_exportError != null) return;

    final generation = ++_pollGeneration;
    setState(() {
      _busy = true;
      _busyLabel = 'جارٍ إنشاء ملف التصدير…';
      _lastJob = null;
    });
    try {
      var job = await widget.repository.createExport(
        scope: _scope,
        entity: _scope == ExportJob.scopeEntity ? _entityKey : null,
        filters: filters,
      );
      if (!mounted || generation != _pollGeneration) return;
      setState(() => _lastJob = job);
      if (job.isPending) {
        setState(
          () => _busyLabel = 'جارٍ تجهيز الملف… قد يستغرق ذلك بعض الوقت.',
        );
        job = await waitForExportJob(
          widget.repository,
          job,
          interval: widget.pollInterval,
          timeout: widget.pollTimeout,
          isCancelled: () => !mounted || generation != _pollGeneration,
          onUpdate: (updated) {
            if (mounted && generation == _pollGeneration) {
              setState(() => _lastJob = updated);
            }
          },
        );
        if (!mounted || generation != _pollGeneration) return;
        setState(() => _lastJob = job);
      }
      if (job.isFailed) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
        _reloadHistory();
        return;
      }
      if (job.isPending) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
        return;
      }
      setState(() {
        _busy = false;
        _busyLabel = null;
      });
      if (job.isReady && job.canDownload) {
        await _download(job: job, fromHistory: false);
      } else if (job.isExpired) {
        setState(
          () =>
              _exportError = 'انتهت صلاحية رابط التنزيل. أنشئ تصديرًا جديدًا.',
        );
      } else {
        setState(
          () => _exportError = 'ملف التصدير غير جاهز للتنزيل. حاول مرة أخرى.',
        );
      }
      _reloadHistory();
    } catch (error) {
      if (!mounted || generation != _pollGeneration) return;
      setState(() {
        _busy = false;
        _busyLabel = null;
        _exportError = excelErrorMessage(error);
      });
    }
  }

  Future<void> _download({
    required ExportJob job,
    required bool fromHistory,
  }) async {
    final token = job.downloadToken;
    if (token == null || token.isEmpty) {
      setState(() {
        final message = 'رابط التنزيل غير متاح. أنشئ تصديرًا جديدًا.';
        if (fromHistory) {
          _historyActionError = message;
        } else {
          _downloadError = message;
        }
      });
      return;
    }
    setState(() {
      _downloading = true;
      _historyDownloadingId = fromHistory ? job.id : null;
      _downloadError = null;
      _historyActionError = null;
      if (!fromHistory) _downloadSuccess = null;
    });
    try {
      final bytes = await widget.repository.downloadExport(job.id, token);
      final name = job.fileName ?? 'raqim-export-${job.id}.xlsx';
      await widget.saver.save(fileName: name, bytes: bytes);
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _historyDownloadingId = null;
        if (fromHistory) {
          _historyActionError = null;
        } else {
          _downloadSuccess = name;
        }
      });
      if (fromHistory) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('تم تنزيل الملف: $name')));
        _reloadHistory();
      }
    } catch (error) {
      if (!mounted) return;
      final message = excelErrorMessage(error);
      setState(() {
        _downloading = false;
        _historyDownloadingId = null;
        if (fromHistory) {
          _historyActionError = message;
        } else {
          _downloadError = message;
        }
      });
    }
  }

  String _scopeLabel(ExportJob job) {
    if (job.isFull) return 'نسخة شاملة';
    for (final entity in widget.entities) {
      if (entity.key == job.entity) return entity.labelAr;
    }
    return job.entity ?? 'كيان محدد';
  }

  @override
  Widget build(BuildContext context) {
    final children = _buildChildren(context);
    final body = RaqimTabEntrance(
      key: widget.entranceKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    if (widget.sliver) {
      return SliverToBoxAdapter(child: body);
    }
    return ListView(padding: const EdgeInsets.all(16), children: [body]);
  }

  /// Prototype `s4-excel` export card: «نوع التصدير» → entity/filters →
  /// «تصدير xlsx», followed by the result, the «التصدير الآمن» banner and the
  /// export history.
  List<Widget> _buildChildren(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return [
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'نوع التصدير',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ExcelChoiceTile(
                  key: const ValueKey('export-scope-full'),
                  label: 'نسخة شاملة (كل الكيانات + التدقيق)',
                  icon: Icons.inventory_2_outlined,
                  selected: _scope == ExportJob.scopeFull,
                  onTap: _busy ? null : () => _selectScope(ExportJob.scopeFull),
                ),
                ExcelChoiceTile(
                  key: const ValueKey('export-scope-entity'),
                  label: 'كيان محدد',
                  icon: Icons.table_chart_outlined,
                  selected: _scope == ExportJob.scopeEntity,
                  onTap: _busy
                      ? null
                      : () => _selectScope(ExportJob.scopeEntity),
                ),
              ],
            ),
            if (_scope == ExportJob.scopeEntity) ...[
              const SizedBox(height: 14),
              Text(
                'الكيان',
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ExcelEntityPicker(
                entities: widget.entities,
                mode: ExcelEntityPickerMode.export,
                selectedKey: _entityKey,
                onSelected: _selectEntity,
                keyPrefix: 'export',
              ),
              if (_entityKey == 'students') ...[
                const SizedBox(height: 14),
                Text(
                  'فلتر الطلاب',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ExcelChoiceTile(
                      key: const ValueKey('export-active-all'),
                      label: 'الكل',
                      selected: _activeFilter == null,
                      onTap: _busy
                          ? null
                          : () => setState(() => _activeFilter = null),
                    ),
                    ExcelChoiceTile(
                      key: const ValueKey('export-active-true'),
                      label: 'النشطون فقط',
                      selected: _activeFilter == 1,
                      onTap: _busy
                          ? null
                          : () => setState(() => _activeFilter = 1),
                    ),
                    ExcelChoiceTile(
                      key: const ValueKey('export-active-false'),
                      label: 'غير النشطين فقط',
                      selected: _activeFilter == 0,
                      onTap: _busy
                          ? null
                          : () => setState(() => _activeFilter = 0),
                    ),
                  ],
                ),
              ],
              if (_entityKey == 'sessions') ...[
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey('export-course-id'),
                  controller: _courseId,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'معرّف الدورة (اختياري)',
                    helperText:
                        'اتركه فارغًا لتصدير جلسات جميع الدورات، أو أدخل رقم الدورة.',
                    prefixIcon: Icon(Icons.filter_alt_outlined),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 12),
            AppButton(
              key: const ValueKey('export-submit'),
              label: _busy ? 'جارٍ تجهيز التصدير…' : 'تصدير xlsx',
              icon: Icons.download_outlined,
              loading: _busy,
              onPressed: _busy ? null : _runExport,
            ),
            if (_busy) ...[
              const SizedBox(height: 12),
              ExcelProgressLine(label: _busyLabel),
            ],
            if (_exportError != null) ...[
              const SizedBox(height: 12),
              ExcelInlineError(
                key: const ValueKey('export-error'),
                message: _exportError!,
                retryKey: const ValueKey('export-retry'),
                onRetry: _busy ? null : _runExport,
              ),
            ],
            if (_lastJob != null && !_busy) ...[
              const SizedBox(height: 12),
              _buildResult(context, tokens, _lastJob!),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      const _ExportSafetyBanner(),
      const SizedBox(height: 16),
      _buildHistory(context),
    ];
  }

  Widget _buildResult(BuildContext context, AppTokens tokens, ExportJob job) {
    final IconData icon;
    final ExcelTone tone;
    if (job.isReady) {
      icon = Icons.check_circle_outline;
      tone = ExcelTone.success;
    } else if (job.isFailed) {
      icon = Icons.error_outline;
      tone = ExcelTone.danger;
    } else {
      icon = Icons.hourglass_empty;
      tone = ExcelTone.warning;
    }
    final downloadingThis = _downloading && _historyDownloadingId == null;
    return RaqimFadePop(
      key: ValueKey('export-result-pop-${job.id}-${job.status}'),
      child: AppCard(
        key: const ValueKey('export-result'),
        color: tokens.surfaceSubtle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'نتيجة التصدير',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ExcelStatusBadge(
                  icon: icon,
                  label: exportStatusAr(job.status),
                  tone: tone,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'الملف: ${job.fileName ?? '—'}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (job.isFailed) ...[
              const SizedBox(height: 6),
              Text(
                'تعذر إنشاء ملف التصدير. حاول مرة أخرى.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.dangerText),
              ),
            ],
            if (job.isReady && job.isExpired) ...[
              const SizedBox(height: 6),
              Text(
                'انتهت صلاحية رابط التنزيل. أنشئ تصديرًا جديدًا.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.dangerText),
              ),
            ],
            if (downloadingThis) ...[
              const SizedBox(height: 10),
              const ExcelProgressLine(label: 'جارٍ تنزيل الملف…'),
            ],
            if (_downloadSuccess != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.download_done, size: 18, color: tokens.rewardText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'تم تنزيل الملف: $_downloadSuccess',
                      key: const ValueKey('export-download-success'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: tokens.rewardText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_downloadError != null) ...[
              const SizedBox(height: 8),
              ExcelInlineError(
                key: const ValueKey('export-download-error'),
                message: _downloadError!,
                retryKey: const ValueKey('export-download-retry'),
                retryLabel: 'إعادة محاولة التنزيل',
                onRetry: (!_downloading && job.canDownload)
                    ? () => _download(job: job, fromHistory: false)
                    : null,
              ),
            ],
            if (job.isReady &&
                job.canDownload &&
                _downloadSuccess == null &&
                _downloadError == null &&
                !downloadingThis) ...[
              const SizedBox(height: 10),
              AppButton(
                key: const ValueKey('export-download'),
                label: 'تنزيل الملف',
                variant: AppButtonVariant.secondary,
                icon: Icons.download_outlined,
                onPressed: _downloading
                    ? null
                    : () => _download(job: job, fromHistory: false),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistory(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          icon: Icons.history,
          title: 'سجل التصديرات',
          trailing: IconButton(
            key: const ValueKey('export-history-refresh'),
            tooltip: 'تحديث',
            onPressed: _historyLoading ? null : _reloadHistory,
            icon: const Icon(Icons.refresh),
          ),
        ),
        if (_historyCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'الإجمالي: $_historyCount',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
            ),
          ),
        const SizedBox(height: 8),
        if (_historyActionError != null) ...[
          ExcelInlineError(
            key: const ValueKey('export-history-action-error'),
            message: _historyActionError!,
            retryKey: const ValueKey('export-history-action-retry'),
            onRetry: _reloadHistory,
          ),
          const SizedBox(height: 8),
        ],
        if (_historyError != null) ...[
          ExcelInlineError(
            key: const ValueKey('export-history-error'),
            message: 'تعذر تحميل سجل التصديرات. $_historyError',
            retryKey: const ValueKey('export-history-retry'),
            onRetry: _reloadHistory,
          ),
          const SizedBox(height: 8),
        ],
        if (_historyLoading && _historyItems.isEmpty)
          const SectionSkeleton(height: 26, lines: 2)
        else if (_historyItems.isEmpty && _historyError == null)
          const ExcelEmptyHint(
            key: ValueKey('export-history-empty'),
            text: 'لا توجد عمليات تصدير سابقة.',
          )
        else
          for (final job in _historyItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildHistoryTile(context, job),
            ),
        if (_historyNext != null)
          AppButton(
            key: const ValueKey('export-history-more'),
            label: _historyLoadingMore ? 'جارٍ التحميل…' : 'تحميل المزيد',
            variant: AppButtonVariant.secondary,
            loading: _historyLoadingMore,
            onPressed: _historyLoadingMore ? null : _loadMoreHistory,
          ),
      ],
    );
  }

  Widget _buildHistoryTile(BuildContext context, ExportJob job) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final badge = _historyBadge(job);
    final downloadingThis = _historyDownloadingId == job.id;
    return AppCard(
      key: ValueKey('export-history-${job.id}'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _scopeLabel(job),
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              ExcelStatusBadge(icon: badge.$1, label: badge.$2, tone: badge.$3),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'الملف: ${job.fileName ?? '—'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(Icons.schedule, size: 14, color: tokens.textMuted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  excelDateTimeLabel(job.createdAt),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
              ),
            ],
          ),
          if (job.canDownload) ...[
            const SizedBox(height: 8),
            AppButton(
              key: ValueKey('export-history-download-${job.id}'),
              label: downloadingThis ? 'جارٍ التنزيل…' : 'تنزيل الملف',
              variant: AppButtonVariant.secondary,
              icon: Icons.download_outlined,
              loading: downloadingThis,
              onPressed: _historyDownloadingId != null
                  ? null
                  : () => _download(job: job, fromHistory: true),
            ),
          ] else if (job.isReady && job.isExpired) ...[
            const SizedBox(height: 6),
            Text(
              'انتهت صلاحية الرابط',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
            ),
          ] else if (job.isReady) ...[
            const SizedBox(height: 6),
            Text(
              'تم تنزيل الملف مسبقًا',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
            ),
          ] else if (job.isFailed) ...[
            const SizedBox(height: 6),
            Text(
              'تعذر إنشاء ملف التصدير.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.dangerText),
            ),
          ],
        ],
      ),
    );
  }

  (IconData, String, ExcelTone) _historyBadge(ExportJob job) {
    if (job.isReady) {
      if (job.isExpired) {
        return (
          Icons.timer_off_outlined,
          exportStatusAr(job.status),
          ExcelTone.neutral,
        );
      }
      return (
        Icons.check_circle_outline,
        exportStatusAr(job.status),
        ExcelTone.success,
      );
    }
    if (job.isFailed) {
      return (
        Icons.error_outline,
        exportStatusAr(job.status),
        ExcelTone.danger,
      );
    }
    if (job.isPending) {
      return (
        Icons.hourglass_empty,
        exportStatusAr(job.status),
        ExcelTone.warning,
      );
    }
    return (Icons.info_outline, exportStatusAr(job.status), ExcelTone.neutral);
  }
}

/// Prototype `.r-banner` «التصدير الآمن» note under the export card.
class _ExportSafetyBanner extends StatelessWidget {
  const _ExportSafetyBanner();

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return AppCard(
      key: const ValueKey('export-safety-banner'),
      color: tokens.infoTint,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: tokens.info),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'التصدير الآمن',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: tokens.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  'النسخة الشاملة تتضمن كل الكيانات وصور الطلاب والتدقيق — بلا كلمات مرور. الملفات الكبيرة تُبنى كمهمة وتُحمَّل برابط ينتهي بعد المهلة.',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
