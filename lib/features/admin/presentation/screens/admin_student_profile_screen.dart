import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/custom_message_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/student_phones_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/storage/screen_cache.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/icon_toggle_group.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_count_up.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_grow.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/permissions.dart';
import '../../../student/domain/models/student_models.dart';
import '../../../student/presentation/widgets/certificates_sheet.dart';
import '../../../student/presentation/widgets/qr_code_view.dart';
import '../../../student/presentation/widgets/quran_map.dart';
import '../../../student/presentation/widgets/tasmi_log_sheet.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import '../widgets/course_metrics_panel.dart';

/// Student file (prototype `d6-student`): deep-green cover (256) with the
/// student avatar, name, barcode · team · year and status chips, the clipboard
/// character bobbing slowly, a floating back bar (staff bell + avatar, or the
/// «قراءة فقط» pill in teacher mode) and the sheet holding the basic data,
/// phones, teams, overview, Quran card, academic output, course records and
/// change requests.
///
/// The same screen serves the teacher portal (`teacherMode: true`): personal
/// data, phones, QR, records editing and change requests stay hidden and only
/// the read-only sections are shown.
class AdminStudentProfileScreen extends StatefulWidget {
  const AdminStudentProfileScreen({
    super.key,
    required this.studentId,
    this.teacherMode = false,
  });

  final int studentId;

  final bool teacherMode;

  @override
  State<AdminStudentProfileScreen> createState() =>
      _AdminStudentProfileScreenState();
}

