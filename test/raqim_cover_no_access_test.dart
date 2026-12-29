import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_backdrop.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_cover.dart';
import 'package:raqim/core/widgets/raqim_cover_character.dart';
import 'package:raqim/core/widgets/raqim_cover_scaffold.dart';
import 'package:raqim/core/widgets/raqim_feedback.dart';
import 'package:raqim/shared/no_access_screen.dart';

Widget _wrap(Widget child, {TextScaler? textScaler}) {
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
  testWidgets('NoAccessScreen uses the a7 ink cover and the sad character', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const NoAccessScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    final scaffold = tester.widget<RaqimCoverScaffold>(
      find.byType(RaqimCoverScaffold),
    );
    expect(scaffold.coverHeight, 308);
    expect(scaffold.backdrop, RaqimBackdropVariant.ink);
    expect(scaffold.title, 'حالة الوصول');
    expect(scaffold.showBack, isTrue);

    final character = tester.widget<RaqimCoverCharacter>(
      find.byType(RaqimCoverCharacter),
    );
    expect(character.pose, RaqimPose.sad);
    expect(character.motion, RaqimCharacterMotion.sway);
    expect(character.slow, isTrue);
    expect(character.width, 130);
    expect(character.bottom, 26);

    expect(find.byType(RaqimCoverBadge), findsNothing);
    expect(find.text('حارس الوصول'), findsNothing);
    expect(find.text('لنصل إلى ما يخصّك فقط'), findsOneWidget);
    expect(find.text('لا وصول بلا ارتباط أو منحة'), findsOneWidget);
    expect(find.byType(RaqimFadePop), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('NoAccessScreen does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(
        const NoAccessScreen(),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(RaqimCoverScaffold), findsOneWidget);
    expect(find.byType(RaqimCoverCharacter), findsOneWidget);
  });
}
