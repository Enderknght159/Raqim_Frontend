import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_type.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';

/// Material app pinned to Arabic so the whole tree lays out RTL.
Widget _rtlApp(Widget home) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  );
}

void _setScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpBackdrop(
  WidgetTester tester, {
  RaqimBackdropVariant variant = RaqimBackdropVariant.green,
  double coverHeight = 252,
  double scrollOffset = 0,
  bool disableAnimations = false,
  bool accessibleNavigation = false,
}) async {
  await tester.pumpWidget(
    _rtlApp(
      MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          disableAnimations: disableAnimations,
          accessibleNavigation: accessibleNavigation,
        ),
        child: Scaffold(
          body: RaqimBackdrop(
            variant: variant,
            coverHeight: coverHeight,
            scrollOffset: scrollOffset,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Finder _inBackdrop(Finder matching) =>
    find.descendant(of: find.byType(RaqimBackdrop), matching: matching);

Set<Color> _expectedBackdropColors(RaqimBackdropVariant variant) {
  final white = Colors.white;
  const b1Green = Color(0xFF12B07C);
  const b1Ink = Color(0xFF0A5C7C);
  const deepBase = Color(0xFF008F67);
  final ring = white.withValues(
    alpha: variant == RaqimBackdropVariant.ink ? 0.07 : 0.08,
  );
  final common = <Color>{
    white.withValues(alpha: 0.10),
    white.withValues(alpha: 0.15),
    ring,
  };
  switch (variant) {
    case RaqimBackdropVariant.green:
      return {
        ...common,
        AppColors.brand,
        b1Green,
        AppColors.sun.withValues(alpha: 0.36),
      };
    case RaqimBackdropVariant.teal:
      return {
        ...common,
        AppColors.brand,
        b1Green,
        AppColors.sun.withValues(alpha: 0.30),
      };
    case RaqimBackdropVariant.amber:
      return {
        ...common,
        AppColors.brand,
        b1Green,
        AppColors.sun.withValues(alpha: 0.50),
      };
    case RaqimBackdropVariant.deep:
      return {
        ...common,
        deepBase,
        AppColors.brand,
        AppColors.sun.withValues(alpha: 0.36),
      };
    case RaqimBackdropVariant.ink:
      return {
        ...common,
        AppColors.teal,
        b1Ink,
        AppColors.brand.withValues(alpha: 0.38),
      };
  }
}

Set<Color> _decoratedColors(WidgetTester tester) {
  final colors = <Color>{};
  for (final element in _inBackdrop(find.byType(DecoratedBox)).evaluate()) {
    final decoration = (element.widget as DecoratedBox).decoration;
    if (decoration is BoxDecoration) {
      final color = decoration.color;
      if (color != null) colors.add(color);
      final border = decoration.border;
      if (border is Border) colors.add(border.top.color);
    } else if (decoration is ShapeDecoration) {
      final color = decoration.color;
      if (color != null) colors.add(color);
      final shape = decoration.shape;
      if (shape is RoundedSuperellipseBorder &&
          shape.side.style != BorderStyle.none) {
        colors.add(shape.side.color);
      }
    }
  }
  return colors;
}

List<Offset> _backdropOffsets(WidgetTester tester) {
  return [
    for (final element in _inBackdrop(find.byType(Transform)).evaluate())
      Offset(
        (element.widget as Transform).transform.storage[12],
        (element.widget as Transform).transform.storage[13],
      ),
  ];
}

void _expectOffsets(List<Offset> actual, List<Offset> expected) {
  expect(actual, hasLength(expected.length), reason: 'actual: $actual');
  for (final offset in expected) {
    expect(
      actual.any((o) => (o - offset).distance < 1e-6),
      isTrue,
      reason: 'expected $offset in $actual',
    );
  }
}

Finder _icon(String name, {double? size}) => find.byWidgetPredicate(
  (w) =>
      w is RaqimIcon &&
      w.name == name &&
      (size == null || w.size == size),
);

Container _firstContainer(WidgetTester tester, Finder scope) {
  return tester.widget<Container>(
    find.descendant(of: scope, matching: find.byType(Container)).first,
  );
}

void main() {
  group('RaqimBackdrop', () {
    testWidgets('renders all five variants at 390x844 with exact colours', (
      tester,
    ) async {
      _setScreen(tester, const Size(390, 844));
      for (final variant in RaqimBackdropVariant.values) {
        await _pumpBackdrop(tester, variant: variant);
        expect(tester.takeException(), isNull, reason: '$variant');
        expect(find.byType(RaqimBackdrop), findsOneWidget);

        // Layer + b1..b5, wrapped in the decorative-only guards.
        expect(_inBackdrop(find.byType(DecoratedBox)), findsNWidgets(6));
        expect(_inBackdrop(find.byType(RepaintBoundary)), findsOneWidget);
        expect(_inBackdrop(find.byType(ClipRect)), findsNWidgets(2));
        expect(_inBackdrop(find.byType(IgnorePointer)), findsOneWidget);
        expect(_inBackdrop(find.byType(ExcludeSemantics)), findsOneWidget);

        final colors = _decoratedColors(tester);
        final expected = _expectedBackdropColors(variant);
        expect(colors, containsAll(expected), reason: '$variant');
        expect(colors, hasLength(expected.length), reason: '$variant');

        // Nothing moves while the scroll offset is zero.
        _expectOffsets(_backdropOffsets(tester), List.filled(6, Offset.zero));
      }
    });

    testWidgets('layer geometry and parallax match the prototype table', (
      tester,
    ) async {
      _setScreen(tester, const Size(390, 844));
      const screenWidth = 390.0;
      await _pumpBackdrop(tester, coverHeight: 270, scrollOffset: 100);
      expect(tester.takeException(), isNull);

      // Layer: top -70, height coverHeight + 200.
      expect(
        find.byWidgetPredicate(
          (w) => w is Positioned && w.top == -70 && w.height == 470,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Positioned && w.left == 0 && w.right == 0,
        ),
        findsOneWidget,
      );

      // b1: 250x250, right -92, top 12. b2: 128x128, left -46, top 154.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Positioned &&
              w.right == -92 &&
              w.left == null &&
              w.top == 12 &&
              w.width == 250,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Positioned &&
              w.left == -46 &&
              w.top == 154 &&
              w.width == 128,
        ),
        findsOneWidget,
      );

      // b3: 86x86, left 38%, top 34.
      final b3 = find.byWidgetPredicate(
        (w) =>
            w is Positioned &&
            w.left == screenWidth * 0.38 &&
            w.top == 34 &&
            w.width == 86,
      );
      expect(b3, findsOneWidget);

      // b4: 54x54, right 26%, top 30, squircle radius 20.
      final b4 = find.byWidgetPredicate(
        (w) =>
            w is Positioned &&
            w.right == screenWidth * 0.26 &&
            w.top == 30 &&
            w.width == 54,
      );
      expect(b4, findsOneWidget);
      final b4Box = tester.widget<DecoratedBox>(
        find.descendant(of: b4, matching: find.byType(DecoratedBox)),
      );
      final b4Deco = b4Box.decoration as ShapeDecoration;
      expect(b4Deco.color, Colors.white.withValues(alpha: 0.15));
      final b4Shape = b4Deco.shape as RoundedSuperellipseBorder;
      expect(b4Shape.borderRadius, BorderRadius.circular(20));

      // b5: 290x290 ring, left -120, top -120, 26px border, no fill.
      final b5 = find.byWidgetPredicate(
        (w) =>
            w is Positioned &&
            w.left == -120 &&
            w.top == -120 &&
            w.width == 290 &&
            w.height == 290,
      );
      expect(b5, findsOneWidget);
      final b5Box = tester.widget<DecoratedBox>(
        find.descendant(of: b5, matching: find.byType(DecoratedBox)),
      );
      final b5Deco = b5Box.decoration as BoxDecoration;
      expect(b5Deco.shape, BoxShape.circle);
      expect(b5Deco.color, isNull);
      final b5Border = b5Deco.border! as Border;
      expect(b5Border.top.width, 26);
      expect(
        b5Border.top.color,
        Colors.white.withValues(alpha: 0.08),
      );

      // Layer 0.40, then each blob's (kx, ky) at scrollOffset 100.
      _expectOffsets(_backdropOffsets(tester), const [
        Offset(0, 40),
        Offset(-14, 10),
        Offset(12, 22),
        Offset(-6, 8),
        Offset(10, -6),
        Offset(8, -4),
      ]);
    });

    testWidgets('defaults coverHeight to 298 (new-identity scale)', (
      tester,
    ) async {
      _setScreen(tester, const Size(390, 844));
      await tester.pumpWidget(
        _rtlApp(
          const MediaQuery(
            data: MediaQueryData(size: Size(390, 844)),
            child: Scaffold(body: RaqimBackdrop()),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      // Layer: top -70, height coverHeight + 200 = 498.
      expect(
        find.byWidgetPredicate(
          (w) => w is Positioned && w.top == -70 && w.height == 498,
        ),
        findsOneWidget,
      );
      // Header blobs keep their fixed prototype geometry at the new height.
      expect(
        find.byWidgetPredicate(
          (w) => w is Positioned && w.right == -92 && w.top == 12 && w.width == 250,
        ),
        findsOneWidget,
      );
    });

    testWidgets('freezes parallax under reduced motion and runs no ticker', (
      tester,
    ) async {
      _setScreen(tester, const Size(390, 844));
      for (final variant in RaqimBackdropVariant.values) {
        await _pumpBackdrop(
          tester,
          variant: variant,
          coverHeight: 300,
          scrollOffset: 120,
          disableAnimations: true,
        );
        expect(tester.takeException(), isNull, reason: '$variant');
        _expectOffsets(_backdropOffsets(tester), List.filled(6, Offset.zero));
        expect(tester.binding.transientCallbackCount, 0, reason: '$variant');
      }

      // accessibleNavigation alone is NOT reduced motion: on Android it can
      // be true whenever any accessibility service is enabled even with
      // animations fully on, so parallax must keep matching the normal case.
      for (final variant in RaqimBackdropVariant.values) {
        await _pumpBackdrop(
          tester,
          variant: variant,
          coverHeight: 300,
          scrollOffset: 120,
        );
        final expected = _backdropOffsets(tester);

        await _pumpBackdrop(
          tester,
          variant: variant,
          coverHeight: 300,
          scrollOffset: 120,
          accessibleNavigation: true,
        );
        expect(tester.takeException(), isNull, reason: '$variant');
        final actual = _backdropOffsets(tester);
        _expectOffsets(actual, expected);
        expect(
          actual.any((o) => o != Offset.zero),
          isTrue,
          reason: '$variant should not freeze under accessibleNavigation',
        );
      }
    });
  });

  group('RaqimCover widgets', () {
    testWidgets('RaqimCoverBody pads by top inset + 74 and honours overrides', (
      tester,
    ) async {
      expect(kRaqimCoverTopGap, 74);
      _setScreen(tester, const Size(390, 844));
      await tester.pumpWidget(
        _rtlApp(
          const MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(top: 24),
            ),
            child: Scaffold(body: RaqimCoverBody(children: [Text('محتوى')])),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final padding = tester.widget<Padding>(
        find
            .descendant(
              of: find.byType(RaqimCoverBody),
              matching: find.byType(Padding),
            )
            .first,
      );
      expect(padding.padding, const EdgeInsets.fromLTRB(18, 98, 18, 30));

      await tester.pumpWidget(
        _rtlApp(
          const Scaffold(
            body: RaqimCoverBody(
              padding: EdgeInsets.all(5),
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [Text('محتوى')],
            ),
          ),
        ),
      );
      await tester.pump();
      final customPadding = tester.widget<Padding>(
        find
            .descendant(
              of: find.byType(RaqimCoverBody),
              matching: find.byType(Padding),
            )
            .first,
      );
      expect(customPadding.padding, const EdgeInsets.all(5));
      final column = tester.widget<Column>(
        find
            .descendant(
              of: find.byType(RaqimCoverBody),
              matching: find.byType(Column),
            )
            .first,
      );
      expect(column.crossAxisAlignment, CrossAxisAlignment.center);
    });

    testWidgets('renders texts, icons, colours and prototype tokens', (
      tester,
    ) async {
      _setScreen(tester, const Size(390, 844));
      await tester.pumpWidget(
        _rtlApp(
          Scaffold(
            body: SingleChildScrollView(
              child: RaqimCoverBody(
                children: const [
                  RaqimCoverHello(
                    kicker: 'صباح الخير',
                    kickerIcon: RaqimIcons.sunrise,
                    title: 'مرحبًا أحمد',
                    highlight: 'أحمد',
                    subtitle: 'جاهز لحفظ خمسة أوجه جديدة اليوم',
                  ),
                  RaqimCoverBadge(label: 'حلقة جديدة', iconName: RaqimIcons.book),
                  RaqimCoverBadge(
                    label: 'متميز',
                    iconName: RaqimIcons.star,
                    amber: true,
                  ),
                  RaqimCoverChips(
                    children: [
                      RaqimCoverChip(
                        label: 'القرآن الكريم',
                        iconName: RaqimIcons.book,
                      ),
                      RaqimCoverChip(label: 'التجويد'),
                    ],
                  ),
                  RaqimCoverTitle(text: 'خطة الحفظ الأسبوعية'),
                  RaqimCoverTitle(text: 'عنوان رئيسي كبير', large: true),
                  RaqimCoverSub(text: 'حلقة التحفيظ'),
                  RaqimCoverSub(text: 'al-madina-1447', ltr: true),
                  RaqimCoverCard(child: Text('بطاقة الغلاف')),
                  RaqimCoverMetrics(
                    children: [
                      RaqimCoverMetric(value: '12', label: 'أيام الحضور'),
                      RaqimCoverMetric(value: '98%', label: 'نسبة الالتزام'),
                      RaqimCoverMetric(
                        value: '5',
                        label: 'أوجه محفوظة',
                        amber: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // ── RaqimCoverHello ────────────────────────────────────────────────
      expect(find.text('صباح الخير'), findsOneWidget);
      expect(find.text('جاهز لحفظ خمسة أوجه جديدة اليوم'), findsOneWidget);
      expect(find.text('مرحبًا أحمد', findRichText: true), findsOneWidget);

      final kicker = tester.widget<Text>(find.text('صباح الخير'));
      expect(kicker.style?.fontSize, RaqimType.label.size);
      expect(kicker.style?.fontWeight, FontWeight.w700);
      expect(kicker.style?.color, Colors.white.withValues(alpha: 0.82));
      expect(kicker.maxLines, 1);
      expect(kicker.overflow, TextOverflow.ellipsis);

      final helloTitle = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) => w is Text && w.textSpan?.toPlainText() == 'مرحبًا أحمد',
        ),
      );
      final helloSpan = helloTitle.textSpan! as TextSpan;
      expect(helloSpan.style?.fontSize, RaqimType.h1.size);
      expect(helloSpan.style?.fontWeight, FontWeight.w800);
      expect(helloSpan.style?.color, Colors.white);
      expect(helloTitle.maxLines, 3);
      expect(helloTitle.overflow, TextOverflow.ellipsis);
      final helloParts = helloSpan.children!.whereType<TextSpan>().toList();
      expect(
        helloParts.any(
          (s) => s.text == 'أحمد' && s.style?.color == AppColors.sun,
        ),
        isTrue,
      );
      expect(
        helloParts.any((s) => s.text == 'مرحبًا ' && s.style == null),
        isTrue,
      );

      final helloSub = tester.widget<Text>(
        find.text('جاهز لحفظ خمسة أوجه جديدة اليوم'),
      );
      expect(helloSub.style?.fontSize, RaqimType.bodySm.size);
      expect(helloSub.style?.fontWeight, FontWeight.w500);
      expect(helloSub.style?.color, Colors.white.withValues(alpha: 0.88));
      expect(helloSub.maxLines, 2);
      expect(helloSub.overflow, TextOverflow.ellipsis);
      expect(
        find.ancestor(
          of: find.text('جاهز لحفظ خمسة أوجه جديدة اليوم'),
          matching: find.byWidgetPredicate(
            (w) =>
                w is ConstrainedBox &&
                w.constraints.maxWidth == 220 &&
                w.constraints.minWidth == 0,
          ),
        ),
        findsOneWidget,
      );
      expect(_icon(RaqimIcons.sunrise, size: 14), findsOneWidget);

      // ── RaqimCoverBadge ────────────────────────────────────────────────
      expect(_icon(RaqimIcons.book, size: 14), findsOneWidget);
      expect(_icon(RaqimIcons.star, size: 14), findsOneWidget);

      final badge = find.byWidgetPredicate(
        (w) => w is RaqimCoverBadge && !w.amber,
      );
      expect(tester.getSize(badge).height, 30);
      final badgeBox = _firstContainer(tester, badge);
      final badgeDeco = badgeBox.decoration! as ShapeDecoration;
      expect(badgeDeco.color, Colors.white.withValues(alpha: 0.16));
      final badgeShape = badgeDeco.shape as RoundedSuperellipseBorder;
      expect(badgeShape.side.color, Colors.white.withValues(alpha: 0.25));
      expect(badgeShape.side.width, 1.5);
      expect(badgeShape.borderRadius, BorderRadius.circular(RaqimRadii.pill));
      final badgeLabel = tester.widget<Text>(find.text('حلقة جديدة'));
      expect(badgeLabel.style?.fontSize, RaqimType.caption.size);
      expect(badgeLabel.style?.fontWeight, FontWeight.w800);
      expect(badgeLabel.style?.color, Colors.white);
      expect(badgeLabel.maxLines, 1);
      expect(badgeLabel.overflow, TextOverflow.ellipsis);

      final amberBadge = find.byWidgetPredicate(
        (w) => w is RaqimCoverBadge && w.amber,
      );
      expect(tester.getSize(amberBadge).height, 30);
      final amberBadgeDeco =
          _firstContainer(tester, amberBadge).decoration! as ShapeDecoration;
      expect(amberBadgeDeco.color, AppColors.sun);
      expect(
        (amberBadgeDeco.shape as RoundedSuperellipseBorder).side,
        BorderSide.none,
      );
      final amberBadgeLabel = tester.widget<Text>(find.text('متميز'));
      expect(amberBadgeLabel.style?.color, AppColors.textPrimary);
      expect(amberBadgeLabel.style?.fontWeight, FontWeight.w800);
      expect(amberBadgeLabel.style?.fontSize, RaqimType.caption.size);

      // ── RaqimCoverChips / RaqimCoverChip ───────────────────────────────
      final wrap = tester.widget<Wrap>(
        find.descendant(
          of: find.byType(RaqimCoverChips),
          matching: find.byType(Wrap),
        ),
      );
      expect(wrap.spacing, 6);
      expect(wrap.runSpacing, 6);
      final chipsPadding = tester.widget<Padding>(
        find
            .descendant(
              of: find.byType(RaqimCoverChips),
              matching: find.byType(Padding),
            )
            .first,
      );
      expect(chipsPadding.padding, const EdgeInsets.only(top: 10));

      final chip = find.byWidgetPredicate(
        (w) => w is RaqimCoverChip && w.label == 'القرآن الكريم',
      );
      expect(tester.getSize(chip).height, 30);
      final chipDeco =
          _firstContainer(tester, chip).decoration! as ShapeDecoration;
      expect(chipDeco.color, Colors.white.withValues(alpha: 0.15));
      final chipShape = chipDeco.shape as RoundedSuperellipseBorder;
      expect(chipShape.side, BorderSide.none);
      expect(chipShape.borderRadius, BorderRadius.circular(RaqimRadii.pill));
      final chipLabel = tester.widget<Text>(find.text('القرآن الكريم'));
      expect(chipLabel.style?.fontSize, RaqimType.caption.size);
      expect(chipLabel.style?.fontWeight, FontWeight.w800);
      expect(chipLabel.style?.color, Colors.white);
      expect(chipLabel.maxLines, 1);
      expect(chipLabel.overflow, TextOverflow.ellipsis);
      expect(_icon(RaqimIcons.book, size: 13), findsOneWidget);
      expect(_icon(RaqimIcons.sunrise, size: 13), findsNothing);

      // ── RaqimCoverTitle ────────────────────────────────────────────────
      final title = tester.widget<Text>(find.text('خطة الحفظ الأسبوعية'));
      expect(title.style?.fontSize, RaqimType.h2.size);
      expect(title.style?.fontWeight, FontWeight.w800);
      expect(title.style?.color, Colors.white);
      expect(title.maxLines, 3);
      expect(title.overflow, TextOverflow.ellipsis);

      final largeTitle = tester.widget<Text>(find.text('عنوان رئيسي كبير'));
      expect(largeTitle.style?.fontSize, RaqimType.h1.size);
      expect(largeTitle.style?.fontWeight, FontWeight.w800);
      expect(largeTitle.style?.color, Colors.white);
      expect(largeTitle.maxLines, 3);

      // ── RaqimCoverSub ──────────────────────────────────────────────────
      final rtlSub = tester.widget<Text>(find.text('حلقة التحفيظ'));
      expect(rtlSub.textDirection, isNull);
      expect(rtlSub.style?.fontSize, RaqimType.bodySm.size);
      expect(rtlSub.style?.fontWeight, FontWeight.w500);
      expect(rtlSub.style?.color, Colors.white.withValues(alpha: 0.88));
      // Meta line is capped at 2 lines (one-meta cover rule).
      expect(rtlSub.maxLines, 2);
      expect(rtlSub.overflow, TextOverflow.ellipsis);

      final ltrSub = tester.widget<Text>(find.text('al-madina-1447'));
      expect(ltrSub.textDirection, TextDirection.ltr);

      // ── RaqimCoverCard ─────────────────────────────────────────────────
      final card = _firstContainer(tester, find.byType(RaqimCoverCard));
      expect(
        card.padding,
        const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      );
      final cardDeco = card.decoration! as ShapeDecoration;
      expect(cardDeco.color, Colors.white.withValues(alpha: 0.15));
      final cardShape = cardDeco.shape as RoundedSuperellipseBorder;
      expect(cardShape.side.color, Colors.white.withValues(alpha: 0.22));
      expect(cardShape.side.width, 1.5);
      expect(cardShape.borderRadius, BorderRadius.circular(25.2));
      expect(find.text('بطاقة الغلاف'), findsOneWidget);

      // ── RaqimCoverMetrics / RaqimCoverMetric ───────────────────────────
      const bodyWidth = 390.0 - 36.0;
      final metricsRow = find.descendant(
        of: find.byType(RaqimCoverMetrics),
        matching: find.byType(Row),
      );
      expect(metricsRow, findsOneWidget);
      expect(
        tester.getSize(metricsRow).width,
        closeTo(bodyWidth * 0.68, 1e-6),
      );
      expect(
        find.descendant(
          of: find.byType(RaqimCoverMetrics),
          matching: find.byType(Expanded),
        ),
        findsNWidgets(3),
      );

      final metricWidth = (bodyWidth * 0.68 - 16) / 3;
      for (var i = 0; i < 3; i++) {
        expect(
          tester.getSize(find.byType(RaqimCoverMetric).at(i)).width,
          closeTo(metricWidth, 1e-6),
        );
      }
      // RTL row: child 0 is the right-most card, child 1 sits 8px to its left.
      final rightRect = tester.getRect(find.byType(RaqimCoverMetric).at(0));
      final middleRect = tester.getRect(find.byType(RaqimCoverMetric).at(1));
      expect(rightRect.left - middleRect.right, closeTo(8, 1e-6));

      final metric = find.byWidgetPredicate(
        (w) => w is RaqimCoverMetric && w.value == '12',
      );
      final metricBox = _firstContainer(tester, metric);
      expect(metricBox.padding, const EdgeInsets.fromLTRB(9, 8, 9, 9));
      final metricDeco = metricBox.decoration! as ShapeDecoration;
      expect(metricDeco.color, Colors.white.withValues(alpha: 0.16));
      final metricShape = metricDeco.shape as RoundedSuperellipseBorder;
      expect(metricShape.borderRadius, BorderRadius.circular(22.4));

      final value = tester.widget<Text>(find.text('12'));
      expect(value.textDirection, TextDirection.ltr);
      expect(value.style?.fontSize, RaqimType.h3.size);
      expect(value.style?.fontWeight, FontWeight.w800);
      expect(value.style?.color, Colors.white);
      expect(value.style?.fontFeatures, RaqimType.tabularFigures);
      expect(value.maxLines, 1);
      expect(value.overflow, TextOverflow.ellipsis);

      final metricLabel = tester.widget<Text>(find.text('أيام الحضور'));
      expect(metricLabel.style?.fontSize, RaqimType.micro.size);
      expect(metricLabel.style?.color, Colors.white.withValues(alpha: 0.82));

      final amberMetric = find.byWidgetPredicate(
        (w) => w is RaqimCoverMetric && w.amber,
      );
      final amberMetricDeco =
          _firstContainer(tester, amberMetric).decoration! as ShapeDecoration;
      expect(amberMetricDeco.color, AppColors.sun);
      final amberValue = tester.widget<Text>(find.text('5'));
      expect(amberValue.style?.color, AppColors.textPrimary);
      expect(amberValue.style?.fontSize, RaqimType.h3.size);
      final amberLabel = tester.widget<Text>(find.text('أوجه محفوظة'));
      expect(
        amberLabel.style?.color,
        AppColors.textPrimary.withValues(alpha: 0.78),
      );
      expect(amberLabel.style?.fontSize, RaqimType.micro.size);
    });

    testWidgets('RaqimCoverHello endReserve keeps text clear of a start character', (
      tester,
    ) async {
      _setScreen(tester, const Size(320, 700));
      const title = 'عنوان طويل للغلاف يمتد على أكثر من سطر عند العرض الصغير';
      const meta = 'سطر وصفي واحد فقط للغلاف الجديد بجانب الشخصية في الأسفل';

      Widget cover({required double endReserve}) {
        return _rtlApp(
          Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 320,
                height: 260,
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          18,
                          kRaqimCoverTopGap,
                          18,
                          30,
                        ),
                        child: SingleChildScrollView(
                          physics: const NeverScrollableScrollPhysics(),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              RaqimCoverHello(
                                title: title,
                                subtitle: meta,
                                endReserve: endReserve,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const RaqimCoverCharacter(
                      pose: RaqimPose.wave,
                      motion: RaqimCharacterMotion.none,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      // With the md slot (104 px) reserved, the text block is
      // 320 - 36 (body padding) - 104 = 180 px wide and never crosses the
      // character (left 8 .. 112).
      await tester.pumpWidget(cover(endReserve: 104));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.ancestor(
          of: find.text(title),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Padding &&
                w.padding == const EdgeInsetsDirectional.only(end: 104),
          ),
        ),
        findsOneWidget,
      );
      final titleText = tester.widget<Text>(find.text(title));
      expect(titleText.maxLines, 3);
      expect(titleText.overflow, TextOverflow.ellipsis);
      final metaText = tester.widget<Text>(find.text(meta));
      expect(metaText.maxLines, 2);
      expect(metaText.overflow, TextOverflow.ellipsis);
      expect(tester.getSize(find.text(title)).width, 180);
      expect(tester.getSize(find.text(meta)).width, 180);
      final character = tester.getRect(
        find.descendant(
          of: find.byType(RaqimCoverCharacter),
          matching: find.byType(SvgPicture),
        ),
      );
      expect(character, const Rect.fromLTWH(8, 126, 104, 104));
      final titleRect = tester.getRect(find.text(title));
      final metaRect = tester.getRect(find.text(meta));
      expect(titleRect.left, greaterThanOrEqualTo(character.right));
      expect(metaRect.left, greaterThanOrEqualTo(character.right));
      expect(titleRect.left - character.right, 10);

      // Default endReserve (0) keeps the full 284 px content width, so the
      // text runs into the character lane at left 18.
      await tester.pumpWidget(cover(endReserve: 0));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.ancestor(
          of: find.text(title),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Padding &&
                w.padding == const EdgeInsetsDirectional.only(end: 0),
          ),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(find.text(title)).width, 284);
      expect(tester.getSize(find.text(meta)).width, 220);
      expect(tester.getRect(find.text(title)).left, 18);
    });

    testWidgets('survives 320px width at textScale 1.3 with long Arabic', (
      tester,
    ) async {
      _setScreen(tester, const Size(320, 900));
      const longBadge = 'حلقة التحفيظ المسائية للبنين والبنات هذا الفصل الدراسي';
      await tester.pumpWidget(
        _rtlApp(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: RaqimCoverBody(
                    children: const [
                      RaqimCoverHello(
                        kicker: 'صباح الخير يا طالب العلم',
                        kickerIcon: RaqimIcons.sunrise,
                        title:
                            'مرحبًا بك في برنامج تحفيظ القرآن الكريم للعام الدراسي الجديد',
                        highlight: 'برنامج تحفيظ القرآن الكريم',
                        subtitle:
                            'جاهز لحفظ خمسة أوجه جديدة اليوم مع مراجعة الأمس والاستعداد لاختبار الأسبوع القادم بإذن الله',
                      ),
                      RaqimCoverBadge(
                        label: longBadge,
                        iconName: RaqimIcons.book,
                      ),
                      RaqimCoverBadge(
                        label: 'متميز هذا الأسبوع',
                        iconName: RaqimIcons.star,
                        amber: true,
                      ),
                      RaqimCoverChips(
                        children: [
                          RaqimCoverChip(
                            label: 'القرآن الكريم والتجويد والإتقان',
                            iconName: RaqimIcons.book,
                          ),
                          RaqimCoverChip(
                            label: 'الحضور والانضباط اليومي',
                            iconName: RaqimIcons.check,
                          ),
                          RaqimCoverChip(label: 'شهادة إتمام الحفظ السنوية'),
                        ],
                      ),
                      RaqimCoverTitle(
                        text:
                            'خطة الحفظ والمراجعة الأسبوعية للفصل الدراسي الثاني',
                        large: true,
                      ),
                      RaqimCoverSub(
                        text:
                            'Al-Madinah Al-Munawwarah Hifz Program - Level 4 - Second Semester 2026',
                        ltr: true,
                      ),
                      RaqimCoverCard(
                        child: Text(
                          'ملاحظة: يُرجى مراجعة المعلم قبل الاختبار الأسبوعي القادم',
                        ),
                      ),
                      RaqimCoverMetrics(
                        children: [
                          RaqimCoverMetric(
                            value: '12',
                            label: 'أيام الحضور الفعلية',
                          ),
                          RaqimCoverMetric(
                            value: '98%',
                            label: 'نسبة الالتزام بالحضور',
                          ),
                          RaqimCoverMetric(
                            value: '5',
                            label: 'أوجه محفوظة',
                            amber: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      const available = 320.0 - 36.0;
      final badges = find.byType(RaqimCoverBadge);
      for (var i = 0; i < tester.widgetList(badges).length; i++) {
        final size = tester.getSize(badges.at(i));
        expect(size.height, 30);
        expect(size.width, lessThanOrEqualTo(available));
      }
      final chips = find.byType(RaqimCoverChip);
      for (var i = 0; i < tester.widgetList(chips).length; i++) {
        final size = tester.getSize(chips.at(i));
        expect(size.height, 30);
        expect(size.width, lessThanOrEqualTo(available));
      }
      // Long badge / chip labels truncate instead of overflowing.
      expect(tester.widget<Text>(find.text(longBadge)).overflow, TextOverflow.ellipsis);
      expect(
        tester.widget<Text>(find.text('الحضور والانضباط اليومي')).overflow,
        TextOverflow.ellipsis,
      );

      final metricsRow = tester.widget<Row>(
        find.descendant(
          of: find.byType(RaqimCoverMetrics),
          matching: find.byType(Row),
        ),
      );
      expect(metricsRow.children, hasLength(5)); // 3 tiles + 2 gaps
      final metricsWidth = tester
          .getSize(
            find.descendant(
              of: find.byType(RaqimCoverMetrics),
              matching: find.byType(Row),
            ),
          )
          .width;
      expect(metricsWidth, closeTo(available * 0.68, 1e-6));

      // Deeply nested long text is clipped/wrapped, never overflows.
      expect(find.textContaining('خطة الحفظ والمراجعة'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('are static: reduced motion leaves no ticker running', (
      tester,
    ) async {
      _setScreen(tester, const Size(390, 844));
      await tester.pumpWidget(
        _rtlApp(
          const MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              disableAnimations: true,
              accessibleNavigation: true,
            ),
            child: Scaffold(
              body: RaqimCoverBody(
                children: [
                  RaqimCoverHello(
                    kicker: 'مرحبًا',
                    kickerIcon: RaqimIcons.sunrise,
                    title: 'أهلًا بك',
                    highlight: 'أهلًا',
                    subtitle: 'وصف قصير',
                  ),
                  RaqimCoverBadge(label: 'وسام', iconName: RaqimIcons.award),
                  RaqimCoverChips(
                    children: [
                      RaqimCoverChip(label: 'شريحة', iconName: RaqimIcons.book),
                    ],
                  ),
                  RaqimCoverTitle(text: 'عنوان'),
                  RaqimCoverSub(text: 'sub'),
                  RaqimCoverCard(child: Text('بطاقة')),
                  RaqimCoverMetrics(
                    children: [RaqimCoverMetric(value: '1', label: 'تسمية')],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });
}
