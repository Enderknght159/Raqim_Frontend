import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/features/whatsapp/data/credentials_api.dart';
import 'package:raqim/features/whatsapp/data/credentials_message_builder.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_colors.dart';

typedef CredentialsSend = void Function(List<WhatsAppRecipient> recipients);

/// Opens the credentials preview sheet for [studentIds].
///
/// [onSend] replaces the default navigation to `/admin/whatsapp-queue`
/// (used by tests and embedding callers).
Future<void> showCredentialsSendSheet(
  BuildContext context, {
  required List<int> studentIds,
  String mosqueName = '',
  CredentialsRepository? repository,
  PublicAppInfoFetcher? fetchAppInfo,
  CredentialsSend? onSend,
}) {
  final hostContext = context;
  final repo = repository ?? CredentialsApiRepository();
  return showAppSheet<void>(
    context: context,
    maxWidth: 640,
    builder: (sheetContext) => CredentialsSendSheet(
      studentIds: studentIds,
      mosqueName: mosqueName,
      repository: repo,
      fetchAppInfo: fetchAppInfo,
      onSend: (recipients) {
        Navigator.of(sheetContext).pop();
        if (onSend != null) {
          onSend(recipients);
          return;
        }
        if (!hostContext.mounted) return;
        GoRouter.of(hostContext).push(
          '/admin/whatsapp-queue',
          extra: recipients,
        );
      },
    ),
  );
}

class CredentialsSendSheet extends StatefulWidget {
  const CredentialsSendSheet({
    super.key,
    required this.studentIds,
    this.mosqueName = '',
    this.repository,
    this.fetchAppInfo,
    this.onSend,
  });

  final List<int> studentIds;
  final String mosqueName;
  final CredentialsRepository? repository;
  final PublicAppInfoFetcher? fetchAppInfo;
  final CredentialsSend? onSend;

  @override
  State<CredentialsSendSheet> createState() => _CredentialsSendSheetState();
}

class _CredentialsSendSheetState extends State<CredentialsSendSheet> {
  late final CredentialsRepository _repo =
      widget.repository ?? CredentialsApiRepository();

