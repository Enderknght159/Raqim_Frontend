import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/network/connectivity_status.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/widgets/connectivity_banner.dart';

const String _offlineLabel = 'وضع عدم الاتصال — تُعرض بيانات مخزنة للقراءة فقط';
const Key _offlineKey = ValueKey<String>('offline');
const Key _onlineKey = ValueKey<String>('online');
const Key _nextKey = ValueKey<String>('next');

ConnectivityStatus _offlineStatus() {
  final status = ConnectivityStatus.forTest(failureThreshold: 1);
  status.markOffline();
  return status;
}

Widget _app(Widget child, {double textScale = 1.0}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
}

/// Banner followed by a keyed 24px box, mirroring the cover sheet where the
/// banner is the first sliver and the next sliver sits directly below it.
Widget _bannerColumn(ConnectivityStatus status) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ConnectivityBanner(status: status),
      const SizedBox(key: _nextKey, height: 24),
    ],
  );
}

void main() {
  group('ConnectivityBanner spacing', () {
    testWidgets('offline banner leaves a 12px gap before the next child', (
      tester,
    ) async {
      final status = _offlineStatus();
      addTearDown(status.reset);

      await tester.pumpWidget(_app(_bannerColumn(status)));
      await tester.pumpAndSettle();

      expect(ConnectivityBanner.gap, 12.0);
      final banner = tester.getRect(find.byKey(_offlineKey));
      final next = tester.getRect(find.byKey(_nextKey));
      expect(next.top - banner.bottom, 12.0);
      expect(next.top - banner.bottom, ConnectivityBanner.gap);
      expect(tester.takeException(), isNull);
    });

    testWidgets('online banner collapses completely (no reserved hole)', (
      tester,
    ) async {
      final status = ConnectivityStatus.forTest();
      addTearDown(status.reset);

      await tester.pumpWidget(_app(_bannerColumn(status)));
      await tester.pumpAndSettle();

      expect(find.byKey(_offlineKey), findsNothing);
      expect(find.byKey(_onlineKey), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_outlined), findsNothing);
      expect(tester.getSize(find.byType(ConnectivityBanner)).height, 0.0);
      expect(tester.getRect(find.byKey(_nextKey)).top, 0.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('offline -> online removes the gap on recovery', (
      tester,
    ) async {
      final status = _offlineStatus();
      addTearDown(status.reset);

      await tester.pumpWidget(_app(_bannerColumn(status)));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(_nextKey)).top -
            tester.getRect(find.byKey(_offlineKey)).bottom,
        12.0,
      );

      status.markOnline();
      await tester.pumpAndSettle();

      expect(find.byKey(_offlineKey), findsNothing);
      expect(tester.getRect(find.byKey(_nextKey)).top, 0.0);
      expect(tester.takeException(), isNull);
    });
  });

  group('ConnectivityBanner identity shape', () {
    testWidgets('offline container uses the r1 squircle shape', (tester) async {
      final status = _offlineStatus();
      addTearDown(status.reset);

      await tester.pumpWidget(_app(_bannerColumn(status)));
      await tester.pumpAndSettle();

      final container = tester.widget<Container>(find.byKey(_offlineKey));
      expect(container.decoration, isA<ShapeDecoration>());
      final decoration = container.decoration! as ShapeDecoration;
      expect(decoration.color, AppColors.amberTint);
      expect(decoration.shape, isA<RoundedSuperellipseBorder>());

      final shape = decoration.shape as RoundedSuperellipseBorder;
      expect(shape.borderRadius, BorderRadius.circular(RaqimRadii.r1));
      expect(
        shape.side,
        const BorderSide(color: AppColors.amber, width: 1),
      );
    });
  });

  group('ConnectivityBanner compact layout', () {
    testWidgets('fits 320px at textScale 1.3 with up to 2 lines, no overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final status = _offlineStatus();
      addTearDown(status.reset);

      await tester.pumpWidget(
        _app(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _bannerColumn(status),
          ),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      final labelFinder = find.text(_offlineLabel);
      expect(labelFinder, findsOneWidget);
      final label = tester.widget<Text>(labelFinder);
      expect(label.maxLines, 2);
      expect(label.softWrap, isNot(false));
      expect(label.overflow, TextOverflow.ellipsis);

      final banner = tester.getRect(find.byKey(_offlineKey));
      final icon = tester.getRect(find.byIcon(Icons.cloud_off_outlined));
      final labelRect = tester.getRect(labelFinder);
      final next = tester.getRect(find.byKey(_nextKey));

      // Everything stays inside the 320px viewport and the sheet padding.
      expect(banner.left, 16.0);
      expect(banner.right, 304.0);
      expect(icon.left, greaterThanOrEqualTo(banner.left + 16));
      expect(icon.right, lessThanOrEqualTo(banner.right - 16));
      expect(labelRect.left, greaterThanOrEqualTo(banner.left + 16));
      expect(labelRect.right, lessThanOrEqualTo(banner.right - 16));
      expect(labelRect.top, greaterThanOrEqualTo(banner.top));
      expect(labelRect.bottom, lessThanOrEqualTo(banner.bottom));
      expect(next.top - banner.bottom, 12.0);

      // Icon is vertically centred against the (up to) two-line label.
      expect(icon.center.dy, closeTo(banner.center.dy, 0.5));

      // Label is rendered over one to two lines at the scaled size.
      final oneLine = TextPainter(
        text: TextSpan(text: label.data, style: label.style),
        textDirection: TextDirection.rtl,
        textScaler: const TextScaler.linear(1.3),
        maxLines: 1,
      )..layout(maxWidth: labelRect.width);
      expect(labelRect.height, greaterThanOrEqualTo(oneLine.height - 0.5));
      expect(labelRect.height, lessThanOrEqualTo(oneLine.height * 2 + 0.5));
    });
  });
}
