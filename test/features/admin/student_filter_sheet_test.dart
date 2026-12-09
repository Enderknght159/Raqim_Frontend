import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/features/admin/domain/admin_capabilities.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/domain/student_filters.dart';
import 'package:raqim/features/admin/presentation/widgets/sort_sheet.dart';
import 'package:raqim/features/admin/presentation/widgets/student_filter_sheet.dart';

const _teams = [
  AdminTeamRow(
    id: 1,
    name: 'حلقة أ',
    typeName: 'تحفيظ',
    teacherName: 'أحمد',
    studentsCount: 12,
  ),
  AdminTeamRow(
    id: 2,
    name: 'حلقة ب',
    typeName: 'تحفيظ',
    teacherName: 'محمود',
    studentsCount: 8,
  ),
];

Widget _app(Widget home) {
  return MaterialApp(theme: AppTheme.light(), home: home);
}

Future<void> _openFilter(
  WidgetTester tester, {
  StudentFilter initial = const StudentFilter(),
  bool? showCounters,
  void Function(StudentFilter?)? onResult,
}) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    _app(
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              final result = await showStudentFilterSheet(
                context,
                filter: initial,
                teams: _teams,
                showCounters: showCounters,
              );
              onResult?.call(result);
            },
            child: const Text('فتح'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('فتح'));
  await tester.pumpAndSettle();
}

