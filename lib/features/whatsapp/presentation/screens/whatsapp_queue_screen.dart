import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/raqim_contrast.dart';
import 'package:raqim/core/theme/raqim_motion.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_shadows.dart';
import 'package:raqim/core/theme/raqim_type.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/app_loading.dart';
import 'package:raqim/core/widgets/connectivity_banner.dart';
import 'package:raqim/core/widgets/progress_bar.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_feedback.dart';
import 'package:raqim/core/widgets/raqim_grow.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';
import 'package:raqim/core/widgets/raqim_reveal.dart';
import 'package:raqim/core/widgets/status_badge.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/phone_normalizer.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_link_builder.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_strings.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';

const double _previewHeight = 168;

/// Prototype `d9-messages` frame values (queue screen).
const double _coverHeight = 284;
const String _barTitle = 'الرسائل وواتساب';
const String _barSubtitle = 'إرسال يدوي عبر wa.me — لا إرسال تلقائي';
const String _sensitiveTitle = 'إرسال بيانات الدخول';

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
    final resumed =
        saved != null && saved.recipients.isNotEmpty && !savedIsSensitive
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

  void _openLog() {
    GoRouter.maybeOf(context)?.push('/admin/whatsapp-log');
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
    return RaqimCoverScaffold(
      coverHeight: _coverHeight,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: _sensitive ? _sensitiveTitle : _barTitle,
      subtitle: _barSubtitle,
      actions: [
        // FittedBox keeps the bar pill inside the 320 px budget at 1.3x.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: RaqimBarPill(
              label: 'إرسال يدوي P1',
              iconName: RaqimIcons.whatsapp,
            ),
          ),
        ),
      ],
      cover: const _QueueCover(),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        ..._bodySlivers(),
      ],
    );
  }

  List<Widget> _bodySlivers() {
    if (_loading) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: AppLoadingView(compact: true)),
          ),
        ),
      ];
    }
    final state = _state;
    if (state == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _QueueEmpty(onBack: () => Navigator.of(context).maybePop()),
        ),
      ];
    }
    if (_finished) return _summarySlivers(state);
    return _queueSlivers(state);
  }

  List<Widget> _queueSlivers(WhatsAppQueueState state) {
    final recipient = _current!;
    return [
      if (_resumed) ...[
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: RaqimReveal(index: 0, child: _ResumedBanner()),
          ),
        ),
      ],
      SliverToBoxAdapter(
        child: RaqimReveal(index: 0, child: _ProgressCard(state: state)),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: RaqimReveal(
            index: 1,
            child: RaqimFadePop(
              key: ValueKey(
                'queue-recipient-${recipient.studentId ?? recipient.phoneE164}-'
                '${state.index}',
              ),
              child: _QueueCard(
                state: state,
                recipient: recipient,
                busy: _busy,
                onOpen: _openWhatsApp,
                onSent: _markSent,
                onPrevious: _previous,
                onNext: _next,
              ),
            ),
          ),
        ),
      ),
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: 12),
          child: RaqimReveal(index: 2, child: _InfoBanner()),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 8)),
    ];
  }

  List<Widget> _summarySlivers(WhatsAppQueueState state) {
    return [
      SliverToBoxAdapter(
        child: RaqimReveal(index: 0, child: _DoneCard(state: state)),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
      SliverToBoxAdapter(
        child: RaqimReveal(index: 1, child: _SummaryCard(state: state)),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
      SliverToBoxAdapter(
        child: RaqimReveal(index: 2, child: _DoneRecipientsCard(state: state)),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: 3,
          child: Row(
            children: [
              Expanded(
                child: _WaButton(
                  label: 'عرض السجل',
                  iconName: RaqimIcons.audit,
                  onPressed: _openLog,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WaButton(
                  label: 'رسالة جديدة',
                  iconName: RaqimIcons.plus,
                  variant: _WaButtonVariant.primary,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 10)),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: 4,
          child: Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'السابق',
                  icon: Icons.arrow_back,
                  variant: AppButtonVariant.secondary,
                  onPressed: _previous,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'عودة',
                  icon: Icons.check,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 8)),
    ];
  }
}

/// Cover content for `d9-messages`: title, one meta line and the pointing
/// character (`point` · `bob slow`, 100 px slot reserved on the end edge).
class _QueueCover extends StatelessWidget {
  const _QueueCover();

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
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 100),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    RaqimCoverTitle(text: 'مركز الرسائل', large: true),
                    RaqimCoverSub(
                      text: 'إرسال يدوي عبر wa.me — لا إرسال تلقائي',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const RaqimCoverCharacter(
          pose: RaqimPose.point,
          size: RaqimCoverCharSize.xs,
          width: 100,
          bottom: 32,
          motion: RaqimCharacterMotion.bob,
          slow: true,
          semanticLabel: 'شخصية رقيم',
        ),
      ],
    );
  }
}

