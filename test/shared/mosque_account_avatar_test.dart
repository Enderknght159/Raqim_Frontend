import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/shared/mosque_account_avatar.dart';

Widget _wrap(Widget child, {double width = 320}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: Center(child: child)),
      ),
    ),
  );
}

AssetImage _imageAsset(WidgetTester tester) {
  final image = tester.widget<Image>(
    find.descendant(
      of: find.byType(MosqueAccountAvatar),
      matching: find.byType(Image),
    ),
  );
  final provider = image.image;
  if (provider is ResizeImage) {
    expect(provider.imageProvider, isA<AssetImage>());
    return provider.imageProvider as AssetImage;
  }
  expect(provider, isA<AssetImage>());
  return provider as AssetImage;
}

void main() {
  testWidgets('aby code shows the aby asset and no initial letter', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const MosqueAccountAvatar(
          displayName: 'عمر',
          mosqueCode: 'aby',
          radius: 20,
        ),
      ),
    );
    await tester.pump();

    expect(_imageAsset(tester).assetName, 'assets/mosque_icons/aby.png');
    expect(
      find.descendant(
        of: find.byType(MosqueAccountAvatar),
        matching: find.byType(Text),
      ),
      findsNothing,
    );
  });

  testWidgets('razi resolves by name only', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const MosqueAccountAvatar(
          displayName: 'أحمد',
          mosqueName: 'جامع الرازي',
          radius: 20,
        ),
      ),
    );
    await tester.pump();

    expect(_imageAsset(tester).assetName, 'assets/mosque_icons/razi.png');
  });

  testWidgets('unknown mosque falls back to the initial letter', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const MosqueAccountAvatar(
          displayName: 'عبدالله',
          mosqueCode: 'unknown',
          mosqueName: 'مسجد آخر',
          radius: 20,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('ع'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MosqueAccountAvatar),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
  });

  testWidgets('empty display name shows a question mark', (tester) async {
    await tester.pumpWidget(
      _wrap(const MosqueAccountAvatar(displayName: '   ', radius: 20)),
    );
    await tester.pump();

    expect(find.text('?'), findsOneWidget);
  });

  testWidgets('320px width with radius 20 does not overflow', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const MosqueAccountAvatar(
          displayName: 'عبدالرحمن',
          mosqueCode: 'aby',
          radius: 20,
        ),
        width: 320,
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);

    final size = tester.getSize(find.byType(MosqueAccountAvatar));
    expect(size.width, lessThanOrEqualTo(320));
    expect(size.height, lessThanOrEqualTo(320));
  });
}
