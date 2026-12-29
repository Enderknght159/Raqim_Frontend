import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/ghost_text_field.dart';
import '../../../../core/widgets/icon_toggle_group.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_confetti.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/rating_bar.dart';
import '../../../../core/widgets/responsive_scope.dart';
import '../../../../core/widgets/search_picker_field.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/permissions.dart';
import '../../../student/domain/models/student_models.dart';
import '../../../student/domain/quran_units.dart';
import '../../../student/domain/transaction_type_style.dart';
import '../../../student/presentation/widgets/quran_unit_picker.dart';
import '../../domain/admin_models.dart';
import '../admin_shell.dart';
import '../widgets/student_picker_field.dart';

/// E5 — record entry, prototype `c2-record` (full-page cover: coverH 270, deep
/// backdrop, no character, back button). Opened as a full-height modal from
/// the teacher/admin screens; the modal hosts the prototype frame itself so
/// the cover, floating bar and sheet match the prototype verbatim.
///
/// Quick (multi) record-entry: حفظ · متون · معاملة.
///
/// Teacher mode may pass [initialStudent], a restricted [allowedKinds] set and
/// an [onSaved] callback so the roster can refresh after each save.
Future<void> showRecordEntrySheet(
  BuildContext context,
  int sessionId, {
  AdminStudentRow? initialStudent,
  List<RecordEntryKind>? allowedKinds,
  bool teacherMode = false,
  VoidCallback? onSaved,
}) {
  final data = ResponsiveScope.of(context);
  // Same host rule as `showAppSheet`: compact portrait gets the modal sheet,
  // rail/expanded (and dense windows) get a centred dialog card.
  if (data.isCompact && !data.dense) {
    return showRaqimSheet<void>(
      context: context,
      builder: (sheetContext) {
        final media = MediaQuery.of(sheetContext);
        // The sheet route lays the builder at the bottom; restore the
        // status-bar inset so the cover and floating bar sit where the
        // prototype puts them.
        return MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(top: media.viewPadding.top),
          ),
          child: SizedBox.expand(
            child: _RecordEntrySheet(
              sessionId: sessionId,
              initialStudent: initialStudent,
              allowedKinds: allowedKinds,
              teacherMode: teacherMode,
              onSaved: onSaved,
            ),
          ),
        );
      },
    );
  }

  final size = MediaQuery.sizeOf(context);
  return showRaqimDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.none,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 720,
          maxHeight: size.height * 0.92,
        ),
        child: Material(
          color: Colors.transparent,
          shape: RaqimRadii.squircle(RaqimRadii.r7),
          clipBehavior: Clip.antiAlias,
          child: _RecordEntrySheet(
            sessionId: sessionId,
            initialStudent: initialStudent,
            allowedKinds: allowedKinds,
            teacherMode: teacherMode,
            onSaved: onSaved,
          ),
        ),
      ),
    ),
  );
}

enum RecordEntryKind { memorization, matn, transaction }

class _RecordEntrySheet extends StatefulWidget {
  const _RecordEntrySheet({
    required this.sessionId,
    this.initialStudent,
    this.allowedKinds,
    this.teacherMode = false,
    this.onSaved,
  });

  final int sessionId;
  final AdminStudentRow? initialStudent;
  final List<RecordEntryKind>? allowedKinds;
  final bool teacherMode;
  final VoidCallback? onSaved;

  @override
  State<_RecordEntrySheet> createState() => _RecordEntrySheetState();
}

class _RecordEntrySheetState extends State<_RecordEntrySheet> {
  late RecordEntryKind _kind;
  AdminStudentRow? _student;
  int _rating = 3;
  List<QuranUnit> _units = const [];
  AdminTeacherRow? _reciter;
  final _lastVerse = TextEditingController();
  AdminTeacherRow? _teacher;
  final _txValue = TextEditingController();
  final _txDesc = TextEditingController();
  String _txType = 'reward';
  int? _matnId;

  List<AdminContentItem> _matns = const [];
  List<AdminTeacherRow> _teachers = const [];
  bool _loading = true;
  bool _saving = false;
  String? _feedback;
  bool _feedbackOk = true;
  String? _loadError;

  /// Incremented on every validation / save error so [RaqimShake] replays.
  int _errorTick = 0;

