import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/network/api_exception.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_loading.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_state.dart';
import 'package:raqim/features/excel/domain/excel_models.dart';
import 'package:raqim/features/excel/presentation/excel_center_screen.dart';
import 'package:raqim/features/excel/presentation/widgets/excel_export_tab.dart';

import 'support/fake_excel.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light(), home: Scaffold(body: child));

Future<void> _pumpExport(
  WidgetTester tester,
  FakeExcelRepository repo,
  FakeExcelFileSaver saver,
) async {
  await tester.pumpWidget(
    _host(
      ExcelExportTab(
        repository: repo,
        saver: saver,
        entities: defaultExcelCatalog(),
        pollInterval: const Duration(milliseconds: 10),
        pollTimeout: const Duration(seconds: 5),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('ExcelExportTab', () {
    testWidgets('full export creates, downloads and saves the file', (
      tester,
    ) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      await _pumpExport(tester, repo, saver);

      expect(repo.exportHistoryCalls, 1);
      await _scrollTap(tester, find.byKey(const ValueKey('export-submit')));

      expect(repo.createExportCalls, 1);
      expect(repo.lastScope, 'full');
      expect(repo.lastEntity, isNull);
      expect(repo.lastFilters, isNull);
      expect(repo.downloadExportCalls, 1);
      expect(repo.downloadedTokens, ['tok-1']);
      expect(saver.saved, hasLength(1));
      expect(saver.saved.single.fileName, 'raqim-full-export.xlsx');
      expect(saver.saved.single.bytes, repo.exportBytes);
      expect(find.byKey(const ValueKey('export-download-success')), findsOneWidget);
      expect(find.textContaining('تم تنزيل الملف'), findsOneWidget);
      // History refreshed after the export.
      expect(repo.exportHistoryCalls, 2);
    });

    testWidgets('entity export sends the students active filter', (tester) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      await _pumpExport(tester, repo, saver);

      await _scrollTap(tester, find.byKey(const ValueKey('export-scope-entity')));
      await _scrollTap(tester, find.byKey(const ValueKey('export-entity-students')));
      await _scrollTap(tester, find.byKey(const ValueKey('export-active-true')));
      await _scrollTap(tester, find.byKey(const ValueKey('export-submit')));

      expect(repo.lastScope, 'entity');
      expect(repo.lastEntity, 'students');
      expect(repo.lastFilters, {'active': true});
      expect(saver.saved.single.fileName, 'students.xlsx');
    });

    testWidgets('phase-2 entity is disabled with an Arabic note', (tester) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      await _pumpExport(tester, repo, saver);

      await _scrollTap(tester, find.byKey(const ValueKey('export-scope-entity')));
      final attendance = find.byKey(const ValueKey('export-entity-attendance'));
      expect(attendance, findsOneWidget);
      expect(find.textContaining('المرحلة الثانية'), findsWidgets);

      await _scrollTap(tester, attendance);
      // Disabled tile never selects the entity.
      await _scrollTap(tester, find.byKey(const ValueKey('export-submit')));
      expect(repo.createExportCalls, 0);
      expect(
        find.text('اختر الكيان المطلوب تصديره أولًا.'),
        findsOneWidget,
      );
    });

    testWidgets('sessions export validates and sends the courseId filter', (
      tester,
    ) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      await _pumpExport(tester, repo, saver);

      await _scrollTap(tester, find.byKey(const ValueKey('export-scope-entity')));
      await _scrollTap(tester, find.byKey(const ValueKey('export-entity-sessions')));
      final field = find.byKey(const ValueKey('export-course-id'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'abc');
      await _scrollTap(tester, find.byKey(const ValueKey('export-submit')));
      expect(repo.createExportCalls, 0);
      expect(find.textContaining('أدخل معرّف دورة صحيحًا'), findsOneWidget);

      await tester.ensureVisible(field);
      await tester.enterText(field, '12');
      await _scrollTap(tester, find.byKey(const ValueKey('export-submit')));
      expect(repo.createExportCalls, 1);
      expect(repo.lastEntity, 'sessions');
      expect(repo.lastFilters, {'courseId': 12});
    });

    testWidgets('processing job is polled until ready then downloaded', (
      tester,
    ) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      repo.onCreateExport = (scope, entity, filters) async => const ExportJob(
        id: 9,
        scope: 'full',
        status: 'processing',
      );
      repo.onExportStatus = (id) async {
        if (repo.exportStatusCalls >= 2) {
          return repo.readyJob(
            id: 9,
            scope: 'full',
            fileName: 'raqim-full-export.xlsx',
            token: 'tok-9',
          );
        }
        return const ExportJob(id: 9, scope: 'full', status: 'processing');
      };

      await _pumpExport(tester, repo, saver);
      final submit = find.byKey(const ValueKey('export-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      await tester.pump();

      expect(repo.createExportCalls, 1);
      expect(repo.exportStatusCalls, 0);
      expect(find.textContaining('جارٍ تجهيز الملف'), findsOneWidget);
      expect(find.byKey(const ValueKey('export-result')), findsNothing);

      for (var i = 0; i < 8 && repo.exportStatusCalls < 2; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();

      expect(repo.exportStatusCalls, 2);
      expect(repo.downloadExportCalls, 1);
      expect(repo.downloadedTokens, ['tok-9']);
      expect(find.byKey(const ValueKey('export-result')), findsOneWidget);
      expect(saver.saved.single.fileName, 'raqim-full-export.xlsx');
      expect(find.byKey(const ValueKey('export-download-success')), findsOneWidget);
    });

    testWidgets('network failure shows Arabic error and retry works', (
      tester,
    ) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      repo.createExportError = const ApiException.network();
      await _pumpExport(tester, repo, saver);

      await _scrollTap(tester, find.byKey(const ValueKey('export-submit')));
      expect(find.byKey(const ValueKey('export-error')), findsOneWidget);
      expect(find.textContaining('تعذر الاتصال بالخادم'), findsOneWidget);
      expect(saver.saved, isEmpty);

      repo.createExportError = null;
      await _scrollTap(tester, find.byKey(const ValueKey('export-retry')));
      expect(repo.createExportCalls, 2);
      expect(saver.saved, hasLength(1));
      expect(find.byKey(const ValueKey('export-error')), findsNothing);
    });

    testWidgets('history lists ready/expired/failed jobs with download buttons', (
      tester,
    ) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      repo.exportHistoryItems = [
        repo.readyJob(id: 11, scope: 'entity', entity: 'students', token: 'h-11'),
        repo.readyJob(
          id: 12,
          scope: 'full',
          token: 'h-12',
          expiresAt: DateTime(2000, 1, 1),
        ),
        const ExportJob(
          id: 13,
          scope: 'full',
          status: 'failed',
          entity: null,
          error: 'boom',
        ),
      ];
      await _pumpExport(tester, repo, saver);

      expect(find.byKey(const ValueKey('export-history-11')), findsOneWidget);
      expect(find.byKey(const ValueKey('export-history-12')), findsOneWidget);
      expect(find.byKey(const ValueKey('export-history-13')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('export-history-download-11')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('export-history-download-12')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('export-history-download-13')),
        findsNothing,
      );
      expect(find.text('انتهت صلاحية الرابط'), findsOneWidget);
      expect(find.text('الطلاب'), findsOneWidget);

      await _scrollTap(
        tester,
        find.byKey(const ValueKey('export-history-download-11')),
      );
      expect(repo.downloadExportCalls, 1);
      expect(repo.downloadedTokens, ['h-11']);
      expect(saver.saved.single.fileName, 'students.xlsx');
      expect(repo.exportHistoryCalls, 2);
    });

    testWidgets('history failure shows retry and recovers', (tester) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      repo.exportHistoryError = const ApiException.network();
      await _pumpExport(tester, repo, saver);

      expect(find.byKey(const ValueKey('export-history-error')), findsOneWidget);
      expect(find.textContaining('تعذر الاتصال بالخادم'), findsOneWidget);

      repo.exportHistoryError = null;
      repo.exportHistoryItems = [repo.readyJob(id: 5, scope: 'full', token: 't5')];
      await _scrollTap(tester, find.byKey(const ValueKey('export-history-retry')));
      expect(find.byKey(const ValueKey('export-history-error')), findsNothing);
      expect(find.byKey(const ValueKey('export-history-5')), findsOneWidget);
    });
  });

  group('ExcelCenterScreen', () {
    testWidgets('shows loading then catalog error with working retry', (
      tester,
    ) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      final picker = FakeExcelFilePicker();
      final gate = Completer<List<ExcelEntity>>();
      repo.onEntities = () => gate.future;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: ExcelCenterScreen(repository: repo, saver: saver, picker: picker),
        ),
      );
      await tester.pump();
      expect(find.byType(AppLoadingDots), findsOneWidget);

      gate.completeError(const ApiException.network());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('excel-catalog-error')), findsOneWidget);
      expect(find.textContaining('تعذر الاتصال بالخادم'), findsOneWidget);

      repo.onEntities = null;
      await _scrollTap(tester, find.byKey(const ValueKey('excel-catalog-retry')));
      expect(find.byKey(const ValueKey('excel-catalog-error')), findsNothing);
      expect(find.byKey(const ValueKey('excel-tab-export')), findsOneWidget);
      expect(find.byKey(const ValueKey('excel-tab-import')), findsOneWidget);
    });

    testWidgets('tabs switch between export and import wizard', (tester) async {
      final repo = FakeExcelRepository();
      final saver = FakeExcelFileSaver();
      final picker = FakeExcelFilePicker();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: ExcelCenterScreen(repository: repo, saver: saver, picker: picker),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الاستيراد والتصدير'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('export-submit')).hitTestable(),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('excel-tab-import')));
      await tester.pumpAndSettle();
      expect(find.text('١. اختر الكيان').hitTestable(), findsOneWidget);
      expect(
        find.byKey(const ValueKey('export-submit')).hitTestable(),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('excel-tab-export')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('export-submit')).hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets('non-admin without the ability is locked inside the screen', (
      tester,
    ) async {
      final repo = FakeExcelRepository();
      final cubit = StubAuthCubit()
        ..forceState(
          const AuthAuthenticated(
            UserProfile(
              id: 9,
              name: 'مشرف',
              role: AppRole.supervisor,
              sections: [AppSection.admin],
            ),
          ),
        );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: ExcelCenterScreen(
              repository: repo,
              saver: FakeExcelFileSaver(),
              picker: FakeExcelFilePicker(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('متاحة للمشرف العام أو من يملك صلاحية'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('export-submit')), findsNothing);
    });

    testWidgets('supervisor with excelImportExport ability sees the tabs', (
      tester,
    ) async {
      final cubit = StubAuthCubit()
        ..forceState(
          const AuthAuthenticated(
            UserProfile(
              id: 10,
              name: 'مشرف صلاحيات',
              role: AppRole.supervisor,
              sections: [AppSection.admin],
              specialAbilities: ['excelImportExport'],
            ),
          ),
        );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: cubit,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: ExcelCenterScreen(
              repository: FakeExcelRepository(),
              saver: FakeExcelFileSaver(),
              picker: FakeExcelFilePicker(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('export-submit')), findsOneWidget);
      expect(find.textContaining('متاحة للمشرف العام'), findsNothing);
    });
  });
}
