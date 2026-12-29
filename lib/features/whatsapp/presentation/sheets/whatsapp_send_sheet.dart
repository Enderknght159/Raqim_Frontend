import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_type.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';
import 'package:raqim/core/widgets/raqim_toast.dart';
import 'package:raqim/core/widgets/sheet_search_field.dart';
import 'package:raqim/core/widgets/status_badge.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_data.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_formatter.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_link_builder.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_message_options_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_send_settings_sheet.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_strings.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';

Future<void> showWhatsAppSendSheet(
  BuildContext context, {
  required List<WhatsAppRecipient> recipients,
  String title = WhatsAppStrings.sendTitle,
  String? intro,
  WhatsAppMessageScope? scope,
  List<WhatsAppGroupMessageData>? groups,
  WhatsAppMessageOptions? options,
  Future<bool> Function(Uri)? launcher,
}) {
  return showAppSheet<void>(
    context: context,
    maxWidth: 640,
    builder: (sheetContext) => _WhatsAppSendSheet(
      hostContext: context,
      recipients: List<WhatsAppRecipient>.unmodifiable(recipients),
      groups: groups,
      title: title,
      intro: intro,
      scope: scope,
      options: options,
      launcher: launcher,
    ),
  );
}

class _WhatsAppSendSheet extends StatefulWidget {
  const _WhatsAppSendSheet({
    required this.hostContext,
    required this.recipients,
    required this.groups,
    required this.title,
    required this.intro,
    required this.scope,
    required this.options,
    required this.launcher,
  });

  final BuildContext hostContext;
  final List<WhatsAppRecipient> recipients;
  final List<WhatsAppGroupMessageData>? groups;
  final String title;
  final String? intro;
  final WhatsAppMessageScope? scope;
  final WhatsAppMessageOptions? options;
  final Future<bool> Function(Uri)? launcher;

  @override
  State<_WhatsAppSendSheet> createState() => _WhatsAppSendSheetState();
}

class _WhatsAppSendSheetState extends State<_WhatsAppSendSheet> {
  late WhatsAppMessageOptions _options;
  late List<WhatsAppRecipient> _recipients;
  late List<String> _keys;
  late Set<String> _selected;
  final _search = TextEditingController();
  String _query = '';

  WhatsAppMessageScope get _scope =>
      widget.scope ?? WhatsAppMessageScope.session;

  bool get _canEditContent => widget.groups != null;