  List<RecordEntryKind> _allowedKinds() {
    final explicit = widget.allowedKinds;
    if (explicit != null) return explicit;
    return [
      if (canEditModule(context, 'memorization')) RecordEntryKind.memorization,
      if (canEditModule(context, 'matn')) RecordEntryKind.matn,
      if (canEditModule(context, 'points')) RecordEntryKind.transaction,
    ];
  }

  @override
  void initState() {
    super.initState();
    _student = widget.initialStudent;
    final allowed = _allowedKinds();
    _kind = allowed.isEmpty ? RecordEntryKind.memorization : allowed.first;
    _load();
  }

  bool get _needsTeachers =>
      _kind == RecordEntryKind.memorization || _kind == RecordEntryKind.matn;

  bool get _needsMatns => _kind == RecordEntryKind.matn;

  Future<void> _load() async {
    if (!mounted) return;
    final repo = AdminRepositoryScope.of(context);
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final teachers = _needsTeachers && _teachers.isEmpty
          ? await repo.teachers()
          : _teachers;
      final matns = _needsMatns && _matns.isEmpty ? await repo.matns() : _matns;
      if (!mounted) return;
      setState(() {
        _teachers = teachers;
        _matns = matns;
        if (_needsTeachers && _reciter == null && teachers.isNotEmpty) {
          _reciter = teachers.first;
        }
        if (_needsMatns) {
          _matnId ??= matns.isEmpty ? null : matns.first.id;
          if (_teacher == null && teachers.isNotEmpty) {
            _teacher = teachers.first;
          }
        }
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = '$error';
      });
    }
  }

  void _changeKind(RecordEntryKind kind) {
    if (kind == _kind) return;
    setState(() => _kind = kind);
    _load();
  }

  @override
  void dispose() {
    _lastVerse.dispose();
    _txValue.dispose();
    _txDesc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final allowed = _allowedKinds();
    return RaqimCoverScaffold(
      coverHeight: 270,
      backdrop: RaqimBackdropVariant.deep,
      title: 'إدخال سجل',
      subtitle: 'حفظ · متون · معاملة',
      showBack: true,
      cover: const _RecordEntryCover(),
      slivers: _slivers(tokens, allowed),
    );
  }

  List<Widget> _slivers(AppTokens tokens, List<RecordEntryKind> allowed) {
    if (_loading) {
      return const [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 200,
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }
    return [
      if (_loadError != null) ...[
        SliverToBoxAdapter(child: _LoadErrorNotice(error: _loadError!)),
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
      ],
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: 0,
          child: _WriteKeysBanner(allowed: allowed),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
      SliverToBoxAdapter(
        child: RaqimReveal(index: 1, child: _formCard(tokens, allowed)),
      ),
    ];
  }

  /// Prototype `.pa-card` (padding 14/12, radius 33.6) carrying the record
  /// form: kind tabs, student, kind fields, feedback, save and the «stays
  /// open» note.
  Widget _formCard(AppTokens tokens, List<RecordEntryKind> allowed) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      borderWidth: 1.5,
      radius: RaqimRadii.r5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_units.isNotEmpty) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusBadge(
                label: '${_units.length} وحدة',
                color: tokens.brand,
              ),
            ),
            const SizedBox(height: 8),
          ],
          // Type: icons only — the label of the selected one appears on the
          // side. Only the record types the account can write are shown, so
          // opening the sheet never depends on an unrelated module.
          IconToggleGroup<RecordEntryKind>(
            value: _kind,
            onChanged: _changeKind,
            options: [
              if (allowed.contains(RecordEntryKind.memorization))
                const IconToggleOption(
                  value: RecordEntryKind.memorization,
                  icon: Icons.menu_book_outlined,
                  label: 'حفظ',
                ),
              if (allowed.contains(RecordEntryKind.matn))
                const IconToggleOption(
                  value: RecordEntryKind.matn,
                  icon: Icons.format_quote_outlined,
                  label: 'متون',
                  color: AppColors.accentViolet,
                ),
              if (allowed.contains(RecordEntryKind.transaction))
                const IconToggleOption(
                  value: RecordEntryKind.transaction,
                  icon: Icons.payments_outlined,
                  label: 'معاملة',
                  color: AppColors.amber,
                ),
            ],
          ),
          const SizedBox(height: 14),
          const _FieldLabel('الطالب'),
          const SizedBox(height: 6),
          StudentPickerField(
            label: 'اختر الطالب',
            selected: _student,
            onChanged: (s) => setState(() => _student = s),
          ),
          const SizedBox(height: 14),
          ..._fields(tokens),
          if (_feedback != null) ...[
            const SizedBox(height: 12),
            RaqimShake(
              trigger: _errorTick,
              enabled: !_feedbackOk,
              child: RaqimFadePop(
                key: ValueKey(_feedback),
                child: _FeedbackNotice(ok: _feedbackOk, message: _feedback!),
              ),
            ),
          ],
          const SizedBox(height: 16),
          AppButton(
            label: _saving ? 'جارٍ الحفظ…' : 'إضافة تسجيل',
            iconName: RaqimIcons.save,
            variant: AppButtonVariant.success,
            loading: _saving,
            onPressed: _saving ? null : _submit,
          ),
          const SizedBox(height: 8),
          Text(
            'يبقى الـSheet مفتوحًا لإدخال المزيد',
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(RaqimType.label, color: tokens.textMuted),
          ),
        ],
      ),
    );
  }

  List<Widget> _fields(AppTokens tokens) {
    switch (_kind) {
      case RecordEntryKind.memorization:
        return [
          const _FieldLabel('الصفحة من خريطة الحفظ'),
          const SizedBox(height: 6),
          QuranUnitPicker(
            selected: _units,
            onChanged: (units) => setState(() => _units = units),
          ),
          const SizedBox(height: 12),
          const _FieldLabel('التقييم', hint: 'الأحدث لكل وحدة هو المعتمد'),
          const SizedBox(height: 6),
          RatingBar(
            levels: kMemorizationRatingLevels,
            value: _rating,
            onChanged: (v) => setState(() => _rating = v),
          ),
          const SizedBox(height: 12),
          const _FieldLabel('المسمِّع (افتراضي: معلم الحلقة)'),
          const SizedBox(height: 6),
          SearchPickerField<AdminTeacherRow>(
            label: 'اختر المسمِّع',
            items: _teachers,
            titleBuilder: (teacher) => teacher.name,
            subtitleBuilder: null,
            value: _reciter,
            onChanged: (teacher) => setState(() => _reciter = teacher),
          ),
        ];
      case RecordEntryKind.matn:
        return [
          const _FieldLabel('المتن'),
          const SizedBox(height: 6),
          SearchPickerField<AdminContentItem>(
            label: 'اختر المتن',
            items: _matns,
            titleBuilder: (m) => m.name,
            subtitleBuilder: (m) => m.subtitle,
            value: _matnId == null
                ? null
                : _matns.where((m) => m.id == _matnId).firstOrNull,
            onChanged: (m) => setState(() => _matnId = m.id),
          ),
          const SizedBox(height: 12),
          GhostTextField(
            controller: _lastVerse,
            ghost: '1',
            label: 'آخر بيت',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          const SizedBox(height: 12),
          const _FieldLabel('المعلم'),
          const SizedBox(height: 6),
          SearchPickerField<AdminTeacherRow>(
            label: 'اختر المعلم',
            items: _teachers,
            titleBuilder: (teacher) => teacher.name,
            subtitleBuilder: null,
            value: _teacher,
            onChanged: (teacher) => setState(() => _teacher = teacher),
          ),
        ];
      case RecordEntryKind.transaction:
        return [
          const _FieldLabel('نوع المعاملة'),
          const SizedBox(height: 6),
          IconToggleGroup<String>(
            value: _txType,
            onChanged: (v) => setState(() => _txType = v),
            options: [
              for (final t in TransactionType.values)
                IconToggleOption(
                  value: t.value,
                  icon: TransactionTypeStyle.of(t, tokens).icon,
                  label: TransactionTypeStyle.of(t, tokens).label,
                  color: TransactionTypeStyle.of(t, tokens).color,
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _txValue,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'القيمة'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _txDesc,
            decoration: const InputDecoration(labelText: 'وصف (اختياري)'),
          ),
        ];
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    final repo = AdminRepositoryScope.of(context);
    final student = _student;
    if (student == null) {
      _snack('اختر طالبًا');
      return;
    }
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      switch (_kind) {
        case RecordEntryKind.memorization:
          if (_units.isEmpty) {
            _snack('اختر صفحة من الخريطة');
            return;
          }
          if (_reciter == null) {
            _snack('اختر المسمّع');
            return;
          }
          await repo.addMemorization(
            studentId: student.id,
            sessionId: widget.sessionId,
            units: _units,
            rating: _rating,
            reciterId: _reciter!.id,
          );
          setState(() {
            _units = const [];
            _rating = 3;
          });
        case RecordEntryKind.matn:
          if (_matnId == null) {
            _snack('لا متون متاحة');
            return;
          }
          if (_teacher == null) {
            _snack('اختر المعلم');
            return;
          }
          await repo.addMatnRecitation(
            studentId: student.id,
            matnId: _matnId!,
            sessionId: widget.sessionId,
            lastVerse: int.tryParse(_lastVerse.text) ?? 1,
            teacherId: _teacher!.id,
          );
        case RecordEntryKind.transaction:
          final value = int.tryParse(_txValue.text) ?? 0;
          if (value == 0) {
            _snack('أدخل قيمة غير صفرية');
            return;
          }
          await repo.addTransaction(
            studentId: student.id,
            sessionId: widget.sessionId,
            type: _txType,
            value: value,
            description: _txDesc.text.trim().isEmpty
                ? null
                : _txDesc.text.trim(),
          );
          _txValue.clear();
          _txDesc.clear();
      }
      if (!mounted) return;
      HapticFeedback.lightImpact();
      widget.onSaved?.call();
      setState(() {
        _feedback = 'تم حفظ تسجيل ${student.name}';
        _feedbackOk = true;
      });
      unawaited(RaqimConfetti.show(context, y: 0.5));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _feedback = 'تعذّر الحفظ: $error';
        _feedbackOk = false;
        _errorTick++;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    setState(() {
      _feedback = message;
      _feedbackOk = false;
      _errorTick++;
    });
  }
}

/// Cover content for `c2-record` (`.pa-cover-inner`): `cv-title` (h1) + ONE
/// meta line, wrapped in a non-scrolling view so 320px + text scale 1.3 never
/// overflows. No badge and no cover character.
class _RecordEntryCover extends StatelessWidget {
  const _RecordEntryCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            RaqimCoverTitle(
              text: 'سجّل تسميعًا أو معاملة',
              large: true,
              maxLines: 2,
            ),
            RaqimCoverSub(text: 'الأنواع المتاحة حسب نوع الحلقة'),
          ],
        ),
      ),
    );
  }
}

