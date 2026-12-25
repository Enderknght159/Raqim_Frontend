import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/responsive_page.dart';
import '../data/excel_api_repository.dart';
import '../data/excel_file_io.dart';
import '../data/excel_repository.dart';
import '../domain/excel_access.dart';
import '../domain/excel_labels.dart';
import '../domain/excel_models.dart';
import 'widgets/excel_common.dart';
import 'widgets/excel_export_tab.dart';
import 'widgets/excel_import_tab.dart';

/// «مركز الاستيراد والتصدير» — route `/admin/excel`.
///
/// Two tabs: export (scope/entity/filters + history) and import (wizard +
/// history with undo). Tests inject [repository] / [saver] / [picker].
class ExcelCenterScreen extends StatefulWidget {
  const ExcelCenterScreen({
    super.key,
    this.repository,
    this.saver,
    this.picker,
    this.initialTab = 0,
    this.pollInterval = const Duration(milliseconds: 800),
    this.pollTimeout = const Duration(seconds: 60),
  });

  final ExcelRepository? repository;
  final ExcelFileSaver? saver;
  final ExcelFilePicker? picker;
  final int initialTab;
  final Duration pollInterval;
  final Duration pollTimeout;

  @override
  State<ExcelCenterScreen> createState() => _ExcelCenterScreenState();
}

class _ExcelCenterScreenState extends State<ExcelCenterScreen> {
  late int _tab = widget.initialTab == 1 ? 1 : 0;
  ExcelRepository? _defaultRepository;
  late final ExcelFileSaver _saver = widget.saver ?? const PlatformExcelFileSaver();
  late final ExcelFilePicker _picker =
      widget.picker ?? const PlatformExcelFilePicker();

  List<ExcelEntity>? _entities;
  bool _loading = true;
  String? _error;

  ExcelRepository get _repository =>
      widget.repository ??
      (_defaultRepository ??= ExcelApiRepository(ApiClient.instance.dio));

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    try {
      final entities = await _repository.entities();
      if (!mounted) return;
      setState(() {
        _entities = entities;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is StateError
            ? 'تعذر تهيئة خدمة الاستيراد والتصدير. أعد تسجيل الدخول وحاول مرة أخرى.'
            : excelErrorMessage(error);
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _loadCatalog();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    if (!canAccessExcelCenter(context)) {
      return Scaffold(
        appBar: AppBar(title: const Text(excelScreenTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 44, color: tokens.textMuted),
                const SizedBox(height: 12),
                Text(
                  'شاشة الاستيراد والتصدير متاحة للمشرف العام أو من يملك صلاحية الاستيراد والتصدير فقط.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text(excelScreenTitle)),
      body: ResponsivePage(
        maxWidth: 1040,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _TabSwitcher(
                tab: _tab,
                onChanged: (value) => setState(() => _tab = value),
              ),
            ),
            Expanded(child: _buildBody(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(padding: EdgeInsets.all(24), child: AppLoadingDots()),
      );
    }
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ExcelInlineError(
            key: const ValueKey('excel-catalog-error'),
            message: 'تعذر تحميل قائمة الكيانات. $_error',
            retryKey: const ValueKey('excel-catalog-retry'),
            onRetry: _retry,
          ),
        ],
      );
    }
    final entities = _entities ?? const <ExcelEntity>[];
    if (entities.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ExcelInlineError(
            key: const ValueKey('excel-catalog-empty'),
            message: 'لا توجد كيانات متاحة للاستيراد أو التصدير حاليًا.',
            retryKey: const ValueKey('excel-catalog-retry'),
            onRetry: _retry,
          ),
        ],
      );
    }
    return IndexedStack(
      index: _tab,
      children: [
        ExcelExportTab(
          repository: _repository,
          saver: _saver,
          entities: entities,
          pollInterval: widget.pollInterval,
          pollTimeout: widget.pollTimeout,
        ),
        ExcelImportTab(
          repository: _repository,
          saver: _saver,
          picker: _picker,
          entities: entities,
        ),
      ],
    );
  }
}

class _TabSwitcher extends StatelessWidget {
  const _TabSwitcher({required this.tab, required this.onChanged});

  final int tab;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tokens.surfaceSubtle,
        borderRadius: BorderRadius.circular(tokens.radiusMedium),
        border: Border.all(color: tokens.borderStructural),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabButton(
              key: const ValueKey('excel-tab-export'),
              icon: Icons.file_download_outlined,
              label: 'تصدير',
              selected: tab == 0,
              onTap: () => onChanged(0),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _TabButton(
              key: const ValueKey('excel-tab-import'),
              icon: Icons.upload_file_outlined,
              label: 'استيراد',
              selected: tab == 1,
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    super.key,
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
    final fg = selected ? tokens.brandText : tokens.textSecondary;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? tokens.surfaceCard : Colors.transparent,
        borderRadius: BorderRadius.circular(tokens.radiusSmall),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(tokens.radiusSmall),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(tokens.radiusSmall),
              border: Border.all(
                color: selected ? tokens.brand : Colors.transparent,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected ? Icons.radio_button_checked : icon,
                  size: 18,
                  color: fg,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: fg,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                    ),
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
