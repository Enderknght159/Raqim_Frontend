import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../data/mosque_application_repository.dart';
import '../../domain/auth_failures.dart';
import '../../domain/models/mosque_application.dart';

/// Navigation payload from the registration success screen (or welcome).
class ApplicationStatusQuery {
  const ApplicationStatusQuery({
    required this.applicationId,
    required this.email,
  });

  final int applicationId;
  final String email;
}

/// F2 — public «متابعة حالة الطلب» screen (`/application-status`).
class ApplicationStatusScreen extends StatefulWidget {
  const ApplicationStatusScreen({
    super.key,
    this.initialApplicationId,
    this.initialEmail,
    this.repository,
  });

  final int? initialApplicationId;
  final String? initialEmail;

  /// Injectable for tests; defaults to the shared Dio client.
  final MosqueApplicationRepository? repository;

  @override
  State<ApplicationStatusScreen> createState() =>
      _ApplicationStatusScreenState();
}

class _ApplicationStatusScreenState extends State<ApplicationStatusScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _idController = TextEditingController(
    text: widget.initialApplicationId == null
        ? ''
        : '${widget.initialApplicationId}',
  );
  late final _emailController = TextEditingController(
    text: widget.initialEmail ?? '',
  );

  MosqueApplicationRepository? _repo;
  MosqueApplicationRepository get _repository =>
      _repo ??= widget.repository ?? MosqueApplicationRepository(ApiClient.instance.dio);

  bool _querying = false;
  String? _error;
  ApplicationStatus? _result;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    final hasId = widget.initialApplicationId != null;
    final hasEmail = (widget.initialEmail ?? '').trim().isNotEmpty;
    if (hasId && hasEmail) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _query();
      });
    }
  }

  @override
  void dispose() {
    _idController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _query() async {
    if (_querying) return;
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;
    FocusScope.of(context).unfocus();
    final applicationId = int.parse(_idController.text.trim());
    final email = _emailController.text.trim();
    setState(() {
      _querying = true;
      _error = null;
    });
    try {
      final result = await _repository.status(
        applicationId: applicationId,
        email: email,
      );
      if (!mounted) return;
      setState(() {
        _querying = false;
        _result = result;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _querying = false;
        _result = null;
        _error = applicationStatusErrorMessage(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _querying = false;
        _result = null;
        _error = 'تعذر جلب حالة الطلب، حاول مرة أخرى.';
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

  void _goLogin(String? adminUsername) {
    try {
      if (adminUsername != null && adminUsername.trim().isNotEmpty) {
        context.push(
          '/login?username=${Uri.encodeComponent(adminUsername.trim())}',
        );
      } else {
        context.go('/login');
      }
    } catch (_) {
      // Standalone widget tests may mount this screen without a GoRouter.
    }
  }

  void _goRegister() {
    try {
      context.push('/register-mosque');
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
        title: const Text('متابعة حالة الطلب'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'متابعة حالة طلب تسجيل المسجد',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: tokens.info,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'أدخل رقم الطلب والبريد الإلكتروني الذي استخدمته عند التسجيل '
                    'لمعرفة حالة الطلب.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: tokens.textMuted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Form(
                    key: _formKey,
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            key: const Key('status-applicationId'),
                            controller: _idController,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.right,
                            decoration: const InputDecoration(
                              labelText: 'رقم الطلب',
                              hintText: '12',
                              prefixIcon: Icon(Icons.tag),
                            ),
                            validator: (v) {
                              final value = v?.trim() ?? '';
                              if (value.isEmpty) return 'أدخل رقم الطلب';
                              final id = int.tryParse(value);
                              if (id == null || id <= 0) {
                                return 'رقم الطلب يجب أن يكون رقمًا صحيحًا';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('status-email'),
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.go,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.right,
                            onFieldSubmitted: (_) => _query(),
                            decoration: const InputDecoration(
                              labelText: 'البريد الإلكتروني',
                              hintText: 'owner@example.com',
                              prefixIcon: Icon(Icons.mail_outline),
                            ),
                            validator: (v) {
                              final value = v?.trim() ?? '';
                              if (value.isEmpty) {
                                return 'أدخل البريد الإلكتروني';
                              }
                              return _emailPattern.hasMatch(value)
                                  ? null
                                  : 'أدخل بريدًا إلكترونيًا صحيحًا';
                            },
                          ),
                          const SizedBox(height: 16),
                          AppButton(
                            key: const Key('status-submit'),
                            label: 'استعلام عن الحالة',
                            icon: Icons.search,
                            loading: _querying,
                            onPressed: _querying ? null : _query,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    _errorBanner(tokens, _error!),
                  ],
                  if (_result != null) ...[
                    const SizedBox(height: 14),
                    _resultCard(tokens, _result!),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorBanner(AppTokens tokens, String message) {
    return Container(
      key: const Key('status-error'),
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
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.dangerText,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(AppTokens tokens, ApplicationStatus result) {
    final (accent, tint, icon) = switch (result.status) {
      'approved' => (
        tokens.rewardText,
        tokens.reward.withValues(alpha: 0.12),
        Icons.verified_outlined,
      ),
      'rejected' => (tokens.dangerText, tokens.danger.withValues(alpha: 0.1), Icons.cancel_outlined),
      _ => (tokens.brandText, tokens.brandTint, Icons.hourglass_top_outlined),
    };
    return AppCard(
      key: const Key('status-result'),
      borderColor: accent.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                child: Icon(icon, color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.statusLabelAr,
                      key: const Key('status-label'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'رقم الطلب: ${result.applicationId}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (result.isPending) ...[
            Text(
              'طلبك بانتظار مراجعة إدارة المنصة. يمكنك العودة لاحقًا والاستعلام '
              'بنفس رقم الطلب والبريد الإلكتروني.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'لم تُنشأ بيانات الدخول بعد، ولا يمكن تسجيل الدخول حتى تتم الموافقة.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textMuted,
                height: 1.5,
              ),
            ),
          ] else if (result.isApproved) ...[
            Text(
              'تمت الموافقة على طلبك وإنشاء المسجد. يمكنك الآن تسجيل الدخول '
              'بحساب مدير المسجد.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            _detailRow(
              tokens,
              label: 'رمز المسجد',
              value: result.mosqueCode ?? '—',
              valueKey: const Key('status-mosque-code'),
            ),
            const SizedBox(height: 8),
            _detailRow(
              tokens,
              label: 'اسم مستخدم المدير',
              value: result.adminUsername ?? '—',
              valueKey: const Key('status-admin-username'),
            ),
            const SizedBox(height: 16),
            AppButton(
              key: const Key('status-go-login'),
              label: 'الذهاب لتسجيل الدخول',
              icon: Icons.login,
              onPressed: () => _goLogin(result.adminUsername),
            ),
          ] else if (result.isRejected) ...[
            Text(
              'تم رفض طلب تسجيل المسجد.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.surfaceSubtle,
                borderRadius: BorderRadius.circular(tokens.radiusSmall),
                border: Border.all(color: tokens.borderStructural),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'سبب الرفض',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: tokens.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    result.rejectionReason?.trim().isNotEmpty == true
                        ? result.rejectionReason!
                        : 'لم يذكر فريق المنصة سببًا للرفض. تواصل معهم لمزيد من التفاصيل.',
                    key: const Key('status-rejection-reason'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: tokens.textPrimary,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'يمكنك تصحيح البيانات وإرسال طلب تسجيل جديد.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textMuted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            AppButton(
              key: const Key('status-new-application'),
              label: 'تسجيل طلب جديد',
              icon: Icons.add_business_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: _goRegister,
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(
    AppTokens tokens, {
    required String label,
    required String value,
    Key? valueKey,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            key: valueKey,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: tokens.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
