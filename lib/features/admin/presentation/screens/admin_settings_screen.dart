import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../shared/permissions.dart';
import '../../../excel/data/excel_api_repository.dart';
import '../../../excel/data/excel_file_io.dart';
import '../../../excel/data/excel_repository.dart';
import '../../../excel/domain/excel_labels.dart';
import '../../../excel/domain/excel_models.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';

/// E17 — Settings (prototype `s9-settings`): mosque identity · policy · full
/// export · deletion, under the 242 deep-green cover with the staff bar and a
/// rounded sheet. General supervisor only; everyone else gets the guard.
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key, this.excelRepository, this.excelSaver});

  /// Optional injection for tests; defaults to the shared API client.
  final ExcelRepository? excelRepository;
  final ExcelFileSaver? excelSaver;

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  static const Color _dangerCardBg = Color(0xFFFFFBF9);
  static const Color _dangerCardBorder = Color(0xFFE2A999);

  /// Bumped after every save/cancel so the mosque and deletion cards refetch.
  int _revision = 0;
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  bool _saving = false;
  bool _exporting = false;
  bool _deletionActive = false;
  String? _mosqueName;
  String? _mosqueCity;
  ExcelRepository? _defaultExcelRepository;

  ExcelRepository get _excelRepository =>
      widget.excelRepository ??
      (_defaultExcelRepository ??= ExcelApiRepository(ApiClient.instance.dio));

  /// App bar subtitle: `mosque.name · mosque.city` (prototype `barSub`).
  String? get _barSubtitle {
    final name = _mosqueName?.trim() ?? '';
    final city = _mosqueCity?.trim() ?? '';
    if (name.isEmpty && city.isEmpty) return null;
    return [
      if (name.isNotEmpty) name,
      if (city.isNotEmpty) city,
    ].join(' · ');
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _email.dispose();
    _phone.dispose();
    _city.dispose();
    super.dispose();
  }

  /// Loads the identity card only; the deletion state has its own section.
  Future<MosqueInfo> _loadMosque() async {
    final mosque = await AdminRepositoryScope.of(context).mosque();
    if (!mounted) return mosque;
    _name.text = mosque.name;
    _code.text = mosque.code;
    _email.text = mosque.contactEmail ?? '';
    _phone.text = mosque.contactPhone ?? '';
    _city.text = mosque.city ?? '';
    final name = mosque.name.trim();
    final city = mosque.city?.trim() ?? '';
    if (name != _mosqueName || city != _mosqueCity) {
      setState(() {
        _mosqueName = name;
        _mosqueCity = city;
      });
    }
    return mosque;
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  Future<void> _refresh() async {
    _reload();
  }

  /// Floating bar actions shared by the cover states: notifications bell with
  /// the unread dot + the staff avatar (prototype `staffActions()`).
  List<Widget> _barActions(BuildContext context, String letter) => [
    RaqimBarButton(
      iconName: RaqimIcons.bell,
      dot: true,
      tooltip: 'الإشعارات الإدارية',
      onTap: () => context.push('/admin/notifications'),
    ),
    RaqimBarAvatar(
      label: letter,
      tooltip: 'حسابي',
      onTap: () => context.go('/admin/account'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final profile = currentProfile(context);
    final isAdmin = profile == null || profile.isAdmin;
    final trimmedName = profile?.name.trim() ?? '';
    final letter = trimmedName.isEmpty ? '?' : trimmedName.characters.first;

    if (!isAdmin) {
      return RaqimCoverScaffold(
        coverHeight: 242,
        backdrop: RaqimBackdropVariant.deep,
        showBack: true,
        title: 'إعدادات المسجد',
        cover: const _SettingsCover(isAdmin: false),
        slivers: const [
          SliverToBoxAdapter(child: ConnectivityBanner()),
          SliverToBoxAdapter(child: _SettingsGuard()),
        ],
      );
    }

    return RaqimCoverScaffold(
      coverHeight: 242,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: 'إعدادات المسجد',
      subtitle: _barSubtitle,
      actions: _barActions(context, letter),
      cover: const _SettingsCover(isAdmin: true),
      onRefresh: _refresh,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        if (_deletionActive)
          SliverToBoxAdapter(
            child: _DeletionActiveBanner(
              onCancel: () => _cancelDeletion(context),
            ),
          ),
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 0,
            child: AsyncSection<MosqueInfo>(
              cacheKey: 'admin-settings-mosque',
              revision: _revision,
              skeleton: const _IdentitySkeleton(),
              errorBuilder: (context, retry) => SectionError(
                onRetry: retry,
                message: 'تعذر تحميل هوية المسجد',
              ),
              load: _loadMosque,
              builder: (context, mosque) => _identityAndPolicy(mosque),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: RaqimReveal(index: 1, child: _exportSection()),
        ),
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 2,
            child: AsyncSection<MosqueDeletionState>(
              cacheKey: 'admin-settings-deletion',
              revision: _revision,
              delay: const Duration(milliseconds: 120),
              skeleton: const SectionSkeleton(height: 56, lines: 2),
              errorBuilder: (context, retry) => SectionError(
                onRetry: retry,
                message: 'تعذر تحميل حالة الحذف',
              ),
              load: () async {
                final state = await AdminRepositoryScope.of(
                  context,
                ).mosqueDeletionState();
                if (mounted && state.isDeleting != _deletionActive) {
                  setState(() => _deletionActive = state.isDeleting);
                }
                return state;
              },
              builder: (context, state) => _dangerSection(state),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
      ],
    );
  }

  /// Prototype sheet order: «هوية المسجد» card (form) then «سياسة الخصوصية».
  Widget _identityAndPolicy(MosqueInfo mosque) {
    final version = mosque.status ?? '—';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SettingsSectionTitle(
          title: 'هوية المسجد',
          iconName: RaqimIcons.mosque,
          note: 'الحفظ يُدقَّق',
          noteIcon: RaqimIcons.audit,
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
          borderWidth: 1.5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                decoration: _fieldDecoration(
                  label: 'اسم المسجد',
                  iconName: RaqimIcons.mosque,
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  final codeField = TextField(
                    key: const ValueKey('mosque-code-readonly'),
                    controller: _code,
                    readOnly: true,
                    decoration: _fieldDecoration(
                      label: 'رمز المسجد — ثابت',
                      iconName: RaqimIcons.lock,
                      helperText:
                          'الرمز ثابت ولا يمكن تغييره. هو السابقة الوحيدة '
                          'لباركود الطلاب وأسماء كل حسابات المسجد.',
                    ),
                  );
                  final cityField = TextField(
                    controller: _city,
                    decoration: _fieldDecoration(
                      label: 'المدينة',
                      iconName: RaqimIcons.flag,
                    ),
                  );
                  if (constraints.maxWidth < 520 * scale) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        codeField,
                        const SizedBox(height: 14),
                        cityField,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: codeField),
                      const SizedBox(width: 12),
                      Expanded(child: cityField),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: _fieldDecoration(
                  label: 'البريد الإلكتروني',
                  iconName: RaqimIcons.send,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: _fieldDecoration(
                  label: 'الهاتف',
                  iconName: RaqimIcons.phone,
                ),
              ),
              const SizedBox(height: 12),
              AppButton(
                label: _saving ? 'جارٍ الحفظ…' : 'حفظ هوية المسجد',
                iconName: RaqimIcons.save,
                loading: _saving,
                onPressed: _saving ? null : () => _save(mosque),
              ),
            ],
          ),
        ),
        _SettingsSectionTitle(
          title: 'سياسة الخصوصية',
          iconName: RaqimIcons.shield,
          note: 'الإصدار $version',
          noteIcon: RaqimIcons.fileOut,
          noteColor: AppColors.teal,
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
          borderWidth: 1.5,
          child: Row(
            children: [
              const _SoftIconTile(iconName: RaqimIcons.fileOut),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'سياسة الخصوصية الحالية',
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'النسخة الحالية: $version · تُدار من المنصة',
                      style: RaqimType.styleOf(
                        RaqimType.caption,
                        color: AppColors.textMuted,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    _notice(context, 'تُدار السياسة من لوحة المنصة'),
                icon: const RaqimIcon(
                  RaqimIcons.eye,
                  size: 15,
                  color: AppColors.teal,
                ),
                label: const Text('عرض'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.teal,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: const BorderSide(color: AppColors.line2, width: 1.2),
                  textStyle: RaqimType.styleOf(RaqimType.buttonSm),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// «نسخة التصدير الكاملة» card: identity row + the single full-export job.
  Widget _exportSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SettingsSectionTitle(
          title: 'نسخة التصدير الكاملة',
          iconName: RaqimIcons.download,
          note: 'كل الكيانات · بلا كلمات مرور',
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
          borderWidth: 1.5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const IconTile(
                    iconName: RaqimIcons.database,
                    color: AppColors.greenDeep,
                    size: 40,
                    iconSize: 19,
                    borderRadius: 15,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'نسخة كاملة من المسجد (xlsx)',
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: AppColors.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w800, height: 1.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'الطلاب والحضور والسجلات والامتحانات والشهادات '
                          'والتدقيق — قد تستغرق دقائق.',
                          style: RaqimType.styleOf(
                            RaqimType.caption,
                            color: AppColors.textMuted,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'مهمة تصدير xlsx برابط تنزيل لمرة واحدة.',
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.textMuted,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              AppButton(
                label: _exporting ? 'جارٍ إنشاء التصدير…' : 'بدء التصدير الكامل',
                iconName: RaqimIcons.download,
                loading: _exporting,
                onPressed: _exporting ? null : () => _export(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// «منطقة الخطر» card: deletion explanation, custom message and the action.
  Widget _dangerSection(MosqueDeletionState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SettingsSectionTitle(
          title: 'منطقة الخطر',
          iconName: RaqimIcons.warning,
        ),
        AppCard(
          color: _dangerCardBg,
          borderColor: _dangerCardBorder,
          borderWidth: 1.5,
          padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const RaqimIcon(
                    RaqimIcons.warning,
                    size: 17,
                    color: AppColors.danger,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'حذف المسجد',
                      style: RaqimType.styleOf(
                        RaqimType.body,
                        color: AppColors.danger,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'طلب الحذف يوقف وصول الجميع فورًا (E24) ويمنح مهلة 30 يومًا '
                'قابلة للإلغاء. بعد انتهاء المهلة يُحذف المسجد نهائيًا بلا رجعة.',
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textSecondary,
                ).copyWith(fontWeight: FontWeight.w500),
              ),
              if (state.deletionMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.dangerTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    state.deletionMessage!,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (state.isDeleting)
                const AppButton(
                  label: 'طلب الحذف نشط حاليًا',
                  iconName: RaqimIcons.hourglass,
                  onPressed: null,
                )
              else
                AppButton(
                  label: 'طلب حذف المسجد',
                  iconName: RaqimIcons.trash,
                  variant: AppButtonVariant.destructive,
                  onPressed: () => _confirmDelete(context),
                ),
            ],
          ),
        ),
      ],
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    required String iconName,
    String? helperText,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helperText,
      helperMaxLines: 3,
      prefixIcon: Padding(
        padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
        child: RaqimIcon(iconName, size: 18, color: AppColors.textMuted),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    );
  }

  Future<void> _save(MosqueInfo mosque) async {
    setState(() => _saving = true);
    try {
      final repo = AdminRepositoryScope.of(context);
      await repo.updateMosque(
        name: _name.text,
        contactEmail: _email.text,
        contactPhone: _phone.text,
        city: _city.text,
      );
      final updated = await repo.mosque();
      if (!mounted) return;
      if (updated.name.trim() != _name.text.trim()) {
        _notice(
          context,
          'لم يتم تأكيد تعديل اسم المسجد على الخادم، حاول مرة أخرى.',
        );
        _reload();
        return;
      }
      _name.text = updated.name;
      _code.text = updated.code;
      _email.text = updated.contactEmail ?? '';
      _phone.text = updated.contactPhone ?? '';
      _city.text = updated.city ?? '';
      _notice(context, 'تم حفظ هوية المسجد');
      _reload();
    } catch (error) {
      if (!mounted) return;
      _notice(context, 'تعذّر الحفظ: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _export(BuildContext context) async {
    setState(() => _exporting = true);
    try {
      final repo = _excelRepository;
      var job = await repo.createExport(scope: ExportJob.scopeFull);
      if (!mounted) return;
      if (job.isPending) {
        job = await waitForExportJob(repo, job, isCancelled: () => !mounted);
        if (!mounted) return;
      }
      if (job.isFailed) {
        _notice(this.context, 'تعذّر إنشاء التصدير الكامل. حاول مرة أخرى.');
        return;
      }
      if (!job.canDownload) {
        _notice(this.context, 'ملف التصدير غير جاهز للتنزيل. حاول مرة أخرى.');
        return;
      }
      final name = job.fileName ?? 'raqim-full-export.xlsx';
      final bytes = await repo.downloadExport(job.id, job.downloadToken!);
      final saver = widget.excelSaver ?? const PlatformExcelFileSaver();
      await saver.save(fileName: name, bytes: bytes);
      if (!mounted) return;
      _notice(this.context, 'تم تنزيل التصدير الكامل: $name');
    } catch (error) {
      if (!mounted) return;
      _notice(this.context, 'تعذّر بدء التصدير: ${excelErrorMessage(error)}');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _cancelDeletion(BuildContext context) async {
    try {
      await AdminRepositoryScope.of(context).cancelMosqueDeletion();
      if (!mounted) return;
      _notice(this.context, 'تم إلغاء طلب الحذف');
      _reload();
    } catch (error) {
      if (!mounted) return;
      _notice(this.context, 'تعذّر إلغاء الطلب: $error');
    }
  }

  void _notice(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final message = TextEditingController();
    final first = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد حذف المسجد'),
        content: const Text('سيبدأ طلب الحذف بمهلة 30 يومًا. متابعة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('متابعة'),
          ),
        ],
      ),
    );
    if (first != true || !context.mounted) return;
    await showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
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
              'رسالة شاشة التوقف',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: message,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'رسالة مخصّصة',
                helperText:
                    'تظهر هذه الرسالة للمستخدمين في شاشة التوقف طوال مهلة '
                    'الـ30 يومًا مع إمكانية إلغاء الحذف',
                helperMaxLines: 3,
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'تأكيد طلب الحذف',
              variant: AppButtonVariant.destructive,
              onPressed: () async {
                Navigator.of(context).pop();
                try {
                  await AdminRepositoryScope.of(
                    context,
                  ).requestMosqueDeletion(message: message.text);
                  if (!mounted) return;
                  _notice(this.context, 'تم إرسال طلب الحذف');
                  _reload();
                } catch (error) {
                  if (!mounted) return;
                  _notice(this.context, 'تعذّر إرسال الطلب: $error');
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Cover content for `s9-settings` (242, deep green, no character). The guard
/// cover swaps the badge and subtitle for the supervisor-only message.
class _SettingsCover extends StatelessWidget {
  const _SettingsCover({required this.isAdmin});

  final bool isAdmin;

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
          children: isAdmin
              ? const [
                  RaqimCoverBadge(
                    iconName: RaqimIcons.shieldCheck,
                    label: 'للمشرف العام · تغييرات مُدقّقة',
                  ),
                  SizedBox(height: 8),
                  RaqimCoverTitle(
                    text: 'إعدادات المسجد',
                    large: true,
                    maxLines: 1,
                  ),
                  RaqimCoverSub(
                    text:
                        'هوية المسجد، السياسة، النسخة الكاملة، ودورة حياة الحذف.',
                    maxLines: 2,
                  ),
                ]
              : const [
                  RaqimCoverBadge(
                    iconName: RaqimIcons.lock,
                    label: 'للمشرف العام فقط',
                  ),
                  SizedBox(height: 8),
                  RaqimCoverTitle(
                    text: 'إعدادات المسجد',
                    large: true,
                    maxLines: 1,
                  ),
                  RaqimCoverSub(
                    text:
                        'هوية المسجد والتبرعات والحذف متاحة للمشرف العام فقط.',
                    maxLines: 2,
                  ),
                ],
        ),
      ),
    );
  }
}

/// Prototype `.sect` header: green 18 px icon + ink title on one side and an
/// optional `.chip-note` caption on the other; wraps safely on narrow widths.
class _SettingsSectionTitle extends StatelessWidget {
  const _SettingsSectionTitle({
    required this.title,
    required this.iconName,
    this.note,
    this.noteIcon,
    this.noteColor,
  });

  final String title;
  final String iconName;
  final String? note;
  final String? noteIcon;
  final Color? noteColor;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    final color = noteColor ?? AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 2,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RaqimIcon(iconName, size: 18, color: AppColors.greenDeep),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (note != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (noteIcon != null) ...[
                  RaqimIcon(noteIcon!, size: 13, color: color),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Active-deletion banner pinned at the top of the sheet (prototype only
/// shows it while `D.deletion.active`).
class _DeletionActiveBanner extends StatelessWidget {
  const _DeletionActiveBanner({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: _AdminSettingsScreenState._dangerCardBg,
      borderColor: _AdminSettingsScreenState._dangerCardBorder,
      borderWidth: 1.5,
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconTile(
                iconName: RaqimIcons.warning,
                color: AppColors.danger,
                size: 40,
                iconSize: 20,
                borderRadius: 15,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'طلب حذف المسجد نشط — 30 يومًا',
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800, height: 1.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'جميع المستخدمين يرون شاشة «المسجد موقوف» فقط (E24). '
                      'يمكن إلغاء الطلب قبل انتهاء المهلة.',
                      style: RaqimType.styleOf(
                        RaqimType.caption,
                        color: AppColors.textMuted,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppButton(
            label: 'إلغاء طلب الحذف',
            iconName: RaqimIcons.undo,
            onPressed: onCancel,
          ),
        ],
      ),
    );
  }
}

/// Supervisor-only guard content (prototype `guardHTML`) inside the sheet.
class _SettingsGuard extends StatelessWidget {
  const _SettingsGuard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const RaqimCharacter(
            pose: RaqimPose.think,
            size: 128,
            motion: RaqimCharacterMotion.bob,
            semanticLabel: 'صلاحية مطلوبة',
          ),
          const SizedBox(height: 4),
          Text(
            'إعدادات المسجد متاحة للمشرف العام فقط',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.title,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              'حساب المشرف يستطيع إدارة اليومي، أما تغيير هوية المسجد أو طلب '
              'الحذف أو التصدير الكامل فمن صلاحيات المدير.',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// `t-soft` 40 squircle tile used by the policy row.
class _SoftIconTile extends StatelessWidget {
  const _SoftIconTile({required this.iconName});

  final String iconName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: AppColors.soft,
        shape: RaqimRadii.squircle(15),
      ),
      child: RaqimIcon(iconName, size: 19, color: AppColors.textSecondary),
    );
  }
}

/// Reserves the identity card plus the policy card while the mosque loads.
class _IdentitySkeleton extends StatelessWidget {
  const _IdentitySkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionSkeleton(height: 150, lines: 2),
        SizedBox(height: 16),
        SectionSkeleton(height: 44, lines: 1),
      ],
    );
  }
}
