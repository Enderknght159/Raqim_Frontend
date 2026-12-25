import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/empty_state.dart';
import 'package:raqim/core/widgets/progress_bar.dart';
import 'package:raqim/core/widgets/responsive_page.dart';
import 'package:raqim/core/widgets/section_header.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/phone_normalizer.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_link_builder.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_colors.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_strings.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';

const double _previewHeight = 168;

class WhatsAppQueueScreen extends StatefulWidget {
  const WhatsAppQueueScreen({
    super.key,
    required this.recipients,
    this.title = 'طابور الإرسال',
  });

  final List<WhatsAppRecipient> recipients;
  final String title;

  @override
  State<WhatsAppQueueScreen> createState() => _WhatsAppQueueScreenState();
}

class _WhatsAppQueueScreenState extends State<WhatsAppQueueScreen> {
  WhatsAppQueueState? _state;
  bool _loading = true;
  bool _resumed = false;
  bool _busy = false;

  /// Sensitive batches (credentials) keep messages in memory only: the queue
  /// is never written to SharedPreferences and the log entry carries no body.
  bool _sensitive = false;

  static const String _credentialsTitle = 'بيانات الدخول';

  @override
  void initState() {
    super.initState();
    _sensitive = widget.recipients.any((recipient) => recipient.sensitive);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    if (widget.recipients.isNotEmpty) {
      final state = WhatsAppQueueState(
        recipients: List<WhatsAppRecipient>.of(widget.recipients),
        statuses: List<String?>.filled(widget.recipients.length, null),
        updatedAt: DateTime.now(),
      );
      if (!_sensitive) {
        await WhatsAppStore.instance.saveQueue(state);
      }
      if (!mounted) return;
      setState(() {
        _state = state;
        _resumed = false;
        _loading = false;
      });
      return;
    }

    final saved = await WhatsAppStore.instance.loadQueue();
    if (!mounted) return;
    final savedIsSensitive =
        saved?.recipients.any((recipient) => recipient.sensitive) ?? false;
    final resumed = saved != null &&
            saved.recipients.isNotEmpty &&
            !savedIsSensitive
        ? saved
        : null;
    setState(() {
      _state = resumed;
      _resumed = resumed != null && resumed.index > 0;
      _loading = false;
    });
  }

  WhatsAppRecipient? get _current {
    final state = _state;
    if (state == null || state.isDone || state.index < 0) return null;
    return state.recipients[state.index];
  }

  bool get _finished {
    final state = _state;
    return state != null && state.index >= state.recipients.length;
  }

  List<String?> _statusesOf(WhatsAppQueueState state) => [
    for (var i = 0; i < state.recipients.length; i++)
      i < state.statuses.length ? state.statuses[i] : null,
  ];

  Future<void> _commit(
    WhatsAppQueueState next, {
    WhatsAppLogEntry? entry,
  }) async {
    setState(() => _state = next);
    if (!_sensitive) await WhatsAppStore.instance.saveQueue(next);
    if (entry != null) await WhatsAppStore.instance.appendLog(entry);
  }

  WhatsAppLogEntry _entry(
    WhatsAppRecipient recipient,
    String status, {
    String? reason,
  }) {
    return WhatsAppLogEntry(
      name: recipient.name,
      phoneE164: recipient.phoneE164,
      status: status,
      at: DateTime.now(),
      reason: reason,
      template: _sensitive ? _credentialsTitle : widget.title,
    );
  }

