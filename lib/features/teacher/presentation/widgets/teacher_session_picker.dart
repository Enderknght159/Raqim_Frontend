import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../admin/data/admin_repository.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/widgets/course_metrics_panel.dart';
import '../../domain/teacher_models.dart';

/// Course-first, session-second picker. The teacher must pick the course
/// before the session so two sessions on the same day in different courses are
/// never confused.
Future<TeacherSessionSelection?> showTeacherSessionPicker(
  BuildContext context, {
  required AdminRepository repository,
  required TeacherSessionSelection? current,
}) {
  return showAppSheet<TeacherSessionSelection>(
    context: context,
    maxWidth: 640,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _TeacherSessionPickerSheet(repository: repository, current: current),
  );
}

class _TeacherSessionPickerSheet extends StatefulWidget {
  const _TeacherSessionPickerSheet({required this.repository, this.current});

  final AdminRepository repository;
  final TeacherSessionSelection? current;

  @override
  State<_TeacherSessionPickerSheet> createState() =>
      _TeacherSessionPickerSheetState();
}

class _TeacherSessionPickerSheetState
    extends State<_TeacherSessionPickerSheet> {
  late Future<List<AdminCourseSummary>> _coursesFuture;
  AdminCourseSummary? _course;
  Future<List<AdminSessionRow>>? _sessionsFuture;

  @override
  void initState() {
    super.initState();
    _coursesFuture = widget.repository.courses();
    _course = widget.current?.course;
    if (_course != null) {
      _sessionsFuture = widget.repository.courseSessions(_course!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottom),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (_course != null)
                  IconButton(
                    tooltip: 'رجوع إلى الدورات',
                    onPressed: () => setState(() {
                      _course = null;
                      _sessionsFuture = null;
                    }),
                    icon: const RaqimIcon(
                      RaqimIcons.arrowRight,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ),
                Expanded(
                  child: Text(
                    _course == null ? 'اختر الدورة' : 'اختر الجلسة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.title,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _course == null
                  ? 'الدورة أولًا، ثم الجلسة — لتجنّب جلسات متشابهة في دورات مختلفة.'
                  : _course!.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: RaqimType.styleOf(
                _course == null ? RaqimType.bodySm : RaqimType.label,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: _course == null ? _courses(context) : _sessions(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _courses(BuildContext context) {
    return FutureBuilder<List<AdminCourseSummary>>(
      future: _coursesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorRetry(
            message: 'تعذّر تحميل الدورات',
            onRetry: () => setState(() {
              _coursesFuture = widget.repository.courses();
            }),
          );
        }
        final courses = snapshot.data ?? const <AdminCourseSummary>[];
        if (courses.isEmpty) {
          return const EmptyState(
            title: 'لا دورات متاحة',
            message: 'لم تُنشأ دورات في المسجد بعد.',
            iconName: RaqimIcons.book,
          );
        }
        return ListView.separated(
          shrinkWrap: true,
          itemCount: courses.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final course = courses[index];
            return AppCard(
              radius: 18,
              color: AppColors.surfaceCard,
              borderColor: AppColors.borderStructural,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () {
                setState(() {
                  _course = course;
                  _sessionsFuture = widget.repository.courseSessions(course.id);
                });
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          course.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RaqimType.styleOf(
                            RaqimType.body,
                            color: AppColors.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        // Icon + number instead of repeating «جلسة»/«طالب» in
                        // every row; the words live in the tooltips.
                        Wrap(
                          spacing: 10,
                          runSpacing: 2,
                          children: [
                            IconCount(
                              icon: Icons.event_note_outlined,
                              value: course.sessionsCount,
                              tooltip: 'عدد الجلسات',
                            ),
                            IconCount(
                              icon: Icons.groups_outlined,
                              value: course.studentsCount,
                              tooltip: 'عدد الطلاب',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppChip(
                    label: course.isActive ? 'نشطة' : 'منتهية',
                    tone: course.isActive ? ChipTone.green : ChipTone.neutral,
                  ),
                  const SizedBox(width: 6),
                  const RaqimIcon(
                    RaqimIcons.chevLeft,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _sessions(BuildContext context) {
    return FutureBuilder<List<AdminSessionRow>>(
      future: _sessionsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorRetry(
            message: 'تعذّر تحميل الجلسات',
            onRetry: () => setState(() {
              _sessionsFuture = widget.repository.courseSessions(_course!.id);
            }),
          );
        }
        // Teacher-facing order: newest first, then the highest session index.
        final sessions = [...(snapshot.data ?? const <AdminSessionRow>[])]
          ..sort((a, b) {
            final byDate = b.date.compareTo(a.date);
            return byDate != 0 ? byDate : b.index.compareTo(a.index);
          });
        if (sessions.isEmpty) {
          return const EmptyState(
            title: 'لا جلسات في هذه الدورة',
            message: 'اطلب من الإدارة إنشاء جلسة أولًا.',
            iconName: RaqimIcons.calendar,
          );
        }
        return ListView.separated(
          shrinkWrap: true,
          itemCount: sessions.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final session = sessions[index];
            final selected = widget.current?.session.id == session.id;
            return AppCard(
              radius: 18,
              color: selected ? AppColors.greenTint : AppColors.surfaceCard,
              borderColor: selected
                  ? AppColors.greenDeep
                  : AppColors.borderStructural,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => Navigator.of(context).pop(
                TeacherSessionSelection(course: _course!, session: session),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'الجلسة ${session.index}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RaqimType.styleOf(
                            RaqimType.body,
                            color: selected
                                ? AppColors.greenDeep
                                : AppColors.textPrimary,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _dateLabel(session.date),
                          maxLines: 1,
                          textDirection: TextDirection.ltr,
                          style: RaqimType.styleOf(
                            RaqimType.caption,
                            color: selected
                                ? AppColors.greenDeep
                                : AppColors.textSecondary,
                          ).copyWith(fontFeatures: RaqimType.tabularFigures),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppChip(
                    label: '${session.present}/${session.total}',
                    iconName: RaqimIcons.userCheck,
                    tone: ChipTone.teal,
                  ),
                  const SizedBox(width: 6),
                  if (selected)
                    const RaqimIcon(
                      RaqimIcons.checkCircle,
                      size: 20,
                      color: AppColors.greenDeep,
                    )
                  else
                    const RaqimIcon(
                      RaqimIcons.chevLeft,
                      size: 20,
                      color: AppColors.textMuted,
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _dateLabel(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}

class _ErrorRetry extends StatelessWidget {
  const _ErrorRetry({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          AppButton(
            label: 'إعادة المحاولة',
            iconName: RaqimIcons.refresh,
            variant: AppButtonVariant.secondary,
            expand: false,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
