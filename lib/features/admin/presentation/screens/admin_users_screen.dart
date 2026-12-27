import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../../shared/permissions.dart';
import '../../data/admin_refresh.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import '../widgets/account_create_sheet.dart';
import '../widgets/admin_role_badges.dart';
import 'admin_user_detail_screen.dart';

/// E11 - Users + permissions. Server-paginated/searchable account list.
/// Permissions are loaded/saved from `/admin/users/{id}/permissions`.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  final _items = <AdminUserRow>[];
  final _snapshot = <AdminUserRow>[];
  String _filter = 'all';
  int _page = 1;
  int _requestId = 0;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;
  bool _refreshing = false;
  bool _creatingAccount = false;
  Object? _error;
  Object? _loadMoreError;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    AdminRefresh.instance.addListener(_onOrgChanged);
    _load(reset: true);
  }

  @override
  void dispose() {
    AdminRefresh.instance.removeListener(_onOrgChanged);
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onOrgChanged() {
    if (!mounted) return;
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    final requestId = ++_requestId;
    if (!mounted) return;
    if (reset) {
      setState(() {
        _loading = _items.isEmpty;
        _refreshing = _items.isNotEmpty;
        _error = null;
        _loadMoreError = null;
        _page = 1;
        _hasMore = true;
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() {
        _loadingMore = true;
        _loadMoreError = null;
      });
    }

    final repo = AdminRepositoryScope.of(context);
    final fetchPage = reset ? 1 : _page;
    if (reset) {
      try {
        final cached = await repo.usersPageCached(
          query: _search.text,
          filter: _filter,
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
        }
      } catch (_) {
        // A cache miss is normal.
      }
    }

    try {
      final result = await repo
          .usersPage(
            query: _search.text,
            filter: _filter,
            page: fetchPage,
            pageSize: 30,
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted || requestId != _requestId) return;
      var items = result.items;
      var hasMore = result.hasMore;
      final query = _search.text.trim();
      if (reset && query.isEmpty) {
        _snapshot
          ..clear()
          ..addAll(items);
      } else if (reset && items.isEmpty && _snapshot.isNotEmpty) {
        // The server only searches name/username/email. Student accounts often
        // have an empty name, so an id/username/display-name match can miss.
        // Fall back to the rows already loaded on this page.
        items = _snapshot.where((row) => _matchesPage(row, query)).toList();
        hasMore = false;
      }
      setState(() {
        if (reset) {
          _items
            ..clear()
            ..addAll(items);
        } else {
          _items.addAll(items);
        }
        _hasMore = hasMore;
        _page = result.page + 1;
        _loading = false;
        _loadingMore = false;
        _refreshing = false;
        _error = null;
        _loadMoreError = null;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _refreshing = false;
        if (reset && _items.isEmpty) {
          _error = error;
        } else if (reset) {
          _loadMoreError = error;
        } else {
          _loadMoreError = error;
        }
      });
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients || _loadingMore || !_hasMore) return;
    if (_loadMoreError != null) return;
    if (_scroll.position.maxScrollExtent <= 0) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 240) {
      _load(reset: false);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _load(reset: true);
    });
  }

  void _setFilter(String filter) {
    if (_filter == filter) return;
    setState(() => _filter = filter);
    _load(reset: true);
  }

  bool _matchesPage(AdminUserRow row, String query) {
    final q = query.trim().toLowerCase();
    if (!_matchesFilter(row)) return false;
    if (q.isEmpty) return true;
    final username = row.username.trim().toLowerCase();
    if (row.id.toString() == q) return true;
    if (row.studentId?.toString() == q) return true;
    if (row.teacherId?.toString() == q) return true;
    return username.contains(q) ||
        row.displayName.toLowerCase().contains(q) ||
        row.teamNames.any((team) => team.toLowerCase().contains(q));
  }

  bool _matchesFilter(AdminUserRow row) {
    return switch (_filter) {
      'student' => row.isStudent,
      'teacher' => row.isTeacher,
      'supervisor' => row.isSupervisor,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final canManage = hasAnyAbility(context, const ['userManagement']);
    return Scaffold(
      appBar: AppBar(
        title: const Text('الحسابات والصلاحيات'),
        actions: [
          if (canManage)
            IconButton(
              tooltip: _creatingAccount
                  ? 'جارٍ إنشاء الحساب…'
                  : 'إنشاء حساب مشرف أو مدرس',
              onPressed: _creatingAccount ? null : _createAccount,
              icon: const Icon(Icons.person_add_alt_1_outlined),
            ),
        ],
      ),
      body: ResponsivePage(
        maxWidth: 900,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: _onSearchChanged,
                decoration: const InputDecoration(
                  hintText: 'ابحث بالاسم أو اسم المستخدم',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            SizedBox(
              height: 4,
              child: _refreshing
                  ? const LinearProgressIndicator(
                      minHeight: 3,
                      color: AppColors.greenDeep,
                      backgroundColor: AppColors.line2,
                    )
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (key, label) in const [
                    ('all', 'الكل'),
                    ('student', 'الطلاب'),
                    ('teacher', 'المعلمون'),
                    ('supervisor', 'المشرفون'),
                  ])
                    AppChip(
                      label: label,
                      selected: _filter == key,
                      onTap: () => _setFilter(key),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(child: _body(context)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading && _items.isEmpty) return const AppLoadingView();
    if (_error != null && _items.isEmpty) {
      return AppErrorView(error: _error, onRetry: () => _load(reset: true));
    }
    if (_items.isEmpty) {
      final canManage = hasAnyAbility(context, const ['userManagement']);
      return EmptyState(
        title: 'لا توجد حسابات',
        icon: Icons.people_outline,
        message: 'جرّب بحثًا آخر أو غيّر التصفية.',
        actionLabel: canManage ? 'إنشاء حساب' : null,
        onAction: canManage ? _createAccount : null,
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: _items.length + 1,
      itemBuilder: (context, i) {
        if (i >= _items.length) return _footer(context);
        return _userTile(context, _items[i]);
      },
    );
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
            const Text('تعذر تحميل المزيد'),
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

  Widget _userTile(BuildContext context, AdminUserRow row) {
    final kind = row.isAdmin
        ? AdminUserKind.admin
        : row.isTeacher
        ? AdminUserKind.teacher
        : AdminUserKind.student;
    final subtitle = [
      if (row.usernameLabel.isNotEmpty) row.usernameLabel,
      if (row.teamNames.isNotEmpty) row.teamNames.join(' • '),
    ].join(' • ');
    final avatarBg = switch (kind) {
      AdminUserKind.admin => AppColors.tealTint,
      AdminUserKind.teacher => AppColors.amberTint,
      AdminUserKind.student => AppColors.greenTint,
    };
    final avatarFg = switch (kind) {
      AdminUserKind.admin => AppColors.teal,
      AdminUserKind.teacher => AppColors.rewardText,
      AdminUserKind.student => AppColors.greenDeep,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        radius: RaqimRadii.md,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onTap: () => _openDetail(context, row, kind),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: avatarBg,
                shape: RaqimRadii.squircle(RaqimRadii.sm),
              ),
              child: Icon(
                switch (kind) {
                  AdminUserKind.admin => Icons.admin_panel_settings,
                  AdminUserKind.teacher => Icons.school,
                  AdminUserKind.student => Icons.person,
                },
                size: 20,
                color: avatarFg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.displayName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.title,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            AdminRoleBadges.fromRow(row, size: 16),
            if (!row.active) ...[
              const SizedBox(width: 6),
              const Tooltip(
                message: 'حساب موقوف',
                triggerMode: TooltipTriggerMode.longPress,
                child: Icon(Icons.block, size: 16, color: AppColors.danger),
              ),
            ],
            const SizedBox(width: 6),
            const Icon(Icons.chevron_left, color: AppColors.line3),
          ],
        ),
      ),
    );
  }

  Future<void> _createAccount() async {
    if (_creatingAccount) return;
    setState(() => _creatingAccount = true);
    try {
      final repo = AdminRepositoryScope.of(context);
      final created = await showCreateAccountSheet(context, repository: repo);
      if (!mounted || created == null) return;
      final refreshed = await repo.user(created.user.id) ?? created.user;
      if (!mounted) return;
      await _load(reset: true);
      if (!mounted) return;
      await _openDetail(
        context,
        refreshed,
        created.role == AdminAccountRole.teacher
            ? AdminUserKind.teacher
            : AdminUserKind.admin,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('تعذّر إنشاء الحساب: $error')));
    } finally {
      if (mounted) setState(() => _creatingAccount = false);
    }
  }

  Future<void> _openDetail(
    BuildContext context,
    AdminUserRow row,
    AdminUserKind kind,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AdminUserDetailScreen(
          userId: row.id,
          name: row.displayName,
          kind: kind,
          isTeacher: row.isTeacher,
          teacherId: row.teacherId,
          studentId: row.studentId,
          username: row.username,
          teams: row.teamNames,
        ),
      ),
    );
    if (!mounted) return;
    _load(reset: true);
  }
}
