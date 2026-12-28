import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/sheet_search_field.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/admin_repository.dart';
import '../../domain/admin_models.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_session_message_builder.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';
import 'package:raqim/features/whatsapp/presentation/sheets/whatsapp_send_sheet.dart';

Future<int?> showAbsenceNoticeSheet(
  BuildContext context, {
  required int sessionId,
  required List<AdminSessionMember> absentees,
  required AdminRepository repository,
  AdminSessionRow? sessionRow,
  List<AdminSessionMember>? members,
}) {
  return showAppSheet<int>(
    context: context,
    maxWidth: 640,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => AbsenceNoticeSheet(
      sessionId: sessionId,
      absentees: absentees,
      repository: repository,
      sessionRow: sessionRow,
      members: members,
    ),
  );
}

class AbsenceNoticeSheet extends StatefulWidget {
  const AbsenceNoticeSheet({
    super.key,
    required this.sessionId,
    required this.absentees,
    required this.repository,
    this.sessionRow,
    this.members,
  });

  final int sessionId;
  final List<AdminSessionMember> absentees;
  final AdminRepository repository;
  final AdminSessionRow? sessionRow;
  final List<AdminSessionMember>? members;

  @override
  State<AbsenceNoticeSheet> createState() => _AbsenceNoticeSheetState();
}

class _AbsenceNoticeSheetState extends State<AbsenceNoticeSheet> {
  late final Set<int> _selected = {
    for (final a in widget.absentees) a.studentId,
  };
  final _search = TextEditingController();
  String _query = '';
  var _loading = false;

  var _whatsAppLoading = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<AdminSessionMember> get _visible {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.absentees;
    return [
      for (final a in widget.absentees)
        if (a.name.toLowerCase().contains(q)) a,
    ];
  }

  bool get _allVisibleSelected {
    final visible = _visible;
    return visible.isNotEmpty &&
        visible.every((a) => _selected.contains(a.studentId));
  }

  Future<void> _send() async {
    if (_selected.isEmpty || _loading) return;
    setState(() => _loading = true);
    final count = await widget.repository.sendAbsenceNotices(
      sessionId: widget.sessionId,
      studentIds: _selected.toList(),
    );
    if (!mounted) return;
    Navigator.of(context).pop(count);
  }

  Future<void> _sendWhatsApp() async {
    if (_selected.isEmpty || _whatsAppLoading || _loading) return;
    setState(() => _whatsAppLoading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repo = widget.repository;
      final row = widget.sessionRow ?? await repo.sessionRow(widget.sessionId);
      final members =
          widget.members ?? await repo.sessionMembers(widget.sessionId);
      final settings = await WhatsAppStore.instance.loadSettings();
      final roster = [...members];
      final known = members.map((m) => m.studentId).toSet();
      for (final a in widget.absentees) {
        if (known.add(a.studentId)) roster.add(a);
      }
      final courseName = row.courseName.trim();
      final groups = await WhatsAppSessionMessageBuilder(repo).build(
        sessionId: widget.sessionId,
        courseName: courseName.isEmpty ? 'الجلسة' : courseName,
        dateLabel: formatDate(row.date),
        members: roster,
        attendance: const [],
        records: const [],
        studentIds: _selected,
        linksByStudent: null,
        includeLinks: settings.linksEnabled,
        allPhones: settings.allPhonesDefault,
        applyAbsenceThreshold: false,
      );
      if (!mounted) return;
      if (groups.isEmpty) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('لا يوجد رقم مؤهل')));
        return;
      }
      setState(() => _whatsAppLoading = false);
      await showWhatsAppSendSheet(
        context,
        recipients: const [],
        groups: groups,
        scope: WhatsAppMessageScope.session,
        title: 'إشعارات الغياب',
      );
    } on Object catch (error) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('تعذر تجهيز رسائل واتساب: $error')),
        );
    } finally {
      if (mounted && _whatsAppLoading) {
        setState(() => _whatsAppLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.campaign_outlined, color: tokens.info),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'إشعارات الغياب',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              StatusBadge(
                label: '${widget.absentees.length} غائب',
                color: widget.absentees.isEmpty
                    ? tokens.textMuted
                    : tokens.danger,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (widget.absentees.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'لا غياب في هذه الجلسة',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            )
          else ...[
            SheetSearchField(
              key: const ValueKey('absence-search'),
              controller: _search,
              hint: 'ابحث بالاسم',
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                TextButton(
                  onPressed: _visible.isEmpty
                      ? null
                      : () => setState(() {
                          final visible = _visible;
                          if (_allVisibleSelected) {
                            _selected.removeAll(
                              visible.map((a) => a.studentId),
                            );
                          } else {
                            _selected.addAll(visible.map((a) => a.studentId));
                          }
                        }),
                  child: Text(
                    _query.trim().isEmpty
                        ? (_allVisibleSelected
                              ? 'إلغاء تحديد الكل'
                              : 'تحديد الكل')
                        : (_allVisibleSelected
                              ? 'إلغاء تحديد الظاهر'
                              : 'تحديد الظاهر'),
                  ),
                ),
                const Spacer(),
                Text(
                  '${_selected.length} من ${widget.absentees.length}',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: tokens.textMuted,
                  ),
                ),
              ],
            ),
            Flexible(
              child: _visible.isEmpty
                  ? SizedBox(
                      height: 72,
                      child: Center(
                        child: Text(
                          'لا نتائج',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: tokens.textMuted),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: _visible.length,
                      itemBuilder: (context, i) {
                        final a = _visible[i];
                        return CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: _selected.contains(a.studentId),
                          title: Text(a.name),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _selected.add(a.studentId);
                            } else {
                              _selected.remove(a.studentId);
                            }
                          }),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 10),
            AppButton(
              label: _loading
                  ? 'جارِ الإرسال…'
                  : 'إرسال الإشعارات (${_selected.length})',
              icon: Icons.send_outlined,
              loading: _loading,
              onPressed: _selected.isEmpty ? null : _send,
            ),
            const SizedBox(height: 8),
            AppButton(
              label: _whatsAppLoading
                  ? 'جارِ تجهيز واتساب…'
                  : 'إرسال عبر واتساب (${_selected.length})',
              icon: Icons.chat_bubble_outline,
              variant: AppButtonVariant.secondary,
              loading: _whatsAppLoading,
              onPressed: _selected.isEmpty || _loading ? null : _sendWhatsApp,
            ),
          ],
        ],
      ),
    );
  }
}
