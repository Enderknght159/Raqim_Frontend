import 'package:flutter/material.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_recipient_resolver.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_colors.dart';
import 'package:raqim/features/whatsapp/presentation/widgets/whatsapp_action.dart';

Future<void> showStudentPhonesSheet(
  BuildContext context,
  AdminRepository repository,
  List<AdminStudentRow> students, {
  String? message,
  String? title,
  WhatsAppPhoneBook? phoneBook,
  Future<bool> Function(Uri)? launcher,
}) {
  return showAppSheet<void>(
    context: context,
    maxWidth: 520,
    builder: (sheetContext) => StudentPhonesSheet(
      repository: repository,
      students: students,
      message: message,
      title: title,
      phoneBook: phoneBook,
      launcher: launcher,
    ),
  );
}

class StudentPhonesSheet extends StatefulWidget {
  const StudentPhonesSheet({
    super.key,
    required this.repository,
    required this.students,
    this.message,
    this.title,
    this.phoneBook,
    this.launcher,
  });

  final AdminRepository repository;
  final List<AdminStudentRow> students;
  final String? message;
  final String? title;
  final WhatsAppPhoneBook? phoneBook;
  final Future<bool> Function(Uri)? launcher;

  @override
  State<StudentPhonesSheet> createState() => _StudentPhonesSheetState();
}

class _StudentPhonesSheetState extends State<StudentPhonesSheet> {
  late final WhatsAppPhoneBook _book;
  late final Future<Map<int, List<WhatsAppPhone>>> _phones;

  @override
  void initState() {
    super.initState();
    // Reuse the composer's book when it hands one over: its cache already has
    // every phone (including empty results), so opening the sheet does not
    // re-read a profile per student to discover the same emptiness.
    _book = widget.phoneBook ?? WhatsAppPhoneBook(widget.repository);
    _phones = _book.numbersForStudents([
      for (final student in widget.students) student.id,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final singleName = widget.students.length == 1
        ? widget.students.first.name.trim()
        : '';
    final title =
        widget.title ??
        (singleName.isNotEmpty ? 'أرقام $singleName' : 'الأرقام');

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: WhatsAppColors.tint,
                    borderRadius: BorderRadius.circular(tokens.radiusSmall),
                    border: Border.all(color: WhatsAppColors.border),
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline,
                    size: 20,
                    color: WhatsAppColors.dark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'إغلاق',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Flexible(
              child: FutureBuilder<Map<int, List<WhatsAppPhone>>>(
                future: _phones,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final phones = snapshot.data ?? const {};
                  if (widget.students.isEmpty) {
                    return _empty(tokens, 'لا يوجد طلاب');
                  }
                  return ListView(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    children: [
                      for (final student in widget.students)
                        _studentBlock(
                          context,
                          tokens,
                          student,
                          phones[student.id] ?? const [],
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _studentBlock(
    BuildContext context,
    AppTokens tokens,
    AdminStudentRow student,
    List<WhatsAppPhone> phones,
  ) {
    final showName = widget.students.length > 1;
    // `/phones` carries the student's own name/teams; prefer it when the row
    // handed in is nameless (e.g. a stale list row), and never fetch again.
    final identity = _book.identityFor(student.id);
    final name = student.name.trim().isNotEmpty
        ? student.name.trim()
        : (identity?.name.trim() ?? '');
    final teamNames = identity?.teamNames ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showName || teamNames.isNotEmpty) ...[
            const SizedBox(height: 4),
            if (showName)
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            if (teamNames.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  teamNames,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
              ),
            const SizedBox(height: 2),
          ],
          if (phones.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.phone_disabled_outlined,
                    size: 18,
                    color: tokens.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'لا يوجد رقم',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
                  ),
                ],
              ),
            )
          else
            for (final phone in phones)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  phone.label == WhatsAppPhoneBook.studentLabel
                      ? Icons.school_outlined
                      : Icons.person_outline,
                  size: 20,
                  color: tokens.textSecondary,
                ),
                title: Text(
                  phone.e164,
                  textDirection: TextDirection.ltr,
                  softWrap: true,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  phone.isPrimary ? '${phone.label} · أساسي' : phone.label,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
                trailing: WhatsAppAction(
                  phone: phone.e164,
                  text: (widget.message?.isEmpty ?? true)
                      ? null
                      : widget.message,
                  iconOnly: true,
                  tooltip: 'فتح واتساب',
                  launcher: widget.launcher,
                  defaultCountryCode: '+963',
                ),
              ),
        ],
      ),
    );
  }

  Widget _empty(AppTokens tokens, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.person_off_outlined, size: 30, color: tokens.textMuted),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
          ),
        ],
      ),
    );
  }
}
