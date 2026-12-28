import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';

Widget _app(Widget home, {bool reduced = false, TextScaler? textScaler}) {
  return MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) {
      var data = MediaQuery.of(context);
      if (reduced) data = data.copyWith(disableAnimations: true);
      if (textScaler != null) data = data.copyWith(textScaler: textScaler);
      return MediaQuery(data: data, child: child!);
    },
    home: home,
  );
}

List<Widget> _rows(int count) => <Widget>[
  SliverList.builder(
    itemCount: count,
    itemBuilder: (context, index) =>
        SizedBox(height: 56, child: Text('صف $index')),
  ),
];

double _titleOpacity(WidgetTester tester, Finder title) {
  final opacity = tester.widget<Opacity>(
    find.ancestor(of: title, matching: find.byType(Opacity)).first,
  );
  return opacity.opacity;
}

ShapeDecoration _buttonShape(WidgetTester tester) {
  // The button face is the first DecoratedBox inside RaqimBarButton (the
  // notification dot later contributes its own DecoratedBox).
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(RaqimBarButton),
      matching: find.byType(DecoratedBox),
    ),
  );
  return boxes.first.decoration as ShapeDecoration;
}

Widget _solidProbe(ValueChanged<double> onSolid) {
  return Builder(
    builder: (context) {
      onSolid(RaqimCoverBarState.maybeOf(context)?.solid ?? -1);
      return const SizedBox.shrink();
    },
  );
}

