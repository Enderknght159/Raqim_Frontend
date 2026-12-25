import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../data/mosque_application_repository.dart';
import '../../domain/auth_failures.dart';
import '../../domain/models/mosque_application.dart';
import 'application_status_screen.dart';

/// F2 — public «تسجيل مسجد جديد» form (`/register-mosque`).
class MosqueRegisterScreen extends StatefulWidget {
  const MosqueRegisterScreen({super.key, this.repository});

  /// Injectable for tests; defaults to the shared Dio client.
  final MosqueApplicationRepository? repository;

  @override
  State<MosqueRegisterScreen> createState() => _MosqueRegisterScreenState();
}

class _MosqueRegisterScreenState extends State<MosqueRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mosqueName = TextEditingController();
  final _desiredCode = TextEditingController();
  final _city = TextEditingController();
  final _contactName = TextEditingController();
  final _contactEmail = TextEditingController();
  final _contactPhone = TextEditingController();
  final _adminUsername = TextEditingController();
  final _adminPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _message = TextEditingController();

  MosqueApplicationRepository? _repo;
  MosqueApplicationRepository get _repository =>
      _repo ??= widget.repository ?? MosqueApplicationRepository(ApiClient.instance.dio);

  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  bool _policyAccepted = false;
  bool _policyTouched = false;
  bool _policyLoading = true;
  String? _policyErrorText;
  PrivacyPolicy? _policy;

  bool _submitting = false;
  String? _submitError;
  MosqueApplicationReceipt? _receipt;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _codePattern = RegExp(r'^[A-Za-z0-9_-]{1,10}$');
  static final _usernamePattern = RegExp(r'^[A-Za-z0-9_-]+$');
  static final _phonePattern = RegExp(r'^[0-9+\-\s]{6,20}$');

  @override
  void initState() {
    super.initState();
    _loadPolicy();
  }

  @override
  void dispose() {
    for (final controller in [
      _mosqueName,
      _desiredCode,
      _city,
      _contactName,
      _contactEmail,
      _contactPhone,
      _adminUsername,
      _adminPassword,
      _confirmPassword,
      _message,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPolicy() async {
    if (!_policyLoading) {
      setState(() {
        _policyLoading = true;
        _policyErrorText = null;
      });
    } else {
      _policyErrorText = null;
    }
    try {
      final policy = await _repository.currentPolicy();
      if (!mounted) return;
      setState(() {
        _policy = policy;
        _policyLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _policyLoading = false;
        _policyErrorText = e.messageAr?.trim().isNotEmpty == true
            ? e.messageAr!.trim()
            : 'تعذر تحميل سياسة الخصوصية، حاول مرة أخرى.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _policyLoading = false;
        _policyErrorText = 'تعذر تحميل سياسة الخصوصية، حاول مرة أخرى.';
      });
    }
  }

  void _openPolicy() {
    final policy = _policy;
    if (policy == null) return;
    final tokens = Theme.of(context).extension<AppTokens>()!;
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final sheetTokens =
            Theme.of(sheetContext).extension<AppTokens>() ?? tokens;
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.privacy_tip_outlined,
                      color: sheetTokens.brandText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        policy.title,
                        style: Theme.of(sheetContext).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                if (policy.version.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'الإصدار ${policy.version}',
                    style: Theme.of(sheetContext).textTheme.bodySmall?.copyWith(
                      color: sheetTokens.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(
                      policy.contentAr,
                      key: const Key('policy-full-content'),
                      style: Theme.of(sheetContext).textTheme.bodyMedium
                          ?.copyWith(
                            color: sheetTokens.textSecondary,
                            height: 1.6,
                          ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AppButton(
                  key: const Key('policy-close'),
                  label: 'إغلاق',
                  variant: AppButtonVariant.secondary,
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final formValid = _formKey.currentState?.validate() ?? false;
    final policyOk = _policyAccepted && _policy != null;
    setState(() {
      _policyTouched = true;
      _submitError = null;
    });
    if (!formValid || !policyOk) return;
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);

    final desiredCode = _desiredCode.text.trim();
    final city = _city.text.trim();
    final message = _message.text.trim();
    final request = MosqueApplicationRequest(
      mosqueName: _mosqueName.text.trim(),
      desiredCode: desiredCode.isEmpty ? null : desiredCode,
      city: city.isEmpty ? null : city,
      contactName: _contactName.text.trim(),
      contactEmail: _contactEmail.text.trim(),
      contactPhone: _contactPhone.text.trim(),
      adminUsername: _adminUsername.text.trim(),
      adminPassword: _adminPassword.text,
      message: message.isEmpty ? null : message,
      policyAccepted: true,
    );

    try {
      final receipt = await _repository.submit(request);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _receipt = receipt;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = applicationSubmitErrorMessage(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = 'تعذر إرسال الطلب، حاول مرة أخرى.';
      });
    }
  }

  void _goBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    _goWelcome();
  }

  void _goWelcome() {
    try {
      context.go('/welcome');
    } catch (_) {
      // Standalone widget tests may mount this screen without a GoRouter.
    }
  }

  void _openStatus() {
    final receipt = _receipt;
    if (receipt == null) return;
    try {
      context.push(
        '/application-status',
        extra: ApplicationStatusQuery(
          applicationId: receipt.applicationId,
          email: _contactEmail.text.trim(),
        ),
      );
    } catch (_) {
      // Standalone widget tests may mount this screen without a GoRouter.
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'رجوع',
          icon: const Icon(Icons.arrow_back),
          onPressed: _goBack,
        ),
        title: Text(_receipt == null ? 'تسجيل مسجد جديد' : 'تم إرسال الطلب'),
      ),
      body: SafeArea(
        child: _receipt == null ? _buildForm(tokens) : _buildSuccess(tokens),
      ),
    );
  }

  Widget _buildForm(AppTokens tokens) {
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'أضف مسجدك إلى منصة رقيم',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: tokens.info,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'املأ البيانات التالية وسيراجعها فريق المنصة. لا يمكن تسجيل الدخول '
                  'إلا بعد الموافقة على الطلب.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.textMuted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                _sectionCard(
                  tokens,
                  title: 'بيانات المسجد',
                  icon: Icons.mosque_outlined,
                  children: [
                    TextFormField(
                      key: const Key('register-mosqueName'),
                      controller: _mosqueName,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'اسم المسجد *',
                        hintText: 'جامع الفرقان',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'أدخل اسم المسجد'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('register-desiredCode'),
                      controller: _desiredCode,
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      decoration: const InputDecoration(
                        labelText: 'الكود المطلوب (اختياري)',
                        hintText: 'frq',
                        helperText:
                            'حروف لاتينية وأرقام وشرطة فقط، 10 أحرف كحد أقصى',
                      ),
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        if (value.isEmpty) return null;
                        return _codePattern.hasMatch(value)
                            ? null
                            : 'الكود يقبل الحروف اللاتينية والأرقام والشرطة فقط (10 أحرف كحد أقصى)';
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('register-city'),
                      controller: _city,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'المدينة (اختياري)',
                        hintText: 'دمشق',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _sectionCard(
                  tokens,
                  title: 'بيانات مسؤول التواصل',
                  icon: Icons.contact_phone_outlined,
                  children: [
                    TextFormField(
                      key: const Key('register-contactName'),
                      controller: _contactName,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'اسم المسؤول *',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'أدخل اسم المسؤول'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('register-contactEmail'),
                      controller: _contactEmail,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      decoration: const InputDecoration(
                        labelText: 'البريد الإلكتروني *',
                        hintText: 'owner@example.com',
                      ),
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        if (value.isEmpty) return 'أدخل البريد الإلكتروني';
                        return _emailPattern.hasMatch(value)
                            ? null
                            : 'أدخل بريدًا إلكترونيًا صحيحًا';
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('register-contactPhone'),
                      controller: _contactPhone,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      decoration: const InputDecoration(
                        labelText: 'رقم الهاتف *',
                        hintText: '0991234567',
                      ),
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        if (value.isEmpty) return 'أدخل رقم الهاتف';
                        return _phonePattern.hasMatch(value)
                            ? null
                            : 'أدخل رقم هاتف صحيحًا';
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _sectionCard(
                  tokens,
                  title: 'حساب مدير المسجد',
                  icon: Icons.admin_panel_settings_outlined,
                  children: [
                    Text(
                      'سيُنشأ هذا الحساب كمدير للمسجد بعد الموافقة على الطلب.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('register-adminUsername'),
                      controller: _adminUsername,
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      decoration: const InputDecoration(
                        labelText: 'اسم مستخدم المدير *',
                        hintText: 'admin',
                      ),
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        if (value.isEmpty) return 'أدخل اسم مستخدم المدير';
                        return _usernamePattern.hasMatch(value)
                            ? null
                            : 'اسم المستخدم يقبل الحروف اللاتينية والأرقام والشرطة والشرطة السفلية فقط';
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('register-adminPassword'),
                      controller: _adminPassword,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'كلمة المرور *',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          key: const Key('register-toggle-password'),
                          tooltip: _obscurePassword ? 'إظهار' : 'إخفاء',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                      validator: (v) {
                        final value = v ?? '';
                        if (value.isEmpty) return 'أدخل كلمة المرور';
                        if (value.length < 6) {
                          return 'كلمة المرور يجب ألا تقل عن 6 أحرف';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('register-confirmPassword'),
                      controller: _confirmPassword,
                      obscureText: _obscureConfirm,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'تأكيد كلمة المرور *',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          key: const Key('register-toggle-confirm'),
                          tooltip: _obscureConfirm ? 'إظهار' : 'إخفاء',
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                        ),
                      ),
                      validator: (v) {
                        final value = v ?? '';
                        if (value.isEmpty) return 'أعد إدخال كلمة المرور';
                        if (value != _adminPassword.text) {
                          return 'كلمتا المرور غير متطابقتين';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _sectionCard(
                  tokens,
                  title: 'ملاحظة (اختياري)',
                  icon: Icons.notes_outlined,
                  children: [
                    TextFormField(
                      key: const Key('register-message'),
                      controller: _message,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'أي معلومات إضافية تود إخبارنا بها',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _policyCard(tokens),
                if (_submitError != null) ...[
                  const SizedBox(height: 14),
                  _errorBanner(tokens, _submitError!),
                ],
                const SizedBox(height: 20),
                AppButton(
                  key: const Key('register-submit'),
                  label: 'إرسال الطلب',
                  icon: Icons.send_outlined,
                  loading: _submitting,
                  onPressed: _submitting ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionCard(
    AppTokens tokens, {
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: tokens.brandText),
              const SizedBox(width: 8),
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: tokens.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _policyCard(AppTokens tokens) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.privacy_tip_outlined,
                size: 20,
                color: tokens.brandText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'سياسة الخصوصية',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_policyLoading) ...[
            const Skeleton(height: 14, width: 160),
            const SizedBox(height: 8),
            const Skeleton(height: 12),
            const SizedBox(height: 8),
            const Skeleton(height: 12, width: 220),
            const SizedBox(height: 10),
            Text(
              'جارٍ تحميل سياسة الخصوصية…',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
            ),
          ] else if (_policy == null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, size: 20, color: tokens.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _policyErrorText ??
                        'تعذر تحميل سياسة الخصوصية، حاول مرة أخرى.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: tokens.dangerText,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const Key('register-policy-retry'),
                label: 'إعادة المحاولة',
                icon: Icons.refresh,
                variant: AppButtonVariant.secondary,
                expand: false,
                onPressed: _loadPolicy,
              ),
            ),
          ] else ...[
            Text(
              _policy!.title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
            if (_policy!.version.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'الإصدار ${_policy!.version}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              _policy!.excerpt,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
                height: 1.6,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const Key('register-read-policy'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                onPressed: _openPolicy,
                child: Text(
                  'قراءة السياسة كاملة',
                  style: TextStyle(color: tokens.brandText),
                ),
              ),
            ),
            Divider(height: 1, color: tokens.borderStructural),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  key: const Key('register-policy-checkbox'),
                  value: _policyAccepted,
                  onChanged: (value) => setState(() {
                    _policyAccepted = value ?? false;
                    _policyTouched = true;
                  }),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() {
                      _policyAccepted = !_policyAccepted;
                      _policyTouched = true;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'أوافق على سياسة الخصوصية وأتعهد بصحة البيانات المدخلة',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: tokens.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_policyTouched && !_policyAccepted)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 16,
                      color: tokens.danger,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'يجب الموافقة على سياسة الخصوصية قبل إرسال الطلب',
                        key: const Key('register-policy-error'),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: tokens.dangerText),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _errorBanner(AppTokens tokens, String message) {
    return Container(
      key: const Key('register-error-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(tokens.radiusSmall),
        border: Border.all(color: tokens.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: tokens.danger, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: tokens.dangerText, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccess(AppTokens tokens) {
    final receipt = _receipt!;
    final email = _contactEmail.text.trim();
    final mosqueName = _mosqueName.text.trim();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: AppCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: tokens.infoTint,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.mark_email_read_outlined,
                      color: tokens.info,
                      size: 34,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'تم إرسال طلب التسجيل',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: tokens.info,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  mosqueName.isEmpty
                      ? 'استلمنا طلب إضافة مسجدك وسيراجعه فريق المنصة.'
                      : 'استلمنا طلب إضافة مسجد «$mosqueName» وسيراجعه فريق المنصة.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surfaceSubtle,
                    borderRadius: BorderRadius.circular(tokens.radiusSmall),
                    border: Border.all(color: tokens.borderStructural),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'رقم الطلب',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${receipt.applicationId}',
                        key: const Key('register-application-id'),
                        textDirection: TextDirection.ltr,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: tokens.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.hourglass_top_outlined,
                            size: 18,
                            color: tokens.brandText,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'الحالة: ${receipt.statusLabelAr}',
                            key: const Key('register-application-status'),
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: tokens.brandText,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'ماذا يحدث بعد المراجعة؟',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                _instruction(tokens, 'يراجع فريق المنصة الطلب ويتحقق من البيانات.'),
                _instruction(
                  tokens,
                  'عند الموافقة يصلك بريد على ${email.isEmpty ? 'بريدك المسجّل' : email} '
                  'يتضمن رمز المسجد واسم مستخدم المدير.',
                ),
                _instruction(
                  tokens,
                  'يمكنك متابعة حالة الطلب في أي وقت برقم الطلب '
                  '${receipt.applicationId} والبريد الإلكتروني نفسه.',
                ),
                _instruction(
                  tokens,
                  'لا يمكن تسجيل الدخول إلى مسجدك قبل الموافقة على الطلب.',
                ),
                const SizedBox(height: 20),
                AppButton(
                  key: const Key('register-follow-status'),
                  label: 'متابعة حالة الطلب',
                  icon: Icons.receipt_long_outlined,
                  onPressed: _openStatus,
                ),
                const SizedBox(height: 10),
                AppButton(
                  key: const Key('register-back-welcome'),
                  label: 'العودة لشاشة البداية',
                  variant: AppButtonVariant.secondary,
                  onPressed: _goWelcome,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _instruction(AppTokens tokens, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Icon(Icons.circle, size: 6, color: tokens.brand),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
