import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/info_banner.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/status_badge.dart';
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
    final bottomInset =
        MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: AppColors.surfacePage,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cover(),
          Expanded(
            child: Transform.translate(
              offset: const Offset(0, -24),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: const ShapeDecoration(
                  color: AppColors.surfacePage,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(36),
                    ),
                  ),
                ),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(18, 12, 18, 52 + bottomInset),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 36,
                              height: 5,
                              decoration: ShapeDecoration(
                                color: AppColors.line3,
                                shape: RaqimRadii.squircle(RaqimRadii.pill),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _buildForm(),
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            InfoBanner(
                              key: const Key('status-error'),
                              message: _error!,
                              iconName: RaqimIcons.error,
                              color: AppColors.danger,
                              dismissible: false,
                              margin: EdgeInsets.zero,
                            ),
                          ],
                          if (_result != null) ...[
                            const SizedBox(height: 14),
                            _buildResult(_result!),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cover() {
    final result = _result;
    final String subtitle;
    if (_querying) {
      subtitle = 'جارٍ التحقق من حالة طلبك...';
    } else if (result != null && result.isApproved) {
      subtitle = 'اكتملت مراجعة طلبك، وبيانات مسجدك جاهزة أدناه.';
    } else if (result != null && result.isRejected) {
      subtitle = 'راجع سبب الرفض أدناه، ويمكنك تصحيح البيانات وإعادة التقديم.';
    } else {
      subtitle =
          'أدخل رقم الطلب والبريد الإلكتروني الذي استخدمته عند التسجيل '
          'لمعرفة حالة الطلب.';
    }
    final RaqimPose pose;
    if (!_querying && result != null && result.isApproved) {
      pose = RaqimPose.thumbsUp;
    } else if (!_querying && result != null && result.isRejected) {
      pose = RaqimPose.sad;
    } else {
      pose = RaqimPose.readStand;
    }
    return ColoredBox(
      color: AppColors.teal,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'رجوع',
                        onPressed: _goBack,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.teal,
                          minimumSize: const Size(44, 44),
                          padding: EdgeInsets.zero,
                          shape: const RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.all(
                              Radius.circular(RaqimRadii.md),
                            ),
                          ),
                        ),
                        icon: const RaqimIcon(
                          RaqimIcons.arrowRight,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: Colors.white,
                          shape: RaqimRadii.squircle(RaqimRadii.pill),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(
                            'متابعة حالة الطلب',
                            style: RaqimType.styleOf(
                              RaqimType.buttonSm,
                              color: AppColors.teal,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.only(left: 96),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'حالة طلب تسجيل المسجد',
                          style: RaqimType.styleOf(
                            RaqimType.h2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
            Positioned(
              left: 18,
              bottom: 34,
              child: RaqimCharacter(pose: pose, size: 96),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: AppCard(
        padding: const EdgeInsets.all(16),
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
                prefixIcon: RaqimIcon(RaqimIcons.clipboard, size: 20),
                errorMaxLines: 2,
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
                prefixIcon: RaqimIcon(RaqimIcons.user, size: 20),
                errorMaxLines: 2,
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
              iconName: RaqimIcons.search,
              loading: _querying,
              onPressed: _querying ? null : _query,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(ApplicationStatus result) {
    final (
      Color accent,
      Color tileInk,
      String iconName,
      String badgeLabel,
      StatusBadgeTone badgeTone,
      String title,
    ) = switch (result.status) {
      'approved' => (
        AppColors.greenDeep,
        Colors.white,
        RaqimIcons.checkCircle,
        'معتمد',
        StatusBadgeTone.green,
        result.statusLabelAr,
      ),
      'rejected' => (
        AppColors.danger,
        Colors.white,
        RaqimIcons.close,
        'مرفوض',
        StatusBadgeTone.danger,
        'تم رفض طلب تسجيل المسجد',
      ),
      _ => (
        AppColors.amber,
        AppColors.textPrimary,
        RaqimIcons.hourglass,
        'معلّق',
        StatusBadgeTone.amber,
        result.statusLabelAr,
      ),
    };
    return AppCard(
      key: const Key('status-result'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StatusTile(color: accent, iconName: iconName, ink: tileInk),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      key: const Key('status-label'),
                      style: RaqimType.styleOf(
                        RaqimType.h3,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge(
                          label: badgeLabel,
                          color: accent,
                          tone: badgeTone,
                        ),
                        Text(
                          'رقم الطلب: ${result.applicationId}',
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (result.isPending) ...[
            const SizedBox(height: 14),
            const InfoBanner(
              message:
                  'طلبك بانتظار مراجعة إدارة المنصة. يمكنك العودة لاحقًا '
                  'والاستعلام بنفس رقم الطلب والبريد الإلكتروني.',
              iconName: RaqimIcons.hourglass,
              color: AppColors.amber,
              dismissible: false,
              margin: EdgeInsets.zero,
            ),
            const SizedBox(height: 10),
            Text(
              'لم تُنشأ بيانات الدخول بعد، ولا يمكن تسجيل الدخول حتى تتم الموافقة.',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
          ] else if (result.isApproved) ...[
            const SizedBox(height: 14),
            Text(
              'اكتملت مراجعة طلبك وأنشئ المسجد. يمكنك الآن تسجيل الدخول '
              'بحساب مدير المسجد.',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            _detailTile(
              label: 'رمز المسجد',
              value: result.mosqueCode ?? '—',
              valueKey: const Key('status-mosque-code'),
            ),
            const SizedBox(height: 8),
            _detailTile(
              label: 'اسم مستخدم المدير',
              value: result.adminUsername ?? '—',
              valueKey: const Key('status-admin-username'),
            ),
            const SizedBox(height: 14),
            AppButton(
              key: const Key('status-go-login'),
              label: 'الذهاب لتسجيل الدخول',
              iconName: RaqimIcons.arrowLeft,
              variant: AppButtonVariant.success,
              onPressed: () => _goLogin(result.adminUsername),
            ),
          ] else if (result.isRejected) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: ShapeDecoration(
                color: AppColors.dangerTint,
                shape: RaqimRadii.squircle(RaqimRadii.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const RaqimIcon(
                        RaqimIcons.warning,
                        size: 18,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'سبب الرفض',
                        style: RaqimType.styleOf(
                          RaqimType.label,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    result.rejectionReason?.trim().isNotEmpty == true
                        ? result.rejectionReason!
                        : 'لم يذكر فريق المنصة سببًا للرفض. تواصل معهم لمزيد من التفاصيل.',
                    key: const Key('status-rejection-reason'),
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.danger,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'يمكنك تصحيح البيانات وإرسال طلب تسجيل جديد.',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            AppButton(
              key: const Key('status-new-application'),
              label: 'تسجيل طلب جديد',
              iconName: RaqimIcons.plus,
              onPressed: _goRegister,
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailTile({
    required String label,
    required String value,
    Key? valueKey,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: ShapeDecoration(
        color: AppColors.greenTint,
        shape: RaqimRadii.squircle(RaqimRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: AppColors.greenDeep,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            key: valueKey,
            textDirection: TextDirection.ltr,
            style: RaqimType.styleOf(
              RaqimType.title,
              color: AppColors.greenDeep,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.color,
    required this.iconName,
    required this.ink,
  });

  final Color color;
  final String iconName;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: color,
        shape: RaqimRadii.squircle(RaqimRadii.md),
      ),
      child: RaqimIcon(iconName, size: 28, color: ink),
    );
  }
}