  CredentialsPreview? _preview;
  String _appLink = CredentialsMessageBuilder.appLinkFallback;
  bool _loading = true;
  Object? _error;
  int? _resettingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ids = List<int>.of(widget.studentIds);
    final linkFuture = CredentialsMessageBuilder.resolveAppLink(
      widget.fetchAppInfo,
    );
    try {
      final preview = await _repo.preview(ids);
      final link = await linkFuture;
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _appLink = link;
        _loading = false;
      });
    } catch (error) {
      await linkFuture;
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _reset(CredentialStudent student) async {
    if (_resettingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إعادة تعيين كلمة المرور'),
        content: const Text(
          'سيتم إعادة كلمة المرور إلى الرقم الافتراضي وإرسالها، '
          'وسيتم إنهاء جلسات الطلاب الحالية. هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            key: const Key('credentials-reset-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('إعادة التعيين'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _resettingId = student.studentId);
    try {
      await _repo.reset([student.studentId]);
      final preview = await _repo.preview(List<int>.of(widget.studentIds));
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _resettingId = null;
      });
      _snack('تمت إعادة تعيين كلمة المرور');
    } catch (error) {
      if (!mounted) return;
      setState(() => _resettingId = null);
      _snack(credentialsErrorMessage(error));
    }
  }

  void _send() {
    final preview = _preview;
    if (preview == null) return;
    if (CredentialsMessageBuilder.blockReason(preview) != null) return;
    final recipients = CredentialsMessageBuilder.buildRecipients(
      preview: preview,
      mosqueName: widget.mosqueName,
      appLink: _appLink,
    );
    if (recipients.isEmpty) return;
    widget.onSend?.call(recipients);
  }

  void _snack(String message) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final preview = _preview;
    final blockReason = preview == null
        ? null
        : CredentialsMessageBuilder.blockReason(preview);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, tokens),
            const SizedBox(height: 10),
            Flexible(child: _body(context, tokens)),
            if (!_loading &&
                _error == null &&
                preview != null &&
                preview.hasRecipients) ...[
              const SizedBox(height: 12),
              if (blockReason != null) ...[
                Container(
                  key: const Key('credentials-blocked'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(tokens.radiusSmall),
                    border: Border.all(
                      color: tokens.danger.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: tokens.dangerText,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          blockReason,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: tokens.dangerText,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              AppButton(
                key: const Key('credentials-send'),
                label:
                    'إرسال عبر واتساب (${preview.groups.length})',
                icon: Icons.chat_bubble_outline,
                onPressed: blockReason == null ? _send : null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, AppTokens tokens) {
    final mosque = widget.mosqueName.trim();
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: WhatsAppColors.tint,
            borderRadius: BorderRadius.circular(tokens.radiusSmall),
            border: Border.all(color: WhatsAppColors.border),
          ),
          child: const Icon(
            Icons.key_outlined,
            size: 20,
            color: WhatsAppColors.dark,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                CredentialStrings.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (mosque.isNotEmpty)
                Text(
                  mosque,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
            ],
          ),
        ),
        IconButton(
          key: const Key('credentials-close'),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close, size: 20),
          tooltip: 'إغلاق',
        ),
      ],
    );
  }

  Widget _body(BuildContext context, AppTokens tokens) {
    if (_loading) {
      return const Padding(
        key: Key('credentials-loading'),
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final error = _error;
    if (error != null) {
      return Padding(
        key: const Key('credentials-error'),
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 32, color: tokens.dangerText),
            const SizedBox(height: 8),
            Text(
              credentialsErrorMessage(error),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            AppButton(
              key: const Key('credentials-retry'),
              label: 'إعادة المحاولة',
              icon: Icons.refresh,
              expand: false,
              onPressed: _load,
            ),
          ],
        ),
      );
    }
    final preview = _preview;
    if (preview == null || preview.isEmpty) {
      return Padding(
        key: const Key('credentials-empty'),
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_off_outlined,
              size: 32,
              color: tokens.textMuted,
            ),
            const SizedBox(height: 8),
            Text(
              CredentialsMessageBuilder.noRecipientsNotice,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      key: const Key('credentials-content'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'ستُرسل رسالة واحدة لكل رقم ولي أمر تضم جميع أبنائه.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.link, size: 14, color: tokens.info),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _appLink,
                  key: const Key('credentials-app-link'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: _appLink.startsWith('http')
                      ? TextDirection.ltr
                      : null,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.info),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final group in preview.groups) ...[
            _groupCard(context, tokens, group),
            const SizedBox(height: 8),
          ],
          if (preview.excluded.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'مستبعدون (${preview.excluded.length})',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            for (final excluded in preview.excluded)
              _excludedRow(context, tokens, excluded),
          ],
        ],
      ),
    );
  }

  Widget _groupCard(
    BuildContext context,
    AppTokens tokens,
    CredentialGroup group,
  ) {
    return AppCard(
      key: ValueKey('credentials-group-${group.phoneE164}'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.phone_iphone,
                size: 18,
                color: WhatsAppColors.dark,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  group.displayPhone,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${group.students.length} أبناء',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              ),
            ],
          ),
          for (final student in group.students) ...[
            Divider(height: 14, color: tokens.borderStructural),
            _studentRow(context, tokens, student),
          ],
        ],
      ),
    );
  }

  Widget _studentRow(
    BuildContext context,
    AppTokens tokens,
    CredentialStudent student,
  ) {
    final password = student.visiblePassword;
    return Column(
      key: ValueKey('credentials-student-${student.studentId}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.person_outline, size: 16, color: tokens.textSecondary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                student.name.trim().isEmpty ? '—' : student.name.trim(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'اسم المستخدم: ${student.username.trim().isEmpty ? '—' : student.username.trim()}',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
        ),
        if (student.hasDefaultPassword) ...[
          const SizedBox(height: 2),
          Text(
            'كلمة المرور: ${password ?? '—'}',
            key: ValueKey('credentials-password-${student.studentId}'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: tokens.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ] else ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                key: ValueKey('credentials-changed-${student.studentId}'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: tokens.danger.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(tokens.radiusSmall),
                  border: Border.all(
                    color: tokens.danger.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  'كلمة المرور مغيّرة',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.dangerText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AppButton(
                key: ValueKey('credentials-reset-${student.studentId}'),
                label: 'إعادة تعيين وإرسال',
                icon: Icons.lock_reset,
                variant: AppButtonVariant.secondary,
                expand: false,
                loading: _resettingId == student.studentId,
                onPressed: _resettingId == null
                    ? () => _reset(student)
                    : null,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _excludedRow(
    BuildContext context,
    AppTokens tokens,
    CredentialExcluded excluded,
  ) {
    return Padding(
      key: ValueKey('credentials-excluded-${excluded.studentId}'),
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.person_off_outlined, size: 18, color: tokens.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  excluded.name.trim().isEmpty ? '—' : excluded.name.trim(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  excluded.reasonAr,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.dangerText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

abstract final class CredentialStrings {
  static const String title = 'بيانات الدخول';
}
