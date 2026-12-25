import 'package:flutter/material.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/raqim_logo.dart';
import 'package:raqim/features/links/data/public_app_api.dart';
import 'package:url_launcher/url_launcher.dart';

const List<String> _arabicMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// Formats [date] as `31 ديسمبر 2026` (Western digits, Arabic month names).
String formatArabicDate(DateTime date) {
  final month = date.month >= 1 && date.month <= 12
      ? _arabicMonths[date.month - 1]
      : '';
  return '${date.day} $month ${date.year}'.trim();
}

enum _LinkPhase { loading, success, notFound, expired, error }

class DeepLinkScreen extends StatefulWidget {
  const DeepLinkScreen({
    super.key,
    required this.token,
    this.repository,
    this.launcher,
  });

  final String token;

  /// Injected in tests; defaults to the public (unauthenticated) API.
  final PublicAppRepository? repository;

  /// Injected in tests; defaults to `url_launcher`.
  final Future<bool> Function(Uri uri)? launcher;

  String get maskedToken {
    final value = token.trim();
    if (value.length <= 8) return '•' * value.length;
    return '${value.substring(0, 4)}••••${value.substring(value.length - 4)}';
  }

  @override
  State<DeepLinkScreen> createState() => _DeepLinkScreenState();
}

class _DeepLinkScreenState extends State<DeepLinkScreen> {
  static final RegExp _tokenPattern = RegExp(r'^[A-Za-z0-9]+$');

  late final PublicAppRepository _repository =
      widget.repository ?? PublicAppApiRepository();

  _LinkPhase _phase = _LinkPhase.loading;
  PublicLinkSummary? _summary;
  PublicAppLinks _app = const PublicAppLinks();
  String? _opening;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final token = widget.token.trim();
    if (!_tokenPattern.hasMatch(token)) {
      setState(() => _phase = _LinkPhase.notFound);
      return;
    }

