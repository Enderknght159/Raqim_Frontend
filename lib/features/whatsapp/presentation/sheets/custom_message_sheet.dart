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
import 'package:raqim/core/widgets/app_chip.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/whatsapp/data/credentials_api.dart';
import 'package:raqim/features/whatsapp/data/credentials_message_builder.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_recipient_resolver.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/credentials_send_sheet.dart';
import 'package:raqim/features/whatsapp/domain/message_template.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_link_builder.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_recipient.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_strings.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';
import 'package:raqim/shared/permissions.dart';

const int maxCustomRecipients = 200;

typedef MessageTemplateDataBuilder =
    MessageTemplateData Function(AdminStudentRow student);

typedef CustomMessageContinue =
    Future<void> Function(List<AdminStudentRow> students, String message);

typedef CustomMessageQueue = void Function(List<WhatsAppRecipient> recipients);

typedef CustomMessageCredentials = void Function(List<AdminStudentRow> students);

Future<void> showCustomMessageSheet(
  BuildContext context, {
  required AdminRepository repository,
  required List<AdminStudentRow> students,
  String? scopeLabel,
  MessageTemplateDataBuilder? dataFor,
  Future<bool> Function(Uri)? launcher,
  CustomMessageQueue? onQueue,
  CredentialsRepository? credentialsRepository,
  PublicAppInfoFetcher? fetchAppInfo,
  String? mosqueName,
}) {
  var recipients = students;
  if (recipients.length > maxCustomRecipients) {
    recipients = recipients.take(maxCustomRecipients).toList(growable: false);
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(const SnackBar(content: Text('الحد 200 طالب لكل رسالة')));
  }
  final hostContext = context;
  // One book for the composer and the follow-up sheet: resolving phones twice
  // would repeat the `[]` -> per-profile fallback for the same rows.
  final phoneBook = WhatsAppPhoneBook(repository);

  return showAppSheet<void>(
    context: context,
    maxWidth: 640,
    builder: (sheetContext) => CustomMessageSheet(
      repository: repository,
      students: recipients,
      scopeLabel: scopeLabel,
      dataFor: dataFor,
      phoneBook: phoneBook,
      onCredentials: (selected) {
        Navigator.of(sheetContext).pop();
        showCredentialsSendSheet(
          hostContext,
          studentIds: [for (final student in selected) student.id],
          mosqueName: mosqueName ?? '',
          repository: credentialsRepository,
          fetchAppInfo: fetchAppInfo,
        );
      },
      onContinue: (selected, message) => _routeCustomMessage(
        sheetContext: sheetContext,
        hostContext: hostContext,
        repository: repository,
        students: selected,
        message: message,
        dataFor: dataFor,
        phoneBook: phoneBook,
        launcher: launcher,
        onQueue: onQueue,
      ),
    ),
  );
}

/// Single recipient launches WhatsApp directly; two or more create one queue
/// batch (the queue screen owns the preview and per-recipient sending).
Future<void> _routeCustomMessage({
  required BuildContext sheetContext,
  required BuildContext hostContext,
  required AdminRepository repository,
  required List<AdminStudentRow> students,
  required String message,
  required MessageTemplateDataBuilder? dataFor,
  required WhatsAppPhoneBook phoneBook,
  required Future<bool> Function(Uri)? launcher,
  required CustomMessageQueue? onQueue,
}) async {
  MessageTemplateData dataOf(AdminStudentRow student) {
    return (dataFor ?? (row) => MessageTemplateData.fromStudent(row))(student);
  }

  if (students.length == 1) {
    final student = students.single;
    final phones = await phoneBook.numbersFor(student.id);
    if (!sheetContext.mounted) return;
    if (phones.isEmpty) {
      _customMessageSnack(sheetContext, 'لا يوجد رقم');
      return;
    }
    final data = dataOf(student);
    final text = MessageTemplate.render(message, data);
    Navigator.of(sheetContext).pop();
    final uri = WhatsAppLinkBuilder.message(phones.first.e164, text);
    final opened = await (launcher ?? WhatsAppLauncher.open)(uri);
    if (!opened && hostContext.mounted) {
      _customMessageSnack(hostContext, WhatsAppStrings.launchFailed);
    }
    return;
  }

  final phones = await phoneBook.numbersForStudents([
    for (final student in students) student.id,
  ]);
  if (!sheetContext.mounted) return;
  final recipients = <WhatsAppRecipient>[];
  for (final student in students) {
    final available = phones[student.id] ?? const <WhatsAppPhone>[];
    if (available.isEmpty) continue;
    final data = dataOf(student);
    final name = data.name.isEmpty ? student.name : data.name;
    recipients.add(
      WhatsAppRecipient(
        studentId: student.id,
        studentIds: [student.id],
        name: name,
        phoneLabel: available.first.label,
        phoneE164: available.first.e164,
        childrenNames: [name],
        message: MessageTemplate.render(message, data),
      ),
    );
  }
  if (recipients.isEmpty) {
    _customMessageSnack(sheetContext, 'لا يوجد رقم');
    return;
  }
  Navigator.of(sheetContext).pop();
  if (onQueue != null) {
    onQueue(recipients);
    return;
  }
  if (!hostContext.mounted) return;
  GoRouter.of(hostContext).push('/admin/whatsapp-queue', extra: recipients);
}

