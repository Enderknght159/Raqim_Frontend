import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/number_stepper.dart';
import 'package:raqim/features/admin/data/admin_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/widgets/course_create_sheet.dart';
import 'package:raqim/features/admin/presentation/widgets/course_criteria_fields.dart';
import 'package:raqim/features/admin/presentation/widgets/course_editor_sheet.dart';

/// Local fake: only the course writes used by the sheets are recorded; every
/// other repository member is never called by these tests.
class _FakeAdminRepository implements AdminRepository {
  final addCalls = <Map<String, Object?>>[];
  final updateCalls = <Map<String, Object?>>[];

  @override
  Future<int> addCourse(
    String name,
    DateTime start,
    DateTime end, {
    int goodPoints = 5,
    int veryGoodPoints = 10,
    int excellentPoints = 15,
    int certificatePoints = 100,
  }) async {
    addCalls.add({
      'name': name,
      'goodPoints': goodPoints,
      'veryGoodPoints': veryGoodPoints,
      'excellentPoints': excellentPoints,
      'certificatePoints': certificatePoints,
    });
    return 42;
  }

  @override
  Future<void> updateCourse(
    int id, {
    required String name,
    required DateTime startDate,
    required DateTime endDate,
    required int goodPoints,
    required int veryGoodPoints,
    required int excellentPoints,
    required int certificatePoints,
  }) async {
    updateCalls.add({
      'id': id,
      'name': name,
      'goodPoints': goodPoints,
      'veryGoodPoints': veryGoodPoints,
      'excellentPoints': excellentPoints,
      'certificatePoints': certificatePoints,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CriteriaHost extends StatefulWidget {
  const _CriteriaHost({
    this.good = 9,
    this.veryGood = 10,
    this.excellent = 2,
    this.certificate = 100,
  });

  final int good;
  final int veryGood;
  final int excellent;
  final int certificate;

  @override
  State<_CriteriaHost> createState() => _CriteriaHostState();
}

class _CriteriaHostState extends State<_CriteriaHost> {
  late int good = widget.good;
  late int veryGood = widget.veryGood;
  late int excellent = widget.excellent;
  late int certificate = widget.certificate;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: CourseCriteriaFields(
              goodPoints: good,
              veryGoodPoints: veryGood,
              excellentPoints: excellent,
              certificatePoints: certificate,
              onGoodPointsChanged: (v) => setState(() => good = v),
              onVeryGoodPointsChanged: (v) => setState(() => veryGood = v),
              onExcellentPointsChanged: (v) => setState(() => excellent = v),
              onCertificatePointsChanged: (v) =>
                  setState(() => certificate = v),
            ),
          ),
        ),
      ),
    );
  }
}

int _stepperValue(WidgetTester tester, int index) => tester
    .widget<NumberStepper>(find.byType(NumberStepper).at(index))
    .value;

String _fieldText(WidgetTester tester, int index) => tester
    .widget<EditableText>(find.byType(EditableText).at(index))
    .controller
    .text;

Finder _rowButton(int row, IconData icon) => find.descendant(
  of: find.byType(NumberStepper).at(row),
  matching: find.widgetWithIcon(IconButton, icon),
);

AdminCourseSummary _course({
  int id = 7,
  int goodPoints = 5,
  int veryGoodPoints = 10,
  int excellentPoints = 15,
  int certificatePoints = 100,
}) => AdminCourseSummary(
  id: id,
  name: 'دورة الحفظ',
  startDate: DateTime(2026, 1, 1),
  endDate: DateTime(2026, 3, 1),
  isActive: true,
  sessionsCount: 0,
  studentsCount: 0,
  lastSessionPresent: 0,
  lastSessionTotal: 0,
  attendancePercent: 0,
  series: const [],
  goodPoints: goodPoints,
  veryGoodPoints: veryGoodPoints,
  excellentPoints: excellentPoints,
  certificatePoints: certificatePoints,
);

