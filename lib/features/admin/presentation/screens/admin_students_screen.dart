import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_dock_scope.dart';
import '../../../../core/widgets/raqim_fab.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/raqim_toast.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/search_picker_field.dart';
import '../../../../shared/mode_switcher.dart';
import '../../../../shared/permissions.dart';
import '../../../barcodes/domain/barcode_student.dart';
import '../../../barcodes/presentation/barcode_export_sheet.dart';
import '../../../student/presentation/widgets/qr_code_view.dart';
import '../../../whatsapp/data/credentials_api.dart';
import '../../../whatsapp/data/credentials_message_builder.dart';
import '../../../whatsapp/presentation/sheets/credentials_send_sheet.dart';
import '../../../whatsapp/presentation/sheets/custom_message_sheet.dart';
import '../../../whatsapp/presentation/sheets/student_phones_sheet.dart';
import '../../domain/admin_models.dart';
import '../../domain/student_filters.dart';
import '../admin_navigation.dart';
import '../admin_shell.dart';
import '../widgets/people_directory.dart';
import '../widgets/selection_action_bar.dart';
import '../widgets/sort_sheet.dart';
import '../widgets/student_filter_sheet.dart';
import '../widgets/student_selection.dart';
import '../widgets/student_team_actions_sheet.dart';
import '../widgets/student_tile.dart';

/// D5 — «الطلاب والحلقات» root tab (prototype `d5-students`): green cover
/// (308) with the «الطلاب والحلقات» title (highlight in sun), the students and
/// teams counts meta line and the `wave-hi` character (bob), the staff floating
/// bar (mode switcher + notifications bell + account avatar), the «طالب جديد /
/// استيراد Excel» FAB on the students tab and the compact [AdminDock].
///
/// The sheet hosts the people switcher (students / teams), the students
/// search + quick filters + sort/filter buttons, the contextual selection
/// header, the lazy student list and the shared teams pane. Loading, error and
/// empty states render inside the same cover frame.
class AdminStudentsScreen extends StatefulWidget {
  const AdminStudentsScreen({
    super.key,
    this.credentialsRepository,
    this.fetchAppInfo,
  });

  final CredentialsRepository? credentialsRepository;
  final PublicAppInfoFetcher? fetchAppInfo;

  @override
  State<AdminStudentsScreen> createState() => _AdminStudentsScreenState();
}

class _AdminStudentsScreenState extends State<AdminStudentsScreen> {
  final _search = TextEditingController();
  final _selection = StudentSelectionController();
  Timer? _debounce;
  final _items = <AdminStudentRow>[];
  final _allRows = <AdminStudentRow>[];
  StudentFilter _filter = const StudentFilter();
  List<AdminTeamRow> _teams = const [];
  Future<List<AdminTeamRow>>? _teamsFuture;
  GeneralStats? _stats;
  int? _matchingStudents;
  int _clientWindow = 30;
  bool _capped = false;
  int _page = 1;
  int _requestId = 0;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;
  bool _refreshing = false;
  bool _addingStudent = false;
  Object? _error;
  Object? _loadMoreError;

  AdminPeopleSegment _segment = AdminPeopleSegment.students;
  int _revision = 0;

  /// `/students` cannot express «بلا حلقة» or a team/status sort
  /// ([StudentFilter.serverSortKey] is null there), so only those facets keep
  /// the single full read. Every other facet (team ids, year, status, barcode,
  /// counter minima, counter sorts) uses the paginated server query.
  bool _requiresFullRead(StudentFilter filter) =>
      filter.noTeam || filter.serverSortKey == null;

  bool get _fullMode => _requiresFullRead(_filter);

  /// Counters are shown only when the loaded rows actually carry them. The
  /// deployment flag requests them, but an old server omits the `counters`
  /// object, so the sheet stays honest («غير متاحة بعد») instead of showing
  /// zeros/controls the backend cannot serve.
  bool get _countersAvailable =>
      _items.any((row) => row.counters != null) ||
      _allRows.any((row) => row.counters != null);

