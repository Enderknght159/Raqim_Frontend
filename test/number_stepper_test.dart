import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/number_stepper.dart';

class _Host extends StatefulWidget {
  const _Host({
    required this.initial,
    required this.max,
    this.min = 0,
    this.editable = true,
  });

  final int initial;
  final int? max;
  final int min;
  final bool editable;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late int value = widget.initial;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: NumberStepper(
              value: value,
              min: widget.min,
              max: widget.max,
              editable: widget.editable,
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _pumpHost(
  WidgetTester tester, {
  required int initial,
  required int? max,
  int min = 0,
  bool editable = true,
}) {
  return tester.pumpWidget(
    _Host(initial: initial, max: max, min: min, editable: editable),
  );
}

int _value(WidgetTester tester) =>
    tester.widget<NumberStepper>(find.byType(NumberStepper)).value;

String _fieldText(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.text;

Finder get _add => find.widgetWithIcon(IconButton, Icons.add_rounded);
Finder get _remove => find.widgetWithIcon(IconButton, Icons.remove_rounded);

Future<void> _blur(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
}

void main() {
  testWidgets('+ keeps increasing past 10 and 100 when max is null', (
    tester,
  ) async {
    await _pumpHost(tester, initial: 9, max: null);
    expect(_value(tester), 9);

    await tester.tap(_add);
    await tester.pump();
    expect(_value(tester), 10);
    expect(_fieldText(tester), '10');

    await tester.tap(_add);
    await tester.pump();
    expect(_value(tester), 11);

    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    await tester.tap(_add);
    await tester.pump();
    expect(_value(tester), 101);
    expect(_fieldText(tester), '101');

    await tester.enterText(find.byType(TextField), '1000000');
    await tester.pump();
    await tester.tap(_add);
    await tester.pump();
    expect(_value(tester), 1000001);
    expect(_fieldText(tester), '1000001');
    expect(tester.takeException(), isNull);
  });

  testWidgets('− decrements to 0 and then disables', (tester) async {
    await _pumpHost(tester, initial: 2, max: null);
    expect(tester.widget<IconButton>(_remove).onPressed, isNotNull);

    await tester.tap(_remove);
    await tester.pump();
    expect(_value(tester), 1);
    expect(_fieldText(tester), '1');

    await tester.tap(_remove);
    await tester.pump();
    expect(_value(tester), 0);
    expect(_fieldText(tester), '0');
    expect(tester.widget<IconButton>(_remove).onPressed, isNull);
    expect(tester.widget<IconButton>(_add).onPressed, isNotNull);

    await tester.tap(_remove, warnIfMissed: false);
    await tester.pump();
    expect(_value(tester), 0);
  });

  testWidgets('typing 500, 10000 and 1000000 is accepted with no cap', (
    tester,
  ) async {
    await _pumpHost(tester, initial: 5, max: null);

    for (final typed in ['500', '10000', '1000000']) {
      await tester.enterText(find.byType(TextField), typed);
      await tester.pump();
      expect(_value(tester), int.parse(typed));
      expect(_fieldText(tester), typed);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('pasting keeps only digits and accepts a formatted million', (
    tester,
  ) async {
    await _pumpHost(tester, initial: 5, max: null);

    // A pasted string with thousands separators and stray letters: only the
    // digits survive the formatter.
    await tester.enterText(find.byType(TextField), '1,000,000 pts');
    await tester.pump();
    expect(_fieldText(tester), '1000000');
    expect(_value(tester), 1000000);
  });

  testWidgets('tapping the field selects all of its text', (tester) async {
    await _pumpHost(tester, initial: 10000, max: null);

    await tester.tap(find.byType(TextField));
    await tester.pump();

    final controller = tester
        .widget<EditableText>(find.byType(EditableText))
        .controller;
    expect(controller.selection.baseOffset, 0);
    expect(controller.selection.extentOffset, 5);
  });

  testWidgets('clearing the field keeps the value and restores it on blur', (
    tester,
  ) async {
    await _pumpHost(tester, initial: 10000, max: null);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(_fieldText(tester), '');
    expect(_value(tester), 10000);
    expect(tester.takeException(), isNull);

    await _blur(tester);
    expect(_fieldText(tester), '10000');
    expect(_value(tester), 10000);
  });

  testWidgets('buttons still work after the field was cleared', (
    tester,
  ) async {
    await _pumpHost(tester, initial: 7, max: null);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    await tester.tap(_add);
    await tester.pump();

    expect(_value(tester), 8);
    expect(_fieldText(tester), '8');
  });

  testWidgets('leading zeros are normalised on blur', (tester) async {
    await _pumpHost(tester, initial: 5, max: null);

    await tester.enterText(find.byType(TextField), '007');
    await tester.pump();
    expect(_value(tester), 7);
    expect(_fieldText(tester), '007');

    await _blur(tester);
    expect(_fieldText(tester), '7');
    expect(_value(tester), 7);
  });

  testWidgets('a non-null max is still enforced on commit', (tester) async {
    await _pumpHost(tester, initial: 5, max: 30);

    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    // Above the cap is not propagated while typing…
    expect(_value(tester), 5);

    // …and is clamped when the field loses focus.
    await _blur(tester);
    expect(_value(tester), 30);
    expect(_fieldText(tester), '30');
    expect(tester.widget<IconButton>(_add).onPressed, isNull);

    await tester.enterText(find.byType(TextField), '12');
    await tester.pump();
    expect(_value(tester), 12);
    expect(tester.widget<IconButton>(_add).onPressed, isNotNull);
  });

  testWidgets('the field widens for large numbers instead of clipping them', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);

    await _pumpHost(tester, initial: 5, max: null);
    final smallSize = tester.getSize(find.byType(TextField));
    expect(smallSize.width, 64.0);

    await tester.enterText(find.byType(TextField), '1000000');
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    final fieldSize = tester.getSize(find.byType(TextField));
    final painter = TextPainter(
      text: TextSpan(text: '1000000', style: field.style),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    // Width must cover the glyphs plus the 6px horizontal padding on each side.
    expect(fieldSize.width, greaterThanOrEqualTo(painter.width + 12));
    expect(fieldSize.width, greaterThan(smallSize.width));
    expect(tester.takeException(), isNull);

    // The −/+ buttons keep their ≥44px hit targets.
    expect(tester.getSize(_add).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(_add).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(_remove).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(_remove).height, greaterThanOrEqualTo(44));
  });
}
