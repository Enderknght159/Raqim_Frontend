import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/config/app_config.dart';
import 'package:raqim/core/localization/app_localizations.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_fab.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/domain/student_filters.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_students_screen.dart';
import 'package:raqim/features/admin/presentation/widgets/people_directory.dart';
import 'package:raqim/features/admin/presentation/widgets/student_tile.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';
import 'package:raqim/features/student/data/student_local_repository.dart';
import 'package:raqim/features/student/presentation/student_shell.dart';

class _Repos {
  _Repos(this.admin, this.student);
  final AdminLocalRepository admin;
  final StudentLocalRepository student;
}

Future<_Repos> _repos() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  await seedDemoDataIfNeeded(db);
  return _Repos(AdminLocalRepository(db), StudentLocalRepository(db));
}

/// Two server pages (30 + 15) so the scroll-triggered lazy load can be proven.
class _PagedStudentsRepo extends AdminLocalRepository {
  _PagedStudentsRepo(super._database);

  final List<int> pageCalls = [];

  static final List<AdminStudentRow> _rows = [
    for (var i = 1; i <= 45; i++)
      AdminStudentRow(
        id: i,
        name: 'طالب $i',
        teamNames: '',
        barcode: 'B-$i',
      ),
  ];

  @override
  Future<PagedResult<AdminStudentRow>?> studentsPageCached({
    String? query,
    int? teamId,
    bool? active,
    int page = 1,
    int pageSize = 30,
  }) async => null;

  @override
  Future<PagedResult<AdminStudentRow>> studentsPage({
    String? query,
    int? teamId,
    bool? active,
    StudentFilter? filter,
    bool includeCounters = false,
    int page = 1,
    int pageSize = 30,
  }) async {
    pageCalls.add(page);
    final start = (page - 1) * pageSize;
    final end = (start + pageSize).clamp(0, _rows.length);
    final items = start >= _rows.length
        ? <AdminStudentRow>[]
        : _rows.sublist(start, end);
    return PagedResult(
      items: items,
      page: page,
      hasMore: end < _rows.length,
      total: _rows.length,
    );
  }
}

Widget _app(_Repos repos, {TextScaler? textScaler}) {
  return AdminRepositoryScope(
    repository: repos.admin,
    child: StudentRepositoryScope(
      repository: repos.student,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale(AppConfig.defaultLocale),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates(),
        builder: textScaler == null
            ? null
            : (context, widget) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                child: widget!,
              ),
        home: const AdminStudentsScreen(),
      ),
    ),
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('AdminStudentsScreen uses the d5 cover, wave-hi character and dock', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repos = await _repos();

    await tester.pumpWidget(_app(repos));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 308);
    expect(scaffold.backdrop, RaqimBackdropVariant.green);
    expect(scaffold.title, 'الطلاب والحلقات');

    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.waveHi);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.width, 140);
    expect(character.bottom, 30);

    expect(find.byType(AdminDock), findsOneWidget);
    expect(find.byType(AdminPeopleSwitcher), findsOneWidget);
    expect(find.byType(AdminStudentTile), findsWidgets);

    // Bar + cover title and the count meta line (no subtitle or chips).
    expect(find.text('الطلاب والحلقات'), findsNWidgets(2));
    expect(find.textContaining('طالبًا'), findsOneWidget);
    expect(find.textContaining('حلقات'), findsWidgets);
    expect(
      find.textContaining('بحث موحّد، باركود وواتساب بجانب كل طالب'),
      findsNothing,
    );
    expect(find.text('باركود لكل طالب'), findsNothing);
    expect(find.text('نوع الحلقة إلزامي'), findsNothing);
    // Switcher segment + dock destination label.
    expect(find.text('الطلاب'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('FAB offers «طالب جديد» and «استيراد Excel» on the students tab', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repos = await _repos();

    await tester.pumpWidget(_app(repos));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimFab), findsOneWidget);
    await tester.tap(find.byType(RaqimFab));
    await tester.pumpAndSettle();
    expect(find.text('طالب جديد'), findsOneWidget);
    expect(find.text('استيراد Excel'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching to the الحلقات segment hides the FAB', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repos = await _repos();

    await tester.pumpWidget(_app(repos));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الحلقات'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminPeopleTeamsPane), findsOneWidget);
    expect(find.byType(RaqimFab), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'AdminStudentsScreen does not overflow at 320px with text scale 1.3',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final repos = await _repos();

      await tester.pumpWidget(
        _app(repos, textScaler: const TextScaler.linear(1.3)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
      expect(find.byType(RaqimCoverCharacter), findsOneWidget);
      expect(find.byType(AdminDock), findsOneWidget);
    },
  );

  testWidgets('scrolling near the end loads the next page', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final db = StudentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final admin = _PagedStudentsRepo(db);

    await tester.pumpWidget(
      _app(_Repos(admin, StudentLocalRepository(db))),
    );
    await tester.pumpAndSettle();
    expect(admin.pageCalls, [1]);
    expect(find.byType(AdminStudentTile), findsWidgets);

    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();

    expect(admin.pageCalls, [1, 2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminStudentsScreen omits the dock on wide windows', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    final repos = await _repos();

    await tester.pumpWidget(_app(repos));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);
    expect(find.byType(AdminDock), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