class _AdminStudentProfileScreenState
    extends State<AdminStudentProfileScreen> {
  int _revision = 0;
  String? _studentName;
  AdminStudentProfile? _profileData;

  Future<AdminStudentProfile>? _profileFuture;
  int _profileToken = 0;
  bool _cacheSeeded = false;

  String get _cachePrefix =>
      '${widget.teacherMode ? 'teacher' : 'admin'}-student-${widget.studentId}';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cacheSeeded) return;
    _cacheSeeded = true;
    final cached = ScreenCache.instance.read<AdminStudentProfile>(
      '$_cachePrefix-header',
    );
    final name = cached?.profile.name;
    if (name != null && name.isNotEmpty) _studentName = name;
    if (cached != null) _profileData = cached;
  }

  Future<T?> _safe<T>(Future<T> future) async {
    try {
      return await future;
    } catch (_) {
      return null;
    }
  }

  Future<AdminStudentProfile> _fetchProfile() async {
    final token = _profileToken;
    final profile = await AdminRepositoryScope.of(
      context,
    ).studentProfile(widget.studentId);
    if (mounted && token == _profileToken) {
      final name = profile.profile.name;
      if (_studentName != name || !identical(_profileData, profile)) {
        setState(() {
          _studentName = name;
          _profileData = profile;
        });
      }
    }
    return profile;
  }

  Future<AdminStudentProfile> _profile() {
    final existing = _profileFuture;
    if (existing != null) return existing;
    final future = _fetchProfile();
    _profileFuture = future;
    future.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_profileFuture, future)) _profileFuture = null;
      },
    );
    return future;
  }

  bool _canEditStudents(BuildContext context) {
    if (widget.teacherMode) {
      return currentProfile(context)?.teacherCanEdit('students') ?? false;
    }
    return canEditModule(context, 'students');
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _profileFuture = null;
      _profileToken++;
      _revision++;
    });
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _profileFuture = null;
      _profileToken++;
      _revision++;
    });
  }

  /// Shared scaffold frame (`d6-student` → coverH 256, bg deep, back + bar).
  Widget _frame(
    BuildContext context, {
    required AdminStudentProfile? profile,
    required List<Widget> slivers,
  }) {
    final typed = profile?.profile.name.trim() ?? '';
    final cachedName = _studentName?.trim() ?? '';
    final name = typed.isNotEmpty ? typed : cachedName;
    return RaqimCoverScaffold(
      coverHeight: 256,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: name.isEmpty ? 'ملف الطالب' : name,
      subtitle: widget.teacherMode ? 'عرض المعلم — قراءة فقط' : 'ملف الطالب',
      actions: _barActions(context),
      cover: _StudentCover(profile: profile, fallbackName: name),
      onRefresh: _refresh,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        ...slivers,
      ],
    );
  }

  /// Prototype bar actions: `قراءة فقط` pill for the teacher, otherwise
  /// `staffActions()` (notifications bell with dot + staff avatar).
  List<Widget> _barActions(BuildContext context) {
    if (widget.teacherMode) {
      return const [
        RaqimBarPill(label: 'قراءة فقط', iconName: RaqimIcons.eye),
      ];
    }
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
        onTap: () => context.go('/admin/account'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<AdminStudentProfile>(
      future: _profile(),
      cacheKey: '$_cachePrefix-header',
      onRetry: _reload,
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) => _frame(
        context,
        profile: _profileData,
        slivers: [
          if (widget.teacherMode)
            const SliverToBoxAdapter(child: _TeacherBanner()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: child,
            ),
          ),
        ],
      ),
      builder: (context, profile) => _frame(
        context,
        profile: profile,
        slivers: _contentSlivers(context, profile),
      ),
    );
  }

  List<Widget> _contentSlivers(BuildContext context, AdminStudentProfile p) {
    final prefix = _cachePrefix;
    final teacher = widget.teacherMode;
    return <Widget>[
      if (teacher)
        const SliverToBoxAdapter(child: _TeacherBanner())
      else
        SliverToBoxAdapter(
          child: RaqimReveal(index: 0, child: _actionRow(context, p)),
        ),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: teacher ? 0 : 1,
          child: _overview(context, p),
        ),
      ),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: teacher ? 1 : 2,
          child: _teamsCard(context, p),
        ),
      ),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: teacher ? 2 : 3,
          child: _dataCard(context, p),
        ),
      ),
      if (!teacher) ...[
        SliverToBoxAdapter(
          child: RaqimReveal(index: 4, child: _phonesCard(context, p)),
        ),
        SliverToBoxAdapter(
          child: RaqimReveal(index: 4, child: _qr(context, p)),
        ),
      ],
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: teacher ? 2 : 5,
          child: _quranCard(context, p),
        ),
      ),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: teacher ? 2 : 5,
          child: _achievementCard(context, p),
        ),
      ),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: teacher ? 3 : 5,
          child: AsyncSection<
            List<({int courseId, String course, int points})>
          >(
            cacheKey: '$prefix-records',
            revision: _revision,
            skeleton: _sectionLoader(),
            errorBuilder: (context, retry) => SectionError(
              onRetry: retry,
              message: 'تعذر تحميل سجلات الدورات',
            ),
            load: () => AdminRepositoryScope.of(
              context,
            ).studentCourseRecords(widget.studentId),
            builder: (context, records) => _records(context, records),
          ),
        ),
      ),
      if (!teacher)
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 5,
            child: AsyncSection<List<AdminChangeRequest>>(
              cacheKey: '$prefix-requests',
              revision: _revision,
              skeleton: _sectionLoader(),
              errorBuilder: (context, retry) => SectionError(
                onRetry: retry,
                message: 'تعذر تحميل طلبات التغيير',
              ),
              load: () async {
                final requests =
                    await _safe(
                      AdminRepositoryScope.of(context).changeRequests(),
                    ) ??
                    const <AdminChangeRequest>[];
                return requests
                    .where((r) => r.studentId == widget.studentId)
                    .toList();
              },
              builder: (context, requests) =>
                  _changeRequests(context, requests),
            ),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 8)),
    ];
  }

  // ── Action row (باركود · رسالة) ──────────────────────────────────────────

  Widget _actionRow(BuildContext context, AdminStudentProfile p) {
    final canMessage = _canMessage(context);
    return Row(
      children: [
        Expanded(
          child: _SoftAction(
            iconName: RaqimIcons.qr,
            label: 'باركود',
            onTap: () => _showQrSheet(context, p),
          ),
        ),
        if (canMessage) ...[
          const SizedBox(width: 8),
          Expanded(
            child: _SoftAction(
              iconName: RaqimIcons.whatsapp,
              label: 'رسالة',
              onTap: () => showStudentPhonesSheet(
                context,
                AdminRepositoryScope.of(context),
                [_messageRow(p)],
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _showQrSheet(BuildContext context, AdminStudentProfile p) {
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'باركود الطالب',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.title,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'اعرضه أمام الماسح عند بوابة الحلقة',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.label,
                color: AppColors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 14),
            Center(
              child: QrCodeCard(code: p.profile.barcode, size: 200),
            ),
          ],
        ),
      ),
    );
  }

  // ── Overview (نظرة عامة) ────────────────────────────────────────────────

  Widget _overview(BuildContext context, AdminStudentProfile p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Sect(
          iconName: RaqimIcons.chart,
          title: 'نظرة عامة',
          first: true,
        ),
        Row(
          children: [
            Expanded(
              child: _KvTile(
                value: p.pagesMemorized,
                label: 'صفحة محفوظة',
                color: AppColors.greenDeep,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KvTile(
                value: p.certificatesCount,
                label: 'شهادة قرآن',
                color: AppColors.rewardText,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KvTile(
                value: p.teams.length,
                label: 'حلقة',
                color: AppColors.teal,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Basic data (البيانات الأساسية) ──────────────────────────────────────

  Widget _dataCard(BuildContext context, AdminStudentProfile p) {
    final profile = p.profile;
    final canEdit = _canEditStudents(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Sect(
          iconName: RaqimIcons.idCard,
          title: 'البيانات الأساسية',
          trailing: widget.teacherMode
              ? null
              : const _ChipNote(
                  iconName: RaqimIcons.audit,
                  label: 'التعديلات تُدقَّق',
                ),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
          borderWidth: 1.5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MetaRow(
                iconName: RaqimIcons.user,
                label: 'الاسم',
                value: profile.name,
                onEdit: !canEdit
                    ? null
                    : () => _editField(
                        context,
                        profile,
                        label: 'الاسم',
                        initial: profile.name,
                        onSave: (v) =>
                            AdminRepositoryScope.of(context).updateStudent(
                              profile.id,
                              name: v,
                              fatherName: profile.fatherName,
                              yearOfBirth: profile.yearOfBirth,
                            ),
                      ),
              ),
              _MetaRow(
                iconName: RaqimIcons.family,
                label: 'اسم الأب',
                value: profile.fatherName ?? '—',
                onEdit: !canEdit
                    ? null
                    : () => _editField(
                        context,
                        profile,
                        label: 'اسم الأب',
                        initial: profile.fatherName ?? '',
                        onSave: (v) =>
                            AdminRepositoryScope.of(context).updateStudent(
                              profile.id,
                              name: profile.name,
                              fatherName: v.isEmpty ? null : v,
                              yearOfBirth: profile.yearOfBirth,
                            ),
                      ),
              ),
              _MetaRow(
                iconName: RaqimIcons.calendar,
                label: 'سنة الميلاد',
                value: profile.yearOfBirth?.toString() ?? '—',
                ltr: true,
                onEdit: !canEdit
                    ? null
                    : () => _editField(
                        context,
                        profile,
                        label: 'سنة الميلاد',
                        initial: profile.yearOfBirth?.toString() ?? '',
                        numeric: true,
                        onSave: (v) =>
                            AdminRepositoryScope.of(context).updateStudent(
                              profile.id,
                              name: profile.name,
                              fatherName: profile.fatherName,
                              yearOfBirth: int.tryParse(v),
                            ),
                      ),
              ),
              _MetaRow(
                iconName: RaqimIcons.idCard,
                label: 'المعرّف والباركود',
                value: profile.barcode,
                ltr: true,
              ),
              _MetaRow(
                iconName: RaqimIcons.clock,
                label: 'آخر حضور',
                value: profile.lastSeenAt == null
                    ? '—'
                    : _fmtDateTime(profile.lastSeenAt!),
                ltr: profile.lastSeenAt != null,
                last: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Phones (أرقام الهاتف) ───────────────────────────────────────────────

  Widget _phonesCard(BuildContext context, AdminStudentProfile p) {
    final phones = p.profile.phones;
    final canEdit = _canEditStudents(context);
    final canMessage = !widget.teacherMode && _canMessage(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Sect(
          iconName: RaqimIcons.phone,
          title: 'أرقام الهاتف',
          trailing: canEdit
              ? _MoreButton(
                  iconName: RaqimIcons.plus,
                  label: 'إضافة رقم',
                  onTap: () => _phoneSheet(context, p),
                )
              : null,
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(13, 2, 13, 4),
          borderWidth: 1.5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (phones.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 2,
                  ),
                  child: Text(
                    'لا أرقام مسجلة.',
                    style: RaqimType.styleOf(
                      RaqimType.label,
                      color: AppColors.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                )
              else
                for (var i = 0; i < phones.length; i++)
                  _phoneRow(
                    context,
                    p,
                    phones[i],
                    canEdit,
                    last: i == phones.length - 1 && !canMessage,
                  ),
              if (canMessage) ...[
                const SizedBox(height: 6),
                const Divider(height: 1),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => showStudentPhonesSheet(
                        context,
                        AdminRepositoryScope.of(context),
                        [_messageRow(p)],
                      ),
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: const Text('أرقام واتساب'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.greenDeep,
                        backgroundColor: AppColors.greenTint,
                        side: const BorderSide(color: AppColors.brandBorder),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showCustomMessageSheet(
                        context,
                        repository: AdminRepositoryScope.of(context),
                        students: [_messageRow(p)],
                        scopeLabel: 'ملف الطالب',
                      ),
                      icon: const Icon(Icons.edit_note, size: 18),
                      label: const Text('رسالة مخصصة'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _phoneRow(
    BuildContext context,
    AdminStudentProfile p,
    Phone phone,
    bool canEdit, {
    required bool last,
  }) {
    final showWhatsApp = phone.type != 'landline';
    final hasTrailing = showWhatsApp || canEdit;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: last
          ? null
          : const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.line2, width: 1),
              ),
            ),
      child: Row(
        children: [
          const _Tile(
            iconName: RaqimIcons.phone,
            background: AppColors.soft,
            foreground: AppColors.textSecondary,
            size: 38,
            radius: 14,
            iconSize: 17,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phone.typeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 1),
                Text(
                  phone.phone,
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          if (hasTrailing) ...[
            const SizedBox(width: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showWhatsApp)
                  WhatsAppAction(phone: phone.phone, iconOnly: true),
                if (canEdit) ...[
                  _EditButton(
                    iconName: RaqimIcons.edit,
                    tooltip: 'تعديل',
                    onTap: () => _phoneSheet(context, p, editing: phone),
                  ),
                  const SizedBox(width: 6),
                  _EditButton(
                    iconName: RaqimIcons.trash,
                    tooltip: 'إزالة',
                    danger: true,
                    onTap: () => _removePhone(p, phone),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  bool _canMessage(BuildContext context) =>
      hasAnyAbility(context, const ['messagesExport']);

  AdminStudentRow _messageRow(AdminStudentProfile p) {
    final teams = [for (final team in p.teams) team.name];
    return AdminStudentRow(
      id: p.profile.id,
      name: p.profile.name,
      teamNames: teams.join(' · '),
      barcode: p.profile.barcode,
      yearOfBirth: p.profile.yearOfBirth,
      teamList: teams,
    );
  }

  Future<void> _removePhone(AdminStudentProfile p, Phone phone) async {
    if (!_canEditStudents(context)) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إزالة رقم الهاتف'),
        content: Text('إزالة الرقم ${phone.phone}؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إزالة'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final repo = AdminRepositoryScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await repo.removePhone(phone.id);
    if (!mounted) return;
    _reload();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('أُزيل الرقم ${phone.phone}'),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'تراجع',
            onPressed: () async {
              await repo.addPhone(p.profile.id, phone.phone, phone.type);
              if (mounted) _reload();
            },
          ),
        ),
      );
  }

  Future<void> _phoneSheet(
    BuildContext context,
    AdminStudentProfile p, {
    Phone? editing,
  }) async {
    if (!_canEditStudents(context)) return;
    final repo = AdminRepositoryScope.of(context);
    final number = TextEditingController(text: editing?.phone ?? '');
    var type = editing?.type ?? 'parent';
    var saving = false;
    String? error;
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
                editing == null ? 'إضافة رقم هاتف' : 'تعديل رقم الهاتف',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: number,
                keyboardType: TextInputType.phone,
                enabled: !saving,
                decoration: const InputDecoration(labelText: 'رقم الهاتف'),
              ),
              const SizedBox(height: 12),
              IconToggleGroup<String>(
                value: type,
                onChanged: saving
                    ? (_) {}
                    : (v) => setSheetState(() => type = v),
                options: const [
                  IconToggleOption(
                    value: 'parent',
                    icon: Icons.family_restroom,
                    label: 'ولي الأمر',
                  ),
                  IconToggleOption(
                    value: 'student',
                    icon: Icons.person_outline,
                    label: 'الطالب',
                  ),
                  IconToggleOption(
                    value: 'landline',
                    icon: Icons.phone_in_talk_outlined,
                    label: 'هاتف أرضي',
                  ),
                ],
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.danger,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AppButton(
                label: saving ? 'جارٍ الحفظ…' : 'حفظ',
                loading: saving,
                onPressed: saving
                    ? null
                    : () async {
                        final value = number.text.trim();
                        if (value.isEmpty) {
                          setSheetState(() => error = 'أدخل رقم الهاتف');
                          return;
                        }
                        setSheetState(() {
                          saving = true;
                          error = null;
                        });
                        try {
                          if (editing == null) {
                            await repo.addPhone(p.profile.id, value, type);
                          } else {
                            await repo.updatePhone(
                              editing.id,
                              phone: value,
                              type: type,
                            );
                          }
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                        } catch (e) {
                          if (sheetContext.mounted) {
                            setSheetState(() {
                              saving = false;
                              error = 'تعذر الحفظ: $e';
                            });
                          }
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    _reload();
  }

  // ── QR card (باركود) ────────────────────────────────────────────────────

  Widget _qr(BuildContext context, AdminStudentProfile p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Sect(iconName: RaqimIcons.qr, title: 'الباركود'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
          borderWidth: 1.5,
          child: Center(child: QrCodeCard(code: p.profile.barcode, size: 180)),
        ),
      ],
    );
  }

  // ── Teams (الحلقات) ─────────────────────────────────────────────────────

  Widget _teamsCard(BuildContext context, AdminStudentProfile p) {
    final teams = p.teams;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Sect(
          iconName: RaqimIcons.team,
          title: 'الحلقات',
          trailing: _ChipNote(
            label: '${teams.length}',
            color: teams.isEmpty ? AppColors.textMuted : AppColors.greenDeep,
          ),
        ),
        if (teams.isEmpty)
          AppCard(
            borderWidth: 1.5,
            child: Text(
              'لا حلقات لهذا الطالب',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w500),
            ),
          )
        else
          for (var i = 0; i < teams.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == teams.length - 1 ? 0 : 8),
              child: _teamCard(context, teams[i]),
            ),
      ],
    );
  }

  Widget _teamCard(BuildContext context, Team team) {
    final isQuran = team.typeName.contains('قرآن');
    final teacher = team.teacherName.isEmpty ? 'بلا معلم' : team.teacherName;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      borderWidth: 1.5,
      onTap: widget.teacherMode ? null : () => _openTeam(team),
      child: Row(
        children: [
          _Tile(
            iconName: isQuran ? RaqimIcons.book : RaqimIcons.scroll,
            background: isQuran ? AppColors.greenTint : AppColors.amberTint,
            foreground: isQuran ? AppColors.greenDeep : AppColors.rewardText,
            size: 40,
            radius: 15,
            iconSize: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  team.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 1),
                Text(
                  '${team.typeName} · $teacher',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          if (!widget.teacherMode) ...[
            const SizedBox(width: 6),
            const RaqimIcon(
              RaqimIcons.chevLeft,
              size: 18,
              color: AppColors.textMuted,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openTeam(Team team) async {
    await context.push('/admin/teams/${team.id}');
    if (!mounted) return;
    _reload();
  }

  // ── Quran card (البطاقة القرآنية) ───────────────────────────────────────

  Widget _quranCard(BuildContext context, AdminStudentProfile p) {
    final tested = <int>{
      for (final c in p.certificates)
        for (var j = c.startJuz; j <= c.endJuz; j++) j,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Sect(
          iconName: RaqimIcons.book,
          title: 'البطاقة القرآنية',
          trailing: _ChipNote(
            label: 'أجزاء مختبرة من 30',
            color: AppColors.teal,
          ),
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
          borderWidth: 1.5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconCount(
                    icon: Icons.auto_stories_outlined,
                    value: p.pagesMemorized,
                    tooltip: 'صفحات محفوظة',
                    color: AppColors.greenDeep,
                  ),
                  IconCount(
                    icon: Icons.fact_check_outlined,
                    value: p.testedJuz,
                    fraction: 30,
                    tooltip: 'أجزاء مختبرة من 30',
                    color: AppColors.teal,
                  ),
                  IconCount(
                    icon: Icons.school_outlined,
                    value: p.certificatesCount,
                    tooltip: 'شهادات',
                    color: AppColors.amber,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (p.memorizations.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'لا صفحات محفوظة بعد',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                )
              else
                QuranMap(memorizations: p.memorizations, testedJuz: tested),
              const SizedBox(height: 8),
              const Divider(height: 1),
              _TapRow(
                iconName: RaqimIcons.mic,
                background: AppColors.soft,
                foreground: AppColors.textSecondary,
                title: 'سجل التسميع',
                subtitle: '${p.memorizations.length} تسجيلة حفظ',
                onTap: () => showTasmiLogSheet(context, p.memorizations),
              ),
              _TapRow(
                iconName: RaqimIcons.award,
                background: AppColors.amberTint,
                foreground: AppColors.rewardText,
                title: 'شهادات القرآن',
                subtitle: '${p.certificates.length} شهادة',
                last: true,
                onTap: () => showCertificatesSheet(context, [
                  for (final c in p.certificates)
                    (
                      startJuz: c.startJuz,
                      endJuz: c.endJuz,
                      mark: c.mark,
                      byHeart: c.byHeart,
                      date: c.date,
                    ),
                ]),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Academic output (النتاج العلمي) ─────────────────────────────────────

  Widget _achievementCard(BuildContext context, AdminStudentProfile p) {
    final hasMore = p.examResults.isNotEmpty || p.matnRecitationLog.isNotEmpty;
    final labelStyle = RaqimType.styleOf(
      RaqimType.label,
      color: AppColors.textSecondary,
    ).copyWith(fontWeight: FontWeight.w600);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Sect(
          iconName: RaqimIcons.cap,
          title: 'النتاج العلمي',
          trailing: hasMore
              ? _MoreButton(
                  label: 'عرض المزيد',
                  iconName: RaqimIcons.chevLeft,
                  iconAfter: true,
                  onTap: () => _showOutputSheet(context, p),
                )
              : null,
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(13, 6, 13, 12),
          borderWidth: 1.5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (p.subjects.isNotEmpty) ...[
                for (final s in p.subjects) _subjectRow(s),
                const SizedBox(height: 4),
                const Divider(height: 1),
                const SizedBox(height: 8),
              ],
              Text('نتائج الاختبارات', style: labelStyle),
              const SizedBox(height: 2),
              if (p.examResults.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    'لا نتائج بعد',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                )
              else
                for (final r in p.examResults.take(3)) _examRow(context, r),
              if (p.matnProgress.isNotEmpty) ...[
                const SizedBox(height: 6),
                const Divider(height: 1),
                const SizedBox(height: 8),
                Text('المتون', style: labelStyle),
                const SizedBox(height: 2),
                for (final m in p.matnProgress) _matnRow(context, m),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _subjectRow(({String subject, int? result}) s) {
    final result = s.result;
    final strong = result != null && result >= 90;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'النتيجة النهائية',
                child: _ChipNote(
                  label: result == null ? '—' : '$result%',
                  color: strong ? AppColors.greenDeep : AppColors.teal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _GrowBar(
            value: (result ?? 0) / 100,
            color: strong ? AppColors.greenDeep : AppColors.tealLight,
            track: strong ? AppColors.greenTint : AppColors.tealTint,
          ),
        ],
      ),
    );
  }

  Widget _matnRow(BuildContext context, AdminMatnProgress m) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  m.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              IconCount(
                icon: Icons.format_quote_outlined,
                value: m.lastVerse,
                fraction: m.totalVerses,
                tooltip: 'البيت الأخير من إجمالي الأبيات',
                color: AppColors.accentMatn,
              ),
            ],
          ),
          const SizedBox(height: 5),
          _GrowBar(
            value: m.percent,
            color: AppColors.tealLight,
            track: AppColors.tealTint,
          ),
        ],
      ),
    );
  }

  Widget _examRow(BuildContext context, AdminExamResult r) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          const Icon(
            Icons.assignment_turned_in_outlined,
            size: 18,
            color: AppColors.accentMatn,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r.subject} · ${r.typeLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${r.date.day}/${r.date.month}/${r.date.year}',
                  textDirection: TextDirection.ltr,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.textMuted,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${_fmtMark(r.mark)}/${r.maxMark}',
            textDirection: TextDirection.ltr,
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: r.passed ? AppColors.greenDeep : AppColors.danger,
            ).copyWith(fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  void _showOutputSheet(BuildContext context, AdminStudentProfile p) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    showAppSheet<void>(
      context: context,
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
            Text(
              'النتاج العلمي الكامل',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.assignment_turned_in_outlined,
                  size: 18,
                  color: tokens.accentMatn,
                ),
                const SizedBox(width: 8),
                Text(
                  'نتائج الاختبارات',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                StatusBadge(
                  label: '${p.examResults.length}',
                  color: tokens.accentMatn,
                ),
              ],
            ),
            if (p.examResults.isEmpty)
              Text(
                'لا نتائج بعد',
                style: Theme.of(context).textTheme.bodyMedium,
              )
            else
              for (final r in p.examResults) _examRow(context, r),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.menu_book_outlined,
                  size: 18,
                  color: tokens.accentMatn,
                ),
                const SizedBox(width: 8),
                Text(
                  'سجلات المتون',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                StatusBadge(
                  label: '${p.matnRecitationLog.length}',
                  color: tokens.info,
                ),
              ],
            ),
            if (p.matnRecitationLog.isEmpty)
              Text(
                'لا تسميعات متون بعد',
                style: Theme.of(context).textTheme.bodyMedium,
              )
            else
              for (final m in p.matnRecitationLog)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.format_quote_outlined,
                    color: tokens.accentMatn,
                  ),
                  title: Text(m.matnName),
                  subtitle: Text(
                    '${m.teacherName}'
                    '${m.date == null ? '' : ' · ${m.date!.day}/${m.date!.month}/${m.date!.year}'}',
                  ),
                  trailing: IconCount(
                    icon: Icons.format_list_numbered_outlined,
                    value: m.lastVerse,
                    tooltip: 'البيت الأخير',
                    color: tokens.accentMatn,
                  ),
                ),
          ],
        ),
      ),
    );
  }

  String _fmtMark(double mark) =>
      mark == mark.roundToDouble() ? '${mark.toInt()}' : '$mark';

  Future<void> _editField(
    BuildContext context,
    StudentProfileModel profile, {
    required String label,
    required String initial,
    required Future<void> Function(String value) onSave,
    bool numeric = false,
  }) async {
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _EditFieldSheet(
        label: label,
        profileName: profile.name,
        profileId: profile.id,
        initial: initial,
        numeric: numeric,
        onSave: onSave,
      ),
    );
    if (!mounted) return;
    _reload();
  }

  // ── Course records (سجلات الدورات) ──────────────────────────────────────

  (Color, Color) _courseTone(int index) => switch (index % 3) {
    0 => (AppColors.greenTint, AppColors.greenDeep),
    1 => (AppColors.tealTint, AppColors.teal),
    _ => (AppColors.amberTint, AppColors.rewardText),
  };

  Widget _records(
    BuildContext context,
    List<({int courseId, String course, int points})> records,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Sect(iconName: RaqimIcons.grid, title: 'سجلات الدورات'),
        if (records.isEmpty)
          AppCard(
            borderWidth: 1.5,
            child: Text(
              'لا سجلات في أي دورة',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w500),
            ),
          )
        else
          for (var i = 0; i < records.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _recordRow(context, records[i], _courseTone(i)),
          ],
      ],
    );
  }

  Widget _recordRow(
    BuildContext context,
    ({int courseId, String course, int points}) r,
    (Color, Color) tone,
  ) {
    final (background, foreground) = tone;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      borderWidth: 1.5,
      onTap: widget.teacherMode
          ? null
          : () => context.push(
              '/admin/students/${widget.studentId}/courses/${r.courseId}',
            ),
      child: Row(
        children: [
          _Tile(
            iconName: RaqimIcons.book,
            background: background,
            foreground: foreground,
            size: 40,
            radius: 15,
            iconSize: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.course,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 1),
                Tooltip(
                  message: 'نقاط الدورة',
                  child: Text(
                    '${formatNumber(r.points)} نقطة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.label,
                      color: AppColors.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          if (!widget.teacherMode) ...[
            const SizedBox(width: 6),
            const RaqimIcon(
              RaqimIcons.chevLeft,
              size: 18,
              color: AppColors.textMuted,
            ),
          ],
        ],
      ),
    );
  }

  // ── Change requests (طلبات التغيير) ─────────────────────────────────────

  Widget _changeRequests(
    BuildContext context,
    List<AdminChangeRequest> requests,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Sect(
          iconName: RaqimIcons.userCheck,
          title: 'طلبات التغيير',
          trailing: _MoreButton(
            label: 'إدارة الطلبات',
            iconName: RaqimIcons.chevLeft,
            iconAfter: true,
            onTap: () => context.push('/admin/change-requests'),
          ),
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(13, 2, 13, 2),
          borderWidth: 1.5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (requests.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 2,
                  ),
                  child: Text(
                    'لا طلبات',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                )
              else
                for (var i = 0; i < requests.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: i == requests.length - 1
                        ? null
                        : const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: AppColors.line2,
                                width: 1,
                              ),
                            ),
                          ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${requests[i].fieldLabel}: ${requests[i].currentValue ?? '—'} → ${requests[i].requestedValue}',
                            style: RaqimType.styleOf(
                              RaqimType.bodySm,
                              color: AppColors.textPrimary,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (requests[i].status == 'pending')
                          _approvalButtons(context, requests[i])
                        else
                          StatusBadge(
                            label: requests[i].status == 'approved'
                                ? 'مقبول'
                                : 'مرفوض',
                            color: requests[i].status == 'approved'
                                ? AppColors.brand
                                : AppColors.danger,
                            iconName: requests[i].status == 'approved'
                                ? RaqimIcons.checkCircle
                                : RaqimIcons.close,
                          ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _approvalButtons(BuildContext context, AdminChangeRequest r) {
    final repo = AdminRepositoryScope.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'اعتماد',
          icon: const Icon(Icons.check_circle_outline),
          color: AppColors.greenDeep,
          onPressed: () async {
            await repo.resolveChangeRequest(r.id, approve: true);
            if (!context.mounted) return;
            _reload();
          },
        ),
        IconButton(
          tooltip: 'رفض',
          icon: const Icon(Icons.cancel_outlined),
          color: AppColors.danger,
          onPressed: () async {
            await repo.resolveChangeRequest(r.id, approve: false);
            if (!context.mounted) return;
            _reload();
          },
        ),
      ],
    );
  }
}

String _fmtDateTime(DateTime d) =>
    '${d.day}/${d.month}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Widget _sectionLoader() => const Padding(
  padding: EdgeInsets.symmetric(vertical: 22),
  child: Center(child: AppLoadingView(compact: true)),
);

// ── Cover (prototype `d6-student` → coverH 256, bg deep) ───────────────────

/// Cover content for `d6-student`: green avatar + name + `barcode · team ·
/// year` + status/last-seen chips, with the clipboard character bobbing
/// slowly at the bottom-start. Scrolls internally so 320px + textScale 1.3
/// clips instead of overflowing the fixed 256 cover box.
class _StudentCover extends StatelessWidget {
  const _StudentCover({this.profile, this.fallbackName = ''});

  final AdminStudentProfile? profile;
  final String fallbackName;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final p = profile;
    final displayName = p == null
        ? fallbackName.trim()
        : p.profile.name.trim();
    final title = displayName.isEmpty ? 'ملف الطالب' : displayName;
    final letter = displayName.isEmpty ? '؟' : displayName.characters.first;
    final barcode = p?.profile.barcode ?? '';
    final teams = p?.teams ?? const <Team>[];
    final teamLabel = teams.isEmpty
        ? 'بلا حلقة'
        : teams.map((t) => t.name).join('، ');
    final year = p?.profile.yearOfBirth?.toString() ?? '—';
    final sub = p == null
        ? null
        : [
            if (barcode.isNotEmpty) barcode,
            teamLabel,
            year,
          ].join(' · ');
    final lastSeen = p?.profile.lastSeenAt;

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
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Row(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.greenDeep,
                      shape: BoxShape.circle,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          letter,
                          maxLines: 1,
                          style: RaqimType.styleOf(
                            RaqimType.h2,
                            color: Colors.white,
                          ).copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RaqimCoverTitle(text: title, maxLines: 2),
                        if (sub != null) RaqimCoverSub(text: sub, maxLines: 2),
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              const RaqimCoverChip(
                                iconName: RaqimIcons.checkCircle,
                                label: 'نشط',
                              ),
                              if (lastSeen != null)
                                RaqimCoverChip(
                                  iconName: RaqimIcons.eye,
                                  label: 'آخر ظهور: ${_fmtDateTime(lastSeen)}',
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.clipboard,
          size: RaqimCoverCharSize.xs,
          motion: RaqimCharacterMotion.bob,
          slow: true,
        ),
      ],
    );
  }
}

// ── Sheet widgets ──────────────────────────────────────────────────────────

class _TeacherBanner extends StatelessWidget {
  const _TeacherBanner();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: _Banner(
        iconName: RaqimIcons.eye,
        title: 'وضع المعلم — قراءة فقط',
        text:
            'تظهر الحلقات والنتائج والسجلات، دون تعديل بيانات شخصية أو هواتف أو طلبات تغيير.',
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.iconName,
    required this.title,
    required this.text,
  });

  final String iconName;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: ShapeDecoration(
        color: AppColors.tealTint,
        shape: RaqimRadii.squircle(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Tile(
            iconName: iconName,
            background: AppColors.paper,
            foreground: AppColors.teal,
            size: 30,
            radius: 10,
            iconSize: 16,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 1),
                Text(
                  text,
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

/// `.sect` header: 18px green icon + 15.5 w800 title + optional trailing.
class _Sect extends StatelessWidget {
  const _Sect({
    required this.iconName,
    required this.title,
    this.trailing,
    this.first = false,
  });

  final String iconName;
  final String title;
  final Widget? trailing;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(2, first ? 2 : 18, 2, 10),
      child: Row(
        children: [
          RaqimIcon(iconName, size: 18, color: AppColors.greenDeep),
          const SizedBox(width: 7),
          Expanded(
            flex: 5,
            child: Text(
              title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.bodyLg,
                color: AppColors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            // Bounded share so a long note/action ellipsizes instead of
            // starving the title or overflowing at 320px + textScale 1.3.
            Expanded(
              flex: 4,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: trailing!,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `.chip-note`: 11px w700 inline note with an optional 13px icon.
class _ChipNote extends StatelessWidget {
  const _ChipNote({
    required this.label,
    this.iconName,
    this.color = AppColors.textSecondary,
  });

  final String label;
  final String? iconName;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (iconName != null) ...[
          RaqimIcon(iconName!, size: 13, color: color),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: color,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// `.sect .more`: 12px w800 teal inline action with a 14px icon.
class _MoreButton extends StatelessWidget {
  const _MoreButton({
    required this.label,
    required this.onTap,
    this.iconName,
    this.iconAfter = false,
  });

  final String label;
  final VoidCallback onTap;
  final String? iconName;
  final bool iconAfter;

  @override
  Widget build(BuildContext context) {
    final icon = iconName;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null && !iconAfter) ...[
              RaqimIcon(icon, size: 14, color: AppColors.tealLight),
              const SizedBox(width: 2),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.label,
                  color: AppColors.tealLight,
                ).copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (icon != null && iconAfter) ...[
              const SizedBox(width: 2),
              RaqimIcon(icon, size: 14, color: AppColors.tealLight),
            ],
          ],
        ),
      ),
    );
  }
}

/// Prototype `.r-btn--sm` ghost action pill (42 high) used in the action row.
class _SoftAction extends StatelessWidget {
  const _SoftAction({
    required this.iconName,
    required this.label,
    required this.onTap,
  });

  final String iconName;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: ShapeDecoration(
          color: AppColors.paper,
          shape: RaqimRadii.squircle(
            RaqimRadii.pill,
            side: const BorderSide(color: AppColors.line2, width: 1.5),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RaqimIcon(iconName, size: 16, color: AppColors.textPrimary),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: RaqimType.styleOf(
                    RaqimType.buttonSm,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Prototype `.r-tile`: rounded squircle icon tile.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.iconName,
    required this.background,
    required this.foreground,
    this.size = 40,
    this.radius = 15,
    this.iconSize = 19,
  });

  final String iconName;
  final Color background;
  final Color foreground;
  final double size;
  final double radius;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(radius),
      ),
      child: RaqimIcon(iconName, size: iconSize, color: foreground),
    );
  }
}

/// Prototype `.edit-btn`: 32×32 soft squircle edit/delete button.
class _EditButton extends StatelessWidget {
  const _EditButton({
    required this.iconName,
    required this.tooltip,
    required this.onTap,
    this.danger = false,
  });

  final String iconName;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: danger ? AppColors.dangerTint : AppColors.soft,
            shape: RaqimRadii.squircle(12),
          ),
          child: RaqimIcon(
            iconName,
            size: 15,
            color: danger ? AppColors.danger : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Prototype `.meta-row`: icon tile + label + bold value + optional edit btn.
class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.iconName,
    required this.label,
    required this.value,
    this.onEdit,
    this.ltr = false,
    this.last = false,
  });

  final String iconName;
  final String label;
  final String value;
  final VoidCallback? onEdit;
  final bool ltr;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
      decoration: last
          ? null
          : const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.line2, width: 1),
              ),
            ),
      child: Row(
        children: [
          _Tile(
            iconName: iconName,
            background: AppColors.soft,
            foreground: AppColors.tealLight,
            size: 32,
            radius: 12,
            iconSize: 16,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: ltr ? TextDirection.ltr : null,
              textAlign: TextAlign.end,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (onEdit != null) ...[
            const SizedBox(width: 7),
            _EditButton(
              iconName: RaqimIcons.edit,
              tooltip: 'تعديل $label',
              onTap: onEdit!,
            ),
          ],
        ],
      ),
    );
  }
}

/// Prototype `.kv` tile: count-up value + caption (overview grid).
class _KvTile extends StatelessWidget {
  const _KvTile({
    required this.value,
    required this.label,
    required this.color,
  });

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
      borderWidth: 1.5,
      radius: 22.4,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: RaqimCountUp(
              value: value,
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.h3,
                color: color,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: RaqimType.styleOf(
              RaqimType.micro,
              color: AppColors.textMuted,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// `[data-grow]` bar: static track with the fill growing from the start edge.
class _GrowBar extends StatelessWidget {
  const _GrowBar({required this.value, required this.color, required this.track});

  final double value;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) {
    const height = 6.0;
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(height),
      ),
      child: FractionallySizedBox(
        widthFactor: 1,
        child: RaqimGrow(
          value: value.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(height),
            ),
          ),
        ),
      ),
    );
  }
}

/// Prototype `.r-row.plain` inside the Quran card: tile + title + subtitle +
/// chevron.
class _TapRow extends StatelessWidget {
  const _TapRow({
    required this.iconName,
    required this.background,
    required this.foreground,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.last = false,
  });

  final String iconName;
  final Color background;
  final Color foreground;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
        decoration: last
            ? null
            : const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppColors.line2, width: 1),
                ),
              ),
        child: Row(
          children: [
            _Tile(
              iconName: iconName,
              background: background,
              foreground: foreground,
              size: 36,
              radius: 13,
              iconSize: 17,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.label,
                      color: AppColors.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w500),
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
    );
  }
}

/// Prototype «تعديل: …» sheet: field + validation + audited save.
class _EditFieldSheet extends StatefulWidget {
  const _EditFieldSheet({
    required this.label,
    required this.profileName,
    required this.profileId,
    required this.initial,
    required this.numeric,
    required this.onSave,
  });

  final String label;
  final String profileName;
  final int profileId;
  final String initial;
  final bool numeric;
  final Future<void> Function(String value) onSave;

  @override
  State<_EditFieldSheet> createState() => _EditFieldSheetState();
}

class _EditFieldSheetState extends State<_EditFieldSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  bool _saving = false;
  String? _error;

  static final RegExp _yearPattern = RegExp(r'^(19|20)\d{2}$');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _error = 'القيمة مطلوبة.');
      return;
    }
    if (widget.numeric && !_yearPattern.hasMatch(value)) {
      setState(() => _error = 'سنة الميلاد 4 أرقام.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(value);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'تعذر الحفظ: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(left: 20, right: 20, top: 0, bottom: 28 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'تعديل: ${widget.label}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            '${widget.profileName} · ${widget.profileId}',
            style: RaqimType.styleOf(
              RaqimType.label,
              color: AppColors.textSecondary,
            ).copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            enabled: !_saving,
            keyboardType: widget.numeric
                ? TextInputType.number
                : TextInputType.text,
            inputFormatters: widget.numeric
                ? [FilteringTextInputFormatter.digitsOnly]
                : null,
            decoration: InputDecoration(labelText: widget.label),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: RaqimType.styleOf(
                RaqimType.label,
                color: AppColors.danger,
              ),
            ),
          ],
          const SizedBox(height: 16),
          AppButton(
            label: _saving ? 'جارٍ الحفظ…' : 'حفظ التعديل',
            icon: Icons.save_outlined,
            loading: _saving,
            onPressed: _saving ? null : _submit,
          ),
          const SizedBox(height: 9),
          Text(
            'كل تعديل يُسجَّل في التدقيق (قبل ← بعد).',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.label,
              color: AppColors.textSecondary,
            ).copyWith(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
