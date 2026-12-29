import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/features/admin/presentation/admin_navigation.dart';
import 'package:raqim/features/admin/presentation/screens/admin_system_screen.dart';

Widget _app(Widget child, {TextScaler? textScaler}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: textScaler == null
        ? null
        : (context, widget) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: widget!,
          ),
    home: child,
  );
}

void main() {
  testWidgets('AdminSystemScreen uses the s1 cover, clipboard character and dock', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(const AdminSystemScreen()));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 308);
    expect(scaffold.backdrop, RaqimBackdropVariant.green);
    expect(scaffold.title, 'النظام');

    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.clipboard);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.width, 130);

    expect(find.byType(AdminDock), findsOneWidget);
    expect(find.text('النظام'), findsWidgets);
    expect(find.text('الأدوات والإدارة'), findsNothing);
    expect(find.text('Deny by default'), findsNothing);
    expect(find.text('كل كتابة مُدقّقة'), findsNothing);
    expect(
      find.text('البطاقات تُفلتر حسب صلاحيات المدير'),
      findsOneWidget,
    );
    expect(find.text('الأدوات'), findsOneWidget);
    expect(find.text('الإدارة'), findsOneWidget);
    expect(find.text('الاستيراد والتصدير'), findsOneWidget);
    expect(find.text('المزامنة والكشك'), findsOneWidget);
    expect(find.text('المستخدمون والصلاحيات'), findsOneWidget);
    expect(find.text('المدرسون'), findsOneWidget);
    expect(find.text('سجل التدقيق'), findsOneWidget);
    expect(find.text('طلبات التغيير'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('الإعدادات'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('الإشعارات الإدارية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'AdminSystemScreen does not overflow at 320px with text scale 1.3',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _app(
          const AdminSystemScreen(),
          textScaler: const TextScaler.linear(1.3),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(RaqimCoverScaffold), findsOneWidget);
      expect(find.byType(RaqimCoverCharacter), findsOneWidget);
      expect(find.byType(AdminDock), findsOneWidget);
    },
  );

  testWidgets('AdminSystemScreen omits the dock on wide windows', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(const AdminSystemScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);
    expect(find.byType(AdminDock), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
