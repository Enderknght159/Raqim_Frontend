import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/permissions.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

import '../../../excel/data/excel_api_repository.dart';
import '../../../excel/data/excel_file_io.dart';
import '../../../excel/data/excel_repository.dart';
import '../../../excel/domain/excel_labels.dart';
import '../../../excel/domain/excel_models.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';

/// E17 — Settings: mosque identity · policy · full export · deletion.
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key, this.excelRepository, this.excelSaver});

  /// Optional injection for tests; defaults to the shared API client.
  final ExcelRepository? excelRepository;
  final ExcelFileSaver? excelSaver;

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  /// Bumped after every save/cancel so the mosque and deletion cards refetch.
  int _revision = 0;
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  bool _saving = false;
  bool _exporting = false;
  ExcelRepository? _defaultExcelRepository;

  ExcelRepository get _excelRepository =>
      widget.excelRepository ??
      (_defaultExcelRepository ??= ExcelApiRepository(ApiClient.instance.dio));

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
    return mosque;
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final profile = currentProfile(context);
    if (profile != null && !profile.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('الإعدادات')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 44, color: tokens.textMuted),
                const SizedBox(height: 12),
                Text(
                  'إعدادات المسجد متاحة للمشرف العام فقط',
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
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ResponsivePage(
        maxWidth: 720,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AsyncSection<MosqueInfo>(
              cacheKey: 'admin-settings-mosque',
              revision: _revision,
              skeleton: const _IdentitySkeleton(),
              errorBuilder: (context, retry) => SectionError(
                onRetry: retry,
                message: 'تعذر تحميل هوية المسجد',
              ),
              load: _loadMosque,
              builder: (context, mosque) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeader(
                          icon: Icons.badge_outlined,
                          title: 'هوية المسجد',
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _name,
                          decoration: const InputDecoration(labelText: 'الاسم'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          key: const ValueKey('mosque-code-readonly'),
                          controller: _code,
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'الرمز',
                            helperText:
                                'الرمز ثابت ولا يمكن تغييره. هو السابقة الوحيدة '
                                'لباركود الطلاب وأسماء كل حسابات المسجد.',
                            suffixIcon: Icon(Icons.lock_outline),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'البريد',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'الهاتف',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _city,
                          decoration: const InputDecoration(
                            labelText: 'المدينة',
                          ),
                        ),
                        const SizedBox(height: 10),
                        AppButton(
                          label: _saving ? 'جارٍ الحفظ…' : 'حفظ',
                          loading: _saving,
                          onPressed: _saving ? null : () => _save(mosque),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeader(
                          icon: Icons.policy_outlined,
                          title: 'سياسة الخصوصية',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'النسخة الحالية: ${mosque.status ?? '—'}',
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _notice(
                            this.context,
                            'تُدار السياسة من لوحة المنصة',
                          ),
                          icon: const Icon(Icons.description_outlined),
                          label: const Text('عرض'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    icon: Icons.file_download_outlined,
                    title: 'تصدير كامل',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'مهمة تصدير xlsx برابط تنزيل لمرة واحدة.',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _exporting ? null : () => _export(context),
                    icon: const Icon(Icons.download),
                    label: Text(
                      _exporting ? 'جارٍ إنشاء التصدير…' : 'تصدير كامل',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AsyncSection<MosqueDeletionState>(
              cacheKey: 'admin-settings-deletion',
              revision: _revision,
              delay: const Duration(milliseconds: 120),
              skeleton: const SectionSkeleton(height: 56, lines: 2),
              errorBuilder: (context, retry) => SectionError(
                onRetry: retry,
                message: 'تعذر تحميل حالة الحذف',
              ),
              load: () =>
                  AdminRepositoryScope.of(context).mosqueDeletionState(),
              builder: (context, state) => AppCard(
                borderColor: AppColors.danger,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionHeader(
                      icon: Icons.delete_forever_outlined,
                      title: 'حذف المسجد',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.isDeleting
                          ? 'طلب الحذف نشط. يمكنك إلغاؤه قبل انتهاء المهلة.'
                          : 'يبدأ طلب الحذف بمهلة 30 يومًا، وتظهر شاشة توقف '
                                'لجميع المستخدمين خلالها مع إمكانية الإلغاء.',
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textSecondary,
                      ),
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
                      AppButton(
                        label: 'إلغاء طلب الحذف',
                        variant: AppButtonVariant.secondary,
                        onPressed: () => _cancelDeletion(context),
                      )
                    else
                      AppButton(
                        label: 'طلب حذف المسجد',
                        variant: AppButtonVariant.dangerOutline,
                        onPressed: () => _confirmDelete(context),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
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
