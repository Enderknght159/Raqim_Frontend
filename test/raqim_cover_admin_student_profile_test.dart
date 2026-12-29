import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:raqim/core/storage/screen_cache.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/data/admin_local_repository.dart';
import 'package:raqim/features/admin/presentation/admin_shell.dart';
import 'package:raqim/features/admin/presentation/screens/admin_student_profile_screen.dart';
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
  addTearDown(db.close);
  await seedDemoDataIfNeeded(db);
  return _Repos(AdminLocalRepository(db), StudentLocalRepository(db));
}

Widget _wrap(_Repos repos, Widget child, {TextScaler? textScaler}) {
  return AdminRepositoryScope(
    repository: repos.admin,
    child: StudentRepositoryScope(
      repository: repos.student,
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: textScaler == null
            ? null
            : (context, widget) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                child: widget!,
              ),
        home: child,
      ),
    ),
  );
}

Future<void> _pumpWide(
  WidgetTester tester,
  _Repos repos,
  Widget screen,
) async {
  tester.view.physicalSize = const Size(900, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_wrap(repos, screen));
  await tester.pumpAndSettle();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ScreenCache.instance.clear();
  });

  testWidgets(
    'student profile uses the d6 cover: 304, deep, back, clipboard bob slow',
    (tester) async {
      final repos = await _repos();
      final seeded = await repos.admin.studentProfile(1);
      await _pumpWide(
        tester,
        repos,
        const AdminStudentProfileScreen(studentId: 1),
      );

      final scaffold = tester.widget<RaqimCoverScaffold>(
        find.byType(RaqimCoverScaffold),
      );
      expect(scaffold.coverHeight, 304);
      expect(scaffold.backdrop, RaqimBackdropVariant.deep);
      expect(scaffold.showBack, isTrue);
      expect(scaffold.title, seeded.profile.name);
      expect(scaffold.subtitle, 'ملف الطالب');

      expect(find.byType(BackButton), findsNothing);
      expect(find.byTooltip('رجوع'), findsOneWidget);
      expect(find.byTooltip('الإشعارات الإدارية'), findsOneWidget);
      expect(find.byTooltip('حسابي'), findsOneWidget);

      final character = tester.widget<RaqimCoverCharacter>(
        find.byType(RaqimCoverCharacter),
      );
      expect(character.pose, RaqimPose.clipboard);
      expect(character.motion, RaqimCharacterMotion.bob);
      expect(character.slow, isTrue);
      expect(character.size, RaqimCoverCharSize.xs);
      expect(character.atEnd, isFalse);
      expect(character.width, 98);
      expect(character.bottom, 30);

      // Cover markup: name and the barcode · team meta line (no chips).
      expect(find.text(seeded.profile.name), findsWidgets);
      expect(find.textContaining(seeded.profile.barcode), findsWidgets);
      expect(find.text('نشط'), findsNothing);
      expect(find.textContaining('آخر ظهور'), findsNothing);
      expect(find.textContaining(seeded.teams.first.name), findsWidgets);

      // Sheet sections.
      for (final title in const [
        'نظرة عامة',
        'البيانات الأساسية',
        'أرقام الهاتف',
        'الحلقات',
        'البطاقة القرآنية',
        'النتاج العلمي',
        'سجلات الدورات',
        'طلبات التغيير',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      expect(find.text('التعديلات تُدقَّق'), findsOneWidget);
      expect(find.text('باركود'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('barcode action opens the QR sheet with the student barcode', (
    tester,
  ) async {
    final repos = await _repos();
    final seeded = await repos.admin.studentProfile(1);
    await _pumpWide(
      tester,
      repos,
      const AdminStudentProfileScreen(studentId: 1),
    );

    await tester.tap(find.text('باركود'));
    await tester.pumpAndSettle();

    expect(find.text('باركود الطالب'), findsOneWidget);
    expect(
      find.text('اعرضه أمام الماسح عند بوابة الحلقة'),
      findsOneWidget,
    );
    expect(find.text(seeded.profile.barcode), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'teacher mode keeps the read-only pill and hides personal sections',
    (tester) async {
      final repos = await _repos();
      final seeded = await repos.admin.studentProfile(1);
      await _pumpWide(
        tester,
        repos,
        const AdminStudentProfileScreen(studentId: 1, teacherMode: true),
      );

      final scaffold = tester.widget<RaqimCoverScaffold>(
        find.byType(RaqimCoverScaffold),
      );
      expect(scaffold.coverHeight, 304);
      expect(scaffold.backdrop, RaqimBackdropVariant.deep);
      expect(scaffold.showBack, isTrue);
      expect(scaffold.title, seeded.profile.name);
      expect(scaffold.subtitle, 'عرض المعلم — قراءة فقط');

      expect(find.text('قراءة فقط'), findsOneWidget);
      expect(find.byTooltip('رجوع'), findsOneWidget);
      expect(find.byTooltip('الإشعارات الإدارية'), findsNothing);
      expect(find.byTooltip('حسابي'), findsNothing);

      // Teacher banner + read-only sections stay.
      expect(find.text('وضع المعلم — قراءة فقط'), findsOneWidget);
      expect(
        find.textContaining('دون تعديل بيانات شخصية أو هواتف'),
        findsOneWidget,
      );
      for (final title in const [
        'نظرة عامة',
        'البيانات الأساسية',
        'الحلقات',
        'البطاقة القرآنية',
        'النتاج العلمي',
        'سجلات الدورات',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }

      // Personal, editable and admin-only sections are hidden.
      expect(find.text('أرقام الهاتف'), findsNothing);
      expect(find.text('أرقام واتساب'), findsNothing);
      expect(find.text('رسالة مخصصة'), findsNothing);
      expect(find.text('طلبات التغيير'), findsNothing);
      expect(find.text('الباركود'), findsNothing);
      expect(find.text('باركود'), findsNothing);
      expect(find.byTooltip('تعديل الاسم'), findsNothing);
      expect(find.byTooltip('تعديل سنة الميلاد'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('profile + teacher mode do not overflow at 320px x 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final repos = await _repos();

    for (final teacher in const [false, true]) {
      await tester.pumpWidget(
        _wrap(
          repos,
          AdminStudentProfileScreen(
            key: ValueKey<bool>(teacher),
            studentId: 1,
            teacherMode: teacher,
          ),
          textScaler: const TextScaler.linear(1.3),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'teacher=$teacher top');

      // Walk the lazily-built sheet down to the end: still no overflow.
      for (var i = 0; i < 12; i++) {
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -400),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'teacher=$teacher scroll $i',
        );
      }
    }
  });
}
