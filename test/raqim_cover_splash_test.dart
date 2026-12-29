import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/storage/secure_storage.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/raqim_character.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';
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

Widget _wrap(
  AuthCubit cubit,
  Widget child, {
  TextScaler? textScaler,
}) {
  return BlocProvider<AuthCubit>.value(
    value: cubit,
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, widget) {
        Widget result = Directionality(
          textDirection: TextDirection.rtl,
          child: widget ?? const SizedBox.shrink(),
        );
        if (textScaler != null) {
          result = MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: result,
          );
        }
        return result;
      },
      home: child,
    ),
  );
}

void main() {
  testWidgets('SplashScreen matches a1-splash layout, texts and widgets', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    final semantics = tester.ensureSemantics();

    final cubit = _StubAuthCubit();
    await tester.pumpWidget(_wrap(cubit, const SplashScreen()));
    // Must terminate: pop entrances are one-shot, ambient loops are off
    // under the test binding.
    await tester.pumpAndSettle();

    // Session restore still runs once.
    expect(cubit.restoreCalls, 1);

    // Green board `#00A572`.
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, AppColors.brand);

    // Texts.
    expect(find.text('رقيم'), findsOneWidget);
    expect(find.text('منصة إدارة الحلقات والمدارس القرآنية'), findsOneWidget);
    expect(find.text('الإقلاع الآمن · استعادة الجلسة'), findsOneWidget);
    expect(find.text('تخطي'), findsOneWidget);
    expect(find.bySemanticsLabel('جارٍ التجهيز'), findsOneWidget);
    semantics.dispose();

    // Character: wave-hi, 190 (new-identity hero scale), bob.
    final character = tester.widget<RaqimCharacter>(
      find.byType(RaqimCharacter),
    );
    expect(character.pose, RaqimPose.waveHi);
    expect(character.size, 190);
    expect(character.motion, RaqimCharacterMotion.bob);
    expect(character.semanticLabel, 'شخصية رقيم ترحب');

    // White logo 76 at top-right (`top: 44 - 20`, `right: 22`).
    final logo = tester.widget<SvgPicture>(find.byKey(const Key('splash-logo')));
    expect(logo.width, 76);
    expect(logo.height, 76);
    expect(logo.semanticsLabel, 'شعار رقيم الأبيض');
    // The white mark is inlined (white body + sun accent), not class-styled.
    final loader = logo.bytesLoader;
    expect(loader, isA<SvgStringLoader>());
    final source = (loader as SvgStringLoader).provideSvg(null);
    expect(source, isNot(contains('<style')));
    expect(source, isNot(contains('class="cls-1"')));
    expect(source.toLowerCase(), contains('fill="#fff"'));
    expect(source.toLowerCase(), contains('fill="#f59e0b"'));
    final logoRect = tester.getRect(find.byKey(const Key('splash-logo')));
    expect(logoRect.width, 76);
    expect(logoRect.height, 76);
    expect(logoRect.right, 390 - 22);
    expect(logoRect.top, 24);

    // Backdrop `.sp-blob` shapes: sizes and literal CSS positions.
    final b1 = tester.getRect(find.byKey(const Key('splash-blob-b1')));
    expect(b1.size, const Size(300, 300));
    expect(b1.right, 390 + 120);
    expect(b1.top, -90);
    final b2 = tester.getRect(find.byKey(const Key('splash-blob-b2')));
    expect(b2.size, const Size(150, 150));
    expect(b2.left, -56);
    expect(b2.bottom, 844 - 150);
    final b3 = tester.getRect(find.byKey(const Key('splash-blob-b3')));
    expect(b3.width, closeTo(88, 0.01));
    expect(b3.height, closeTo(88, 0.01));
    expect(b3.left, closeTo(390 * 0.22, 0.01));
    expect(b3.top, closeTo(844 * 0.16, 0.01));

    // Three 9 px preparing dots.
    final dots = find.descendant(
      of: find.byKey(const Key('splash-dots')),
      matching: find.byType(Container),
    );
    expect(dots, findsNWidgets(3));
    for (final element in dots.evaluate()) {
      final box = element.renderObject! as RenderBox;
      expect(box.size, const Size(9, 9));
    }

    // Foot pill: 34 px capsule with the 15 px shield-check icon.
    final pill = tester.getSize(find.byKey(const Key('splash-pill')));
    expect(pill.height, 34);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is RaqimIcon &&
            w.name == RaqimIcons.shieldCheck &&
            w.size == 15 &&
            w.color == Colors.white,
      ),
      findsOneWidget,
    );

    // Skip: 36 px outlined capsule with the trailing arrow.
    final skip = tester.getSize(find.byKey(const Key('splash-skip')));
    expect(skip.height, 36);
    expect(
      find.byWidgetPredicate(
        (w) => w is RaqimIcon && w.name == RaqimIcons.arrowLeft,
      ),
      findsOneWidget,
    );

    // Nothing animating after settle in tests (ambient loops off).
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SplashScreen does not overflow at 320px with text scale 1.3', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    final cubit = _StubAuthCubit();
    await tester.pumpWidget(
      _wrap(
        cubit,
        const SplashScreen(),
        textScaler: const TextScaler.linear(1.3),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('رقيم'), findsOneWidget);
    expect(find.text('الإقلاع الآمن · استعادة الجلسة'), findsOneWidget);
    expect(find.text('تخطي'), findsOneWidget);
    expect(find.byType(RaqimCharacter), findsOneWidget);
  });

  testWidgets('reduced motion keeps the splash still — dots never tick', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    // Opt in to ambient loops first: only reduced motion may stop them now.
    SplashScreen.debugAmbientLoopsInTests = true;
    addTearDown(() => SplashScreen.debugAmbientLoopsInTests = false);

    final cubit = _StubAuthCubit();
    await tester.pumpWidget(
      _wrap(
        cubit,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: true),
            child: const SplashScreen(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.binding.transientCallbackCount, 0);
    expect(find.text('رقيم'), findsOneWidget);
    expect(find.text('منصة إدارة الحلقات والمدارس القرآنية'), findsOneWidget);

    Finder blobBox() => find.descendant(
      of: find.byKey(const Key('splash-blob-b1')),
      matching: find.byType(DecoratedBox),
    );
    final before = tester.getRect(blobBox());
    await tester.pump(const Duration(milliseconds: 1200));
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.getRect(blobBox()), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ambient loops animate when opted in and stop on dispose', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    SplashScreen.debugAmbientLoopsInTests = true;
    addTearDown(() => SplashScreen.debugAmbientLoopsInTests = false);

    final cubit = _StubAuthCubit();
    await tester.pumpWidget(_wrap(cubit, const SplashScreen()));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    Finder blobBox() => find.descendant(
      of: find.byKey(const Key('splash-blob-b1')),
      matching: find.byType(DecoratedBox),
    );
    final before = tester.getRect(blobBox());
    await tester.pump(const Duration(milliseconds: 900));
    final after = tester.getRect(blobBox());
    expect(after.top, isNot(equals(before.top)));

    // Disposing the tree stops and disposes every ticker and timer.
    await tester.pumpWidget(const SizedBox());
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('skip replaces the splash with /welcome immediately', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    final cubit = _StubAuthCubit();
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: '/welcome',
          builder: (context, state) =>
              const Scaffold(body: Text('welcome-route')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<AuthCubit>.value(
        value: cubit,
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(cubit.restoreCalls, 1);
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('splash-skip')));
    await tester.pumpAndSettle();

    expect(find.text('welcome-route'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(router.canPop(), isFalse);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/welcome');
    expect(tester.takeException(), isNull);
  });

  testWidgets('splash auto-advances to /welcome after 2500ms', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    final cubit = _StubAuthCubit();
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: '/welcome',
          builder: (context, state) =>
              const Scaffold(body: Text('welcome-route')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<AuthCubit>.value(
        value: cubit,
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(cubit.restoreCalls, 1);

    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('welcome-route'), findsNothing);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('welcome-route'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
