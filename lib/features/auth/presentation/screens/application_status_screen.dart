import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/info_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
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

/// F2 — public «متابعة حالة الطلب» screen (`/application-status`), prototype
/// `a5-status`: deep cover (228, back button, no dock), the query form in the
/// sheet and the pending / approved / rejected result cards under it.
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
    final result = _result;
    return RaqimCoverScaffold(
      coverHeight: 228,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      onBack: _goBack,
      title: 'متابعة حالة الطلب',
      cover: const _StatusCover(),
      slivers: <Widget>[
        SliverToBoxAdapter(child: _buildForm()),
        if (_querying)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: AppLoadingView(compact: true)),
            ),
          ),
        if (_error != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: InfoBanner(
                key: const Key('status-error'),
                message: _error!,
                iconName: RaqimIcons.error,
                color: AppColors.danger,
                dismissible: false,
                margin: EdgeInsets.zero,
              ),
            ),
          ),
        if (result != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _PopIn(
                key: ValueKey<String>('status-pop-${result.status}'),
                child: _buildResult(result),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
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
          const SizedBox(height: 14),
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
              hintText: 'name@example.com',
              prefixIcon: RaqimIcon(RaqimIcons.send, size: 20),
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
          const SizedBox(height: 12),
          AppButton(
            key: const Key('status-submit'),
            label: 'استعلام',
            iconName: RaqimIcons.search,
            loading: _querying,
            onPressed: _querying ? null : _query,
          ),
        ],
      ),
    );
  }

  Widget _buildResult(ApplicationStatus result) {
    if (result.isApproved) return _approvedResult(result);
    if (result.isRejected) return _rejectedResult(result);
    return _pendingResult(result);
  }

  Widget _pendingResult(ApplicationStatus result) {
    return Column(
      key: const Key('status-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResultCard(
          color: AppColors.amberTint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ResultHeader(
                tile: const _ResultTile(
                  color: AppColors.amberTint,
                  iconColor: AppColors.rewardText,
                  iconName: RaqimIcons.hourglass,
                ),
                // «طلبك قيد المراجعة»: the keyed status text stays the model's
                // status label, the greeting wraps with it.
                title: Wrap(
                  spacing: 4,
                  children: [
                    Text('طلبك', style: _ResultText.title),
                    Text(
                      'قيد المراجعة',
                      key: const Key('status-label'),
                      style: _ResultText.title,
                    ),
                  ],
                ),
                subtitle: Text(
                  'يُراجع يدويًا خلال يوم عمل',
                  style: _ResultText.meta,
                ),
                badge: const StatusBadge(
                  label: 'معلّق',
                  color: AppColors.amber,
                  tone: StatusBadgeTone.amber,
                  iconName: RaqimIcons.hourglass,
                ),
              ),
              _MetaRow(
                iconName: RaqimIcons.clipboard,
                text: 'رقم الطلب: ${result.applicationId}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const _StatusBanner(
          iconName: RaqimIcons.info,
          title: 'لا يمكن تسجيل الدخول قبل الاعتماد',
          message:
              'طلبك بانتظار مراجعة إدارة المنصة. ستصلك بيانات الدخول عبر '
              'الهاتف المؤكد بعد موافقة إدارة المنصة.',
        ),
        const SizedBox(height: 12),
        AppButton(
          key: const Key('status-go-welcome'),
          label: 'العودة إلى الترحيب',
          iconName: RaqimIcons.arrowRight,
          variant: AppButtonVariant.secondary,
          onPressed: _goWelcome,
        ),
      ],
    );
  }

  Widget _approvedResult(ApplicationStatus result) {
    return Column(
      key: const Key('status-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResultCard(
          color: AppColors.greenTint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ResultHeader(
                tile: const _ResultTile(
                  color: AppColors.brand,
                  iconColor: Colors.white,
                  iconName: RaqimIcons.checkCircle,
                ),
                title: Text('تم اعتماد مسجدك', style: _ResultText.title),
                subtitle: Text(
                  'أهلًا بك في رقيم — بيانات الدخول جاهزة',
                  style: _ResultText.meta,
                ),
                badge: const StatusBadge(
                  label: 'تمت الموافقة',
                  color: AppColors.brand,
                  tone: StatusBadgeTone.green,
                  iconName: RaqimIcons.checkCircle,
                ),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _KvTile(
                        label: 'رمز المسجد',
                        value: result.mosqueCode ?? '—',
                        valueKey: const Key('status-mosque-code'),
                        valueStyle: _ResultText.code,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KvTile(
                        label: 'اسم مستخدم المدير',
                        value: result.adminUsername ?? '—',
                        valueKey: const Key('status-admin-username'),
                        valueStyle: _ResultText.username,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: RaqimIcon(
                      RaqimIcons.whatsapp,
                      size: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'أُرسلت بيانات الدخول إلى هاتف المسؤول المؤكد. غيّر '
                      'كلمة المرور بعد أول دخول.',
                      style: _ResultText.meta,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppButton(
          key: const Key('status-go-login'),
          label: 'الذهاب إلى تسجيل الدخول',
          iconName: RaqimIcons.arrowLeft,
          variant: AppButtonVariant.success,
          onPressed: () => _goLogin(result.adminUsername),
        ),
      ],
    );
  }

  Widget _rejectedResult(ApplicationStatus result) {
    final reason = result.rejectionReason?.trim();
    return Column(
      key: const Key('status-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResultCard(
          color: AppColors.dangerTint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ResultHeader(
                tile: const _ResultTile(
                  color: AppColors.dangerTint,
                  iconColor: AppColors.danger,
                  iconName: RaqimIcons.close,
                ),
                title: Text(
                  'تم رفض طلب تسجيل المسجد',
                  key: const Key('status-label'),
                  style: _ResultText.title,
                ),
                badge: const StatusBadge(
                  label: 'مرفوض',
                  color: AppColors.danger,
                  tone: StatusBadgeTone.danger,
                  iconName: RaqimIcons.close,
                ),
              ),
              const SizedBox(height: 12),
              _ResultCard(
                color: AppColors.paper,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('سبب الرفض', style: _ResultText.meta),
                    const SizedBox(height: 2),
                    Text(
                      reason != null && reason.isNotEmpty
                          ? reason
                          : 'لم يذكر فريق المنصة سببًا للرفض. تواصل معهم لمزيد من التفاصيل.',
                      key: const Key('status-rejection-reason'),
                      style: _ResultText.reason,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppButton(
          key: const Key('status-new-application'),
          label: 'تسجيل طلب جديد',
          iconName: RaqimIcons.plus,
          onPressed: _goRegister,
        ),
      ],
    );
  }
}

/// Cover content for `a5-status`: search badge, heading and subtitle (the
/// prototype cover has no character).
class _StatusCover extends StatelessWidget {
  const _StatusCover();

  @override
  Widget build(BuildContext context) {
    // Scroll guard: at 320 px / textScale 1.3 the copy is taller than the
    // 228 px cover; the prototype cover clips, this never throws.
    return const SingleChildScrollView(
      physics: NeverScrollableScrollPhysics(),
      child: RaqimCoverBody(
        children: [
          RaqimCoverBadge(iconName: RaqimIcons.search, label: 'استعلام سريع'),
          SizedBox(height: 8),
          RaqimCoverTitle(text: 'أين وصل طلب مسجدك؟', large: true, maxLines: 2),
          RaqimCoverSub(
            text: 'أدخل رقم الطلب والبريد الإلكتروني المسجّلين',
            maxLines: 3,
          ),
        ],
      ),
    );
  }
}

/// Result typography (`RaqimType` tokens only).
abstract final class _ResultText {
  static final TextStyle title = RaqimType.styleOf(
    RaqimType.bodyLg,
    color: AppColors.textPrimary,
  ).copyWith(fontWeight: FontWeight.w800);

  static final TextStyle meta = RaqimType.styleOf(
    RaqimType.caption,
    color: AppColors.textMuted,
  ).copyWith(fontWeight: FontWeight.w600);

  static final TextStyle reason = RaqimType.styleOf(
    RaqimType.bodySm,
    color: AppColors.textPrimary,
  ).copyWith(fontWeight: FontWeight.w800);

  static final TextStyle kvLabel = RaqimType.styleOf(
    RaqimType.micro,
    color: AppColors.textMuted,
  );

  static final TextStyle code = RaqimType.styleOf(
    RaqimType.h3,
    color: AppColors.greenDeep,
  );

  static final TextStyle username = RaqimType.styleOf(
    RaqimType.title,
    color: AppColors.teal,
  );
}

/// Prototype `.pa-card` (radius 33.6, padding 13/13/14).
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      decoration: ShapeDecoration(
        color: color,
        shape: RaqimRadii.squircle(33.6),
      ),
      child: child,
    );
  }
}

/// Result card header (`.pa-row`): 44 px tile + title/subtitle + status pill.
/// On narrow cards (or large text scales) the pill drops below the title so
/// the row never overflows at 320 px / 1.3.
class _ResultHeader extends StatelessWidget {
  const _ResultHeader({
    required this.tile,
    required this.title,
    required this.badge,
    this.subtitle,
  });

  final Widget tile;
  final Widget title;
  final Widget? subtitle;
  final Widget badge;

  @override
  Widget build(BuildContext context) {
    final scaledLabel = MediaQuery.textScalerOf(context).scale(12);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        if (subtitle != null) ...[const SizedBox(height: 1), subtitle!],
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 280 || scaledLabel > 13.5;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  tile,
                  const SizedBox(width: 8),
                  Expanded(child: text),
                ],
              ),
              const SizedBox(height: 8),
              badge,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            tile,
            const SizedBox(width: 8),
            Expanded(child: text),
            const SizedBox(width: 8),
            badge,
          ],
        );
      },
    );
  }
}

