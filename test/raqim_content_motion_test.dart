import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/raqim_type.dart';
import 'package:raqim/core/widgets/raqim_count_up.dart';
import 'package:raqim/core/widgets/raqim_grow.dart';
import 'package:raqim/core/widgets/raqim_reveal.dart';

Widget _host(Widget child, {bool reduced = false}) {
  return MaterialApp(
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: Center(child: child),
      ),
    ),
  );
}

double _revealOpacity(WidgetTester tester, {Finder? within}) {
  final finder = find.descendant(
    of: within ?? find.byType(RaqimReveal),
    matching: find.byType(FadeTransition),
  );
  return tester.widget<FadeTransition>(finder).opacity.value;
}

List<Transform> _revealTransforms(WidgetTester tester) {
  return tester
      .widgetList<Transform>(
        find.descendant(
          of: find.byType(RaqimReveal),
          matching: find.byType(Transform),
        ),
      )
      .toList();
}

double _growScaleX(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find.descendant(
      of: find.byType(RaqimGrow),
      matching: find.byType(Transform),
    ),
  );
  return transform.transform.storage[0];
}

void main() {
  group('formatCount', () {
    test('groups thousands with Western digits', () {
      expect(formatCount(1234), '1,234');
      expect(formatCount(1234.5, decimals: 1), '1,234.5');
      expect(formatCount(0.25, decimals: 2), '0.25');
    });

    test('keeps the sign and rounds to the requested decimals', () {
      expect(formatCount(-1234), '-1,234');
      expect(formatCount(1234.6), '1,235');
    });
  });

  group('RaqimReveal', () {
    testWidgets('starts hidden and settles fully visible after its delay', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const RaqimReveal(index: 3, child: Text('مرحبا'))),
      );

      expect(_revealOpacity(tester), 0);
      var transforms = _revealTransforms(tester);
      expect(transforms, hasLength(2));
      expect(
        transforms.first.transform.storage[13],
        moreOrLessEquals(16, epsilon: 0.01),
      );

      // index 3 => min(3, 5) * 42ms = 126ms delay.
      await tester.pump(const Duration(milliseconds: 126));
      expect(_revealOpacity(tester), 0);

      await tester.pump(const Duration(milliseconds: 600));
      expect(_revealOpacity(tester), 1);
      transforms = _revealTransforms(tester);
      expect(
        transforms.first.transform.storage[13],
        moreOrLessEquals(0, epsilon: 0.01),
      );
      expect(
        transforms.last.transform.storage[0],
        moreOrLessEquals(1, epsilon: 0.01),
      );
    });

    testWidgets('index 0 starts earlier than index 3', (tester) async {
      await tester.pumpWidget(
        _host(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RaqimReveal(key: ValueKey('early'), child: Text('early')),
              RaqimReveal(key: ValueKey('late'), index: 3, child: Text('late')),
            ],
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        _revealOpacity(tester, within: find.byKey(const ValueKey('early'))),
        greaterThan(0),
      );
      expect(
        _revealOpacity(tester, within: find.byKey(const ValueKey('late'))),
        0,
      );

      await tester.pumpAndSettle();
      expect(
        _revealOpacity(tester, within: find.byKey(const ValueKey('late'))),
        1,
      );
    });

    testWidgets('reduced motion renders the child immediately', (tester) async {
      await tester.pumpWidget(
        _host(const RaqimReveal(index: 4, child: Text('ثابت')), reduced: true),
      );

      expect(find.text('ثابت'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RaqimReveal),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('play: false never animates', (tester) async {
      await tester.pumpWidget(
        _host(const RaqimReveal(index: 2, play: false, child: Text('جاهز'))),
      );

      final revealFade = find.descendant(
        of: find.byType(RaqimReveal),
        matching: find.byType(FadeTransition),
      );
      expect(find.text('جاهز'), findsOneWidget);
      expect(revealFade, findsNothing);

      await tester.pump(const Duration(milliseconds: 400));
      expect(revealFade, findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('disposing mid-delay cancels the pending timer', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const RaqimReveal(index: 5, child: Text('مؤقت'))),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(_host(const SizedBox()));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    });
  });

  group('RaqimCountUp', () {
    testWidgets('first frame shows 0 and counts to 1,234', (tester) async {
      await tester.pumpWidget(_host(const RaqimCountUp(value: 1234)));
      expect(find.text('0'), findsOneWidget);

      await tester.pump(Duration.zero);
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('1,234'), findsOneWidget);
    });

    testWidgets('shows prefix and suffix at both ends', (tester) async {
      await tester.pumpWidget(
        _host(
          const RaqimCountUp(
            value: 1234,
            prefix: '+',
            suffix: ' نقطة',
            delay: Duration(milliseconds: 100),
          ),
        ),
      );
      expect(find.text('+0 نقطة'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('+0 نقطة'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('+1,234 نقطة'), findsOneWidget);
    });

    testWidgets('formats decimals', (tester) async {
      await tester.pumpWidget(
        _host(const RaqimCountUp(value: 12.5, decimals: 1)),
      );
      expect(find.text('0.0'), findsOneWidget);

      await tester.pump(Duration.zero);
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('12.5'), findsOneWidget);
    });

    testWidgets('reduced motion shows the final value on the first frame', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const RaqimCountUp(value: 1234, prefix: '+', suffix: ' نقطة'),
          reduced: true,
        ),
      );

      expect(find.text('+1,234 نقطة'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('changing value re-animates from 0 to the new value', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const RaqimCountUp(value: 100)));
      await tester.pump(Duration.zero);
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('100'), findsOneWidget);

      await tester.pumpWidget(_host(const RaqimCountUp(value: 250)));
      expect(find.text('0'), findsOneWidget);

      await tester.pump(Duration.zero);
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('250'), findsOneWidget);
    });

    testWidgets('adds tabular figures once without duplicating them', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const RaqimCountUp(value: 7), reduced: true),
      );
      var text = tester.widget<Text>(find.text('7'));
      expect(text.style?.fontFeatures, RaqimType.tabularFigures);

      await tester.pumpWidget(
        _host(
          const RaqimCountUp(
            value: 7,
            style: TextStyle(
              fontSize: 14,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          reduced: true,
        ),
      );
      text = tester.widget<Text>(find.text('7'));
      expect(text.style?.fontFeatures, hasLength(1));

      await tester.pumpWidget(
        _host(
          const RaqimCountUp(value: 7, style: TextStyle(fontSize: 14)),
          reduced: true,
        ),
      );
      text = tester.widget<Text>(find.text('7'));
      expect(text.style?.fontFeatures, RaqimType.tabularFigures);
    });
  });

  group('RaqimGrow', () {
    const bar = SizedBox(width: 100, height: 8);

    testWidgets('grows from scaleX 0 to value after delay + duration', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const RaqimGrow(child: bar)));
      expect(_growScaleX(tester), moreOrLessEquals(0, epsilon: 0.01));

      await tester.pump(const Duration(milliseconds: 100));
      expect(_growScaleX(tester), moreOrLessEquals(0, epsilon: 0.01));

      await tester.pump(const Duration(milliseconds: 830));
      expect(_growScaleX(tester), moreOrLessEquals(1.0, epsilon: 0.01));
    });

    testWidgets('ends at the custom value 0.6', (tester) async {
      await tester.pumpWidget(_host(const RaqimGrow(value: 0.6, child: bar)));
      expect(_growScaleX(tester), moreOrLessEquals(0, epsilon: 0.01));

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 830));
      expect(_growScaleX(tester), moreOrLessEquals(0.6, epsilon: 0.01));
    });

    testWidgets('reduced motion shows the value immediately with no ticker', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const RaqimGrow(value: 0.6, child: bar), reduced: true),
      );

      expect(_growScaleX(tester), moreOrLessEquals(0.6, epsilon: 0.01));
      expect(
        find.descendant(
          of: find.byType(RaqimGrow),
          matching: find.byType(AnimatedBuilder),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('zero duration shows the value immediately with no ticker', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const RaqimGrow(value: 0.4, duration: Duration.zero, child: bar)),
      );

      expect(_growScaleX(tester), moreOrLessEquals(0.4, epsilon: 0.01));
      expect(
        find.descendant(
          of: find.byType(RaqimGrow),
          matching: find.byType(AnimatedBuilder),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
    });
  });
}
