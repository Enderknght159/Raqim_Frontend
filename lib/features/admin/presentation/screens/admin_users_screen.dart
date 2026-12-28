import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../shared/permissions.dart';
import '../../data/admin_refresh.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import '../widgets/account_create_sheet.dart';
import 'admin_user_detail_screen.dart';

/// E11 — Users + teachers (prototype `s2-users`): accounts list with search,
/// role filters and multi-role badges, plus a teachers tab, under a deep
/// 274px cover with a floating back bar.
///
/// Server-paginated/searchable account list. Permissions are loaded/saved from
/// `/admin/users/{id}/permissions` on the detail screen.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  final _items = <AdminUserRow>[];
  final _snapshot = <AdminUserRow>[];
  final _teachers = <AdminTeacherRow>[];
  String _filter = 'all';
  String _tab = 'users';
  int _page = 1;
  int _requestId = 0;
  int _totalUsers = 0;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;
  bool _refreshing = false;
  bool _creatingAccount = false;
  Object? _error;
  Object? _loadMoreError;
  bool _teachersLoading = false;
  bool _teachersLoaded = false;
  Object? _teachersError;

  @override
  void initState() {
    super.initState();
    AdminRefresh.instance.addListener(_onOrgChanged);
    _load(reset: true);
    _loadTeachers();
  }

  @override
  void dispose() {
    AdminRefresh.instance.removeListener(_onOrgChanged);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onOrgChanged() {
    if (!mounted) return;
    _load(reset: true);
    _loadTeachers();
  }

  Future<void> _refresh() async {
    await Future.wait([_load(reset: true), _loadTeachers()]);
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
        if (_filter == 'all') _totalUsers = result.total;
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

  Future<void> _loadTeachers() async {
    if (!mounted) return;
    setState(() {
      _teachersLoading = true;
      _teachersError = null;
    });
    try {
      final rows = await AdminRepositoryScope.of(context).teachers();
      if (!mounted) return;
      setState(() {
        _teachers
          ..clear()
          ..addAll(rows);
        _teachersLoading = false;
        _teachersLoaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _teachersLoading = false;
        _teachersError = error;
      });
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || _tab != 'users') return false;
    if (!notification.metrics.hasContentDimensions) return false;
    if (_loadingMore || !_hasMore || _loadMoreError != null) return false;
    final metrics = notification.metrics;
    if (metrics.maxScrollExtent <= 0) return false;
    if (metrics.pixels >= metrics.maxScrollExtent - 240) {
      _load(reset: false);
    }
    return false;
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

  void _setTab(String tab) {
    if (_tab == tab) return;
    setState(() => _tab = tab);
    if (tab == 'teachers' && !_teachersLoaded && !_teachersLoading) {
      _loadTeachers();
    }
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
    final profile = currentProfile(context);
    final profileName = profile?.name.trim() ?? '';
    final avatarLetter = profileName.isEmpty
        ? 'م'
        : profileName.characters.first;
    final userCount = _totalUsers > 0 ? _totalUsers : _items.length;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: RaqimCoverScaffold(
        coverHeight: 274,
        backdrop: RaqimBackdropVariant.deep,
        title: 'المستخدمون والمدرسون',
        showBack: true,
        actions: [
          RaqimBarButton(
            iconName: RaqimIcons.bell,
            dot: true,
            tooltip: 'الإشعارات الإدارية',
            onTap: () => context.push('/admin/notifications'),
          ),
          RaqimBarAvatar(
            label: avatarLetter,
            tooltip: 'حسابي',
            onTap: () => context.push('/admin/account'),
          ),
        ],
        cover: _UsersCover(
          userCount: userCount,
          teacherCount: _teachers.length,
        ),
        onRefresh: _refresh,
        slivers: [
          const SliverToBoxAdapter(child: ConnectivityBanner()),
          SliverToBoxAdapter(
            child: RaqimReveal(
              index: 0,
              child: _UsersTabs(tab: _tab, onChanged: _setTab),
            ),
          ),
          if (_tab == 'users')
            ..._userSlivers(context, canManage)
          else
            ..._teacherSlivers(context),
        ],
      ),
    );
  }

  List<Widget> _userSlivers(BuildContext context, bool canManage) {
    return [
      SliverToBoxAdapter(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'ابحث بالاسم أو اسم المستخدم',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            if (canManage) ...[
              const SizedBox(width: 8),
              _CreateAccountButton(
                busy: _creatingAccount,
                onTap: _creatingAccount ? null : _createAccount,
              ),
            ],
          ],
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 4,
          child: _refreshing
              ? const LinearProgressIndicator(
                  minHeight: 3,
                  color: AppColors.greenDeep,
                  backgroundColor: AppColors.line2,
                )
              : null,
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 9, bottom: 10),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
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
      ),
      ..._usersBody(context, canManage),
    ];
  }

  List<Widget> _usersBody(BuildContext context, bool canManage) {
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
            child: AppErrorView(
              error: _error,
              onRetry: () => _load(reset: true),
            ),
          ),
        ),
      ];
    }
    if (_items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: EmptyState(
              title: 'لا توجد حسابات',
              icon: Icons.people_outline,
              message: 'جرّب بحثًا آخر أو غيّر التصفية.',
              actionLabel: canManage ? 'إنشاء حساب' : null,
              onAction: canManage ? _createAccount : null,
            ),
          ),
        ),
      ];
    }
    // One box sliver keeps every loaded row of the current page in the tree
    // (server pagination loads 30 at a time; "load more" stays scroll-driven).
    return [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < _items.length; i++)
              _userTile(context, _items[i], i),
            _footer(context),
          ],
        ),
      ),
    ];
  }

  List<Widget> _teacherSlivers(BuildContext context) {
    if (_teachersLoading && _teachers.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: AppLoadingView(compact: true)),
          ),
        ),
      ];
    }
    if (_teachersError != null && _teachers.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AppErrorView(error: _teachersError, onRetry: _loadTeachers),
          ),
        ),
      ];
    }
    if (_teachers.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: EmptyState(
              title: 'لا يوجد مدرسون',
              icon: Icons.school_outlined,
              message: 'لم يُضف أي معلم بعد.',
            ),
          ),
        ),
      ];
    }
    return [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < _teachers.length; i++)
              _teacherTile(context, _teachers[i], i),
            RaqimReveal(
              index: _teachers.length > 5 ? 5 : _teachers.length,
              child: const Padding(
                padding: EdgeInsets.only(top: 2, bottom: 8),
                child: _TeacherKeysBanner(),
              ),
            ),
          ],
        ),
      ),
    ];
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

  (String, Color, Color) _avatarSpec(AdminUserRow row) {
    final name = row.displayName;
    final letter = name.isEmpty ? '؟' : name.characters.first;
    if (row.isAdmin) return (letter, AppColors.teal, Colors.white);
    if (row.isSupervisor) {
      return (letter, AppColors.amber, AppColors.textPrimary);
    }
    if (row.isTeacher) return (letter, AppColors.tealLight, Colors.white);
    return (letter, AppColors.greenDeep, Colors.white);
  }

  Widget _userTile(BuildContext context, AdminUserRow row, int index) {
    final kind = row.isAdmin
        ? AdminUserKind.admin
        : row.isTeacher
        ? AdminUserKind.teacher
        : AdminUserKind.student;
    final (letter, avatarBg, avatarFg) = _avatarSpec(row);
    final subtitle = [
      if (row.usernameLabel.isNotEmpty) row.usernameLabel,
      if (row.teamNames.isNotEmpty) row.teamNames.join(' • '),
    ].join(' • ');
    return RaqimReveal(
      index: index,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          radius: 33.6,
          borderColor: AppColors.borderStructural,
          borderWidth: 1.5,
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
          onTap: () => _openDetail(context, row, kind),
          child: Row(
            children: [
              _UserAvatar(
                letter: letter,
                background: avatarBg,
                foreground: avatarFg,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.body,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.label,
                          color: AppColors.textSecondary,
                        ).copyWith(fontWeight: FontWeight.w500),
                      ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        if (row.isAdmin)
                          const _RoleStatusPill(
                            label: 'مدير',
                            tone: _RoleTone.amber,
                          ),
                        if (row.isSupervisor)
                          const _RoleStatusPill(
                            label: 'مشرف',
                            tone: _RoleTone.teal,
                          ),
                        if (row.isTeacher)
                          const _RoleStatusPill(label: 'معلم'),
                        if (row.isStudent)
                          const _RoleStatusPill(
                            label: 'طالب',
                            tone: _RoleTone.teal,
                          ),
                        if (!row.active)
                          const _RoleStatusPill(
                            label: 'حساب موقوف',
                            iconName: RaqimIcons.lock,
                            tone: _RoleTone.neutral,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const RaqimIcon(
                RaqimIcons.chevLeft,
                size: 18,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _teacherTile(
    BuildContext context,
    AdminTeacherRow teacher,
    int index,
  ) {
    final name = teacher.name.trim().isEmpty
        ? 'معلم بدون اسم'
        : teacher.name.trim();
    final letter = name.characters.first;
    final teamsLabel = teacher.teamsCount > 0
        ? '${teacher.teamsCount} حلقة'
        : 'بلا حلقات';
    return RaqimReveal(
      index: index,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          radius: 33.6,
          borderColor: AppColors.borderStructural,
          borderWidth: 1.5,
          padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
          onTap: () => _openTeacher(context, teacher),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _UserAvatar(
                    letter: letter,
                    background: AppColors.teal,
                    foreground: Colors.white,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.body,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const _RoleStatusPill(
                    label: 'مدرّس',
                    iconName: RaqimIcons.teacher,
                    tone: _RoleTone.teal,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _NoteChip(
                      iconName: RaqimIcons.team,
                      label: teamsLabel,
                      color: AppColors.teal,
                    ),
                  ],
                ),
              ),
            ],
          ),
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

  Future<void> _openTeacher(
    BuildContext context,
    AdminTeacherRow teacher,
  ) async {
    await context.push('/admin/teachers/${Uri.encodeComponent(teacher.name)}');
    if (!mounted) return;
    _load(reset: true);
    _loadTeachers();
  }
}

/// Cover content for `s2-users`: account/teacher count badge, title, subtitle
/// and the two permission chips. Scrolls internally so 320px + textScale 1.3
/// clips instead of overflowing the fixed 274 cover box.
class _UsersCover extends StatelessWidget {
  const _UsersCover({required this.userCount, required this.teacherCount});

  final int userCount;
  final int teacherCount;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RaqimCoverBadge(
              iconName: RaqimIcons.users,
              label: '$userCount حسابًا · $teacherCount معلمين',
            ),
            const SizedBox(height: 8),
            const RaqimCoverTitle(
              text: 'المستخدمون والصلاحيات',
              large: true,
              maxLines: 2,
            ),
            const RaqimCoverSub(
              text:
                  'الأدوار تُشتق من الارتباطات والمنح — والحساب قد يجمع أكثر من دور.',
              maxLines: 2,
            ),
            const RaqimCoverChips(
              children: [
                RaqimCoverChip(
                  iconName: RaqimIcons.shieldCheck,
                  label: '7 حزم صلاحيات',
                ),
                RaqimCoverChip(iconName: RaqimIcons.layers, label: '3 مستويات'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Sliding two-tab switch (`.tabs-slide`): «المستخدمون» / «المدرسون».
class _UsersTabs extends StatelessWidget {
  const _UsersTabs({required this.tab, required this.onChanged});

  final String tab;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: ShapeDecoration(
          color: AppColors.soft,
          shape: RaqimRadii.squircle(25.2),
        ),
        child: Row(
          children: [
            Expanded(
              child: _UsersTabButton(
                key: const ValueKey<String>('users-tab-users'),
                selected: tab == 'users',
                iconName: RaqimIcons.users,
                label: 'المستخدمون',
                onTap: () => onChanged('users'),
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: _UsersTabButton(
                key: const ValueKey<String>('users-tab-teachers'),
                selected: tab == 'teachers',
                iconName: RaqimIcons.teacher,
                label: 'المدرسون',
                onTap: () => onChanged('teachers'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UsersTabButton extends StatelessWidget {
  const _UsersTabButton({
    super.key,
    required this.selected,
    required this.iconName,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final String iconName;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(21);
    final fg = selected ? Colors.white : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.cta : Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 38),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RaqimIcon(iconName, size: 15, color: fg),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Search-row action (`.r-iconbtn.tint`): green-tinted squircle that opens the
/// «إنشاء حساب» sheet.
class _CreateAccountButton extends StatelessWidget {
  const _CreateAccountButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(22.4);
    return Tooltip(
      message: busy ? 'جارٍ إنشاء الحساب…' : 'إنشاء حساب مشرف أو مدرس',
      child: Opacity(
        opacity: busy ? 0.45 : 1,
        child: Material(
          color: AppColors.greenTint,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: shape,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.greenDeep,
                        ),
                      )
                    : const RaqimIcon(
                        RaqimIcons.userPlus,
                        size: 20,
                        color: AppColors.greenDeep,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round initial avatar (`.r-avatar`): 46px solid circle with a bold letter.
class _UserAvatar extends StatelessWidget {
  const _UserAvatar({
    required this.letter,
    required this.background,
    required this.foreground,
  });

  final String letter;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          letter,
          maxLines: 1,
          textAlign: TextAlign.center,
          style: RaqimType.styleOf(
            RaqimType.title,
            color: foreground,
          ).copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

enum _RoleTone { green, teal, amber, neutral }

/// Compact role/status pill (`.r-status`): 24px min height, 10.5 w800 label.
class _RoleStatusPill extends StatelessWidget {
  const _RoleStatusPill({
    required this.label,
    this.iconName,
    this.tone = _RoleTone.green,
  });

  final String label;
  final String? iconName;
  final _RoleTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      _RoleTone.green => (AppColors.greenTint, AppColors.greenDeep),
      _RoleTone.teal => (AppColors.tealTint, AppColors.teal),
      _RoleTone.amber => (AppColors.amberTint, AppColors.rewardText),
      _RoleTone.neutral => (AppColors.soft, AppColors.textMuted),
    };
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.fromLTRB(8, 3, 8, 4),
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(16.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconName != null) ...[
            RaqimIcon(iconName!, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.micro,
                color: fg,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// Inline icon + label note (`.chip-note`).
class _NoteChip extends StatelessWidget {
  const _NoteChip({
    required this.iconName,
    required this.label,
    required this.color,
  });

  final String iconName;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RaqimIcon(iconName, size: 13, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: RaqimType.styleOf(RaqimType.caption, color: color),
          ),
        ),
      ],
    );
  }
}

/// Info banner under the teachers list (`.r-banner` in teal tint).
class _TeacherKeysBanner extends StatelessWidget {
  const _TeacherKeysBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
      decoration: ShapeDecoration(
        color: AppColors.tealTint,
        shape: RaqimRadii.squircle(25.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.paper,
              shape: RaqimRadii.squircle(14),
            ),
            child: const RaqimIcon(
              RaqimIcons.info,
              size: 16,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'صلاحيات المعلم لا تُضبط يدويًا',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  'حقوق الكتابة تُشتق من الحلقة ونوعها؛ إسناد الحلقة أو إزالتها يتم من صفحة المستخدم.',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