/// Prototype 44 px result tile (`.r-tile`, radius 28) with a 22 px icon.
class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.color,
    required this.iconColor,
    required this.iconName,
  });

  final Color color;
  final Color iconColor;
  final String iconName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: color,
        shape: RaqimRadii.squircle(28),
      ),
      child: RaqimIcon(iconName, size: 22, color: iconColor),
    );
  }
}

/// Prototype `.meta-row`: 32 px soft icon box + bold value.
class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.iconName, required this.text});

  final String iconName;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.soft,
              shape: RaqimRadii.squircle(12),
            ),
            child: RaqimIcon(iconName, size: 16, color: AppColors.teal),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prototype `.kv` tile: paper fill, 1.5 hairline border, radius 22.4, small
/// muted label above an LTR value.
class _KvTile extends StatelessWidget {
  const _KvTile({
    required this.label,
    required this.value,
    required this.valueStyle,
    this.valueKey,
  });

  final String label;
  final String value;
  final TextStyle valueStyle;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shape: RaqimRadii.squircle(
          22.4,
          side: const BorderSide(
            color: AppColors.borderStructural,
            width: 1.5,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: _ResultText.kvLabel),
          const SizedBox(height: 1),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                key: valueKey,
                textDirection: TextDirection.ltr,
                maxLines: 1,
                style: valueStyle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prototype `.r-banner` (tinted teal): 34 px white icon box + bold title and
/// ink2 message.
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.iconName,
    required this.title,
    required this.message,
  });

  final String iconName;
  final String title;
  final String message;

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
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.paper,
              shape: RaqimRadii.squircle(16.8),
            ),
            child: RaqimIcon(iconName, size: 18, color: AppColors.teal),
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
                  message,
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

/// Prototype `fade-pop`: 450 ms spring from opacity 0 + scale .9 + 8 px down.
/// Skipped under reduced motion.
class _PopIn extends StatelessWidget {
  const _PopIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (RaqimMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: RaqimMotion.spring,
      child: child,
      builder: (context, t, child) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - t)),
            child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
          ),
        );
      },
    );
  }
}