void main() {
  testWidgets('renders four unbounded editable steppers without BR-304', (
    tester,
  ) async {
    await tester.pumpWidget(const _CriteriaHost());

    expect(
      find.text('نقاط الحفظ حسب تقييم التسميع ونقاط الشهادة لكل جزء.'),
      findsOneWidget,
    );
    expect(find.textContaining('BR-304'), findsNothing);
    expect(find.byType(NumberStepper), findsNWidgets(4));
    for (final stepper in tester.widgetList<NumberStepper>(
      find.byType(NumberStepper),
    )) {
      expect(stepper.min, 0);
      expect(stepper.max, isNull);
      expect(stepper.editable, isTrue);
    }
  });

  testWidgets('+ goes past 10 and − stops at 0 then disables', (tester) async {
    await tester.pumpWidget(const _CriteriaHost());

    // Good: 9 → 10 → 11.
    expect(_stepperValue(tester, 0), 9);
    await tester.tap(_rowButton(0, Icons.add_rounded));
    await tester.pump();
    expect(_stepperValue(tester, 0), 10);
    await tester.tap(_rowButton(0, Icons.add_rounded));
    await tester.pump();
    expect(_stepperValue(tester, 0), 11);
    expect(_fieldText(tester, 0), '11');

    // Certificate: 100 → 101 (no stop at the old caps).
    await tester.tap(_rowButton(3, Icons.add_rounded));
    await tester.pump();
    expect(_stepperValue(tester, 3), 101);

    // Excellent: 2 → 1 → 0, then − disables.
    await tester.tap(_rowButton(2, Icons.remove_rounded));
    await tester.pump();
    await tester.tap(_rowButton(2, Icons.remove_rounded));
    await tester.pump();
    expect(_stepperValue(tester, 2), 0);
    expect(_fieldText(tester, 2), '0');
    expect(
      tester.widget<IconButton>(_rowButton(2, Icons.remove_rounded)).onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('typed large values stay in sync with the +/− buttons', (
    tester,
  ) async {
    await tester.pumpWidget(const _CriteriaHost());

    await tester.enterText(find.byType(TextField).at(3), '1000000');
    await tester.pump();
    expect(_stepperValue(tester, 3), 1000000);
    expect(_fieldText(tester, 3), '1000000');

    await tester.tap(_rowButton(3, Icons.add_rounded));
    await tester.pump();
    expect(_stepperValue(tester, 3), 1000001);
    expect(_fieldText(tester, 3), '1000001');

    await tester.tap(_rowButton(3, Icons.remove_rounded));
    await tester.pump();
    expect(_stepperValue(tester, 3), 1000000);
    expect(_fieldText(tester, 3), '1000000');

    // Clearing is temporary and restores the valid value on blur.
    await tester.enterText(find.byType(TextField).at(3), '');
    await tester.pump();
    expect(_fieldText(tester, 3), '');
    expect(_stepperValue(tester, 3), 1000000);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(_fieldText(tester, 3), '1000000');
    expect(_stepperValue(tester, 3), 1000000);
  });

  testWidgets('large numbers are never clipped and never overflow at 360px', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const _CriteriaHost(
        good: 500,
        veryGood: 10000,
        excellent: 100000,
        certificate: 1000000,
      ),
    );
    expect(tester.takeException(), isNull);

    final fields = find.byType(TextField);
    for (final entry in {
      0: '500',
      1: '10000',
      3: '1000000',
    }.entries) {
      final field = tester.widget<TextField>(fields.at(entry.key));
      final size = tester.getSize(fields.at(entry.key));
      final painter = TextPainter(
        text: TextSpan(text: entry.value, style: field.style),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout();
      expect(
        size.width,
        greaterThanOrEqualTo(painter.width + 12),
        reason: 'field for ${entry.value} must fit its digits',
      );
    }
  });

  testWidgets('create sheet saves 500 / 10000 / 1000000 through the repo', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1200);
    addTearDown(tester.view.reset);

    final fake = _FakeAdminRepository();
    int? createdId;
    await tester.pumpWidget(
      AdminRepositoryScope(
        repository: fake,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      createdId = await showCourseCreateSheet(context);
                    },
                    child: const Text('فتح إنشاء دورة'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('فتح إنشاء دورة'));
    await tester.pumpAndSettle();
    expect(find.text('دورة جديدة'), findsOneWidget);
    expect(find.textContaining('BR-304'), findsNothing);
    expect(find.byType(NumberStepper), findsNWidgets(4));

    await tester.enterText(find.byType(TextField).first, 'دورة النقاط الكبيرة');
    // Criteria fields follow the name field: good, very good, excellent, cert.
    await tester.enterText(find.byType(TextField).at(1), '500');
    await tester.enterText(find.byType(TextField).at(2), '10000');
    await tester.enterText(find.byType(TextField).at(3), '1000000');
    await tester.enterText(find.byType(TextField).at(4), '250000');
    await tester.pump();

    // EditableText index 0 is the course name; criteria are 1..4.
    expect(_fieldText(tester, 1), '500');
    expect(_fieldText(tester, 2), '10000');
    expect(_fieldText(tester, 3), '1000000');
    expect(_fieldText(tester, 4), '250000');

    await tester.ensureVisible(find.text('إنشاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إنشاء'));
    await tester.pumpAndSettle();

    expect(fake.addCalls, hasLength(1));
    expect(fake.addCalls.single, {
      'name': 'دورة النقاط الكبيرة',
      'goodPoints': 500,
      'veryGoodPoints': 10000,
      'excellentPoints': 1000000,
      'certificatePoints': 250000,
    });
    expect(createdId, 42);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit sheet saves 1000000 and shows it in full when reopened', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1400);
    addTearDown(tester.view.reset);

    final fake = _FakeAdminRepository();
    var current = _course();
    await tester.pumpWidget(
      AdminRepositoryScope(
        repository: fake,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () => showCourseEditorSheet(
                      context,
                      course: current,
                    ),
                    child: const Text('فتح التعديل'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('فتح التعديل'));
    await tester.pumpAndSettle();
    expect(find.text('تعديل الدورة'), findsOneWidget);
    expect(find.textContaining('BR-304'), findsNothing);

    await tester.enterText(find.byType(TextField).at(1), '10000');
    await tester.enterText(find.byType(TextField).at(2), '500');
    await tester.enterText(find.byType(TextField).at(3), '1000000');
    await tester.enterText(find.byType(TextField).at(4), '1000000');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    await tester.ensureVisible(find.text('حفظ التعديلات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ التعديلات'));
    await tester.pumpAndSettle();

    expect(fake.updateCalls, hasLength(1));
    final saved = fake.updateCalls.single;
    expect(saved['id'], 7);
    expect(saved['goodPoints'], 10000);
    expect(saved['veryGoodPoints'], 500);
    expect(saved['excellentPoints'], 1000000);
    expect(saved['certificatePoints'], 1000000);
    expect(tester.takeException(), isNull);

    // Reopen with the saved values: they are shown in full, not clamped.
    current = _course(
      goodPoints: saved['goodPoints'] as int,
      veryGoodPoints: saved['veryGoodPoints'] as int,
      excellentPoints: saved['excellentPoints'] as int,
      certificatePoints: saved['certificatePoints'] as int,
    );
    await tester.tap(find.text('فتح التعديل'));
    await tester.pumpAndSettle();
    expect(_fieldText(tester, 1), '10000');
    expect(_fieldText(tester, 2), '500');
    expect(_fieldText(tester, 3), '1000000');
    expect(_fieldText(tester, 4), '1000000');
    expect(find.textContaining('1000000'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