class _ResumedBanner extends StatelessWidget {
  const _ResumedBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: ShapeDecoration(
        color: AppColors.greenTint,
        shape: RaqimRadii.squircle(
          RaqimRadii.r3,
          side: const BorderSide(color: AppColors.brandBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          const RaqimIcon(
            RaqimIcons.undo,
            size: 16,
            color: AppColors.greenDeep,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'استُئنف الطابور المحفوظ',
              style: RaqimType.styleOf(
                RaqimType.label,
                color: AppColors.greenDeep,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Progress card (`.pa-card`): recipient position, grown bar, remaining chip
/// and the four status chips (sent, skipped, failed, remaining).
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.state});

  final WhatsAppQueueState state;

  @override
  Widget build(BuildContext context) {
    final total = state.recipients.length;
    final completed = state.sentCount + state.skippedCount + state.failedCount;
    final remaining = (total - completed).clamp(0, total);
    return Container(
      key: const ValueKey<String>('whatsapp-queue-progress'),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shadows: RaqimShadows.card,
        shape: RaqimRadii.squircle(
          RaqimRadii.r5,
          side: const BorderSide(color: AppColors.borderStructural, width: 1.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'المستلم ${state.index + 1} من $total',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.body,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                ),
              ),
              const SizedBox(width: 8),
              _ChipNote(label: 'متبقٍّ $remaining', tone: _ChipTone.green),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: RaqimGrow(
                  value: state.progress,
                  child: ProgressBar(
                    value: 1,
                    color: AppColors.brand,
                    height: 8,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$completed/$total',
                textDirection: TextDirection.ltr,
                style: RaqimType.styleOf(
                  RaqimType.label,
                  color: AppColors.textMuted,
                ).copyWith(fontFeatures: RaqimType.tabularFigures),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _CountChip(
                label: 'تم ${state.sentCount}',
                iconName: RaqimIcons.checkCircle,
                color: AppColors.greenDeep,
                tone: StatusBadgeTone.green,
              ),
              _CountChip(
                label: 'تخطي ${state.skippedCount}',
                iconName: RaqimIcons.hourglass,
                color: AppColors.amber,
                tone: StatusBadgeTone.amber,
              ),
              _CountChip(
                label: 'فشل ${state.failedCount}',
                iconName: RaqimIcons.close,
                color: AppColors.danger,
                tone: StatusBadgeTone.danger,
              ),
              _CountChip(
                label: 'متبقي $remaining',
                iconName: RaqimIcons.hourglass,
                color: AppColors.textMuted,
                tone: StatusBadgeTone.neutral,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Recipient + message card (`.wa-card`) with the bubble, copy/skip actions
/// and the previous / open WhatsApp / sent / next buttons.
class _QueueCard extends StatelessWidget {
  const _QueueCard({
    required this.state,
    required this.recipient,
    required this.busy,
    required this.onOpen,
    required this.onSent,
    required this.onPrevious,
    required this.onNext,
  });

  final WhatsAppQueueState state;
  final WhatsAppRecipient recipient;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onSent;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  void _copy(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.of(context);
    Clipboard.setData(ClipboardData(text: message)).ignore();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('نُسخ نص الرسالة'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final total = state.recipients.length;
    final index = state.index;
    final displayName = recipient.name.trim().isEmpty
        ? 'بدون اسم'
        : recipient.name;
    final children = recipient.childrenNames
        .where((name) => name.trim().isNotEmpty)
        .toList();
    final message = recipient.message?.trim() ?? '';
    final link = recipient.linkUrl?.trim() ?? '';
    return Container(
      key: const ValueKey<String>('whatsapp-queue-card'),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shadows: RaqimShadows.card,
        shape: RaqimRadii.squircle(
          RaqimRadii.r5,
          side: const BorderSide(color: AppColors.borderStructural, width: 1.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _WaAvatar(
                letter: recipient.name.trim().isEmpty
                    ? '؟'
                    : recipient.name.trim().characters.first,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          displayName,
                          style: RaqimType.styleOf(
                            RaqimType.body,
                            color: AppColors.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                        ),
                        if (children.isNotEmpty)
                          _ChipNote(
                            label: 'ولي أمر ${children.join('، ')}',
                            tone: _ChipTone.teal,
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            recipient.phoneE164,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.label,
                              color: AppColors.textSecondary,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (recipient.phoneLabel != null) ...[
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '· ${recipient.phoneLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: RaqimType.styleOf(
                                RaqimType.caption,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusPill(status: state.currentStatus),
            ],
          ),
          const SizedBox(height: 12),
          _MessageBubble(
            message: message,
            link: link,
            timeLabel: '${index + 1} / $total',
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _WaButton(
                  label: 'نسخ النص',
                  iconName: RaqimIcons.copy,
                  onPressed: message.isEmpty
                      ? null
                      : () => _copy(context, message),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _WaButton(
                  label: 'تخطي',
                  iconName: RaqimIcons.hourglass,
                  onPressed: busy ? null : onNext,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _WaButton(
                  label: 'السابق',
                  iconName: RaqimIcons.arrowRight,
                  onPressed: busy || index <= 0 ? null : onPrevious,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _WaButton(
                  label: 'فتح واتساب',
                  iconName: RaqimIcons.whatsapp,
                  variant: _WaButtonVariant.green,
                  onPressed: busy ? null : onOpen,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _WaButton(
                  label: 'تم الإرسال',
                  iconName: RaqimIcons.send,
                  onPressed: busy ? null : onSent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _WaButton(
            label: 'التالي',
            iconName: RaqimIcons.arrowLeft,
            iconAtEnd: true,
            expand: true,
            onPressed: busy ? null : onNext,
          ),
        ],
      ),
    );
  }
}

/// `.wa-bubble`: green-tinted squircle bubble holding the clipped preview (no
/// gradient), optional link, LTR time label and the expand (`قراءة المزيد`)
/// action that opens [_MessageSheet].
class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.link,
    required this.timeLabel,
  });

  final String message;
  final String link;
  final String timeLabel;

  @override
  Widget build(BuildContext context) {
    final Widget body = message.isEmpty
        ? Align(
            alignment: AlignmentDirectional.topStart,
            child: Text(
              'لا توجد رسالة',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textMuted,
              ),
            ),
          )
        : ClipRect(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Text(
                message,
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: AppColors.textPrimary,
                ).copyWith(height: 1.8),
              ),
            ),
          );

    return SizedBox(
      height: _previewHeight,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: AppColors.greenTint,
          shape: RaqimRadii.squircle(
            RaqimRadii.r3,
            side: const BorderSide(color: AppColors.brandBorder, width: 1.5),
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(13, 11, 13, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 24),
                        child: body,
                      ),
                    ),
                    if (link.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const RaqimIcon(
                            RaqimIcons.link,
                            size: 14,
                            color: AppColors.tealLight,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              link,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.right,
                              style: RaqimType.styleOf(
                                RaqimType.caption,
                                color: AppColors.tealLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      timeLabel,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.caption,
                        color: AppColors.textSecondary,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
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
                color: AppColors.textMuted,
                icon: const Icon(Icons.unfold_more, size: 18),
                onPressed: () => showAppSheet<void>(
                  context: context,
                  builder: (_) => _MessageSheet(message: message, link: link),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.r-banner`: the manual-send P1 notice under the queue card.
class _InfoBanner extends StatelessWidget {
  const _InfoBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
      decoration: ShapeDecoration(
        color: AppColors.tealTint,
        shape: RaqimRadii.squircle(RaqimRadii.r3),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.paper,
              shape: RaqimRadii.squircle(RaqimRadii.r1),
            ),
            child: const RaqimIcon(
              RaqimIcons.info,
              size: 16,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الإرسال في P1 يدوي بالكامل',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800, height: 1.65),
                ),
                Text(
                  'لا إرسال تلقائي ولا API. عند فشل فتح واتساب: انسخ الرسالة أو الرقم وأرسله يدويًا ثم علّم «تم الإرسال».',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w500, height: 1.65),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty queue state (`U.empty('read-rug', ...)`).
class _QueueEmpty extends StatelessWidget {
  const _QueueEmpty({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const RaqimCharacter(
              pose: RaqimPose.readRug,
              size: 128,
              motion: RaqimCharacterMotion.bob,
            ),
            const SizedBox(height: 12),
            Text(
              'لا يوجد طابور',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.h3,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'ابدأ من شيت الإرسال.',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.body,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'ابدأ من شيت اختيار المستلمين ثم «متابعة إلى الطابور».',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'عودة',
              iconName: RaqimIcons.arrowRight,
              expand: false,
              onPressed: onBack,
            ),
          ],
        ),
      ),
    );
  }
}

/// Completed queue card (`[data-wa-done]`): green-tint card with the jumping
/// character (124 px, bob, «اكتمل الطابور») and the result status chips.
class _DoneCard extends StatelessWidget {
  const _DoneCard({required this.state});

  final WhatsAppQueueState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('whatsapp-done-card'),
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
      decoration: ShapeDecoration(
        color: AppColors.greenTint,
        shape: RaqimRadii.squircle(RaqimRadii.r5),
      ),
      child: Column(
        children: [
          const RaqimCharacter(
            pose: RaqimPose.jump,
            size: 124,
            motion: RaqimCharacterMotion.bob,
            semanticLabel: 'اكتمل الطابور',
          ),
          const SizedBox(height: 4),
          Text(
            'اكتمل الطابور',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.h3,
              color: AppColors.textPrimary,
            ).copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            'راجع النتائج ثم عد إلى السجل لمتابعة الحالات.',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: AppColors.textSecondary,
            ).copyWith(fontWeight: FontWeight.w600, height: 1.6),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _CountChip(
                label: 'تم ${state.sentCount}',
                iconName: RaqimIcons.checkCircle,
                color: AppColors.greenDeep,
                tone: StatusBadgeTone.green,
              ),
              _CountChip(
                label: 'تخطي ${state.skippedCount}',
                iconName: RaqimIcons.hourglass,
                color: AppColors.amber,
                tone: StatusBadgeTone.amber,
              ),
              _CountChip(
                label: 'فشل ${state.failedCount}',
                iconName: RaqimIcons.close,
                color: AppColors.danger,
                tone: StatusBadgeTone.danger,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kept summary rows (sent / skipped / failed / recipients) as an [AppCard].
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.state});

  final WhatsAppQueueState state;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          _SummaryRow(
            icon: Icons.check_circle_outline,
            label: 'تم الإرسال',
            value: state.sentCount,
            color: AppColors.greenDeep,
          ),
          const Divider(height: 1, color: AppColors.borderStructural),
          _SummaryRow(
            icon: Icons.skip_next_outlined,
            label: 'تخطي',
            value: state.skippedCount,
            color: AppColors.textMuted,
          ),
          if (state.failedCount > 0) ...[
            const Divider(height: 1, color: AppColors.borderStructural),
            _SummaryRow(
              icon: Icons.error_outline,
              label: 'فشل',
              value: state.failedCount,
              color: AppColors.danger,
            ),
          ],
          const Divider(height: 1, color: AppColors.borderStructural),
          _SummaryRow(
            icon: Icons.people_outline,
            label: 'المستلمون',
            value: state.recipients.length,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

/// `.list-card` of every recipient with its final status pill.
class _DoneRecipientsCard extends StatelessWidget {
  const _DoneRecipientsCard({required this.state});

  final WhatsAppQueueState state;

  String? _statusAt(int index) {
    if (index >= state.statuses.length) return null;
    return state.statuses[index];
  }

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < state.recipients.length; i++) {
      if (i > 0) {
        rows.add(
          const Divider(
            height: 1,
            thickness: 1,
            color: AppColors.borderStructural,
          ),
        );
      }
      final recipient = state.recipients[i];
      final name = recipient.name.trim().isEmpty ? 'بدون اسم' : recipient.name;
      final children = recipient.childrenNames
          .where((child) => child.trim().isNotEmpty)
          .toList();
      final title = children.isEmpty ? name : '$name · ${children.join('، ')}';
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800, height: 1.45),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      recipient.phoneE164,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      style: RaqimType.styleOf(
                        RaqimType.label,
                        color: AppColors.textSecondary,
                      ).copyWith(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusPill(status: _statusAt(i)),
            ],
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shadows: RaqimShadows.card,
        shape: RaqimRadii.squircle(
          RaqimRadii.r5,
          side: const BorderSide(color: AppColors.borderStructural, width: 1.5),
        ),
      ),
      child: Column(children: rows),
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
              style: RaqimType.styleOf(
                RaqimType.h2,
                color: AppColors.info,
              ).copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      message.isEmpty ? 'لا توجد رسالة' : message,
                      style: RaqimType.styleOf(
                        RaqimType.body,
                        color: message.isEmpty
                            ? AppColors.textMuted
                            : AppColors.textPrimary,
                      ).copyWith(height: 1.7),
                    ),
                    if (link.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.link,
                            size: 16,
                            color: AppColors.info,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SelectableText(
                              link,
                              style: RaqimType.styleOf(
                                RaqimType.bodySm,
                                color: AppColors.info,
                              ),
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
    final (
      String label,
      String iconName,
      Color color,
      StatusBadgeTone tone,
    ) = switch (status) {
      WhatsAppQueueStatus.sent => (
        'تم',
        RaqimIcons.checkCircle,
        AppColors.greenDeep,
        StatusBadgeTone.green,
      ),
      WhatsAppQueueStatus.opened => (
        'فُتح',
        RaqimIcons.eye,
        AppColors.teal,
        StatusBadgeTone.teal,
      ),
      WhatsAppQueueStatus.skipped => (
        'تخطي',
        RaqimIcons.hourglass,
        AppColors.amber,
        StatusBadgeTone.amber,
      ),
      WhatsAppQueueStatus.failed => (
        'فشل',
        RaqimIcons.close,
        AppColors.danger,
        StatusBadgeTone.danger,
      ),
      _ => ('جديد', RaqimIcons.hourglass, AppColors.teal, StatusBadgeTone.teal),
    };

    return StatusBadge(
      label: label,
      color: color,
      tone: tone,
      iconName: iconName,
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.label,
    required this.iconName,
    required this.color,
    required this.tone,
  });

  final String label;
  final String iconName;
  final Color color;
  final StatusBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      label: label,
      color: color,
      tone: tone,
      iconName: iconName,
    );
  }
}

enum _ChipTone { green, teal }

/// `.chip-note`: compact pill (green or teal tone).
class _ChipNote extends StatelessWidget {
  const _ChipNote({required this.label, this.tone = _ChipTone.green});

  final String label;
  final _ChipTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      _ChipTone.green => (AppColors.greenTint, AppColors.greenDeep),
      _ChipTone.teal => (AppColors.tealTint, AppColors.teal),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 4, 9, 5),
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(RaqimRadii.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: RaqimType.styleOf(
          RaqimType.caption,
          color: fg,
        ).copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// `.r-avatar.green`: 46 px deep-green circle with the first letter.
class _WaAvatar extends StatelessWidget {
  const _WaAvatar({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.greenDeep,
        shape: BoxShape.circle,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Text(
            letter,
            maxLines: 1,
            style: RaqimType.styleOf(
              RaqimType.title,
              color: RaqimSurface.greenDeep.on,
            ).copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}

enum _WaButtonVariant { ghost, primary, green }

/// `r-btn r-btn--sm`: 42 px min-height, squircle 22.4, springs to 0.955 on
/// press. Ghost is paper + teal + 2 px line3 border; primary is CTA; green is
/// the Fab green. Labels scale down instead of overflowing.
class _WaButton extends StatefulWidget {
  const _WaButton({
    required this.label,
    this.iconName,
    this.onPressed,
    this.variant = _WaButtonVariant.ghost,
    this.iconAtEnd = false,
    this.expand = false,
  });

  final String label;
  final String? iconName;
  final VoidCallback? onPressed;
  final _WaButtonVariant variant;
  final bool iconAtEnd;
  final bool expand;

  @override
  State<_WaButton> createState() => _WaButtonState();
}

class _WaButtonState extends State<_WaButton> {
  static const Duration _pressDuration = RaqimMotion.press;
  static const Duration _pressColorDuration = RaqimMotion.pressColor;

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg, side) = switch (widget.variant) {
      _WaButtonVariant.ghost => (
        AppColors.paper,
        AppColors.teal,
        const BorderSide(color: AppColors.line3, width: 2),
      ),
      _WaButtonVariant.primary => (
        AppColors.cta,
        RaqimSurface.cta.on,
        BorderSide.none,
      ),
      _WaButtonVariant.green => (
        AppColors.greenDeep,
        RaqimSurface.greenDeep.on,
        BorderSide.none,
      ),
    };
    final enabled = widget.onPressed != null;
    final reduced = RaqimMotion.reduced(context);
    final duration = reduced ? Duration.zero : _pressDuration;
    final colorDuration = reduced ? Duration.zero : _pressColorDuration;
    final icon = widget.iconName;
    final label = Flexible(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          widget.label,
          maxLines: 1,
          style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
        ),
      ),
    );

    return Opacity(
      opacity: enabled ? 1 : 0.42,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        child: AnimatedScale(
          scale: _pressed ? 0.955 : 1,
          duration: duration,
          curve: RaqimMotion.spring,
          child: AnimatedContainer(
            duration: colorDuration,
            constraints: const BoxConstraints(minHeight: 42),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: ShapeDecoration(
              color: bg,
              shape: RaqimRadii.squircle(RaqimRadii.r2, side: side),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (icon != null && !widget.iconAtEnd) ...[
                  RaqimIcon(icon, size: 16, color: fg),
                  const SizedBox(width: 6),
                ],
                label,
                if (icon != null && widget.iconAtEnd) ...[
                  const SizedBox(width: 6),
                  RaqimIcon(icon, size: 16, color: fg),
                ],
              ],
            ),
          ),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textSecondary,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            '$value',
            textDirection: TextDirection.ltr,
            style: RaqimType.styleOf(RaqimType.title, color: color).copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: RaqimType.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
