import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/attendance/presentation/screens/session_attendance_screen.dart';
import 'package:raqim/features/student/data/local/demo_seed.dart';
import 'package:raqim/features/student/data/local/student_database.dart';

Future<AdminLocalRepository> _repo() async {
  final db = StudentDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await seedDemoDataIfNeeded(db);
  return AdminLocalRepository(db);
}

Widget _wrap(
  AdminLocalRepository repo,
  Widget child, {
  TextScaler? textScaler,
}) {
  return AdminRepositoryScope(
    repository: repo,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, widget) {
        final rtl = Directionality(
          textDirection: TextDirection.rtl,
          child: widget!,
        );
        if (textScaler == null) return rtl;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: rtl,
        );
      },
      home: child,
    ),
  );
}

void _surface(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
    'session attendance uses the d4-scan frame (266/deep) with the session '
    'line and scan cover',
    (tester) async {
      _surface(tester, const Size(800, 1400));
      final repo = await _repo();
      await tester.pumpWidget(
        _wrap(repo, const SessionAttendanceScreen(sessionId: 100)),
      );
      await tester.pumpAndSettle();

      final frame = tester.widget<RaqimCoverScaffold>(
        find.byType(RaqimCoverScaffold),
      );
      expect(frame.coverHeight, 266);
      expect(frame.backdrop, RaqimBackdropVariant.deep);
      expect(frame.showBack, isTrue);
      expect(frame.title, 'تسجيل الحضور');
      expect(frame.subtitle, startsWith('الجلسة 1 · '));
      expect(frame.onRefresh, isNotNull);
      expect(frame.actions, isNotEmpty);
      expect(frame.floatingActionButton, isNull);
      expect(frame.bottomBar, isNull);

      expect(find.byType(BackButton), findsNothing);
      expect(find.byTooltip('رجوع'), findsOneWidget);
      expect(find.text('كشك'), findsOneWidget);

      // Cover .cv-* content (d4-scan): headline and one meta line.
      expect(find.text('مسح الباركود + بحث يدوي'), findsOneWidget);
      expect(find.text('سجّل الحضور بسرعة'), findsOneWidget);
      expect(
        find.text('وجّه الكاميرا نحو باركود الطالب — يُسجَّل الوقت تلقائيًا.'),
        findsNothing,
      );

      // Sheet: search, count line, «تحديد» and filter chips.
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('بحث: اسم / معرّف / باركود'), findsOneWidget);
      expect(find.byKey(const Key('attendance-select-toggle')), findsOneWidget);
      expect(find.text('اضغط للتسجيل · اضغط مطولًا للزمن'), findsOneWidget);
      expect(find.text('الكل'), findsOneWidget);
      expect(find.text('مبكر'), findsOneWidget);
      expect(find.text('في الوقت'), findsOneWidget);
      expect(find.text('متأخر'), findsOneWidget);
      expect(find.text('غائب'), findsOneWidget);
      expect(find.textContaining('طالب · سُجّل'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('إضافة طالب'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('no-results state pairs the think character (84, bob) with the '
      'message', (tester) async {
    _surface(tester, const Size(800, 1400));
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(repo, const SessionAttendanceScreen(sessionId: 100)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'زززززز');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('لا نتائج'), findsOneWidget);
    expect(
      find.text('لا يوجد طالب مطابق في هذه الدورة أو في المسجد'),
      findsOneWidget,
    );
    final character = tester.widget<RaqimCharacter>(
      find.byType(RaqimCharacter),
    );
    expect(character.pose, RaqimPose.think);
    expect(character.size, 84);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter chip narrows the roster and shows the prototype empty '
      'copy', (tester) async {
    _surface(tester, const Size(800, 1400));
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(repo, const SessionAttendanceScreen(sessionId: 100)),
    );
    await tester.pumpAndSettle();

    // Session 100 has no late arrivals: the late chip empties the roster.
    await tester.tap(find.byKey(const ValueKey('attendance-filter-late')));
    await tester.pumpAndSettle();
    expect(find.text('لا طلاب في هذا التصنيف'), findsOneWidget);
    expect(
      find.text('غيّر التصنيف أو امسح البحث لعرض بقية الروستر.'),
      findsOneWidget,
    );
    final character = tester.widget<RaqimCharacter>(
      find.byType(RaqimCharacter),
    );
    expect(character.pose, RaqimPose.think);

    await tester.tap(find.byKey(const ValueKey('attendance-filter-all')));
    await tester.pumpAndSettle();
    expect(find.text('لا طلاب في هذا التصنيف'), findsNothing);
    expect(find.byType(RaqimCharacter), findsNothing);
    expect(find.textContaining('طالب · سُجّل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('session attendance does not overflow at 320px with text scale '
      '1.3', (tester) async {
    _surface(tester, const Size(320, 640));
    final repo = await _repo();
    await tester.pumpWidget(
      _wrap(
        repo,
        const SessionAttendanceScreen(sessionId: 100),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.text('سجّل الحضور بسرعة'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // Empty state (think character + message) also fits at this size.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'زززززز');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('لا نتائج'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
