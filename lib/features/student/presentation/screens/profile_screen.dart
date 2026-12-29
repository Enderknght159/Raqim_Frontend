import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/async_view.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/icon_toggle_group.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/account_switcher.dart';
import '../../../../shared/mode_switcher.dart';
import '../../../auth/presentation/cubits/auth_cubit.dart';
import '../../data/student_repository.dart';
import '../../domain/models/student_models.dart';
import '../student_navigation.dart';
import '../student_shell.dart';
import '../widgets/qr_code_view.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

/// B5 — الملف: welcome header (with mosque name) + barcode + data + phones +
/// edit requests + account.
///
/// The profile is a single request, so the page keeps one `AsyncView` (with the
/// stale-while-revalidate cache); pull-to-refresh really refetches it instead
/// of doing nothing.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<({StudentProfileModel profile, String mosqueName})>? _future;
  Future<({StudentProfileModel profile, String mosqueName})?>? _cached;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repo = StudentRepositoryScope.of(context);
    _future ??= _load(repo);
    _cached ??= _cachedLoad(repo);
  }

  Future<({StudentProfileModel profile, String mosqueName})> _load(
    StudentRepository repo,
  ) async {
    final profile = await repo.profile();
    final mosque = await repo.mosqueName();
    return (profile: profile, mosqueName: mosque);
  }

  Future<({StudentProfileModel profile, String mosqueName})?> _cachedLoad(
    StudentRepository repo,
  ) async {
    final profile = await repo.cachedProfile();
    if (profile == null) return null;
    return (profile: profile, mosqueName: await repo.mosqueName());
  }

  Future<void> _refresh() async {
    final repo = StudentRepositoryScope.of(context);
    final future = _load(repo);
    final cached = _cachedLoad(repo);
    if (!mounted) return;
    setState(() {
      _future = future;
      _cached = cached;
    });
    try {
      await future;
    } catch (_) {
      // `AsyncView` renders the error/stale state; the indicator just stops.
    }
  }

  Widget _frame({
    required StudentProfileModel? profile,
    bool sheetIsSliver = false,
    Widget? sheet,
    List<Widget> slivers = const <Widget>[],
  }) {
    final compact = ResponsiveScope.of(context).isCompact;
    final name = profile?.name.trim() ?? '';
    final letter = name.isEmpty ? 'ع' : name.characters.first;
    return RaqimCoverScaffold(
      coverHeight: 298,
      backdrop: RaqimBackdropVariant.deep,
      title: 'الملف',
      actions: [
        const ModeSwitcher(),
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات',
          onTap: () => context.push('/my-progress/notifications'),
        ),
        RaqimBarAvatar(
          label: letter,
          tooltip: 'الملف الشخصي',
          onTap: () => context.go('/my-progress/profile'),
        ),
      ],
      cover: _ProfileCover(profile: profile),
      onRefresh: _refresh,
      bottomBar: compact ? const StudentDock(selectedIndex: 4) : null,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        if (sheet != null)
          if (sheetIsSliver) sheet else SliverToBoxAdapter(child: sheet),
        ...slivers,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<({StudentProfileModel profile, String mosqueName})>(
      future: _future!,
      cacheKey: 'student-profile',
      cached: _cached,
      onRetry: _refresh,
      loading: const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: AppLoadingView(compact: true)),
      ),
      frame: (context, child) => _frame(
        profile: null,
        sheet: Padding(padding: const EdgeInsets.all(24), child: child),
      ),
      builder: (context, data) {
        final profile = data.profile;
        return _frame(
          profile: profile,
          sheetIsSliver: true,
          sheet: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                RaqimReveal(
                  index: 0,
                  child: RaqimFadePop(
                    key: ValueKey('profile-qr-${profile.barcode}'),
                    child: _barcodeCard(context, profile),
                  ),
                ),
                const SizedBox(height: 16),
                RaqimReveal(
                  index: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(
                        icon: Icons.person_outline,
                        title: 'البيانات',
                      ),
                      const SizedBox(height: 8),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Column(
                          children: [
                            _infoRow(
                              context,
                              icon: Icons.person_outline,
                              tone: AppColors.greenDeep,
                              label: 'الاسم',
                              value: profile.name,
                              onEdit: () => _requestEdit(
                                context,
                                label: 'الاسم',
                                currentValue: profile.name,
                                kind: EditKind.text,
                                field: 'name',
                              ),
                            ),
                            _divider(),
                            _infoRow(
                              context,
                              icon: Icons.family_restroom,
                              tone: AppColors.teal,
                              label: 'اسم الأب',
                              value: profile.fatherName ?? '—',
                              onEdit: () => _requestEdit(
                                context,
                                label: 'اسم الأب',
                                currentValue: profile.fatherName ?? '',
                                kind: EditKind.text,
                                field: 'fatherName',
                              ),
                            ),
                            _divider(),
                            _infoRow(
                              context,
                              icon: Icons.cake_outlined,
                              tone: AppColors.rewardText,
                              label: 'سنة الميلاد',
                              value: profile.yearOfBirth?.toString() ?? '—',
                              onEdit: () => _requestEdit(
                                context,
                                label: 'سنة الميلاد',
                                currentValue:
                                    profile.yearOfBirth?.toString() ?? '',
                                kind: EditKind.year,
                                field: 'yearOfBirth',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                RaqimReveal(
                  index: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeader(
                        icon: Icons.phone_outlined,
                        title: 'أرقام الهاتف',
                        trailing: _iconAction(
                          tooltip: 'إضافة رقم',
                          icon: Icons.add,
                          onPressed: () => _addOrEditPhone(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Column(
                          children: [
                            if (profile.phones.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                child: Text(
                                  'لا أرقام مسجلة',
                                  style: RaqimType.styleOf(
                                    RaqimType.bodySm,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            else
                              for (
                                var i = 0;
                                i < profile.phones.length;
                                i++
                              ) ...[
                                if (i > 0) _divider(),
                                _phoneRow(
                                  context,
                                  profile.phones[i],
                                  onEdit: () => _addOrEditPhone(
                                    context,
                                    editing: profile.phones[i],
                                  ),
                                ),
                              ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                RaqimReveal(
                  index: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(
                        icon: Icons.manage_accounts_outlined,
                        title: 'الحساب',
                      ),
                      const SizedBox(height: 8),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        onTap: () => _switchAccount(context),
                        child: Row(
                          children: [
                            const IconTile(
                              icon: Icons.swap_horiz,
                              color: AppColors.teal,
                              size: 38,
                              iconSize: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'تبديل الحساب',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: RaqimType.styleOf(
                                  RaqimType.body,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_left,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      AppButton(
                        label: 'خروج',
                        variant: AppButtonVariant.dangerOutline,
                        icon: Icons.logout,
                        onPressed: () => _confirmLogout(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Confirms before ending the session (student side).
  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showRaqimDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل تريد تسجيل الخروج من حسابك؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).extension<AppTokens>()!.danger,
            ),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final next = await context.read<AuthCubit>().logout();
    if (!context.mounted) return;
    context.go(next == null ? '/welcome' : '/');
  }

  /// Flat deep cover with the student identity in white. The existing
  /// [StudentHeader] is re-tinted through a local token override.
  Widget _barcodeCard(BuildContext context, StudentProfileModel profile) {
    return AppCard(
      borderColor: AppColors.line2,
      onTap: () => _showBarcode(context, profile),
      child: Row(
        children: [
          const IconTile(
            icon: Icons.qr_code_2,
            color: AppColors.teal,
            size: 44,
            iconSize: 26,
            borderRadius: RaqimRadii.r1,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.barcode,
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ).copyWith(letterSpacing: 1.2),
                ),
                const SizedBox(height: 2),
                Text(
                  'اضغط للعرض الكامل',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_left, color: AppColors.textMuted),
        ],
      ),
    );
  }

  void _showBarcode(BuildContext context, StudentProfileModel profile) {
    // Scale the QR to the viewport and keep the sheet scrollable so short
    // screens never overflow (the old fixed sheet overflowed by ~81px).
    final size = MediaQuery.sizeOf(context);
    final qrSize = (size.width - 96).clamp(140.0, 220.0);
    showAppSheet<void>(
      context: context,
      maxWidth: 420,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'الباركود الخاص بك',
                textAlign: TextAlign.center,
                style: RaqimType.styleOf(
                  RaqimType.title,
                  color: AppColors.teal,
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: QrCodeCard(code: profile.barcode, size: qrSize),
              ),
              const SizedBox(height: 12),
              Text(
                'اعرضه أمام الماسح عند بوابة الحلقة',
                textAlign: TextAlign.center,
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _divider() =>
      const Divider(height: 1, thickness: 1, color: AppColors.borderStructural);

  Widget _iconAction({
    required IconData icon,
    required VoidCallback onPressed,
    required String tooltip,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 20, color: AppColors.teal),
    );
  }

  Widget _infoRow(
    BuildContext context, {
    required IconData icon,
    required Color tone,
    required String label,
    required String value,
    required VoidCallback onEdit,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          IconTile(icon: icon, color: tone, size: 38, iconSize: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.body,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          _iconAction(
            tooltip: 'تعديل $label',
            icon: Icons.edit_outlined,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }

  Widget _phoneRow(
    BuildContext context,
    Phone phone, {
    required VoidCallback onEdit,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const IconTile(
            icon: Icons.phone_outlined,
            color: AppColors.teal,
            size: 38,
            iconSize: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    phone.phone,
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.body,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: StatusBadge(
                    label: phone.typeLabel,
                    color: AppColors.info,
                    tone: StatusBadgeTone.teal,
                  ),
                ),
              ],
            ),
          ),
          _iconAction(
            tooltip: 'تعديل الرقم',
            icon: Icons.edit_outlined,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }

  void _requestEdit(
    BuildContext context, {
    required String label,
    required String currentValue,
    required EditKind kind,
    required String field,
  }) {
    final controller = TextEditingController(text: currentValue);
    var error = '';
    showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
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
                'طلب تعديل — $label',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'يُرسل الطلب للموافقة من الإدارة',
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                keyboardType: _keyboardFor(kind),
                inputFormatters: _formattersFor(kind),
                onChanged: (_) {
                  if (error.isNotEmpty) setState(() => error = '');
                },
                decoration: InputDecoration(
                  labelText: label,
                  errorText: error.isEmpty ? null : error,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'إرسال الطلب',
                onPressed: () async {
                  final newValue = controller.text.trim();
                  if (newValue.isEmpty || newValue == currentValue.trim()) {
                    setState(
                      () => error = 'أدخل قيمة جديدة مختلفة عن القيمة الحالية',
                    );
                    return;
                  }
                  try {
                    await StudentRepositoryScope.of(
                      context,
                    ).requestChange(field: field, requestedValue: newValue);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'تم إرسال طلب التعديل — بانتظار الموافقة',
                        ),
                      ),
                    );
                    Navigator.of(context).pop();
                  } catch (e) {
                    setState(() => error = 'تعذّر الإرسال: $e');
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _addOrEditPhone(BuildContext context, {Phone? editing}) {
    final numberController = TextEditingController(text: editing?.phone ?? '');
    var type = editing?.type ?? 'parent';
    var error = '';
    showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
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
              const SizedBox(height: 8),
              Text(
                'الأنواع: ولي الأمر · الطالب · أرضي',
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: numberController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                ],
                onChanged: (_) {
                  if (error.isNotEmpty) setState(() => error = '');
                },
                decoration: InputDecoration(
                  labelText: 'رقم الهاتف',
                  errorText: error.isEmpty ? null : error,
                ),
              ),
              const SizedBox(height: 12),
              IconToggleGroup<String>(
                value: type,
                onChanged: (v) => setState(() => type = v),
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
              const SizedBox(height: 16),
              AppButton(
                label: 'إرسال الطلب',
                onPressed: () async {
                  final newPhone = numberController.text.trim();
                  if (newPhone.isEmpty ||
                      (editing != null &&
                          newPhone == editing.phone.trim() &&
                          type == editing.type)) {
                    setState(
                      () => error = 'أدخل رقمًا جديدًا مختلفًا أو غيّر النوع',
                    );
                    return;
                  }
                  try {
                    await StudentRepositoryScope.of(context).requestChange(
                      field: 'phoneNumber',
                      requestedValue: newPhone,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          editing == null
                              ? 'تم إرسال طلب إضافة الرقم'
                              : 'تم إرسال طلب تعديل الرقم',
                        ),
                      ),
                    );
                    Navigator.of(context).pop();
                  } catch (e) {
                    setState(() => error = 'تعذّر الإرسال: $e');
                  }
                },
              ),
              if (editing != null) ...[
                const SizedBox(height: 8),
                AppButton(
                  label: 'إزالة هذا الرقم',
                  variant: AppButtonVariant.destructive,
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم إرسال طلب إزالة الرقم')),
                    );
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  TextInputType _keyboardFor(EditKind kind) => switch (kind) {
    EditKind.year => TextInputType.number,
    EditKind.text => TextInputType.text,
  };

  List<TextInputFormatter> _formattersFor(EditKind kind) => switch (kind) {
    EditKind.year => [FilteringTextInputFormatter.digitsOnly],
    EditKind.text => [],
  };

  void _switchAccount(BuildContext context) {
    showAccountSwitcher(context);
  }
}

enum EditKind { text, year }

/// Cover content for `b7-profile`: amber avatar, name, last-seen meta line and
/// the `think` character (sway slow).
class _ProfileCover extends StatelessWidget {
  const _ProfileCover({required this.profile});

  final StudentProfileModel? profile;

  static const double _charWidth = 94;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final p = profile;
    final name = p?.name.trim() ?? '';
    final letter = name.isEmpty ? '?' : name.characters.first;
    final seen = p?.lastSeenAt;
    final lastSeen = seen == null
        ? '?'
        : '${formatDate(seen)} ${formatTime(seen)}';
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
            child: p == null
                ? const Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RaqimCoverTitle(text: 'الملف الشخصي', large: true),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.sun,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: RaqimSurface.green.on,
                            width: 3,
                          ),
                        ),
                        child: Text(
                          letter,
                          style: RaqimType.styleOf(
                            RaqimType.h2,
                            color: AppColors.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: _charWidth,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              RaqimCoverTitle(text: name, maxLines: 2),
                              RaqimCoverSub(
                                text: 'آخر ظهور: $lastSeen',
                                maxLines: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.think,
          width: _charWidth,
          bottom: 32,
          motion: RaqimCharacterMotion.sway,
          slow: true,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}