  @override
  void initState() {
    super.initState();
    _options = widget.options ?? WhatsAppMessageOptions.defaultsFor(_scope);
    _recipients = _compose();
    _keys = _buildKeys(_recipients);
    _selected = {..._keys};
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Stable per-recipient key: students + phone, with an ordinal only when two
  /// identical rows coexist, so filtering never changes what is selected.
  List<String> _buildKeys(List<WhatsAppRecipient> rows) {
    final seen = <String, int>{};
    final keys = <String>[];
    for (final row in rows) {
      final base =
          '${row.studentIds.join('-')}|${row.studentId ?? ''}|${row.phoneE164}';
      final ordinal = seen.update(base, (v) => v + 1, ifAbsent: () => 0);
      keys.add('$base#$ordinal');
    }
    return keys;
  }

  List<int> get _visibleIndexes {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return [for (var i = 0; i < _recipients.length; i++) i];
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return [
      for (var i = 0; i < _recipients.length; i++)
        if (_matches(_recipients[i], q, digits)) i,
    ];
  }

  bool _matches(WhatsAppRecipient recipient, String q, String digits) {
    if (recipient.name.toLowerCase().contains(q)) return true;
    if (recipient.phoneE164.toLowerCase().contains(q)) return true;
    if (digits.isNotEmpty &&
        recipient.phoneE164.replaceAll(RegExp(r'\D'), '').contains(digits)) {
      return true;
    }
    for (final child in recipient.childrenNames) {
      if (child.toLowerCase().contains(q)) return true;
    }
    return false;
  }

  List<WhatsAppRecipient> _compose() {
    final groups = widget.groups;
    if (groups == null) return widget.recipients;
    return [
      for (final group in groups)
        WhatsAppRecipient(
          studentId: group.students.isEmpty
              ? null
              : group.students.first.studentId,
          studentIds: [for (final student in group.students) student.studentId],
          name: group.guardianName,
          phoneLabel: 'ولي الأمر',
          phoneE164: group.phoneE164,
          childrenNames: [
            for (final student in group.students)
              if (student.name.trim().isNotEmpty) student.name.trim(),
          ],
          message: WhatsAppMessageFormatter.format(
            group,
            scope: _scope,
            options: _options,
          ),
          linkUrl: _linkFor(group),
        ),
    ];
  }

  String? _linkFor(WhatsAppGroupMessageData group) {
    final own = group.linkUrl?.trim();
    if (own != null && own.isNotEmpty) return own;
    for (final student in group.students) {
      final link = student.linkUrl?.trim();
      if (link != null && link.isNotEmpty) return link;
    }
    return null;
  }

  Future<void> _editContent() async {
    if (!_canEditContent) return;
    final next = await showWhatsAppMessageOptionsSheet(
      context,
      scope: _scope,
      initial: _options,
    );
    if (next == null || !mounted) return;
    setState(() {
      _options = next;
      _recipients = _compose();
      final previous = _selected;
      _keys = _buildKeys(_recipients);
      _selected = {
        for (final key in _keys)
          if (previous.contains(key)) key,
      };
    });
  }

  Future<void> _editSettings() async {
    await showWhatsAppSendSettingsSheet(context);
  }

  void _toggleAll() {
    setState(() {
      final visible = [for (final i in _visibleIndexes) _keys[i]];
      if (visible.isNotEmpty && visible.every(_selected.contains)) {
        _selected.removeAll(visible);
      } else {
        _selected.addAll(visible);
      }
    });
  }

  void _toggle(String key, bool? value) {
    setState(() {
      if (value == true) {
        _selected.add(key);
      } else {
        _selected.remove(key);
      }
    });
  }

  Future<void> _continue() async {
    final selected = [
      for (var i = 0; i < _recipients.length; i++)
        if (_selected.contains(_keys[i])) _recipients[i],
    ];
    if (selected.isEmpty) return;

    // One recipient goes straight to WhatsApp; only a real batch needs the
    // queue screen for its preview and per-recipient sending.
    if (selected.length == 1) {
      final recipient = selected.single;
      final text = recipient.message?.trim() ?? '';
      final hostContext = widget.hostContext;
      Navigator.of(context).pop();
      Uri uri;
      try {
        uri = text.isEmpty
            ? WhatsAppLinkBuilder.chat(recipient.phoneE164)
            : WhatsAppLinkBuilder.message(recipient.phoneE164, text);
      } on ArgumentError {
        if (hostContext.mounted) {
          RaqimToast.show(hostContext, 'رقم غير صالح');
        }
        return;
      }
      final opened = await (widget.launcher ?? WhatsAppLauncher.open)(uri);
      if (!opened && hostContext.mounted) {
        RaqimToast.show(hostContext, WhatsAppStrings.launchFailed);
      }
      return;
    }

    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push('/admin/whatsapp-queue', extra: selected);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final total = _recipients.length;
    final selectedCount = _selected.length;
    final visible = _visibleIndexes;
    final allSelected =
        visible.isNotEmpty &&
        visible.every((i) => _selected.contains(_keys[i]));
    final anySelected = visible.any((i) => _selected.contains(_keys[i]));
    final preview = _previewRecipient();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const IconTile(
                  iconName: RaqimIcons.whatsapp,
                  color: AppColors.greenDeep,
                  size: 40,
                  iconSize: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.h3,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                if (total > 0) ...[
                  const SizedBox(width: 6),
                  StatusBadge(
                    label: '$total مستلم',
                    color: AppColors.greenDeep,
                    tone: StatusBadgeTone.green,
                  ),
                ],
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'إغلاق',
                ),
              ],
            ),
            if (widget.intro?.trim().isNotEmpty ?? false) ...[
              const SizedBox(height: 4),
              Text(
                widget.intro!.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: tokens.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ToolButton(
                    iconName: RaqimIcons.sliders,
                    label: 'إعدادات الإرسال',
                    onTap: _editSettings,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ToolButton(
                    iconName: RaqimIcons.clipboard,
                    label: 'محتوى الرسالة',
                    onTap: _canEditContent ? _editContent : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (total == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 26),
                child: Column(
                  children: [
                    Icon(
                      Icons.person_off_outlined,
                      size: 30,
                      color: tokens.textMuted,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'لا يوجد مستلمون مؤهلون',
                      textAlign: TextAlign.center,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: tokens.textMuted,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              SheetSearchField(
                key: const ValueKey('whatsapp-search'),
                controller: _search,
                hint: 'ابحث بالاسم أو الهاتف',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Checkbox(
                    value: allSelected
                        ? true
                        : anySelected
                        ? null
                        : false,
                    tristate: true,
                    visualDensity: VisualDensity.compact,
                    onChanged: visible.isEmpty ? null : (_) => _toggleAll(),
                  ),
                  Expanded(
                    child: Text(
                      _query.trim().isEmpty
                          ? (allSelected ? 'إلغاء الكل' : 'تحديد الكل')
                          : (allSelected
                                ? 'إلغاء تحديد الظاهر'
                                : 'تحديد الظاهر'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: tokens.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$selectedCount / $total',
                    textDirection: TextDirection.ltr,
                    style:
                        RaqimType.styleOf(
                          RaqimType.label,
                          color: tokens.textMuted,
                        ).copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: RaqimType.tabularFigures,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: visible.isEmpty
                    ? SizedBox(
                        height: 72,
                        child: Center(
                          child: Text(
                            'لا نتائج',
                            style: RaqimType.styleOf(
                              RaqimType.bodySm,
                              color: tokens.textMuted,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: visible.length,
                        separatorBuilder: (context, index) =>
                            Divider(height: 1, color: tokens.borderStructural),
                        itemBuilder: (context, position) {
                          final index = visible[position];
                          final recipient = _recipients[index];
                          return _RecipientRow(
                            recipient: recipient,
                            selected: _selected.contains(_keys[index]),
                            onChanged: (value) => _toggle(_keys[index], value),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 12),
              _PreviewCard(recipient: preview, maxLength: _options.maxLength),
            ],
            const SizedBox(height: 16),
            AppButton(
              label: 'متابعة ($selectedCount)',
              iconName: RaqimIcons.send,
              onPressed: selectedCount == 0 ? null : _continue,
            ),
          ],
        ),
      ),
    );
  }

  WhatsAppRecipient? _previewRecipient() {
    for (var i = 0; i < _recipients.length; i++) {
      if (_selected.contains(_keys[i])) return _recipients[i];
    }
    return null;
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.iconName,
    required this.label,
    required this.onTap,
  });

  final String iconName;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final enabled = onTap != null;
    final shape = RaqimRadii.squircle(
      RaqimRadii.r2,
      side: BorderSide(
        color: enabled ? AppColors.brandBorder : tokens.borderStructural,
        width: 1.2,
      ),
    );
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RaqimIcon(
              iconName,
              size: 18,
              color: enabled ? AppColors.greenDeep : tokens.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: RaqimType.styleOf(
                    RaqimType.buttonSm,
                    color: enabled ? tokens.textPrimary : tokens.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: tokens.surfaceCard,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? body
            : InkWell(onTap: onTap, customBorder: shape, child: body),
      ),
    );
  }
}

class _RecipientRow extends StatelessWidget {
  const _RecipientRow({
    required this.recipient,
    required this.selected,
    required this.onChanged,
  });

  final WhatsAppRecipient recipient;
  final bool selected;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final children = recipient.childrenNames
        .where((name) => name.trim().isNotEmpty)
        .toList();
    return CheckboxListTile(
      value: selected,
      onChanged: onChanged,
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      shape: RaqimRadii.squircle(RaqimRadii.r1),
      title: Row(
        children: [
          Expanded(
            child: Text(
              recipient.name.trim().isEmpty ? 'مستلم' : recipient.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: tokens.textPrimary,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            recipient.phoneE164,
            textDirection: TextDirection.ltr,
            style: RaqimType.styleOf(
              RaqimType.caption,
              color: tokens.textSecondary,
            ).copyWith(fontFeatures: RaqimType.tabularFigures),
          ),
        ],
      ),
      subtitle: children.length > 1
          ? Text(
              children.join('، '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: tokens.textMuted,
              ),
            )
          : null,
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.recipient, required this.maxLength});

  final WhatsAppRecipient? recipient;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final message = recipient?.message?.trim() ?? '';
    final length = message.length;
    final limit = maxLength > 0 ? maxLength : 1600;
    final ratio = length / limit;
    final nearLimit = length > 0 && ratio >= 0.9;

    return AppCard(
      radius: RaqimRadii.r5,
      color: tokens.surfaceSubtle,
      borderColor: tokens.borderStructural,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.visibility_outlined,
                size: 16,
                color: tokens.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                'معاينة',
                style: RaqimType.styleOf(
                  RaqimType.caption,
                  color: tokens.textMuted,
                ).copyWith(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              if (nearLimit) ...[
                Icon(
                  Icons.warning_amber_rounded,
                  size: 15,
                  color: tokens.dangerText,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                '$length / $limit',
                textDirection: TextDirection.ltr,
                style:
                    RaqimType.styleOf(
                      RaqimType.label,
                      color: nearLimit ? tokens.dangerText : tokens.textMuted,
                    ).copyWith(
                      fontWeight: nearLimit ? FontWeight.w800 : FontWeight.w700,
                      fontFeatures: RaqimType.tabularFigures,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            message.isEmpty ? 'بدون رسالة' : message,
            maxLines: 8,
            overflow: TextOverflow.ellipsis,
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: message.isEmpty ? tokens.textMuted : tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'يدوي بالكامل: «تم الإرسال» تأكيد بشري بلا إثبات تسليم.',
            style: RaqimType.styleOf(RaqimType.micro, color: tokens.textMuted),
          ),
        ],
      ),
    );
  }
}