Future<void> _expandAdvanced(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('student-filter-advanced-toggle')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => AdminCapabilities.current = const AdminCapabilities());
  tearDown(() => AdminCapabilities.current = const AdminCapabilities());

  group('StudentFilterSheet', () {
    testWidgets('starts with quick chips and a collapsed advanced section', (
      tester,
    ) async {
      await _openFilter(tester);

      expect(find.text('فلاتر متقدمة'), findsOneWidget);
      expect(find.byKey(const Key('student-filter-team-picker')), findsNothing);

      await _expandAdvanced(tester);
      expect(
        find.byKey(const Key('student-filter-team-picker')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('student-filter-status-any')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('student-filter-barcode-switch')),
        findsNothing,
      );
    });

    testWidgets('returns team, status and the active count on apply', (
      tester,
    ) async {
      StudentFilter? result;
      await _openFilter(
        tester,
        initial: const StudentFilter(query: 'عبد الله'),
        onResult: (value) => result = value,
      );
      await _expandAdvanced(tester);

      await tester.ensureVisible(
        find.byKey(const Key('student-filter-team-picker')),
      );
      await tester.tap(find.byKey(const Key('student-filter-team-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حلقة أ').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('student-filter-status-inactive')),
      );
      await tester.tap(find.byKey(const Key('student-filter-status-inactive')));
      await tester.pump();

      expect(find.text('تطبيق (2)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('student-filter-apply')));
      await tester.pumpAndSettle();

      expect(result!.teamId, 1);
      expect(result!.active, isFalse);
      expect(result!.activeCount, 2);
      expect(result!.query, 'عبد الله');
    });

    testWidgets('barcode filter is gone from chips and advanced', (
      tester,
    ) async {
      await _openFilter(tester);

      expect(
        find.byKey(const Key('student-filter-quick-no-barcode')),
        findsNothing,
      );
      expect(find.text('بلا باركود'), findsNothing);

      await _expandAdvanced(tester);
      expect(
        find.byKey(const Key('student-filter-barcode-switch')),
        findsNothing,
      );
      expect(find.text('له باركود'), findsNothing);
    });

    testWidgets('team picker offers all, named teams and no-team', (
      tester,
    ) async {
      StudentFilter? result;
      await _openFilter(tester, onResult: (value) => result = value);
      await _expandAdvanced(tester);

      await tester.tap(find.byKey(const Key('student-filter-team-picker')));
      await tester.pumpAndSettle();
      // A searchable picker sheet, not a chip row.
      expect(find.text('بحث في كل الحلقات'), findsOneWidget);
      expect(find.text('كل الحلقات'), findsWidgets);
      expect(find.text('بلا حلقة'), findsWidgets);
      expect(find.text('حلقة ب'), findsWidgets);

      await tester.tap(find.text('بلا حلقة').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('student-filter-apply')));
      await tester.pumpAndSettle();

      expect(result!.noTeam, isTrue);
      expect(result!.teamId, isNull);
      expect(result!.activeCount, 1);
    });

    testWidgets('reset clears every facet but keeps the query and sort', (
      tester,
    ) async {
      StudentFilter? result;
      await _openFilter(
        tester,
        initial: const StudentFilter(
          teamId: 2,
          yearFrom: 2000,
          yearTo: 2010,
          active: false,
          query: 'سمير',
          sort: StudentSort.yearAsc,
        ),
        onResult: (value) => result = value,
      );

      expect(find.text('3'), findsOneWidget);
      await tester.tap(find.byKey(const Key('student-filter-reset')));
      await tester.pump();

      expect(find.text('تطبيق'), findsOneWidget);
      await tester.tap(find.byKey(const Key('student-filter-apply')));
      await tester.pumpAndSettle();

      expect(result!.activeCount, 0);
      expect(result!.teamId, isNull);
      expect(result!.active, isNull);
      expect(result!.yearFrom, isNull);
      expect(result!.yearTo, isNull);
      expect(result!.query, 'سمير');
      expect(result!.sort, StudentSort.yearAsc);
    });

    testWidgets('counter controls stay absent while the capability is off', (
      tester,
    ) async {
      AdminCapabilities.current = const AdminCapabilities(
        studentCounters: false,
      );
      await _openFilter(tester);
      await _expandAdvanced(tester);

      expect(
        find.byKey(const Key('student-filter-counter-pages')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('student-filter-counter-attendance')),
        findsNothing,
      );
      expect(
        find.text('فلاتر الصفحات والجلسات والأجزاء غير متاحة بعد.'),
        findsOneWidget,
      );
    });

    testWidgets('counter controls appear when the capability is on', (
      tester,
    ) async {
      AdminCapabilities.current = const AdminCapabilities(
        studentCounters: true,
      );
      await _openFilter(tester);
      await _expandAdvanced(tester);

      expect(
        find.byKey(const Key('student-filter-counter-pages')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('student-filter-counter-attendance')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('student-filter-counter-juz')),
        findsOneWidget,
      );
    });

    testWidgets('counter minimums are staged and returned as filters', (
      tester,
    ) async {
      AdminCapabilities.current = const AdminCapabilities(
        studentCounters: true,
      );
      StudentFilter? result;
      await _openFilter(tester, onResult: (value) => result = value);
      await _expandAdvanced(tester);

      final pagesField = find.byKey(
        const Key('student-filter-counter-pages-field'),
      );
      await tester.ensureVisible(pagesField);
      await tester.enterText(pagesField, '15');
      await tester.pump();

      final sessionsField = find.byKey(
        const Key('student-filter-counter-attendance-field'),
      );
      await tester.ensureVisible(sessionsField);
      await tester.enterText(sessionsField, '3');
      await tester.pump();

      expect(find.text('تطبيق (1)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('student-filter-apply')));
      await tester.pumpAndSettle();

      expect(result!.minPages, 15);
      expect(result!.minSessions, 3);
      expect(result!.minTestedJuz, isNull);
      expect(result!.activeCount, 1);
      expect(result!.isDefault, isFalse);
    });

    testWidgets('counter minimums are clearable back to «أي»', (tester) async {
      AdminCapabilities.current = const AdminCapabilities(
        studentCounters: true,
      );
      StudentFilter? result;
      await _openFilter(
        tester,
        initial: const StudentFilter(minPages: 20, minTestedJuz: 2),
        onResult: (value) => result = value,
      );
      await _expandAdvanced(tester);

      final clearPages = find.byKey(
        const Key('student-filter-counter-pages-clear'),
      );
      await tester.ensureVisible(clearPages);
      await tester.tap(clearPages);
      await tester.pump();

      // The other minimum is untouched, the cleared one returns to null.
      expect(
        find.byKey(const Key('student-filter-counter-juz-clear')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('student-filter-apply')));
      await tester.pumpAndSettle();

      expect(result!.minPages, isNull);
      expect(result!.minTestedJuz, 2);
      expect(result!.activeCount, 1);
    });

    testWidgets(
      'counters from the server show controls before the flag flips',
      (tester) async {
        // Capability off, but the screen saw real counters → controls are real.
        await _openFilter(tester, showCounters: true);
        await _expandAdvanced(tester);

        expect(
          find.byKey(const Key('student-filter-counter-pages-field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('student-filter-counter-juz-field')),
          findsOneWidget,
        );
        expect(
          find.text('فلاتر الصفحات والجلسات والأجزاء غير متاحة بعد.'),
          findsNothing,
        );
      },
    );

    testWidgets('an old server keeps the honest note even with the flag on', (
      tester,
    ) async {
      AdminCapabilities.current = const AdminCapabilities(
        studentCounters: true,
      );
      await _openFilter(tester, showCounters: false);
      await _expandAdvanced(tester);

      expect(
        find.byKey(const Key('student-filter-counter-pages-field')),
        findsNothing,
      );
      expect(
        find.text('فلاتر الصفحات والجلسات والأجزاء غير متاحة بعد.'),
        findsOneWidget,
      );
    });

    testWidgets('counter minimums stay absent when the capability is off', (
      tester,
    ) async {
      AdminCapabilities.current = const AdminCapabilities(
        studentCounters: false,
      );
      await _openFilter(tester);
      await _expandAdvanced(tester);

      expect(
        find.byKey(const Key('student-filter-counter-pages-field')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('student-filter-counter-attendance-field')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('student-filter-counter-juz-field')),
        findsNothing,
      );
    });
  });

  group('StudentFilter', () {
    AdminStudentRow row({String team = 'حلقة أ', StudentCounters? counters}) {
      return AdminStudentRow(
        id: 1,
        name: 'طالب',
        teamNames: team,
        teamList: team.isEmpty ? const [] : [team],
        counters: counters,
      );
    }

    test('re-checks the resolved team name in full mode', () {
      const filter = StudentFilter(
        teamId: 1,
        teamName: 'حلقة أ',
        sort: StudentSort.yearAsc,
      );

      expect(filter.isDefault, isFalse);
      expect(filter.matches(row()), isTrue);
      expect(filter.matches(row(team: 'حلقة ب')), isFalse);
      expect(filter.matches(row(team: '')), isFalse);
      expect(
        StudentFilter(
          teamId: 1,
          teamName: 'حلقة أ',
          noTeam: true,
          sort: StudentSort.yearAsc,
        ).matches(row(team: '')),
        isFalse,
      );
      // Rows that only carry the joined display string still count as a team.
      expect(
        const StudentFilter(noTeam: true).matches(
          const AdminStudentRow(id: 2, name: 'طالب', teamNames: 'حلقة أ'),
        ),
        isFalse,
      );
    });

    test('counter minimums exclude null counters and never fake zeros', () {
      const below = StudentCounters(
        memorizedPages: 4,
        attendedSessions: 0,
        testedJuz: 1,
      );
      const above = StudentCounters(
        memorizedPages: 12,
        attendedSessions: 3,
        testedJuz: 2,
      );
      const filter = StudentFilter(
        minPages: 10,
        minSessions: 1,
        minTestedJuz: 2,
      );

      expect(filter.matches(row(counters: above)), isTrue);
      expect(filter.matches(row(counters: below)), isFalse);
      expect(filter.matches(row()), isFalse);
      expect(filter.isDefault, isFalse);
      expect(filter.activeCount, 1);
      expect(
        const StudentFilter(minPages: 10).matches(
          row(
            counters: const StudentCounters(
              memorizedPages: 10,
              attendedSessions: 0,
              testedJuz: 0,
            ),
          ),
        ),
        isTrue,
      );
    });
  });

  group('SortSheet', () {
    testWidgets('marks the current choice and returns the picked value', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(500, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      StudentSort? picked;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  picked = await showSortSheet<StudentSort>(
                    context,
                    title: 'ترتيب الطلاب',
                    selected: StudentSort.name,
                    options: const [
                      (
                        value: StudentSort.name,
                        label: 'الاسم',
                        icon: Icons.sort_by_alpha,
                      ),
                      (
                        value: StudentSort.yearAsc,
                        label: 'سنة الميلاد',
                        icon: Icons.cake_outlined,
                      ),
                    ],
                  );
                },
                child: const Text('فتح الترتيب'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('فتح الترتيب'));
      await tester.pumpAndSettle();

      expect(find.text('ترتيب الطلاب'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      await tester.tap(find.byKey(const Key('sort-option-1')));
      await tester.pumpAndSettle();
      expect(picked, StudentSort.yearAsc);
    });
  });
}
