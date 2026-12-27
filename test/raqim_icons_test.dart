import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';

void main() {
  group('Raqim icon set', () {
    test('lists exactly the 101 identity icons and all assets exist', () {
      expect(RaqimIcons.all, hasLength(101));
      for (final name in RaqimIcons.all) {
        final file = File('${RaqimIcons.assetDir}$name.svg');
        expect(file.existsSync(), isTrue, reason: 'missing asset $name.svg');
      }
    });

    test('reserved words get an Icon suffix while keeping the asset name', () {
      expect(RaqimIcons.switchIcon, 'switch');
      expect(RaqimIcons.all, contains('switch'));
    });

    testWidgets('RaqimIcon renders an SvgPicture', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: RaqimIcon(
              RaqimIcons.home,
              size: 24,
              color: Colors.white,
              semanticLabel: 'الرئيسية',
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.bySemanticsLabel('الرئيسية'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('directional icons render with matchTextDirection', (
      tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: RaqimIcon(RaqimIcons.chevLeft, matchTextDirection: true),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