/// Prototype `.r-banner` of `c2-record`: 30 px white shield tile, bold title
/// and the write keys the account's circle allows (derived from [allowed]).
class _WriteKeysBanner extends StatelessWidget {
  const _WriteKeysBanner({required this.allowed});

  final List<RecordEntryKind> allowed;

  String get _message => [
    if (allowed.contains(RecordEntryKind.memorization)) 'حفظ وتسميع ✓',
    if (allowed.contains(RecordEntryKind.transaction)) 'نقاط ✓',
    if (allowed.contains(RecordEntryKind.matn))
      'المتون ✓'
    else
      'المتون قراءة فقط',
  ].join(' · ');

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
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
              RaqimIcons.shieldCheck,
              size: 16,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مفاتيح الكتابة لحلقتك (القرآن الكريم)',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  _message,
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

/// Prototype `.pa-label` + `small`: bold ink label with an optional muted
/// hint, wrapping safely at 320px and text scale 1.3.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label, {this.hint});

  final String label;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final hintText = hint;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 2,
        children: [
          Text(
            label,
            style: RaqimType.styleOf(
              RaqimType.label,
              color: AppColors.textPrimary,
            ).copyWith(fontWeight: FontWeight.w800),
          ),
          if (hintText != null)
            Text(
              hintText,
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: AppColors.textMuted,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
        ],
      ),
    );
  }
}

/// Success / validation feedback box inside the form card.
class _FeedbackNotice extends StatelessWidget {
  const _FeedbackNotice({required this.ok, required this.message});

  final bool ok;
  final String message;

  @override
  Widget build(BuildContext context) {
    final fg = ok ? AppColors.greenDeep : AppColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: ShapeDecoration(
        color: ok ? AppColors.greenTint : AppColors.dangerTint,
        shape: RaqimRadii.squircle(RaqimRadii.r2),
      ),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_outline : Icons.error_outline,
            size: RaqimType.iconMd,
            color: fg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: fg,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Load failure notice (kept from the old sheet header).
class _LoadErrorNotice extends StatelessWidget {
  const _LoadErrorNotice({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: ShapeDecoration(
        color: AppColors.dangerTint,
        shape: RaqimRadii.squircle(RaqimRadii.r2),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline,
            size: RaqimType.iconSm,
            color: AppColors.danger,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'تعذّر تحميل بعض البيانات: $error',
              style: RaqimType.styleOf(
                RaqimType.label,
                color: AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
