import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/metric_charts.dart';
import 'package:raqim/core/widgets/raqim_confetti.dart';
import 'package:raqim/features/auth/data/auth_remote_data_source.dart';
import 'package:raqim/features/auth/data/auth_repository.dart';
import 'package:raqim/features/auth/domain/auth_session.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:raqim/features/auth/presentation/cubits/auth_state.dart';
import 'package:raqim/shared/splash_screen.dart';

/// Auth cubit that records the restore call and holds [AuthRestoring] —
/// no storage or network.
class _StubAuthCubit extends AuthCubit {
  _StubAuthCubit()
    : super(
        AuthRepository(
          remote: AuthRemoteDataSource(dio: Dio()),
          storage: SecureStorage(),
          session: ApiSession(),
        ),
      );

  int restoreCalls = 0;

  @override
  Future<void> restoreSession() async {
    restoreCalls++;
    emit(const AuthRestoring());
  }
}

Widget _wrapSplash(AuthCubit cubit, Widget child) {
  return BlocProvider<AuthCubit>.value(
    value: cubit,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, widget) => Directionality(
        textDirection: TextDirection.rtl,
        child: widget ?? const SizedBox.shrink(),
      ),
      home: child,
    ),
  );
}

void main() {
  group('DistributionBars (haraka.html hdBars)', () {
    testWidgets('grows over 600ms soft with a 50ms default stagger', (
      tester,
    ) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SizedBox(
              width: 200,
              child: DistributionBars(
                key: key,
                values: const [2, 4, 1, 3],
              ),
            ),
          ),
        ),
      );

      final widget = tester.widget<DistributionBars>(find.byKey(key));
      expect(widget.stagger, const Duration(milliseconds: 50));

      List<double> scales() => tester
          .widgetList<Transform>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(Transform),
            ),
          )
          .map((t) => t.transform.storage[5])
          .toList();

      // Anchor the ticker at t = 0, then advance inside the start delay so
      // every bar is still collapsed.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(scales().every((s) => s.abs() < 0.001), isTrue);

      // 300 ms in: 100 ms start delay + 200 ms into the 600 ms soft growth
      // (t = .333 → ~.88), not the old 780 ms curve (~.77), and each bar lags
      // the previous by 50 ms.
      await tester.pump(const Duration(milliseconds: 220));
      final mid = scales();
      expect(mid[0], greaterThan(0.8));
      expect(mid[0], greaterThan(mid[1]));
      expect(mid[1], greaterThan(mid[2]));
      expect(mid[2], greaterThan(mid[3]));
      expect(mid[3], greaterThan(0));

      await tester.pumpAndSettle();
      expect(scales().every((s) => (s - 1).abs() < 0.001), isTrue);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion renders full bars with no transforms', (
      tester,
    ) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: SizedBox(
              width: 200,
              child: DistributionBars(
                key: key,
                values: const [2, 4, 1],
              ),
            ),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byKey(key),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('RaqimConfetti (haraka.html celebration 750ms)', () {
    testWidgets('burst lasts 750ms, then removes itself and completes', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.expand();
            },
          ),
        ),
      );

      var done = false;
      RaqimConfetti.show(context, count: 12).then((_) => done = true);
      await tester.pump();
      expect(find.byKey(raqimConfettiKey), findsOneWidget);
      // Anchor the newly started ticker at t = 0.
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(raqimConfettiKey), findsOneWidget);
      expect(done, isFalse);

      // 500 + 250 = 750 ms: the 750 ms flight is over (not 1400 ms). The
      // controller reports completion on the following frame, which removes
      // the overlay entry.
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump();
      expect(find.byKey(raqimConfettiKey), findsNothing);
      expect(done, isTrue);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('does nothing under reduced motion', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (c) {
                context = c;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );

      final done = RaqimConfetti.show(context);
      await tester.pump();
      expect(find.byKey(raqimConfettiKey), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      await done;
      expect(tester.takeException(), isNull);
    });
  });

  group('SplashScreen root entrance (fade + gentle scale)', () {
    testWidgets('enters with fade + scale, then settles with no wrappers', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final cubit = _StubAuthCubit();
      await tester.pumpWidget(_wrapSplash(cubit, const SplashScreen()));
      await tester.pump();

      Iterable<Opacity> titleOpacities() => tester.widgetList<Opacity>(
        find.ancestor(of: find.text('رقيم'), matching: find.byType(Opacity)),
      );
      Iterable<Transform> titleTransforms() =>
          tester.widgetList<Transform>(
            find.ancestor(
              of: find.text('رقيم'),
              matching: find.byType(Transform),
            ),
          );

      bool isIdentity(Transform t) {
        final m = t.transform.storage;
        return m[0] == 1 && m[5] == 1 && m[12] == 0 && m[13] == 0;
      }

      // First frame: screen fade + scale (and the title pop) start hidden and
      // scaled down (X/Y scale < 1).
      expect(titleOpacities().any((o) => o.opacity == 0), isTrue);
      expect(
        titleTransforms().any(
          (t) =>
              t.transform.storage[0] > 0 &&
              t.transform.storage[0] < 1 &&
              t.transform.storage[5] > 0 &&
              t.transform.storage[5] < 1,
        ),
        isTrue,
      );

      // Mid-flight: still fading in.
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        titleOpacities().any((o) => o.opacity > 0 && o.opacity < 1),
        isTrue,
      );

      await tester.pumpAndSettle();
      expect(titleOpacities().every((o) => o.opacity == 1), isTrue);
      expect(titleTransforms().every(isIdentity), isTrue);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion renders immediately with no tickers', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final cubit = _StubAuthCubit();
      await tester.pumpWidget(
        _wrapSplash(
          cubit,
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: const SplashScreen(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.binding.transientCallbackCount, 0);
      expect(
        tester
            .widgetList<Opacity>(
              find.ancestor(
                of: find.text('رقيم'),
                matching: find.byType(Opacity),
              ),
            )
            .where((o) => o.opacity < 1),
        isEmpty,
      );
      expect(
        tester
            .widgetList<Transform>(
              find.ancestor(
                of: find.text('رقيم'),
                matching: find.byType(Transform),
              ),
            )
            .every((t) {
              final m = t.transform.storage;
              return m[0] == 1 && m[5] == 1 && m[12] == 0 && m[13] == 0;
            }),
        isTrue,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      expect(tester.binding.transientCallbackCount, 0);
    });
  });
}
