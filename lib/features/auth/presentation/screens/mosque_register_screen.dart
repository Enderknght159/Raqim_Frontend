import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_confetti.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_character.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/section_header.dart';
import '../../data/mosque_application_repository.dart';
import '../../domain/auth_failures.dart';
import '../../domain/models/mosque_application.dart';
import 'application_status_screen.dart';

/// F2 — public «تسجيل مسجد جديد» form (`/register-mosque`),
/// prototype `a4-register`: deep cover (296) with a back button, title +
/// one meta line, clipboard character (bob slow) on the form and a thumbs-up
/// character (hop once) on the success state. Validation/network failures
/// shake the submit action; success fade-pops the status card and fires a
/// calm confetti burst.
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

  /// Incremented on every validation / network failure to replay [RaqimShake].
  int _errorTick = 0;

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
    showAppSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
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
                    const RaqimIcon(
                      RaqimIcons.shieldCheck,
                      size: 20,
                      color: AppColors.greenDeep,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        policy.title,
                        style: RaqimType.styleOf(
                          RaqimType.title,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (policy.version.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'الإصدار ${policy.version}',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(
                      policy.contentAr,
                      key: const Key('policy-full-content'),
                      style: RaqimType.styleOf(
                        RaqimType.body,
                        color: AppColors.textSecondary,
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
    final valid = formValid && policyOk;
    setState(() {
      _policyTouched = true;
      _submitError = null;
      if (!valid) _errorTick++;
    });
    if (!valid) return;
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
      RaqimConfetti.show(context, y: 0.5);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = applicationSubmitErrorMessage(e);
        _errorTick++;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = 'تعذر إرسال الطلب، حاول مرة أخرى.';
        _errorTick++;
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
    final isSuccess = _receipt != null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: RaqimCoverScaffold(
        // Form and success are two different pages of a4-register: remounting
        // resets the scroll to the top when the receipt arrives.
        key: ValueKey<bool>(isSuccess),
        coverHeight: 296,
        backdrop: RaqimBackdropVariant.deep,
        showBack: true,
        onBack: _goBack,
        title: isSuccess ? 'تم إرسال الطلب' : 'إضافة مسجدي',
        cover: _RegisterCover(isSuccess: isSuccess),
        slivers: [
          SliverToBoxAdapter(
            child: isSuccess ? _buildSuccess() : _buildForm(),
          ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _section(
                title: 'بيانات المسجد',
                iconName: RaqimIcons.mosque,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('register-mosqueName'),
                      controller: _mosqueName,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'اسم المسجد *',
                        hintText: 'مثال: جامع النور',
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
                        hintText: 'noor',
                        helperText: 'لاتيني/أرقام/شرطة ≤ 10',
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
                        hintText: 'حلب',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _section(
                title: 'مسؤول التواصل',
                iconName: RaqimIcons.phone,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('register-contactName'),
                      controller: _contactName,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'اسم المسؤول *',
                        hintText: 'الاسم الكامل',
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
                        hintText: 'name@example.com',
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
                        hintText: '+963 9xx xxx xxx',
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
              ),
              const SizedBox(height: 18),
              _section(
                title: 'حساب مدير المسجد',
                iconName: RaqimIcons.shieldCheck,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'سيُنشأ هذا الحساب كمدير للمسجد بعد الموافقة على الطلب.',
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textMuted,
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
                        hintText: 'noor-admin',
                        helperText: 'يُفضّل أن يبدأ بكود المسجد',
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
                        hintText: '٦ أحرف على الأقل',
                        prefixIcon: const RaqimIcon(
                          RaqimIcons.lock,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        suffixIcon: IconButton(
                          key: const Key('register-toggle-password'),
                          tooltip: _obscurePassword ? 'إظهار' : 'إخفاء',
                          icon: RaqimIcon(
                            _obscurePassword
                                ? RaqimIcons.eye
                                : RaqimIcons.eyeOff,
                            size: 20,
                            color: AppColors.textSecondary,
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
                        hintText: 'أعد كتابتها',
                        prefixIcon: const RaqimIcon(
                          RaqimIcons.lock,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        suffixIcon: IconButton(
                          key: const Key('register-toggle-confirm'),
                          tooltip: _obscureConfirm ? 'إظهار' : 'إخفاء',
                          icon: RaqimIcon(
                            _obscureConfirm
                                ? RaqimIcons.eye
                                : RaqimIcons.eyeOff,
                            size: 20,
                            color: AppColors.textSecondary,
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
              ),
              const SizedBox(height: 18),
              _section(
                title: 'ملاحظة (اختياري)',
                iconName: RaqimIcons.chat,
                child: TextFormField(
                  key: const Key('register-message'),
                  controller: _message,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'أي معلومات إضافية تود إخبارنا بها',
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _policySection(),
              if (_submitError != null) ...[
                const SizedBox(height: 14),
                _inlineError(
                  _submitError!,
                  key: const Key('register-error-banner'),
                ),
              ],
              const SizedBox(height: 20),
              RaqimShake(
                trigger: _errorTick,
                child: AppButton(
                  key: const Key('register-submit'),
                  label: 'إرسال طلب التسجيل',
                  iconName: RaqimIcons.send,
                  variant: AppButtonVariant.success,
                  loading: _submitting,
                  onPressed: _submitting ? null : _submit,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'لا تُنشأ بيانات دخول قبل اعتماد الطلب من إدارة المنصة.',
                textAlign: TextAlign.center,
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section({
    required String title,
    required String iconName,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: title,
          iconName: iconName,
          color: AppColors.greenDeep,
        ),
        const SizedBox(height: 10),
        AppCard(
          borderColor: AppColors.borderStructural,
          child: child,
        ),
      ],
    );
  }

  Widget _policySection() {
    return _section(
      title: 'سياسة الخصوصية',
      iconName: RaqimIcons.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_policyLoading) ...[
            const Center(child: AppLoadingView(compact: true)),
            const SizedBox(height: 10),
            Text(
              'جارٍ تحميل سياسة الخصوصية…',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textMuted,
              ),
            ),
          ] else if (_policy == null) ...[
            _inlineError(
              _policyErrorText ?? 'تعذر تحميل سياسة الخصوصية، حاول مرة أخرى.',
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const Key('register-policy-retry'),
                label: 'إعادة المحاولة',
                iconName: RaqimIcons.refresh,
                variant: AppButtonVariant.secondary,
                expand: false,
                onPressed: _loadPolicy,
              ),
            ),
          ] else ...[
            Text(
              _policy!.title,
              style: RaqimType.styleOf(
                RaqimType.title,
                color: AppColors.textPrimary,
              ),
            ),
            if (_policy!.version.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'الإصدار ${_policy!.version}',
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textMuted,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              _policy!.excerpt,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const Key('register-read-policy'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.greenDeep,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _openPolicy,
                child: Text(
                  'قراءة السياسة كاملة',
                  style: RaqimType.styleOf(
                    RaqimType.buttonSm,
                    color: AppColors.greenDeep,
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.borderStructural),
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
                        style: RaqimType.styleOf(
                          RaqimType.body,
                          color: AppColors.textPrimary,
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
                    const RaqimIcon(
                      RaqimIcons.error,
                      size: 16,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'يجب الموافقة على سياسة الخصوصية قبل إرسال الطلب',
                        key: const Key('register-policy-error'),
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: AppColors.danger,
                        ),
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

  Widget _inlineError(String message, {Key? key}) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: ShapeDecoration(
        color: AppColors.dangerTint,
        shape: RaqimRadii.squircle(RaqimRadii.r3),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RaqimIcon(
            RaqimIcons.warning,
            size: 20,
            color: AppColors.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccess() {
    final receipt = _receipt!;
    final email = _contactEmail.text.trim();
    final mosqueName = _mosqueName.text.trim();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 4),
            Text(
              'تم إرسال طلب التسجيل',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.h3,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              mosqueName.isEmpty
                  ? 'وصل طلبك إلى إدارة المنصة'
                  : 'وصل طلب «$mosqueName» إلى إدارة المنصة',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.bodyLg,
                color: AppColors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'تُراجع الطلبات يدويًا خلال يوم عمل واحد، وسنتواصل معك عبر الهاتف المؤكد قبل الاعتماد.',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            RaqimFadePop(
              key: ValueKey<String>(
                'register-status-${receipt.applicationId}',
              ),
              child: AppCard(
                color: AppColors.amberTint,
                borderColor: AppColors.amberTint,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Column(
                  children: [
                    Text(
                      'رقم الطلب',
                      style: RaqimType.styleOf(
                        RaqimType.label,
                        color: AppColors.rewardText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${receipt.applicationId}',
                      key: const Key('register-application-id'),
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: RaqimType.styleOf(
                        RaqimType.stat,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const RaqimIcon(
                          RaqimIcons.hourglass,
                          size: 18,
                          color: AppColors.rewardText,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'الحالة: ${receipt.statusLabelAr}',
                            key: const Key('register-application-status'),
                            style: RaqimType.styleOf(
                              RaqimType.buttonSm,
                              color: AppColors.rewardText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const _StepRow(
              iconName: RaqimIcons.clipboard,
              title: '1. مراجعة الطلب',
              subtitle: 'تتحقق إدارة المنصة من بيانات المسجد ومسؤول التواصل',
            ),
            const SizedBox(height: 6),
            const _StepRow(
              iconName: RaqimIcons.key,
              title: '2. الاعتماد وتوليد كود المسجد',
              subtitle: 'يُرسل كود المسجد واسم مستخدم المدير عبر الهاتف المؤكد',
            ),
            const SizedBox(height: 6),
            const _StepRow(
              iconName: RaqimIcons.mosque,
              title: '3. بدء الاستخدام',
              subtitle: 'تسجّل الدخول، تغيّر كلمة المرور، وتبدأ بدعوة المعلمين',
            ),
            const SizedBox(height: 12),
            _instruction(
              'عند الموافقة يصلك بريد على ${email.isEmpty ? 'بريدك المسجّل' : email} '
              'يتضمن رمز المسجد واسم مستخدم المدير.',
            ),
            _instruction('لا يمكن تسجيل الدخول إلى مسجدك قبل الموافقة على الطلب.'),
            const SizedBox(height: 12),
            AppButton(
              key: const Key('register-follow-status'),
              label: 'متابعة حالة الطلب',
              iconName: RaqimIcons.clipboard,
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
    );
  }

  Widget _instruction(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 9),
            child: Icon(Icons.circle, size: 6, color: AppColors.greenDeep),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cover for `a4-register`: deep-green backdrop handled by the scaffold;
/// title + one meta line (reserving the start character lane) and one
/// character per state (`clipboard` 100 bobbing slowly on the form,
/// `thumbs-up` 104 hopping once on success).
class _RegisterCover extends StatelessWidget {
  const _RegisterCover({required this.isSuccess});

  final bool isSuccess;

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
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RaqimCoverHello(
                    title: isSuccess
                        ? 'تم إرسال طلب تسجيل المسجد'
                        : 'أضف مسجدك إلى رقيم',
                    subtitle: isSuccess
                        ? 'احتفظ برقم الطلب لمتابعة حالته'
                        : 'نتواصل معك خلال يوم عمل',
                    endReserve: isSuccess ? 104 : 100,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isSuccess)
          const RaqimCoverCharacter(
            pose: RaqimPose.thumbsUp,
            width: 104,
            motion: RaqimCharacterMotion.none,
            hopOnAppear: true,
            semanticLabel: 'تم بنجاح',
          )
        else
          const RaqimCoverCharacter(
            pose: RaqimPose.clipboard,
            width: 100,
            left: 6,
            bottom: 8,
            motion: RaqimCharacterMotion.bob,
            slow: true,
            semanticLabel: 'شخصية رقيم',
          ),
      ],
    );
  }
}

/// Numbered post-review step (prototype `.r-optrow` with a soft icon tile).
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.iconName,
    required this.title,
    required this.subtitle,
  });

  final String iconName;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.soft,
              shape: RaqimRadii.squircle(RaqimRadii.r1),
            ),
            child: RaqimIcon(
              iconName,
              size: 18,
              color: AppColors.textSecondary,
            ),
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
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