    try {
      final summary = await _repository.fetchLinkSummary(token);
      if (!mounted) return;
      if (summary.isExpiredAt(DateTime.now())) {
        setState(() => _phase = _LinkPhase.expired);
        return;
      }

      var app = summary.app;
      if (!app.hasAnyUrl) {
        // The link payload had no download URLs (backend env unset when the
        // link was created); fall back to the session-cached public app info.
        try {
          final info = await _repository.fetchAppInfo();
          app = info.links;
        } catch (_) {
          // Keep the disabled buttons and their Arabic notice.
        }
      }
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _app = app;
        _phase = _LinkPhase.success;
      });
    } on PublicLinkNotFoundException {
      if (mounted) setState(() => _phase = _LinkPhase.notFound);
    } on PublicLinkExpiredException {
      if (mounted) setState(() => _phase = _LinkPhase.expired);
    } catch (_) {
      if (mounted) setState(() => _phase = _LinkPhase.error);
    }
  }

  void _retry() {
    setState(() {
      _phase = _LinkPhase.loading;
      _summary = null;
    });
    _load();
  }

  Future<void> _openUrl(
    String? raw, {
    required String slot,
    required String missingMessage,
  }) async {
    if (_opening != null) return;
    final uri = _parseWebUri(raw);
    if (uri == null) {
      _snack(missingMessage);
      return;
    }

    setState(() => _opening = slot);
    bool opened;
    try {
      opened = await (widget.launcher ?? _launchExternal)(uri);
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    setState(() => _opening = null);
    if (!opened) _snack('تعذر فتح الرابط. حاول مرة أخرى.');
  }

  static Future<bool> _launchExternal(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  static Uri? _parseWebUri(String? raw) {
    if (raw == null) return null;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
    return uri;
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: RaqimLogo(size: 80)),
                    const SizedBox(height: 18),
                    switch (_phase) {
                      _LinkPhase.loading => _buildLoading(tokens),
                      _LinkPhase.success => _buildSuccess(tokens),
                      _LinkPhase.notFound => _buildMessage(
                        tokens,
                        key: const ValueKey('deep-link-not-found'),
                        icon: Icons.link_off,
                        title: 'الرابط غير موجود',
                        body:
                            'هذا الرابط غير صالح أو تم حذفه. تأكد من الرابط المرسل إليك أو اطلبه من إدارة المسجد.',
                      ),
                      _LinkPhase.expired => _buildMessage(
                        tokens,
                        key: const ValueKey('deep-link-expired'),
                        icon: Icons.timer_off_outlined,
                        title: 'انتهت صلاحية الرابط',
                        body:
                            'لم يعد هذا الرابط صالحًا للعرض. اطلب من إدارة المسجد رابطًا جديدًا.',
                      ),
                      _LinkPhase.error => _buildMessage(
                        tokens,
                        key: const ValueKey('deep-link-error'),
                        icon: Icons.cloud_off_outlined,
                        title: 'تعذر تحميل الملخص',
                        body:
                            'تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.',
                        onRetry: _retry,
                      ),
                    },
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoading(AppTokens tokens) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      key: const ValueKey('deep-link-loading'),
      label: 'جارٍ تحميل الملخص',
      liveRegion: true,
      child: Column(
        children: [
          const SizedBox(height: 8),
          SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: tokens.brand,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'جارٍ تحميل الملخص…',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: tokens.textSecondary,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccess(AppTokens tokens) {
    final textTheme = Theme.of(context).textTheme;
    final summary = _summary;
    if (summary == null) return const SizedBox.shrink();

    final mosqueName = summary.mosqueName;
    final courseName = summary.courseName;
    final expiresAt = summary.expiresAt;
    final students = summary.students;
    final apkAvailable = _parseWebUri(_app.apkUrl) != null;
    final pageAvailable = _parseWebUri(_app.downloadPageUrl) != null;

    return Column(
      key: const ValueKey('deep-link-success'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          mosqueName ?? 'ملخصك في رقيم',
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'ملخص مجموعة مشترك عبر رابط رقيم.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: tokens.textSecondary,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 20),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          color: tokens.surfaceSubtle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (mosqueName != null) ...[
                _InfoRow(
                  icon: Icons.mosque_outlined,
                  label: 'المسجد',
                  value: mosqueName,
                ),
                const SizedBox(height: 12),
              ],
              if (courseName != null) ...[
                _InfoRow(
                  icon: Icons.menu_book_outlined,
                  label: 'الدورة',
                  value: courseName,
                ),
                const SizedBox(height: 12),
              ],
              if (expiresAt != null) ...[
                _InfoRow(
                  key: const ValueKey('deep-link-expiry'),
                  icon: Icons.event_outlined,
                  label: 'تاريخ الانتهاء',
                  value: formatArabicDate(expiresAt.toLocal()),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Icon(
                    Icons.groups_outlined,
                    size: 18,
                    color: tokens.brandText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'الطلاب (${students.length})',
                      style: textTheme.labelLarge?.copyWith(
                        color: tokens.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (students.isEmpty)
                Text(
                  'لا توجد أسماء طلاب في هذا الرابط.',
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                  ),
                )
              else
                for (var i = 0; i < students.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == students.length - 1 ? 0 : 6,
                    ),
                    child: Row(
                      key: ValueKey('deep-link-student-$i'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 17,
                          color: tokens.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            students[i],
                            style: textTheme.bodyMedium?.copyWith(
                              color: tokens.textPrimary,
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.link,
                    size: 16,
                    color: tokens.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        widget.maskedToken,
                        textAlign: TextAlign.start,
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.textMuted,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppButton(
          key: const ValueKey('deep-link-apk-button'),
          label: 'تحميل التطبيق (APK)',
          icon: Icons.download_rounded,
          loading: _opening == 'apk',
          onPressed: apkAvailable
              ? () => _openUrl(
                  _app.apkUrl,
                  slot: 'apk',
                  missingMessage: 'رابط تحميل التطبيق (APK) غير متوفر حاليًا.',
                )
              : null,
        ),
        if (!apkAvailable) ...[
          const SizedBox(height: 6),
          Text(
            'رابط تحميل التطبيق (APK) غير متوفر حاليًا. اطلب الرابط من إدارة المسجد.',
            key: const ValueKey('deep-link-apk-missing'),
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: tokens.dangerText,
              height: 1.5,
            ),
          ),
        ],
        const SizedBox(height: 10),
        AppButton(
          key: const ValueKey('deep-link-download-page-button'),
          label: 'صفحة التحميل',
          icon: Icons.language,
          variant: AppButtonVariant.secondary,
          loading: _opening == 'page',
          onPressed: pageAvailable
              ? () => _openUrl(
                  _app.downloadPageUrl,
                  slot: 'page',
                  missingMessage: 'رابط صفحة التحميل غير متوفر حاليًا.',
                )
              : null,
        ),
        if (!pageAvailable) ...[
          const SizedBox(height: 6),
          Text(
            'رابط صفحة التحميل غير متوفر حاليًا. اطلب الرابط من إدارة المسجد.',
            key: const ValueKey('deep-link-page-missing'),
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: tokens.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMessage(
    AppTokens tokens, {
    required Key key,
    required IconData icon,
    required String title,
    required String body,
    VoidCallback? onRetry,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      key: key,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: tokens.brandTint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: tokens.brandText),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: tokens.textSecondary,
              height: 1.6,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 20),
            AppButton(
              key: const ValueKey('deep-link-retry'),
              label: 'إعادة المحاولة',
              icon: Icons.refresh,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: tokens.brandText),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.labelMedium?.copyWith(
                  color: tokens.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: textTheme.bodyMedium?.copyWith(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