  /// The first-page cache is keyed on the legacy args only, so it is safe just
  /// when the filter carries no facet at all.
  bool get _canUseCachedPage =>
      _filter.query.trim().isEmpty &&
      _filter.effectiveTeamIds.isEmpty &&
      _filter.active == null &&
      _filter.yearFrom == null &&
      _filter.yearTo == null &&
      _filter.hasBarcode == null &&
      _filter.minPages == null &&
      _filter.minSessions == null &&
      _filter.minTestedJuz == null &&
      _filter.sort == StudentSort.name;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
    unawaited(_loadStats());
    unawaited(_ensureTeams());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _selection.dispose();
    super.dispose();
  }

  /// Mosque totals for the cover kicker («N من M طالبًا · K من H حلقات»).
  /// Decorative: a failure simply keeps the loaded counts.
  Future<void> _loadStats() async {
    try {
      final stats = await AdminRepositoryScope.of(
        context,
      ).generalStats().timeout(const Duration(seconds: 10));
      if (!mounted) return;
      setState(() => _stats = stats);
    } catch (_) {}
  }

  List<AdminPeopleSegment> _segments(BuildContext context) => [
    if (canViewModule(context, 'students')) AdminPeopleSegment.students,
    if (canViewModule(context, 'teams')) AdminPeopleSegment.teams,
  ];

  /// Switches the people segment; leaving the students view also ends any
  /// bulk selection, so no hidden selection lingers behind the teams pane.
  void _switchSegment(AdminPeopleSegment segment) {
    if (segment == _segment) return;
    if (_selection.active) _selection.end();
    setState(() => _segment = segment);
  }

  void _syncVisible() {
    _selection.syncVisible(_items.map((row) => row.id));
  }

  Future<void> _load({required bool reset, bool forceFull = false}) async {
    final requestId = ++_requestId;
    if (!mounted) return;
    if (!reset) {
      if (_fullMode) {
        if (!_hasMore) return;
        setState(() {
          _clientWindow += 30;
          _applyClientWindow();
        });
        _syncVisible();
        return;
      }
      if (_loadingMore || !_hasMore) return;
      setState(() {
        _loadingMore = true;
        _loadMoreError = null;
      });
    } else {
      setState(() {
        _loading = _items.isEmpty;
        _refreshing = _items.isNotEmpty;
        _error = null;
        _loadMoreError = null;
        _page = 1;
        _hasMore = true;
        _clientWindow = 30;
        if (forceFull) {
          _allRows.clear();
          _capped = false;
        }
      });
    }

    final repo = AdminRepositoryScope.of(context);

    if (_fullMode) {
      try {
        if (_allRows.isEmpty) {
          // Client-only facet: one full read with counters, then match/sort
          // locally (counter minima and year range also work here).
          final rows = await repo
              .students(includeCounters: true)
              .timeout(const Duration(seconds: 20));
          if (!mounted || requestId != _requestId) return;
          _capped = rows.length > 1000;
          _allRows
            ..clear()
            ..addAll(rows.length > 1000 ? rows.take(1000) : rows);
        }
        if (!mounted || requestId != _requestId) return;
        setState(() {
          _applyClientWindow();
          _loading = false;
          _loadingMore = false;
          _refreshing = false;
          _error = null;
          _loadMoreError = null;
        });
        _syncVisible();
      } catch (error) {
        if (!mounted || requestId != _requestId) return;
        setState(() {
          _loading = false;
          _loadingMore = false;
          _refreshing = false;
          if (_items.isEmpty) {
            _error = error;
          } else {
            _loadMoreError = error;
          }
        });
      }
      return;
    }

    final fetchPage = reset ? 1 : _page;
    if (reset && _canUseCachedPage) {
      try {
        final cached = await repo.studentsPageCached(
          query: _filter.query,
          teamId: _filter.teamId,
          active: _filter.active,
          page: 1,
          pageSize: 30,
        );
        if (!mounted || requestId != _requestId) return;
        if (cached != null && cached.items.isNotEmpty) {
          setState(() {
            _items
              ..clear()
              ..addAll(cached.items);
            _hasMore = cached.hasMore;
            _loading = false;
            _refreshing = true;
          });
          _syncVisible();
        }
      } catch (_) {}
    }

    try {
      final result = await repo
          .studentsPage(
            // The whole filter (not just query/team/active) travels with every
            // page, so load-more keeps the same facet set as page 1.
            filter: _filter,
            includeCounters: true,
            page: fetchPage,
            pageSize: 30,
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted || requestId != _requestId) return;
      setState(() {
        if (reset) {
          _items
            ..clear()
            ..addAll(result.items);
          _matchingStudents = result.total;
        } else {
          _items.addAll(result.items);
        }
        _hasMore = result.hasMore;
        _page = result.page + 1;
        _loading = false;
        _loadingMore = false;
        _refreshing = false;
        _error = null;
        _loadMoreError = null;
      });
      _syncVisible();
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _refreshing = false;
        if (reset && _items.isEmpty) {
          _error = error;
        } else {
          _loadMoreError = error;
        }
      });
    }
  }

  /// Applies the current filter/sort over the cached full read and re-windows
  /// the visible slice. Must be called inside `setState`.
  void _applyClientWindow() {
    final filtered = [
      for (final row in _allRows)
        if (_filter.matches(row)) row,
    ]..sort(_filter.compare);
    _matchingStudents = filtered.length;
    final visible = filtered.take(_clientWindow).toList(growable: false);
    _items
      ..clear()
      ..addAll(visible);
    _hasMore = filtered.length > visible.length;
  }

  /// Lazy loading over the cover scroll: the next page (or the next client
  /// window) is requested once the user scrolls within 240 px of the end.
  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is! ScrollUpdateNotification) return false;
    if ((notification.scrollDelta ?? 0) <= 0) return false;
    if (_loading || _refreshing || _loadMoreError != null) return false;
    if (notification.metrics.extentAfter > 240) return false;
    _load(reset: false);
    return false;
  }

  void _onSearchChanged(String value) {
    _filter = _filter.copyWith(query: value);
    _debounce?.cancel();
    if (_fullMode) {
      setState(() {
        _clientWindow = 30;
        _applyClientWindow();
      });
      _syncVisible();
      return;
    }
    // Scan/paste shaped input (no spaces, contains a digit) is a code: filter
    // at once so a scan never waits for the typing debounce.
    final trimmed = value.trim();
    final looksLikeCode =
        trimmed.isNotEmpty &&
        !trimmed.contains(RegExp(r'\s')) &&
        trimmed.contains(RegExp(r'\d'));
    if (looksLikeCode) {
      _load(reset: true);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _load(reset: true);
    });
  }

  Future<void> _reload() => _load(reset: true);

  void _applyFilter(StudentFilter next) {
    // Rows carry team names, not ids, so resolve the selected team before the
    // client path can filter on it. This keeps a team chip honest when any
    // other client facet (year/barcode/sort) forces the full-read mode.
    final name = next.teamId == null ? null : _teamNameFor(next.teamId!);
    final filter = next.copyWith(
      query: _search.text,
      teamName: name,
      clearTeamName: name == null,
    );
    final full = _requiresFullRead(filter);
    setState(() {
      _filter = filter;
      _page = 1;
      _hasMore = true;
      _clientWindow = 30;
      _loadMoreError = null;
      if (full && _allRows.isNotEmpty) _applyClientWindow();
    });
    if (full) {
      if (_allRows.isEmpty) {
        _load(reset: true);
      } else {
        _syncVisible();
      }
    } else {
      _load(reset: true);
    }
  }

  void _clearFilters() {
    _debounce?.cancel();
    _search.clear();
    _applyFilter(const StudentFilter());
  }

  String? _teamNameFor(int id) {
    for (final team in _teams) {
      if (team.id == id) return team.name;
    }
    return null;
  }

  String? get _teamLabel {
    final id = _filter.teamId;
    if (id == null) return null;
    return _teamNameFor(id) ?? 'حلقة';
  }

  Future<List<AdminTeamRow>> _ensureTeams() {
    final cached = _teamsFuture;
    if (cached != null) return cached;
    final repo = AdminRepositoryScope.of(context);
    final future = repo
        .teams()
        .then((teams) {
          if (mounted) setState(() => _teams = teams);
          return teams;
        })
        .catchError((_) => const <AdminTeamRow>[]);
    _teamsFuture = future;
    return future;
  }

  @override
  Widget build(BuildContext context) {
    final segments = _segments(context);
    if (segments.isEmpty) {
      return _frame(
        context,
        slivers: const [
          SliverToBoxAdapter(child: ConnectivityBanner()),
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              title: 'لا صلاحية',
              icon: Icons.lock_outline,
              message: 'لا صلاحية للعرض',
            ),
          ),
        ],
      );
    }
    final selected = segments.contains(_segment) ? _segment : segments.first;
    return ListenableBuilder(
      listenable: _selection,
      builder: (context, _) => PopScope(
        // Back cancels selection instead of leaving the students page.
        canPop: !_selection.active,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && _selection.active) _selection.end();
        },
        child: _frame(
          context,
          slivers: selected == AdminPeopleSegment.students
              ? _studentSlivers(context, segments, selected)
              : _teamSlivers(context, segments, selected),
        ),
      ),
    );
  }

  /// Pull-to-refresh: reloads the students page (when visible), the mosque
  /// counts, the cached team list and bumps the teams pane revision.
  Future<void> _refresh() async {
    _teamsFuture = null;
    unawaited(_ensureTeams());
    final stats = _loadStats();
    if (mounted) setState(() => _revision++);
    await Future.wait(<Future<void>>[_load(reset: true), stats]);
  }

  /// Prototype `d5-students` frame: green cover 308, staff floating bar,
  /// compact dock, students FAB and every sheet sliver.
  Widget _frame(BuildContext context, {required List<Widget> slivers}) {
    final compact = ResponsiveScope.of(context).isCompact;
    final hostedDock = compact && RaqimDockHost.isHosted(context);
    final segments = _segments(context);
    final selected = segments.contains(_segment)
        ? _segment
        : (segments.isEmpty ? null : segments.first);
    final profile = adminProfileOf(context);
    final rawName = profile?.name.trim() ?? '';
    final isAdmin = profile == null || profile.isAdmin;
    final avatarLetter = rawName.isEmpty
        ? (isAdmin ? 'ع' : 'س')
        : rawName.characters.first;
    final loadingCover = _loading && _items.isEmpty && _teams.isEmpty;

    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: RaqimCoverScaffold(
        coverHeight: 308,
        backdrop: RaqimBackdropVariant.green,
        title: 'الطلاب والحلقات',
        actions: [
          const ModeSwitcher(),
          RaqimBarButton(
            iconName: RaqimIcons.bell,
            dot: true,
            tooltip: 'الإشعارات الإدارية',
            onTap: () => context.push('/admin/notifications'),
          ),
          RaqimBarAvatar(
            label: avatarLetter,
            tooltip: 'حسابي',
            onTap: () => context.go('/admin/account'),
          ),
        ],
        cover: _StudentsCover(
          meta: loadingCover
              ? null
              : _coverKicker(
                  shownStudents: _items.length,
                  totalStudents: _stats?.students ?? _matchingStudents,
                  shownTeams: _teams.length,
                  totalTeams: _stats?.teams,
                ),
        ),
        onRefresh: _refresh,
        // The shared teams pane brings its own 16 px side padding, so the
        // teams sheet spans the full width (same geometry as before; keeps
        // its section header fitting at 320 px).
        sheetPadding: selected == AdminPeopleSegment.teams
            ? _teamsSheetPadding(context, compact)
            : null,
        bottomBar: _bottomBar(context, compact, selected, hostedDock),
        reserveDock: hostedDock,
        floatingActionButton:
            !_selection.active &&
                selected == AdminPeopleSegment.students &&
                canEditModule(context, 'students')
            ? _buildFab()
            : null,
        slivers: slivers,
      ),
    );
  }

  /// Prototype cover meta: «N من M طالبًا · K من H حلقات».
  String _coverKicker({
    required int shownStudents,
    required int? totalStudents,
    required int shownTeams,
    required int? totalTeams,
  }) {
    final String students;
    if (totalStudents != null && totalStudents > shownStudents) {
      students =
          '${formatNumber(shownStudents)} من ${formatNumber(totalStudents)} طالبًا';
    } else {
      students = '${formatNumber(shownStudents)} طالبًا';
    }
    final String teams;
    if (totalTeams != null && totalTeams > shownTeams) {
      teams =
          '${formatNumber(shownTeams)} من ${formatNumber(totalTeams)} حلقات';
    } else {
      teams = '${formatNumber(shownTeams)} حلقات';
    }
    return '$students · $teams';
  }

  /// Sheet padding for the teams segment: zero side padding (the pane pads
  /// itself) and the same bottom inset [RaqimCoverScaffold] would use.
  EdgeInsets _teamsSheetPadding(BuildContext context, bool compact) {
    final bottom =
        (compact ? 118.0 : 44.0) + MediaQuery.paddingOf(context).bottom;
    return EdgeInsets.fromLTRB(0, 12, 0, bottom);
  }

  /// Bulk selection bar above the dock on compact windows, or alone on wide
  /// ones. Only shown while the students segment is in view.
  Widget? _bottomBar(
    BuildContext context,
    bool compact,
    AdminPeopleSegment? selected,
    bool hostedDock,
  ) {
    // When the shell hosts the dock, only the selection bar is local and the
    // scaffold lifts it above the hosted dock lane.
    final dock = compact && !hostedDock
        ? const AdminDock(selectedPath: '/admin/students')
        : null;
    final bar = selected == AdminPeopleSegment.students && _selection.active
        ? RaqimFadePop(
            key: ValueKey<int>(_selection.count),
            child: _selectionBar(context),
          )
        : null;
    if (bar == null) return dock;
    if (dock == null) return bar;
    return Column(mainAxisSize: MainAxisSize.min, children: [bar, dock]);
  }

  /// Prototype FAB (`إضافة`): «طالب جديد» + «استيراد Excel».
  Widget _buildFab() => RaqimFab(
    tooltip: 'إضافة',
    actions: [
      RaqimFabAction(
        label: 'طالب جديد',
        iconName: RaqimIcons.userPlus,
        onPressed: _addStudent,
      ),
      RaqimFabAction(
        label: 'استيراد Excel',
        iconName: RaqimIcons.fileIn,
        onPressed: () => context.push('/admin/excel'),
      ),
    ],
  );

  Future<void> _openRoute(String path) async {
    await context.push(path);
    if (mounted) setState(() => _revision++);
  }

  List<Widget> _studentSlivers(
    BuildContext context,
    List<AdminPeopleSegment> segments,
    AdminPeopleSegment selected,
  ) {
    final visible = _items;
    return [
      const SliverToBoxAdapter(child: ConnectivityBanner()),
      if (segments.length > 1)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AdminPeopleSwitcher(
              segments: segments,
              selected: selected,
              onChanged: _switchSegment,
            ),
          ),
        ),
      SliverToBoxAdapter(child: _searchRow(context)),
      // The contextual header replaces the toolbar in place: the bar keeps
      // its height (Visibility maintainSize) so entering selection never
      // pushes the list down. Search stays usable.
      SliverToBoxAdapter(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Visibility(
              visible: !_selection.active,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: _toolbar(context),
            ),
            if (_selection.active) _selectionHeader(visible),
          ],
        ),
      ),
      if (_filter.activeCount > 0)
        SliverToBoxAdapter(child: _summaryRow(context)),
      SliverToBoxAdapter(child: _progressBar(context)),
      ..._bodySlivers(context),
    ];
  }

  List<Widget> _teamSlivers(
    BuildContext context,
    List<AdminPeopleSegment> segments,
    AdminPeopleSegment selected,
  ) {
    final compact = ResponsiveScope.of(context).isCompact;
    // Keep the pane's own scrollable list clear of the floating dock.
    final dockInset = compact
        ? 82.0 + MediaQuery.paddingOf(context).bottom
        : 0.0;
    return [
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: ConnectivityBanner(),
        ),
      ),
      if (segments.length > 1)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: AdminPeopleSwitcher(
              segments: segments,
              selected: selected,
              onChanged: _switchSegment,
            ),
          ),
        ),
      SliverFillRemaining(
        hasScrollBody: true,
        child: Padding(
          padding: EdgeInsets.only(bottom: dockInset),
          child: AdminPeopleTeamsPane(
            revision: _revision,
            openRoute: _openRoute,
          ),
        ),
      ),
    ];
  }

  Widget _progressBar(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return SizedBox(
      height: 3,
      child: _refreshing
          ? LinearProgressIndicator(
              minHeight: 3,
              color: tokens.brand,
              backgroundColor: tokens.surfaceSubtle,
            )
          : null,
    );
  }

  Widget _selectionHeader(List<AdminStudentRow> visible) {
    // The header switches to a 40px icon action below 360px, so it fits the
    // narrowest phone without a horizontal scroller.
    return RaqimFadePop(
      key: ValueKey<int>(_selection.count),
      child: StudentSelectionHeader(controller: _selection, visible: visible),
    );
  }

  Widget _searchRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 8),
      child: TextField(
        controller: _search,
        onChanged: _onSearchChanged,
        // Neither the server nor the full-read path exposes phones, so
        // the hint must not promise a phone search that cannot match.
        decoration: const InputDecoration(
          hintText: 'ابحث: اسم / باركود / حلقة',
          prefixIcon: Icon(Icons.search),
        ),
      ),
    );
  }

  Widget _toolbar(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final sortActive = _filter.sort != StudentSort.name;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsetsDirectional.only(start: 0, end: 4),
              child: Row(
                children: [
                  _quickChip(
                    'الكل',
                    selected: _filter.activeCount == 0,
                    onTap: _clearFilters,
                  ),
                  const SizedBox(width: 6),
                  _quickChip(
                    'بلا حلقة',
                    selected: _filter.noTeam,
                    onTap: () => _applyFilter(
                      _filter.noTeam
                          ? _filter.copyWith(noTeam: false)
                          : _filter.copyWith(noTeam: true, clearTeam: true),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _quickChip(
                    'معطّل',
                    selected: _filter.active == false,
                    onTap: () => _applyFilter(
                      _filter.active == false
                          ? _filter.copyWith(clearActive: true)
                          : _filter.copyWith(active: false),
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            key: const Key('students-filter-button'),
            tooltip: 'تصفية',
            icon: Badge(
              isLabelVisible: _filter.activeCount > 0,
              label: Text('${_filter.activeCount}'),
              child: const Icon(Icons.filter_list),
            ),
            onPressed: _openFilterSheet,
          ),
          IconButton(
            key: const Key('students-sort-button'),
            tooltip: 'ترتيب',
            icon: Badge(
              isLabelVisible: sortActive,
              smallSize: 8,
              child: Icon(Icons.sort, color: sortActive ? tokens.brand : null),
            ),
            onPressed: _openSortSheet,
          ),
        ],
      ),
    );
  }

  Widget _quickChip(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      selectedColor: tokens.brandTint,
      backgroundColor: tokens.surfaceSubtle,
      side: BorderSide(
        color: selected ? tokens.brandBorder : tokens.borderStructural,
      ),
      shape: RaqimRadii.squircle(RaqimRadii.pill),
      labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: selected ? tokens.brandText : tokens.textSecondary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
      ),
      onSelected: (_) => onTap(),
    );
  }

  Widget _summaryRow(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final chips = <Widget>[];
    if (_filter.noTeam) {
      chips.add(
        _summaryChip(
          'بلا حلقة',
          () => _applyFilter(_filter.copyWith(noTeam: false)),
        ),
      );
    } else if (_filter.teamId != null) {
      chips.add(
        _summaryChip(
          _teamLabel ?? 'حلقة',
          () => _applyFilter(_filter.copyWith(clearTeam: true)),
        ),
      );
    }
    if (_filter.yearFrom != null || _filter.yearTo != null) {
      final from = _filter.yearFrom;
      final to = _filter.yearTo;
      chips.add(
        _summaryChip(
          from != null && to != null ? 'ميلاد $from–$to' : 'سنة الميلاد',
          () => _applyFilter(_filter.copyWith(clearYear: true)),
        ),
      );
    }
    if (_filter.active != null) {
      chips.add(
        _summaryChip(
          _filter.active == false ? 'معطّل' : 'نشط',
          () => _applyFilter(_filter.copyWith(clearActive: true)),
        ),
      );
    }
    if (_filter.minPages != null) {
      chips.add(
        _summaryChip(
          'صفحات ≥ ${_filter.minPages}',
          () => _applyFilter(_filter.copyWith(clearMinPages: true)),
        ),
      );
    }
    if (_filter.minSessions != null) {
      chips.add(
        _summaryChip(
          'جلسات ≥ ${_filter.minSessions}',
          () => _applyFilter(_filter.copyWith(clearMinSessions: true)),
        ),
      );
    }
    if (_filter.minTestedJuz != null) {
      chips.add(
        _summaryChip(
          'أجزاء ≥ ${_filter.minTestedJuz}',
          () => _applyFilter(_filter.copyWith(clearMinTestedJuz: true)),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 6),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: chips,
            ),
          ),
          TextButton(
            key: const Key('students-clear-filters'),
            onPressed: _clearFilters,
            style: TextButton.styleFrom(foregroundColor: tokens.textMuted),
            child: const Text('مسح'),
          ),
        ],
      ),
    );
  }

  Widget _summaryChip(String label, VoidCallback onClear) {
    return AppChip(
      label: label,
      icon: Icons.close,
      color: Theme.of(context).extension<AppTokens>()!.info,
      onTap: onClear,
    );
  }

  Future<void> _openFilterSheet() async {
    final teams = await _ensureTeams();
    if (!mounted) return;
    final result = await showStudentFilterSheet(
      context,
      filter: _filter,
      teams: teams,
      showCounters: _countersAvailable,
    );
    if (result != null && mounted) _applyFilter(result);
  }

  Future<void> _openSortSheet() async {
    final counters = _countersAvailable;
    final options = <({StudentSort value, String label, IconData icon})>[
      (value: StudentSort.name, label: 'الاسم', icon: Icons.sort_by_alpha),
      (
        value: StudentSort.yearAsc,
        label: 'سنة الميلاد (الأقدم)',
        icon: Icons.arrow_upward,
      ),
      (
        value: StudentSort.yearDesc,
        label: 'سنة الميلاد (الأحدث)',
        icon: Icons.arrow_downward,
      ),
      if (counters) ...[
        (
          value: StudentSort.pagesDesc,
          label: 'الصفحات المحفوظة',
          icon: Icons.menu_book_outlined,
        ),
        (
          value: StudentSort.attendanceDesc,
          label: 'الجلسات المحضورة',
          icon: Icons.event_available_outlined,
        ),
        (
          value: StudentSort.testedJuzDesc,
          label: 'الأجزاء المختبرة',
          icon: Icons.workspace_premium_outlined,
        ),
      ],
    ];
    final result = await showSortSheet<StudentSort>(
      context,
      title: 'ترتيب الطلاب',
      options: options,
      selected: _filter.sort,
    );
    if (result != null && mounted) {
      _applyFilter(_filter.copyWith(sort: result));
    }
  }

  /// Loading, error, empty and data states as slivers inside the same sheet.
  List<Widget> _bodySlivers(BuildContext context) {
    if (_loading && _items.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: AppLoadingView(compact: true)),
          ),
        ),
      ];
    }
    if (_error != null && _items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SectionError(onRetry: _reload, message: 'تعذر تحميل الطلاب'),
          ),
        ),
      ];
    }
    if (_items.isEmpty) {
      if (_filter.activeCount > 0 || _filter.query.trim().isNotEmpty) {
        return [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 24),
              child: EmptyState(
                title: 'لا طلاب بهذا البحث',
                message: 'جرّب اسمًا آخر أو امسح التصفية لعرض كل الطلاب.',
                icon: Icons.search_off,
                actionLabel: 'مسح الفلاتر',
                onAction: _clearFilters,
              ),
            ),
          ),
        ];
      }
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 24),
            child: EmptyState(
              title: 'لا طلاب',
              icon: Icons.groups_outlined,
              message: 'أضف أول طالب',
            ),
          ),
        ),
      ];
    }
    final compact = ResponsiveScope.of(context).isCompact;
    return [
      SliverToBoxAdapter(
        child: RaqimFadePop(
          key: ValueKey<String>(
            'students-caption-${_filter.query}-${_items.length}',
          ),
          child: _tableCaption(context),
        ),
      ),
      SliverList.builder(
        itemCount: _items.length,
        itemBuilder: (context, index) => RaqimReveal(
          index: index,
          child: _studentTile(context, _items[index]),
        ),
      ),
      if (_capped) SliverToBoxAdapter(child: _cappedHint(context)),
      SliverToBoxAdapter(child: _footer(context)),
      // While selecting, the bulk bar sits above the dock (compact) or alone
      // at the bottom (wide): reserve room so the last row stays reachable.
      if (_selection.active)
        SliverToBoxAdapter(child: SizedBox(height: compact ? 68 : 0)),
    ];
  }

  Widget _tableCaption(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final countStyle = RaqimType.styleOf(
      RaqimType.label,
      color: tokens.textMuted,
    ).copyWith(fontWeight: FontWeight.w700);
    final noteStyle = RaqimType.styleOf(
      RaqimType.caption,
      color: tokens.textMuted,
    );
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'الطلاب (${_items.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: countStyle,
                  ),
                ),
                if (_fullMode) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'فلترة محلية',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: noteStyle,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'الطالب · الحلقة · الباركود',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: noteStyle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cappedHint(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        'تُعرض أول 1000 نتيجة فقط. ضيّق الفلاتر لرؤية الباقي.',
        textAlign: TextAlign.center,
        style: RaqimType.styleOf(RaqimType.label, color: tokens.textMuted),
      ),
    );
  }

  Widget _studentTile(BuildContext context, AdminStudentRow student) {
    final canMessage = hasAnyAbility(context, const ['messagesExport']);
    return AdminStudentTile(
      key: ValueKey('student-row-${student.id}'),
      student: student,
      selected: _selection.contains(student.id),
      selecting: _selection.active,
      onTap: () {
        if (_selection.active) {
          _selection.toggle(student.id, student);
          if (_selection.count == 0) _selection.end();
        } else {
          context.push('/admin/students/${student.id}');
        }
      },
      onLongPress: () => _beginSelection(student),
      // Never offer a QR sheet for a row the server returned without a code;
      // the bulk export path can still resolve missing codes.
      onBarcode: student.hasBarcode
          ? () => _showStudentBarcode(context, student)
          : null,
      onWhatsApp: canMessage
          ? () => _sendStudentWhatsApp(context, student)
          : null,
      // Selection is entered from the header or a long-press; the old
      // «تحديد» overflow item only duplicated it and crowded the name column.
    );
  }

  void _beginSelection(AdminStudentRow student) {
    _selection.begin(student.id, student);
    _syncVisible();
  }

  Widget _footer(BuildContext context) {
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: AppLoadingDots(size: 8, spacing: 6)),
      );
    }
    if (_loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            const Text('تعذّر تحميل المزيد'),
            TextButton.icon(
              onPressed: () => _load(reset: false),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }
    if (!_hasMore) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: TextButton.icon(
          onPressed: () => _load(reset: false),
          icon: const Icon(Icons.expand_more, size: 18),
          label: const Text('تحميل المزيد'),
        ),
      ),
    );
  }

  Widget _selectionBar(BuildContext context) {
    final rows = _selection.selectedRows;
    final canBarcode = hasAnyAbility(context, const ['barcodeExport']);
    final canMessage = hasAnyAbility(context, const ['messagesExport']);
    // Team membership is a teams write, not a students write.
    final canTeams = canEditModule(context, 'teams');
    final canActivate = canDeleteModule(context, 'students');
    final hasTeams = rows.any((row) => row.teamList.isNotEmpty);
    final anyActive = rows.any((row) => row.active);
    final anyInactive = rows.any((row) => !row.active);
    final more = <SelectionAction>[
      if (canMessage)
        SelectionAction(
          label: 'رسالة مخصصة',
          subtitle: 'اكتب نصًا وأرسله للمحددين',
          icon: Icons.edit_note,
          onPressed: _composeMessage,
        ),
      if (canMessage)
        SelectionAction(
          label: 'إرسال بيانات الدخول',
          subtitle: 'اسم المستخدم وكلمة المرور ورابط التطبيق',
          icon: Icons.key_outlined,
          onPressed: _sendCredentials,
        ),
      if (canTeams)
        SelectionAction(
          label: 'إضافة إلى حلقة',
          icon: Icons.group_add_outlined,
          onPressed: _addToTeam,
        ),
      if (canTeams && hasTeams)
        SelectionAction(
          label: 'إزالة من حلقة',
          icon: Icons.group_remove_outlined,
          onPressed: _removeFromTeam,
        ),
      if (canActivate && anyActive)
        SelectionAction(
          label: 'تعطيل',
          icon: Icons.block,
          danger: true,
          onPressed: () => _setActive(false),
        ),
      if (canActivate && anyInactive)
        SelectionAction(
          label: 'تنشيط',
          icon: Icons.check_circle_outline,
          onPressed: () => _setActive(true),
        ),
    ];
    return SelectionActionBar(
      barcode: canBarcode
          ? SelectionAction(
              label: 'باركود',
              icon: Icons.qr_code_2,
              onPressed: _exportBarcodes,
            )
          : null,
      message: canMessage
          ? SelectionAction(
              label: 'رسالة',
              icon: Icons.chat_bubble_outline,
              onPressed: _showPhones,
            )
          : null,
      more: more,
    );
  }

  Future<void> _exportBarcodes() async {
    final rows = List<AdminStudentRow>.of(_selection.selectedRows);
    if (rows.isEmpty) return;
    final repo = AdminRepositoryScope.of(context);
    final missing = [
      for (final row in rows)
        if (!row.hasBarcode) row.id,
    ];
    var codes = const <int, String>{};
    if (missing.isNotEmpty) {
      try {
        codes = await repo.barcodesFor(missing);
      } catch (_) {}
    }
    if (!mounted) return;
    await showBarcodeExportSheet(
      context,
      title: 'الطلاب المحددون',
      students: [
        for (final row in rows)
          BarcodeStudent(
            id: row.id,
            name: row.name,
            code: row.hasBarcode ? row.barcode : (codes[row.id] ?? ''),
          ),
      ],
    );
  }

  /// The visible «رسالة» action is the plain per-number list: no composer,
  /// no recipient count, no queue.
  void _showPhones() {
    final rows = List<AdminStudentRow>.of(_selection.selectedRows);
    if (rows.isEmpty) return;
    showStudentPhonesSheet(context, AdminRepositoryScope.of(context), rows);
  }

  void _composeMessage() {
    final rows = List<AdminStudentRow>.of(_selection.selectedRows);
    if (rows.isEmpty) return;
    showCustomMessageSheet(
      context,
      students: rows,
      repository: AdminRepositoryScope.of(context),
      scopeLabel: 'الطلاب',
      credentialsRepository: widget.credentialsRepository,
      fetchAppInfo: widget.fetchAppInfo,
      mosqueName: currentProfile(context)?.mosqueName,
    );
  }

  void _sendCredentials() {
    final rows = List<AdminStudentRow>.of(_selection.selectedRows);
    if (rows.isEmpty) return;
    showCredentialsSendSheet(
      context,
      studentIds: [for (final row in rows) row.id],
      mosqueName: currentProfile(context)?.mosqueName ?? '',
      repository: widget.credentialsRepository,
      fetchAppInfo: widget.fetchAppInfo,
    );
  }

  Future<void> _addToTeam() async {
    final rows = List<AdminStudentRow>.of(_selection.selectedRows);
    if (rows.isEmpty) return;
    final repo = AdminRepositoryScope.of(context);
    final teams = await _ensureTeams();
    if (!mounted) return;
    if (teams.isEmpty) {
      _snack('لا حلقات متاحة');
      return;
    }
    final outcome = await showStudentTeamActionsSheet(
      context,
      title: 'إضافة إلى حلقة',
      actionLabel: 'إضافة',
      subtitle: '${rows.length} طالب',
      teams: teams,
      repository: repo,
      studentIds: [for (final row in rows) row.id],
      add: true,
    );
    if (outcome == null || !mounted) return;
    _bulkSnack('تمت إضافة', outcome.result);
    _selection.end();
    _load(reset: true, forceFull: true);
  }

  Future<void> _removeFromTeam() async {
    final rows = List<AdminStudentRow>.of(_selection.selectedRows);
    if (rows.isEmpty) return;
    final repo = AdminRepositoryScope.of(context);
    final allTeams = await _ensureTeams();
    if (!mounted) return;
    final ids = {for (final row in rows) ...row.teamIds};
    final names = <String>{for (final row in rows) ...row.teamList};
    final teams = [
      for (final team in allTeams)
        if (ids.contains(team.id) || names.contains(team.name)) team,
    ];
    if (teams.isEmpty) {
      _snack('لا حلقة مشتركة بين الطلاب المحددين');
      return;
    }
    final outcome = await showStudentTeamActionsSheet(
      context,
      title: 'إزالة من حلقة',
      actionLabel: 'إزالة',
      subtitle: '${rows.length} طالب',
      teams: teams,
      repository: repo,
      studentIds: [for (final row in rows) row.id],
      add: false,
      confirm: (team) async =>
          await _confirm(
            title: 'إزالة ${rows.length} طالب من ${team.name}؟',
            body: 'سيبقون في سجلات الحضور.',
            confirmLabel: 'إزالة',
            danger: true,
          ) ??
          false,
    );
    if (outcome == null || !mounted) return;
    _bulkSnack('تمت إزالة', outcome.result);
    _selection.end();
    _load(reset: true, forceFull: true);
  }

  Future<void> _setActive(bool active) async {
    final rows = List<AdminStudentRow>.of(_selection.selectedRows);
    if (rows.isEmpty) return;
    final ok = await _confirm(
      title: active
          ? 'تنشيط ${rows.length} طالب؟'
          : 'تعطيل ${rows.length} طالب؟',
      body: active ? 'سيعودون إلى القوائم النشطة.' : 'سيبقون في السجلات.',
      confirmLabel: active ? 'تنشيط' : 'تعطيل',
      danger: !active,
    );
    if (ok != true || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    try {
      final result = await repo.bulkSetStudentsActive([
        for (final row in rows) row.id,
      ], active);
      if (!mounted) return;
      _bulkSnack(active ? 'تم تنشيط' : 'تم تعطيل', result);
      _selection.end();
      _load(reset: true, forceFull: true);
    } catch (error) {
      if (mounted) _snack('تعذّر تحديث الطلاب: $error');
    }
  }

  Future<bool?> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    bool danger = false,
  }) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return showRaqimDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            key: const Key('student-confirm-action'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: danger
                ? TextButton.styleFrom(foregroundColor: tokens.dangerText)
                : null,
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  /// One compact snack for a bulk result: updated count plus a per-reason
  /// skipped summary (`forbidden`, `typeConflict`), never a raw error dump.
  void _bulkSnack(String done, AdminBulkStudentResult result) {
    if (!result.hasSkipped) {
      _snack('$done ${result.updated}');
      return;
    }
    final counts = <String, int>{};
    for (final skip in result.skipped) {
      counts.update(skip.reason, (value) => value + 1, ifAbsent: () => 1);
    }
    String label(String reason) => switch (reason) {
      'forbidden' => 'بلا صلاحية',
      'typeConflict' => 'تعارض نوع',
      _ => 'سبب آخر',
    };
    final summary = counts.entries
        .map((entry) => '${label(entry.key)} ${entry.value}')
        .join('، ');
    _snack(
      '$done ${result.updated} · تُخطّي ${result.skipped.length} ($summary)',
    );
  }

  void _snack(String message) {
    if (!mounted) return;
    RaqimToast.show(context, message);
  }

  void _showStudentBarcode(BuildContext context, AdminStudentRow student) {
    showAppSheet<void>(
      context: context,
      maxWidth: 420,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'باركود ${student.name}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            QrCodeCard(code: student.barcode, size: 180),
            const SizedBox(height: 8),
            Text(
              student.barcode,
              textDirection: TextDirection.ltr,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).extension<AppTokens>()!.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addStudent() async {
    if (_addingStudent) return;
    setState(() => _addingStudent = true);
    final repo = AdminRepositoryScope.of(context);
    final name = TextEditingController();
    final father = TextEditingController();
    final year = TextEditingController();
    final phone = TextEditingController();
    try {
      final teams = await repo.teams();
      if (!mounted) return;
      int? teamId;
      var submitting = false;
      var error = '';
      final created = await showAppSheet<int>(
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
                  'طالب جديد',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: name,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'الاسم'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: father,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'اسم الأب',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: year,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'سنة الميلاد',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'رقم ولي الأمر (اختياري)',
                  ),
                ),
                const SizedBox(height: 12),
                SearchPickerField<AdminTeamRow>(
                  label: 'اختر الحلقة (اختياري)',
                  items: teams,
                  titleBuilder: (t) => t.name,
                  subtitleBuilder: (t) =>
                      '${t.typeName} · ${t.studentsCount} طالب',
                  value: teamId == null
                      ? null
                      : teams.where((t) => t.id == teamId).firstOrNull,
                  onChanged: (t) => setSheetState(() => teamId = t.id),
                ),
                const SizedBox(height: 8),
                Text(
                  'يُنشأ الباركود والحساب تلقائيًا.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                  label: submitting ? 'جارٍ الإنشاء…' : 'إنشاء',
                  loading: submitting,
                  onPressed: submitting
                      ? null
                      : () async {
                          final trimmed = name.text.trim();
                          if (trimmed.isEmpty) {
                            setSheetState(
                              () => error = 'أدخل اسم الطالب أولًا.',
                            );
                            return;
                          }
                          setSheetState(() {
                            submitting = true;
                            error = '';
                          });
                          try {
                            final id = await repo.addStudent(
                              name: trimmed,
                              fatherName: father.text.trim().isEmpty
                                  ? null
                                  : father.text.trim(),
                              yearOfBirth: int.tryParse(year.text),
                              teamId: teamId,
                              phone: phone.text.trim(),
                            );
                            if (context.mounted) {
                              Navigator.of(context).pop(id);
                            }
                          } catch (e) {
                            if (!context.mounted) return;
                            setSheetState(() {
                              submitting = false;
                              error = 'تعذّر إنشاء الطالب: $e';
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
      if (created != null) {
        context.push('/admin/students/$created');
      }
      _reload();
    } catch (error) {
      if (!mounted) return;
      _snack('تعذّر فتح نموذج الطالب: $error');
    } finally {
      if (mounted) setState(() => _addingStudent = false);
    }
  }
}

Future<void> _sendStudentWhatsApp(
  BuildContext context,
  AdminStudentRow student,
) {
  // Plain per-number list, exactly like the student profile page: no recipient
  // count, session settings or queue on a single-student action.
  return showStudentPhonesSheet(context, AdminRepositoryScope.of(context), [
    student,
  ]);
}

/// Cover content for `d5-students`: the «الطلاب والحلقات» title (highlight in
/// sun), the students/teams counts meta line and the waving `wave-hi`
/// character (bob).
class _StudentsCover extends StatelessWidget {
  const _StudentsCover({required this.meta});

  final String? meta;

  static const double _charWidth = 140;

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
            // Never throws on short/narrow covers: content is clipped, not
            // overflowed, at 320 px with 1.3 text scale.
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: RaqimCoverHello(
                title: 'الطلاب والحلقات',
                highlight: 'والحلقات',
                subtitle: meta,
                endReserve: _charWidth,
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.waveHi,
          width: _charWidth,
          bottom: 30,
          motion: RaqimCharacterMotion.bob,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}
