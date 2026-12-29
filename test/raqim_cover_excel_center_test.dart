import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/auth/domain/models/app_role.dart';
import 'package:raqim/features/auth/domain/models/user_profile.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_state.dart';
import 'package:raqim/features/excel/presentation/excel_center_screen.dart';

import 'features/excel/support/fake_excel.dart';

const _exportTabKey = ValueKey('excel-tab-export');
const _importTabKey = ValueKey('excel-tab-import');
const _exportSubmitKey = ValueKey('export-submit');

Widget _wrap(Widget child, {TextScaler? textScaler, AuthCubit? cubit}) {
  final app = MaterialApp(
    theme: AppTheme.light(),
    builder: textScaler == null
        ? null
        : (context, widget) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: widget!,
          ),
    home: child,
  );
  if (cubit == null) return app;
  return BlocProvider<AuthCubit>.value(value: cubit, child: app);
}

Widget _screen() => ExcelCenterScreen(
  repository: FakeExcelRepository(),
  saver: FakeExcelFileSaver(),
  picker: FakeExcelFilePicker(),
);

void main() {
  testWidgets('Excel center uses the 324 deep cover with prototype content', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_screen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 324);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.showBack, isTrue);
    expect(scaffold.title, 'مركز الاستيراد والتصدير');

    // Prototype `s4-excel` cover: headline and one meta line (no badge/chips).
    expect(find.text('الاستيراد والتصدير'), findsOneWidget);
    expect(find.text('xlsx · عربي · بلا فقدان بيانات'), findsOneWidget);
    expect(find.textContaining('صدّر أي كيان أو نسخة شاملة'), findsNothing);
    expect(find.text('تصدير كيان/شامل'), findsNothing);
    expect(find.text('استيراد 5 خطوات'), findsNothing);

    // Floating bar: back button + staffActions (bell with dot, avatar).
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(find.byTooltip('الإشعارات الإدارية'), findsOneWidget);
    expect(find.byTooltip('حسابي'), findsOneWidget);

    // Sheet: grip, tabs and the export tab inside the shared scroll view.
    expect(find.byKey(const ValueKey('raqim-cover-grip')), findsOneWidget);
    expect(find.byKey(_exportTabKey), findsOneWidget);
    expect(find.byKey(_importTabKey), findsOneWidget);
    expect(find.byKey(_exportSubmitKey), findsOneWidget);
    expect(find.text('تصدير xlsx'), findsOneWidget);
    expect(find.text('التصدير الآمن'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guard mode keeps the cover identity and the lock message', (
    tester,
  ) async {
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

    await tester.pumpWidget(_wrap(_screen(), cubit: cubit));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 324);
    expect(scaffold.backdrop, RaqimBackdropVariant.deep);
    expect(scaffold.title, 'مركز Excel');
    expect(find.text('الاستيراد والتصدير'), findsOneWidget);
    expect(find.text('للمدير أو صلاحية excelImportExport'), findsOneWidget);
    expect(find.text('xlsx · عربي · بلا فقدان بيانات'), findsNothing);
    expect(find.text('لا تملك صلاحية Excel'), findsOneWidget);
    expect(
      find.textContaining('متاحة للمشرف العام أو من يملك صلاحية'),
      findsOneWidget,
    );
    expect(find.byKey(_exportTabKey), findsNothing);
    expect(find.byKey(_exportSubmitKey), findsNothing);
    expect(find.byTooltip('رجوع'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tabs switch between export and import inside the sheet', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_screen()));
    await tester.pumpAndSettle();
    expect(find.byKey(_exportSubmitKey).hitTestable(), findsOneWidget);

    await tester.tap(find.byKey(_importTabKey));
    await tester.pumpAndSettle();
    expect(find.text('١. اختر الكيان').hitTestable(), findsOneWidget);
    expect(find.textContaining('الخطوة 1 من 5'), findsOneWidget);
    expect(find.byKey(_exportSubmitKey), findsNothing);

    await tester.tap(find.byKey(_exportTabKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_exportSubmitKey).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('excel center does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(_screen(), textScaler: const TextScaler.linear(1.3)),
    );
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'export tab at 320x640 x1.3',
    );

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1400));
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'export tab end at 320x640 x1.3',
    );

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 1600));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_importTabKey));
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'import tab at 320x640 x1.3',
    );

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'import tab end at 320x640 x1.3',
    );
  });
}
