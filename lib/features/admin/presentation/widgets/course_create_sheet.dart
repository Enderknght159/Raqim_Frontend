import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../admin_shell.dart';
import 'course_criteria_fields.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';

/// Opens the «دورة جديدة» sheet. Returns the new course id when created.
Future<int?> showCourseCreateSheet(BuildContext context) {
  return showAppSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const CourseCreateSheet(),
  );
}

class CourseCreateSheet extends StatefulWidget {
  const CourseCreateSheet({super.key});

  @override
  State<CourseCreateSheet> createState() => _CourseCreateSheetState();
}

class _CourseCreateSheetState extends State<CourseCreateSheet> {
  final TextEditingController _name = TextEditingController();

  // Same defaults the API applies to a new course.
  int _goodPoints = 5;
  int _veryGoodPoints = 10;
  int _excellentPoints = 15;
  int _certificatePoints = 100;
  String _error = '';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'أدخل اسم الدورة');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final now = DateTime.now();
    try {
      final id = await AdminRepositoryScope.of(context).addCourse(
        name,
        now,
        now.add(const Duration(days: 60)),
        goodPoints: _goodPoints,
        veryGoodPoints: _veryGoodPoints,
        excellentPoints: _excellentPoints,
        certificatePoints: _certificatePoints,
      );
      if (!mounted) return;
      Navigator.of(context).pop(id);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'تعذر إنشاء الدورة. تحقق من الاتصال وحاول مرة أخرى.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: 28 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('دورة جديدة', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'اسم الدورة'),
            ),
            const SizedBox(height: 16),
            CourseCriteriaFields(
              goodPoints: _goodPoints,
              veryGoodPoints: _veryGoodPoints,
              excellentPoints: _excellentPoints,
              certificatePoints: _certificatePoints,
              onGoodPointsChanged: (v) => setState(() => _goodPoints = v),
              onVeryGoodPointsChanged: (v) =>
                  setState(() => _veryGoodPoints = v),
              onExcellentPointsChanged: (v) =>
                  setState(() => _excellentPoints = v),
              onCertificatePointsChanged: (v) =>
                  setState(() => _certificatePoints = v),
            ),
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                _error,
                style: RaqimType.styleOf(
                  RaqimType.bodySm,
                  color: tokens.dangerText,
                ),
              ),
            ],
            const SizedBox(height: 16),
            AppButton(label: 'إنشاء', onPressed: _saving ? null : _create),
          ],
        ),
      ),
    );
  }
}