void main() {
  group('RaqimCoverScaffold', () {
    testWidgets('renders cover, grip and sheet at the requested cover height', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const RaqimCoverScaffold(
            coverHeight: 252,
            cover: SizedBox.expand(
              key: ValueKey<String>('test-cover'),
              child: Center(child: Text('نص الغلاف')),
            ),
            slivers: <Widget>[SliverToBoxAdapter(child: Text('محتوى الورقة'))],
          ),
        ),
      );
      await tester.pump();

      expect(find.text('نص الغلاف'), findsOneWidget);
      expect(find.text('محتوى الورقة'), findsOneWidget);

      final cover = find.byKey(const ValueKey<String>('test-cover'));
      expect(tester.getSize(cover).height, 252);
      expect(tester.getTopLeft(cover).dy, 0);

      final grip = find.byKey(const ValueKey<String>('raqim-cover-grip'));
      expect(grip, findsOneWidget);
      expect(tester.getSize(grip), const Size(42, 5));
      // Sheet starts at coverHeight - 24, then sheet top padding 12 + grip
      // top margin 2.
      expect(tester.getTopLeft(grip).dy, 252 - 24 + 12 + 2);
      expect(tester.getCenter(grip).dx, 400);

      final sheet = tester.widget<DecoratedSliver>(
        find.byType(DecoratedSliver),
      );
      final decoration = sheet.decoration as ShapeDecoration;
      expect(decoration.color, AppColors.surfacePage);
      final shape = decoration.shape as RoundedSuperellipseBorder;
      expect(
        shape.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(39.2)),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('scrolling past solidAt flips the bar to solid and reveals the title', (
      tester,
    ) async {
      var solid = -1.0;
      await tester.pumpWidget(
        _app(
          RaqimCoverScaffold(
            coverHeight: 252,
            title: 'عنوان الشاشة',
            subtitle: 'وصف قصير',
            actions: <Widget>[
              _solidProbe((value) => solid = value),
              RaqimBarButton(iconName: RaqimIcons.bell, dot: true, onTap: () {}),
            ],
            slivers: _rows(40),
          ),
        ),
      );
      await tester.pump();

      final title = find.text('عنوان الشاشة');
      expect(title, findsOneWidget);
      expect(solid, 0);
      expect(_titleOpacity(tester, title), 0);
      final translucent = _buttonShape(tester);
      expect(translucent.color, Colors.white.withValues(alpha: 0.16));
      expect(
        (translucent.shape as RoundedSuperellipseBorder).side.color,
        Colors.white.withValues(alpha: 0.28),
      );

      // solidAt = max(56, 252 - 108) = 144: dragging past it flips the bar.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -260));
      await tester.pumpAndSettle();

      expect(solid, 1);
      expect(_titleOpacity(tester, title), 1);
      final solidShape = _buttonShape(tester);
      expect(solidShape.color, AppColors.paper);
      final side = (solidShape.shape as RoundedSuperellipseBorder).side;
      expect(side.color, AppColors.line2);
      expect(side.width, 1.5);

      // Back to the top: the bar returns to the transparent cover state.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(solid, 0);
      expect(_titleOpacity(tester, title), 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('showBack shows a back button that pops the pushed route', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RaqimCoverScaffold(
                        title: 'شاشة تفاصيل',
                        showBack: true,
                        slivers: <Widget>[
                          SliverToBoxAdapter(child: Text('تفاصيل')),
                        ],
                      ),
                    ),
                  ),
                  child: const Text('افتح'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();

      final title = find.text('شاشة تفاصيل');
      expect(title, findsOneWidget);
      expect(find.text('تفاصيل'), findsOneWidget);
      expect(find.byTooltip('رجوع'), findsOneWidget);
      // showBack keeps the title visible before any scrolling.
      expect(_titleOpacity(tester, title), 1);

      await tester.tap(find.byTooltip('رجوع'));
      await tester.pumpAndSettle();
      expect(find.text('شاشة تفاصيل'), findsNothing);
      expect(find.text('افتح'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('scrolling down hides the dock and FAB, scrolling up shows them', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          RaqimCoverScaffold(
            coverHeight: 252,
            bottomBar: const SizedBox(
              key: ValueKey<String>('test-dock'),
              height: 64,
              child: Center(child: Text('الشريط السفلي')),
            ),
            floatingActionButton: const SizedBox(
              key: ValueKey<String>('test-fab'),
              width: 54,
              height: 54,
            ),
            slivers: _rows(40),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AnimatedSlide slideOf(String key) => tester.widget<AnimatedSlide>(
        find.ancestor(
          of: find.byKey(ValueKey<String>(key)),
          matching: find.byType(AnimatedSlide),
        ),
      );
      AnimatedOpacity fadeOf(String key) => tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byKey(ValueKey<String>(key)),
          matching: find.byType(AnimatedOpacity),
        ),
      );

      expect(slideOf('test-dock').offset, Offset.zero);
      expect(fadeOf('test-dock').opacity, 1);
      final fabRestY = tester.getTopLeft(find.byKey(const ValueKey<String>('test-fab'))).dy;
      expect(fabRestY, closeTo(600 - 86 - 54, 0.01));
      expect(fadeOf('test-fab').opacity, 1);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();

      expect(slideOf('test-dock').offset, const Offset(0, 1.18));
      expect(fadeOf('test-dock').opacity, 0);
      // The FAB hides with a fixed 146 px translate (not a % of its height).
      expect(
        tester.getTopLeft(find.byKey(const ValueKey<String>('test-fab'))).dy,
        closeTo(fabRestY + 146, 0.01),
      );
      expect(fadeOf('test-fab').opacity, 0);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 200));
      await tester.pumpAndSettle();

      expect(slideOf('test-dock').offset, Offset.zero);
      expect(fadeOf('test-dock').opacity, 1);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey<String>('test-fab'))).dy,
        closeTo(fabRestY, 0.01),
      );
      expect(fadeOf('test-fab').opacity, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion shows content and dock immediately with no tickers', (
      tester,
    ) async {
      var solid = -1.0;
      await tester.pumpWidget(
        _app(
          reduced: true,
          RaqimCoverScaffold(
            coverHeight: 252,
            title: 'عنوان',
            actions: <Widget>[_solidProbe((value) => solid = value)],
            bottomBar: const SizedBox(
              key: ValueKey<String>('test-dock'),
              height: 64,
              child: Center(child: Text('الشريط السفلي')),
            ),
            floatingActionButton: const SizedBox(
              key: ValueKey<String>('test-fab'),
              width: 54,
              height: 54,
            ),
            slivers: _rows(30),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('الشريط السفلي'), findsOneWidget);
      expect(find.text('صف 0'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('raqim-cover-grip')), findsOneWidget);
      // Entrance skipped: the bottom bar is placed flush (600 - 64); docks
      // bring their own 10 px bottom padding via RaqimDock.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey<String>('test-dock'))).dy,
        closeTo(536, 0.01),
      );
      expect(tester.binding.transientCallbackCount, 0);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -260));
      await tester.pump();

      expect(solid, 1);
      expect(_titleOpacity(tester, find.text('عنوان')), 1);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 px with 1.3 text scale and long bar content does not overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _app(
          textScaler: const TextScaler.linear(1.3),
          RaqimCoverScaffold(
            coverHeight: 252,
            title: 'عنوان طويل جدًا لشاشة صغيرة جدًا في التطبيق',
            subtitle: 'وصف فرعي طويل جدًا قد يلتف أو يُقص بأمان',
            showBack: true,
            actions: <Widget>[
              const RaqimBarPill(label: '٣٠', iconName: RaqimIcons.award),
              RaqimBarButton(iconName: RaqimIcons.bell, dot: true, onTap: () {}),
              const RaqimBarAvatar(label: 'أح'),
            ],
            bottomBar: const SizedBox(
              height: 64,
              child: Center(child: Text('الشريط السفلي')),
            ),
            floatingActionButton: const SizedBox(width: 54, height: 54),
            slivers: <Widget>[
              const SliverToBoxAdapter(
                child: Text(
                  'نص تجريبي طويل داخل الورقة للتحقق من الالتفاف الآمن عند '
                  'عرض 320 بكسل مع تكبير النص 1.3 دون أي تجاوز.',
                ),
              ),
              ..._rows(20),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -260));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