  Future<void> _openWhatsApp() async {
    if (_busy) return;
    final state = _state;
    final recipient = _current;
    if (state == null || recipient == null) return;

    setState(() => _busy = true);
    try {
      final settings = await WhatsAppStore.instance.loadSettings();
      if (!mounted) return;
      final normalized = PhoneNormalizer.normalize(
        recipient.phoneE164,
        defaultCountryCode: settings.defaultCountryCode,
      );
      if (!normalized.isValid) {
        _showMessage(WhatsAppStrings.invalidPhone(normalized.errorCode));
        return;
      }

      final link = recipient.linkUrl?.trim() ?? '';
      var outgoing = recipient.message;
      if (link.isNotEmpty &&
          settings.linksEnabled &&
          !(outgoing?.contains(link) ?? false)) {
        final body = outgoing?.trimRight() ?? '';
        outgoing = body.isEmpty
            ? 'للتفاصيل: $link'
            : '$body\n\nللتفاصيل: $link';
      }

      final uri = outgoing == null || outgoing.trim().isEmpty
          ? WhatsAppLinkBuilder.chat(normalized.e164)
          : WhatsAppLinkBuilder.message(normalized.e164, outgoing);

      final opened = await WhatsAppLauncher.open(uri);
      if (!mounted) return;
      if (!opened) {
        _showFailure(uri);
        return;
      }

      final statuses = _statusesOf(state);
      if (statuses[state.index] != WhatsAppQueueStatus.sent) {
        statuses[state.index] = WhatsAppQueueStatus.opened;
        await _commit(
          state.copyWith(statuses: statuses, updatedAt: DateTime.now()),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markSent() async {
    if (_busy) return;
    final state = _state;
    final recipient = _current;
    if (state == null || recipient == null) return;

    setState(() => _busy = true);
    try {
      final statuses = _statusesOf(state);
      final alreadySent = statuses[state.index] == WhatsAppQueueStatus.sent;
      statuses[state.index] = WhatsAppQueueStatus.sent;
      final entry = alreadySent
          ? null
          : _entry(recipient, WhatsAppQueueStatus.sent);
      await _commit(
        state.copyWith(
          statuses: statuses,
          index: state.index + 1,
          log: entry == null ? state.log : [...state.log, entry],
          updatedAt: DateTime.now(),
        ),
        entry: entry,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    if (_busy) return;
    final state = _state;
    final recipient = _current;
    if (state == null || recipient == null) return;

    setState(() => _busy = true);
    try {
      final statuses = _statusesOf(state);
      final current = statuses[state.index];
      WhatsAppLogEntry? entry;
      if (current != WhatsAppQueueStatus.sent) {
        statuses[state.index] = WhatsAppQueueStatus.skipped;
        entry = current == WhatsAppQueueStatus.skipped
            ? null
            : _entry(recipient, WhatsAppQueueStatus.skipped, reason: 'تخطي');
      }
      await _commit(
        state.copyWith(
          statuses: statuses,
          index: state.index + 1,
          log: entry == null ? state.log : [...state.log, entry],
          updatedAt: DateTime.now(),
        ),
        entry: entry,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _previous() async {
    if (_busy) return;
    final state = _state;
    if (state == null || state.index <= 0) return;

    setState(() => _busy = true);
    try {
      await _commit(
        state.copyWith(index: state.index - 1, updatedAt: DateTime.now()),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showFailure(Uri uri) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(WhatsAppStrings.launchFailed),
          action: SnackBarAction(
            label: WhatsAppStrings.copyLink,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: uri.toString()));
              _showMessage(WhatsAppStrings.linkCopied);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_sensitive ? 'إرسال بيانات الدخول' : widget.title),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _state == null
          ? EmptyState(
              title: 'لا يوجد طابور',
              message: 'ابدأ من شيت الإرسال.',
              icon: Icons.chat_bubble_outline,
              actionLabel: 'عودة',
              onAction: () => Navigator.of(context).maybePop(),
            )
          : _finished
          ? _SummaryView(
              state: _state!,
              onPrevious: _previous,
              onDone: () => Navigator.of(context).maybePop(),
            )
          : _QueueView(
              state: _state!,
              resumed: _resumed,
              busy: _busy,
              onOpen: _openWhatsApp,
              onSent: _markSent,
              onPrevious: _previous,
              onNext: _next,
            ),
    );
  }
}

class _QueueView extends StatelessWidget {
  const _QueueView({
    required this.state,
    required this.resumed,
    required this.busy,
    required this.onOpen,
    required this.onSent,
    required this.onPrevious,
    required this.onNext,
  });

  final WhatsAppQueueState state;
  final bool resumed;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onSent;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final total = state.recipients.length;
    final recipient = state.recipients[state.index];
    final completed = state.sentCount + state.skippedCount + state.failedCount;
    final remaining = (total - completed).clamp(0, total);
    final message = recipient.message?.trim() ?? '';
    final link = recipient.linkUrl?.trim() ?? '';

    return ResponsivePage(
      maxWidth: 620,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (resumed) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: WhatsAppColors.tint,
                  borderRadius: BorderRadius.circular(tokens.radiusSmall),
                  border: Border.all(color: WhatsAppColors.border),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.restore, size: 16, color: WhatsAppColors.dark),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'استُئنف الطابور المحفوظ',
                        style: TextStyle(
                          fontSize: 12,
                          color: WhatsAppColors.dark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              'المستلم ${state.index + 1} من $total',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            ProgressBar(
              value: state.progress,
              color: WhatsAppColors.green,
              height: 8,
              label: '$completed/$total',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _CountChip(
                  label: 'تم ${state.sentCount}',
                  icon: Icons.check_circle_outline,
                  color: WhatsAppColors.dark,
                ),
                _CountChip(
                  label: 'تخطي ${state.skippedCount}',
                  icon: Icons.skip_next_outlined,
                  color: tokens.textMuted,
                ),
                _CountChip(
                  label: 'متبقي $remaining',
                  icon: Icons.hourglass_empty,
                  color: tokens.info,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SectionHeader(
              title: 'المستلم',
              icon: Icons.person_outline,
              color: WhatsAppColors.dark,
              trailing: _StatusPill(status: state.currentStatus),
            ),
            const SizedBox(height: 8),
            AppCard(
              padding: const EdgeInsets.all(14),
              borderColor: WhatsAppColors.border,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: WhatsAppColors.tint,
                    child: Text(
                      recipient.name.trim().isEmpty
                          ? '؟'
                          : recipient.name.trim().characters.first,
                      style: const TextStyle(
                        color: WhatsAppColors.dark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          recipient.name.trim().isEmpty
                              ? 'بدون اسم'
                              : recipient.name,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: tokens.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        if (recipient.childrenNames.length > 1)
                          Text(
                            recipient.childrenNames.join('، '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(
                              Icons.phone_outlined,
                              size: 13,
                              color: tokens.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                recipient.phoneE164,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: tokens.textSecondary),
                              ),
                            ),
                            if (recipient.phoneLabel != null) ...[
                              const SizedBox(width: 4),
                              Text(
                                '· ${recipient.phoneLabel}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: tokens.textMuted),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionHeader(
              title: 'الرسالة',
              icon: Icons.article_outlined,
              color: WhatsAppColors.green,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: _previewHeight,
              child: AppCard(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 8, 12),
                color: tokens.surfaceSubtle,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 34),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: message.isEmpty
                                  ? Align(
                                      alignment: AlignmentDirectional.topStart,
                                      child: Text(
                                        'لا توجد رسالة',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(color: tokens.textMuted),
                                      ),
                                    )
                                  : ShaderMask(
                                      blendMode: BlendMode.dstIn,
                                      shaderCallback: (rect) => LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.white,
                                          Colors.white,
                                          Colors.white.withValues(alpha: 0),
                                        ],
                                        stops: const [0, 0.72, 1],
                                      ).createShader(rect),
                                      child: ClipRect(
                                        child: SingleChildScrollView(
                                          physics:
                                              const NeverScrollableScrollPhysics(),
                                          child: Text(
                                            message,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color: tokens.textPrimary,
                                                  height: 1.6,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                            if (link.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    Icons.link,
                                    size: 14,
                                    color: tokens.info,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      link,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: tokens.info),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 0,
                      end: 0,
                      child: IconButton(
                        tooltip: 'قراءة المزيد',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        color: tokens.textMuted,
                        icon: const Icon(Icons.unfold_more, size: 18),
                        onPressed: () => showAppSheet<void>(
                          context: context,
                          builder: (_) =>
                              _MessageSheet(message: message, link: link),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            AppButton(
              label: 'فتح واتساب',
              icon: Icons.chat_bubble_outline,
              onPressed: busy ? null : onOpen,
            ),
            const SizedBox(height: 10),
            AppButton(
              label: 'تم الإرسال',
              icon: Icons.check_circle_outline,
              onPressed: busy ? null : onSent,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'السابق',
                    icon: Icons.arrow_back,
                    variant: AppButtonVariant.secondary,
                    onPressed: busy || state.index <= 0 ? null : onPrevious,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'التالي',
                    icon: Icons.arrow_forward,
                    variant: AppButtonVariant.secondary,
                    onPressed: busy ? null : onNext,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageSheet extends StatelessWidget {
  const _MessageSheet({required this.message, required this.link});

  final String message;
  final String link;

  void _copy(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    Clipboard.setData(ClipboardData(text: message)).ignore();
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('تم نسخ الرسالة'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: 20,
          end: 20,
          top: 8,
          bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'الرسالة',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: tokens.info,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      message.isEmpty ? 'لا توجد رسالة' : message,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: message.isEmpty
                            ? tokens.textMuted
                            : tokens.textPrimary,
                        height: 1.7,
                      ),
                    ),
                    if (link.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.link, size: 16, color: tokens.info),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SelectableText(
                              link,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: tokens.info),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            AppButton(
              label: 'نسخ',
              icon: Icons.copy_all_outlined,
              onPressed: message.isEmpty ? null : () => _copy(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String? status;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final (label, icon, color) = switch (status) {
      WhatsAppQueueStatus.sent => (
        'تم',
        Icons.check_circle_outline,
        WhatsAppColors.dark,
      ),
      WhatsAppQueueStatus.opened => (
        'فُتح',
        Icons.mark_chat_read_outlined,
        tokens.info,
      ),
      WhatsAppQueueStatus.skipped => (
        'تخطي',
        Icons.skip_next_outlined,
        tokens.textMuted,
      ),
      WhatsAppQueueStatus.failed => ('فشل', Icons.error_outline, tokens.danger),
      _ => ('جديد', Icons.radio_button_unchecked, tokens.textMuted),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryView extends StatelessWidget {
  const _SummaryView({
    required this.state,
    required this.onPrevious,
    required this.onDone,
  });

  final WhatsAppQueueState state;
  final VoidCallback onPrevious;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final total = state.recipients.length;

    return ResponsivePage(
      maxWidth: 520,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Center(
              child: CircleAvatar(
                radius: 34,
                backgroundColor: WhatsAppColors.tint,
                child: const Icon(
                  Icons.task_alt,
                  size: 34,
                  color: WhatsAppColors.dark,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'اكتمل الطابور',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 18),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  _SummaryRow(
                    icon: Icons.check_circle_outline,
                    label: 'تم الإرسال',
                    value: state.sentCount,
                    color: WhatsAppColors.dark,
                  ),
                  Divider(height: 1, color: tokens.borderStructural),
                  _SummaryRow(
                    icon: Icons.skip_next_outlined,
                    label: 'تخطي',
                    value: state.skippedCount,
                    color: tokens.textMuted,
                  ),
                  if (state.failedCount > 0) ...[
                    Divider(height: 1, color: tokens.borderStructural),
                    _SummaryRow(
                      icon: Icons.error_outline,
                      label: 'فشل',
                      value: state.failedCount,
                      color: tokens.danger,
                    ),
                  ],
                  Divider(height: 1, color: tokens.borderStructural),
                  _SummaryRow(
                    icon: Icons.people_outline,
                    label: 'المستلمون',
                    value: total,
                    color: tokens.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'السابق',
                    icon: Icons.arrow_back,
                    variant: AppButtonVariant.secondary,
                    onPressed: onPrevious,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'عودة',
                    icon: Icons.check,
                    onPressed: onDone,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '$value',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