void _customMessageSnack(BuildContext context, String message) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

class CustomMessageSheet extends StatefulWidget {
  const CustomMessageSheet({
    super.key,
    required this.repository,
    required this.students,
    this.scopeLabel,
    this.dataFor,
    this.phoneBook,
    this.onContinue,
    this.onCredentials,
  });

  final AdminRepository repository;
  final List<AdminStudentRow> students;
  final String? scopeLabel;
  final MessageTemplateDataBuilder? dataFor;
  final WhatsAppPhoneBook? phoneBook;
  final CustomMessageContinue? onContinue;
  final CustomMessageCredentials? onCredentials;

  @override
  State<CustomMessageSheet> createState() => _CustomMessageSheetState();
}

class _CustomMessageSheetState extends State<CustomMessageSheet> {
  final _body = TextEditingController();
  final _search = TextEditingController();
  late final Future<Map<int, List<WhatsAppPhone>>> _phones;
  late final Set<int> _selected = {
    for (final student in widget.students) student.id,
  };

  String get _query => _search.text.trim().toLowerCase();

  MessageTemplateData _dataFor(AdminStudentRow student) {
    return (widget.dataFor ?? (row) => MessageTemplateData.fromStudent(row))(
      student,
    );
  }

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _body.addListener(() => setState(() {}));
    final book = widget.phoneBook ?? WhatsAppPhoneBook(widget.repository);
    _phones = book.numbersForStudents([
      for (final student in widget.students) student.id,
    ]);
  }

  @override
  void dispose() {
    _body.dispose();
    _search.dispose();
    super.dispose();
  }

  void _insertToken(MessageTemplateToken token) {
    final value = _body.value;
    final text = value.text;
    final placeholder = token.placeholder;
    final selection = value.selection;
    final start = selection.isValid && selection.start <= text.length
        ? selection.start
        : text.length;
    final end = selection.isValid && selection.end <= text.length
        ? selection.end
        : start;
    final next = text.replaceRange(start, end, placeholder);
    _body.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + placeholder.length),
    );
  }

  bool _matches(AdminStudentRow student, Map<int, List<WhatsAppPhone>> phones) {
    final query = _query;
    if (query.isEmpty) return true;
    if (student.name.toLowerCase().contains(query)) return true;
    if (student.barcode.toLowerCase().contains(query)) return true;
    final digits = query.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 2) return false;
    for (final phone in phones[student.id] ?? const <WhatsAppPhone>[]) {
      if (phone.e164.replaceAll(RegExp(r'\D'), '').contains(digits)) {
        return true;
      }
    }
    return false;
  }

  void _openCredentials() {
    final selected = [
      for (final student in widget.students)
        if (_selected.contains(student.id)) student,
    ];
    if (selected.isEmpty) return;
    widget.onCredentials?.call(selected);
  }

  void _continue() {
    final selected = [
      for (final student in widget.students)
        if (_selected.contains(student.id)) student,
    ];
    if (selected.isEmpty) return;
    widget.onContinue?.call(selected, _body.text).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final total = widget.students.length;
    final preview = _preview();
    final canContinue = _selected.isNotEmpty && _body.text.trim().isNotEmpty;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const IconTile(
                    iconName: RaqimIcons.edit,
                    color: AppColors.teal,
                    size: 40,
                    iconSize: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'رسالة مخصصة ($total)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.h3,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                  if (total > 1 &&
                      hasAnyAbility(context, const ['messagesExport'])) ...[
                    IconButton(
                      key: const Key('custom-message-settings'),
                      onPressed: () {
                        final router = GoRouter.of(context);
                        Navigator.of(context).pop();
                        router.push('/admin/whatsapp-settings');
                      },
                      icon: const Icon(Icons.settings_outlined, size: 20),
                      tooltip: 'إعدادات واتساب',
                    ),
                  ],
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'إغلاق',
                  ),
                ],
              ),
              if (widget.scopeLabel?.trim().isNotEmpty ?? false) ...[
                const SizedBox(height: 2),
                Text(
                  widget.scopeLabel!.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: tokens.textMuted,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                key: const Key('custom-message-body'),
                controller: _body,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(hintText: 'اكتب الرسالة…'),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (widget.onCredentials != null &&
                      hasAnyAbility(context, const ['messagesExport']))
                    AppChip(
                      key: const Key('custom-message-credentials'),
                      label: 'بيانات الدخول',
                      icon: Icons.key_outlined,
                      tone: ChipTone.green,
                      onTap: _openCredentials,
                    ),
                  for (final token in MessageTemplate.tokens)
                    AppChip(
                      label: token.label,
                      icon: Icons.add,
                      tone: ChipTone.teal,
                      onTap: () => _insertToken(token),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    'معاينة',
                    style: RaqimType.styleOf(
                      RaqimType.title,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_selected.length} محدد',
                    style: RaqimType.styleOf(
                      RaqimType.label,
                      color: tokens.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              AppCard(
                radius: RaqimRadii.md,
                color: tokens.surfaceSubtle,
                borderColor: tokens.borderStructural,
                padding: const EdgeInsets.all(12),
                child: Text(
                  preview.isEmpty ? 'ستظهر الرسالة هنا' : preview,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: preview.isEmpty
                        ? tokens.textMuted
                        : tokens.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('custom-message-search'),
                controller: _search,
                decoration: InputDecoration(
                  hintText: 'ابحث بالاسم أو الرقم أو الباركود',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'مسح',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: _search.clear,
                        ),
                ),
              ),
              const SizedBox(height: 4),
              Flexible(
                child: FutureBuilder<Map<int, List<WhatsAppPhone>>>(
                  future: _phones,
                  builder: (context, snapshot) {
                    final phones = snapshot.data ?? const {};
                    final rows = [
                      for (final student in widget.students)
                        if (_matches(student, phones)) student,
                    ];
                    if (rows.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 22),
                        child: Text(
                          'لا نتائج',
                          textAlign: TextAlign.center,
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: tokens.textMuted,
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: rows.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        color: tokens.borderStructural,
                      ),
                      itemBuilder: (context, index) {
                        final student = rows[index];
                        final meta = [
                          if (student.teamNames.trim().isNotEmpty)
                            student.teamNames.trim(),
                          if (student.barcode.trim().isNotEmpty)
                            student.barcode.trim(),
                        ].join(' · ');
                        return CheckboxListTile(
                          key: ValueKey('custom-message-student-${student.id}'),
                          value: _selected.contains(student.id),
                          onChanged: (value) {
                            setState(() {
                              if (value == true) {
                                _selected.add(student.id);
                              } else {
                                _selected.remove(student.id);
                              }
                            });
                          },
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          shape: RaqimRadii.squircle(RaqimRadii.sm),
                          title: Text(
                            student.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.bodySm,
                              color: tokens.textPrimary,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                          subtitle: meta.isEmpty
                              ? null
                              : Text(
                                  meta,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: RaqimType.styleOf(
                                    RaqimType.caption,
                                    color: tokens.textMuted,
                                  ),
                                ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              AppButton(
                // One selected student is launched straight into WhatsApp, so
                // the action must not promise a numbers step that never appears.
                label: _selected.length == 1
                    ? 'فتح واتساب'
                    : 'متابعة إلى الأرقام (${_selected.length})',
                icon: _selected.length == 1
                    ? Icons.open_in_new
                    : Icons.arrow_forward,
                onPressed: canContinue ? _continue : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _preview() {
    for (final student in widget.students) {
      if (!_selected.contains(student.id)) continue;
      return MessageTemplate.render(_body.text, _dataFor(student));
    }
    return _body.text;
  }
}
