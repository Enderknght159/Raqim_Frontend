import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/date_grouped_list.dart' show defaultDayLabel;
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/responsive_page.dart';
import '../admin_shell.dart';

/// E13 — Audit log (trial: derived recent writes; restore needs the server).
/// Grouped by date with kind filter + free search.
class AdminAuditScreen extends StatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  State<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

typedef _Write = ({
  String model,
  String action,
  String description,
  DateTime when,
  int recordId,
});

class _DayMarker {
  const _DayMarker(this.day);
  final DateTime day;
}

class _AdminAuditScreenState extends State<AdminAuditScreen> {
  final _search = TextEditingController();
  String? _modelFilter;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('التدقيق')),
      body: AsyncSection<List<_Write>>(
        cacheKey: 'admin-audit',
        cacheTtl: const Duration(seconds: 15),
        load: () => AdminRepositoryScope.of(context).recentWrites(),
        skeleton: const _AuditSkeleton(),
        errorBuilder: (context, retry) => Padding(
          padding: const EdgeInsets.all(16),
          child: SectionError(
            onRetry: retry,
            message: 'تعذر تحميل سجل التدقيق',
          ),
        ),
        builder: (context, writes) {
          if (writes.isEmpty) {
            return const EmptyState(
              title: 'لا سجلات',
              icon: Icons.history_outlined,
              message: 'لا توجد كتابات بعد',
            );
          }
          final models = writes.map((w) => w.model).toSet().toList();
          final q = _search.text.trim().toLowerCase();
          final visible = writes.where((w) {
            if (_modelFilter != null && w.model != _modelFilter) return false;
            if (q.isEmpty) return true;
            return w.description.toLowerCase().contains(q) ||
                w.model.toLowerCase().contains(q);
          }).toList();
          final entries = _groupByDay(visible);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'بحث في السجل',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  children: [
                    AppChip(
                      label: 'الكل',
                      selected: _modelFilter == null,
                      onTap: () => setState(() => _modelFilter = null),
                    ),
                    const SizedBox(width: 8),
                    for (final m in models) ...[
                      AppChip(
                        label: _modelLabel(m),
                        selected: _modelFilter == m,
                        onTap: () => setState(() => _modelFilter = m),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? Center(
                        child: Text(
                          'لا نتائج',
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    : ResponsivePage(
                        maxWidth: 1200,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                          itemCount: entries.length,
                          itemBuilder: (context, i) {
                            final entry = entries[i];
                            if (entry is _DayMarker) {
                              return _dayHeader(entry.day);
                            }
                            return _row(context, entry as _Write);
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Flattens the newest-first list into day headers + rows for a lazy list.
  List<Object> _groupByDay(List<_Write> items) {
    final entries = <Object>[];
    DateTime? lastDay;
    for (final w in items) {
      final d = w.when;
      final day = DateTime(d.year, d.month, d.day);
      if (lastDay != day) {
        entries.add(_DayMarker(day));
        lastDay = day;
      }
      entries.add(w);
    }
    return entries;
  }

  Widget _dayHeader(DateTime day) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 14,
            decoration: ShapeDecoration(
              color: AppColors.greenDeep,
              shape: RaqimRadii.squircle(2),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              defaultDayLabel(day),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                RaqimType.label,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, _Write w) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        radius: 16,
        borderColor: AppColors.borderStructural,
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ActionTile(action: w.action),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    w.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${_modelLabel(w.model)} · ${_actionLabel(w.action)}',
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        formatTime(w.when),
                        textDirection: TextDirection.ltr,
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: AppColors.textSecondary,
                        ).copyWith(fontFeatures: RaqimType.tabularFigures),
                      ),
                      _idChip(w.recordId),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'استرجاع',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.restore, size: 20),
              color: AppColors.teal,
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('الاسترجاع يتطلب الخادم (مؤجّل تجريبيًا)'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _idChip(int id) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: ShapeDecoration(
        color: AppColors.soft,
        shape: RaqimRadii.squircle(8),
      ),
      child: Text(
        '#$id',
        textDirection: TextDirection.ltr,
        style: RaqimType.styleOf(
          RaqimType.caption,
          color: AppColors.textMuted,
        ).copyWith(fontFeatures: RaqimType.tabularFigures),
      ),
    );
  }

  String _actionLabel(String action) => adminAuditActionLabel(action);

  String _modelLabel(String model) => adminAuditModelLabel(model);
}

/// Leading tinted tile that encodes the write action kind.
class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.action});

  final String action;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (action) {
      'create' => (AppColors.greenTint, AppColors.greenDeep, RaqimIcons.plus),
      'update' => (AppColors.tealTint, AppColors.teal, RaqimIcons.edit),
      'delete' => (AppColors.dangerTint, AppColors.danger, RaqimIcons.trash),
      'restore' => (AppColors.soft, AppColors.textSecondary, RaqimIcons.undo),
      _ => (AppColors.soft, AppColors.textSecondary, RaqimIcons.change),
    };
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: bg,
        shape: RaqimRadii.squircle(12),
      ),
      child: RaqimIcon(icon, size: 18, color: fg),
    );
  }
}

/// Arabic label for an audit write action; unknown actions read as «تغيير».
String adminAuditActionLabel(String action) => switch (action) {
  'create' => 'إنشاء',
  'update' => 'تعديل',
  'delete' => 'حذف',
  'restore' => 'استرجاع',
  _ => 'تغيير',
};

/// Arabic label for an audited model; unknown models fall back to «سجل»
/// so a raw backend class name is never shown.
String adminAuditModelLabel(String model) => switch (model) {
  'Attendance' => 'الحضور',
  'Memorization' || 'QuranMemorization' => 'الحفظ',
  'Transaction' => 'المعاملات',
  'Recitation' => 'التلاوة',
  'MatnRecitation' || 'Matn' => 'التسميع',
  'TajweedRating' => 'التجويد',
  'RecitationTest' => 'اختبار التلاوة',
  'Exam' || 'ExamSubmission' => 'الامتحانات',
  'Certificate' || 'QuranCertificate' => 'الشهادات',
  'Student' => 'الطلاب',
  'Guardian' => 'أولياء الأمور',
  'Team' || 'TeamMember' => 'الحلقات',
  'Course' || 'CourseStudent' => 'الدورات',
  'Session' => 'الجلسات',
  'Subject' => 'المواد',
  'Level' => 'المستويات',
  'PhoneNumber' => 'أرقام الهواتف',
  _ => 'سجل',
};

/// Rough shape of the search bar, the filter chips and the first rows.
class _AuditSkeleton extends StatelessWidget {
  const _AuditSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionSkeleton(height: 40, lines: 1, showCard: false),
          SizedBox(height: 12),
          SectionSkeleton(height: 44, lines: 1),
          SizedBox(height: 8),
          SectionSkeleton(height: 44, lines: 1),
          SizedBox(height: 8),
          SectionSkeleton(height: 44, lines: 1),
        ],
      ),
    );
  }
}
