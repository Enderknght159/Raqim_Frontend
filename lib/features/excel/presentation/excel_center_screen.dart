import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/raqim_icons.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/raqim_type.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/connectivity_banner.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/raqim_backdrop.dart';
import '../../../core/widgets/raqim_cover.dart';
import '../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../core/widgets/raqim_tabs.dart';
import '../../../shared/permissions.dart';
import '../data/excel_api_repository.dart';
import '../data/excel_file_io.dart';
import '../data/excel_repository.dart';
import '../domain/excel_access.dart';
import '../domain/excel_labels.dart';
import '../domain/excel_models.dart';
import 'widgets/excel_common.dart';
import 'widgets/excel_export_tab.dart';
import 'widgets/excel_import_tab.dart';

/// «مركز الاستيراد والتصدير» — route `/admin/excel` (prototype `s4-excel`).
///
/// Deep-green cover (324) with the flat sheet holding the Export / Import
/// tabs. Export = scope/entity/filters → create → poll → download + history;
/// import = wizard + history with undo. Tests inject [repository] / [saver] /
/// [picker].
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
  static const double _coverHeight = 324;

  late int _tab = widget.initialTab == 1 ? 1 : 0;
  ExcelRepository? _defaultRepository;
  late final ExcelFileSaver _saver =
      widget.saver ?? const PlatformExcelFileSaver();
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

  /// Prototype `staffActions()`: admin notifications bell + account avatar.
  List<Widget> _barActions(BuildContext context) {
    final name = currentProfile(context)?.name.trim() ?? '';
    return [
      RaqimBarButton(
        iconName: RaqimIcons.bell,
        dot: true,
        tooltip: 'الإشعارات الإدارية',
        onTap: () => context.push('/admin/notifications'),
      ),
      RaqimBarAvatar(
        label: name.isEmpty ? 'م' : name.characters.first,
        tooltip: 'حسابي',
        onTap: () => context.push('/admin/account'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final allowed = canAccessExcelCenter(context);
    return RaqimCoverScaffold(
      coverHeight: _coverHeight,
      backdrop: RaqimBackdropVariant.deep,
      title: allowed ? 'مركز الاستيراد والتصدير' : 'مركز Excel',
      subtitle: allowed ? 'Excel · xlsx' : null,
      showBack: true,
      actions: allowed ? _barActions(context) : const <Widget>[],
      cover: _ExcelCover(allowed: allowed),
      slivers: <Widget>[
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        if (!allowed) _guardSliver(context) else ..._contentSlivers(context),
      ],
    );
  }

  Widget _guardSliver(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IconTile(
              iconName: RaqimIcons.lock,
              color: AppColors.teal,
              size: 56,
              iconSize: 26,
            ),
            const SizedBox(height: 12),
            Text(
              'لا تملك صلاحية Excel',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.title,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'شاشة الاستيراد والتصدير متاحة للمشرف العام أو من يملك صلاحية الاستيراد والتصدير فقط.',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: tokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _contentSlivers(BuildContext context) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 12),
          child: RaqimSlidingTabs(
            semanticsLabel: 'أقسام الاستيراد والتصدير',
            selectedIndex: _tab,
            onChanged: (value) => setState(() => _tab = value),
            tabs: const [
              RaqimTabSpec(
                key: ValueKey('excel-tab-export'),
                label: 'تصدير',
                iconName: RaqimIcons.download,
              ),
              RaqimTabSpec(
                key: ValueKey('excel-tab-import'),
                label: 'استيراد',
                iconName: RaqimIcons.upload,
              ),
            ],
          ),
        ),
      ),
      ..._bodySlivers(context),
    ];
  }

  List<Widget> _bodySlivers(BuildContext context) {
    if (_loading) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: AppLoadingView(compact: true)),
          ),
        ),
      ];
    }
    if (_error != null) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: ExcelInlineError(
              key: const ValueKey('excel-catalog-error'),
              message: 'تعذر تحميل قائمة الكيانات. $_error',
              retryKey: const ValueKey('excel-catalog-retry'),
              onRetry: _retry,
            ),
          ),
        ),
      ];
    }
    final entities = _entities ?? const <ExcelEntity>[];
    if (entities.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: ExcelInlineError(
              key: const ValueKey('excel-catalog-empty'),
              message: 'لا توجد كيانات متاحة للاستيراد أو التصدير حاليًا.',
              retryKey: const ValueKey('excel-catalog-retry'),
              onRetry: _retry,
            ),
          ),
        ),
      ];
    }
    return [
      // Both tabs stay mounted (like the previous IndexedStack) so export
      // picks and import wizard progress survive a tab switch.
      SliverVisibility(
        visible: _tab == 0,
        maintainState: true,
        sliver: ExcelExportTab(
          sliver: true,
          repository: _repository,
          saver: _saver,
          entities: entities,
          pollInterval: widget.pollInterval,
          pollTimeout: widget.pollTimeout,
          entranceKey: ValueKey('excel-export-body-$_tab'),
        ),
      ),
      SliverVisibility(
        visible: _tab == 1,
        maintainState: true,
        sliver: ExcelImportTab(
          sliver: true,
          repository: _repository,
          saver: _saver,
          picker: _picker,
          entities: entities,
          entranceKey: ValueKey('excel-import-body-$_tab'),
        ),
      ),
    ];
  }
}

/// Cover content (`.pa-cover`) for `s4-excel`: allowed and guard variants.
class _ExcelCover extends StatelessWidget {
  const _ExcelCover({required this.allowed});

  final bool allowed;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      // Non-interactive scroll guard: keeps 320px + textScale 1.3 from
      // overflowing the fixed cover height.
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const RaqimCoverTitle(text: 'الاستيراد والتصدير', large: true),
            RaqimCoverSub(
              text: allowed
                  ? 'xlsx · عربي · بلا فقدان بيانات'
                  : 'للمدير أو صلاحية excelImportExport',
            ),
          ],
        ),
      ),
    );
  }
}
