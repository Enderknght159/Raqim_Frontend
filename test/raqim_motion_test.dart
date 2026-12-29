import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/raqim_motion.dart';

void main() {
  group('RaqimMotion tokens', () {
    test('the five durations are the approved 120..720 ms steps', () {
      expect(RaqimMotion.t1, const Duration(milliseconds: 120));
      expect(RaqimMotion.t2, const Duration(milliseconds: 200));
      expect(RaqimMotion.t3, const Duration(milliseconds: 320));
      expect(RaqimMotion.t4, const Duration(milliseconds: 480));
      expect(RaqimMotion.t5, const Duration(milliseconds: 720));
    });

    test('named prototype durations keep their literal millisecond values', () {
      const expected = <String, Duration>{
        'revealOpacity': Duration(milliseconds: 500),
        'revealMove': Duration(milliseconds: 580),
        'stagger': Duration(milliseconds: 42),
        'tab': Duration(milliseconds: 380),
        'page': Duration(milliseconds: 500),
        'countUp': Duration(milliseconds: 900),
        'grow': Duration(milliseconds: 780),
        'growDelay': Duration(milliseconds: 100),
        'ring': Duration(milliseconds: 950),
        'ringDelay': Duration(milliseconds: 120),
        'draw': Duration(milliseconds: 900),
        'drawDelay': Duration(milliseconds: 160),
        'fadePop': Duration(milliseconds: 450),
        'shake': Duration(milliseconds: 420),
        'shakeStep': Duration(milliseconds: 60),
        'sheetIn': Duration(milliseconds: 560),
        'sheetOut': Duration(milliseconds: 280),
        'backdropIn': Duration(milliseconds: 300),
        'dialogIn': Duration(milliseconds: 460),
        'dialogFade': Duration(milliseconds: 220),
        'appBarSolid': Duration(milliseconds: 280),
        'press': Duration(milliseconds: 90),
        'pressColor': Duration(milliseconds: 120),
        'hop': Duration(milliseconds: 820),
        'charPop': Duration(milliseconds: 450),
        'sheetDragClose': Duration(milliseconds: 1500),
        'scan': Duration(milliseconds: 2200),
      };
      final actual = <String, Duration>{
        'revealOpacity': RaqimMotion.revealOpacity,
        'revealMove': RaqimMotion.revealMove,
        'stagger': RaqimMotion.stagger,
        'tab': RaqimMotion.tab,
        'page': RaqimMotion.page,
        'countUp': RaqimMotion.countUp,
        'grow': RaqimMotion.grow,
        'growDelay': RaqimMotion.growDelay,
        'ring': RaqimMotion.ring,
        'ringDelay': RaqimMotion.ringDelay,
        'draw': RaqimMotion.draw,
        'drawDelay': RaqimMotion.drawDelay,
        'fadePop': RaqimMotion.fadePop,
        'shake': RaqimMotion.shake,
        'shakeStep': RaqimMotion.shakeStep,
        'sheetIn': RaqimMotion.sheetIn,
        'sheetOut': RaqimMotion.sheetOut,
        'backdropIn': RaqimMotion.backdropIn,
        'dialogIn': RaqimMotion.dialogIn,
        'dialogFade': RaqimMotion.dialogFade,
        'appBarSolid': RaqimMotion.appBarSolid,
        'press': RaqimMotion.press,
        'pressColor': RaqimMotion.pressColor,
        'hop': RaqimMotion.hop,
        'charPop': RaqimMotion.charPop,
        'sheetDragClose': RaqimMotion.sheetDragClose,
        'scan': RaqimMotion.scan,
      };
      expect(actual, expected);
    });

    test('curves match the prototype cubic-bezier literals', () {
      List<double> points(Curve curve) {
        final cubic = curve as Cubic;
        return [cubic.a, cubic.b, cubic.c, cubic.d];
      }

      expect(points(RaqimMotion.out), [0.22, 1, 0.36, 1]);
      expect(points(RaqimMotion.soft), [0.32, 1.25, 0.5, 1]);
      expect(points(RaqimMotion.inCurve), [0.5, 0, 0.75, 0]);
      expect(points(RaqimMotion.spring), [0.34, 1.56, 0.64, 1]);
      expect(points(RaqimMotion.snap), [0.2, 0, 0, 1]);
    });

    test('spring presets carry the approved stiffness and damping', () {
      expect(RaqimMotion.snapSpring.stiffness, 600);
      expect(RaqimMotion.snapSpring.damping, 38);
      expect(RaqimMotion.popSpring.stiffness, 420);
      expect(RaqimMotion.popSpring.damping, 26);
      expect(RaqimMotion.settleSpring.stiffness, 260);
      expect(RaqimMotion.settleSpring.damping, 28);
      expect(RaqimMotion.hopSpring.stiffness, 340);
      expect(RaqimMotion.hopSpring.damping, 20);
    });

    testWidgets('reduced motion is detected and collapses durations to zero', (
      tester,
    ) async {
      late BuildContext normal;
      late BuildContext reduced;

      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              Builder(
                builder: (context) {
                  normal = context;
                  return const SizedBox();
                },
              ),
              MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: Builder(
                  builder: (context) {
                    reduced = context;
                    return const SizedBox();
                  },
                ),
              ),
            ],
          ),
        ),
      );

      expect(RaqimMotion.reduced(normal), isFalse);
      expect(RaqimMotion.duration(normal, RaqimMotion.t3), RaqimMotion.t3);

      expect(RaqimMotion.reduced(reduced), isTrue);
      expect(
        RaqimMotion.duration(reduced, RaqimMotion.t3),
        Duration.zero,
      );
    });

    testWidgets(
      'ambient is off in widget tests by default and opt-in except reduced',
      (tester) async {
        addTearDown(() => RaqimMotion.debugAmbientInTests = false);
        RaqimMotion.debugAmbientInTests = false;

        late BuildContext normal;
        late BuildContext reduced;
        late BuildContext bothReduced;
        late BuildContext accessibleOnly;

        await tester.pumpWidget(
          MaterialApp(
            home: Column(
              children: [
                Builder(
                  builder: (context) {
                    normal = context;
                    return const SizedBox();
                  },
                ),
                MediaQuery(
                  data: const MediaQueryData(disableAnimations: true),
                  child: Builder(
                    builder: (context) {
                      reduced = context;
                      return const SizedBox();
                    },
                  ),
                ),
                MediaQuery(
                  data: const MediaQueryData(
                    disableAnimations: true,
                    accessibleNavigation: true,
                  ),
                  child: Builder(
                    builder: (context) {
                      bothReduced = context;
                      return const SizedBox();
                    },
                  ),
                ),
                MediaQuery(
                  data: const MediaQueryData(accessibleNavigation: true),
                  child: Builder(
                    builder: (context) {
                      accessibleOnly = context;
                      return const SizedBox();
                    },
                  ),
                ),
              ],
            ),
          ),
        );

        // The test binding is detected, so ambient is gated off by default.
        expect(RaqimMotion.debugAmbientInTests, isFalse);
        expect(RaqimMotion.ambient(normal), isFalse);
        expect(RaqimMotion.reduced(normal), isFalse);

        // Opting in enables ambient motion on a normal MediaQuery…
        RaqimMotion.debugAmbientInTests = true;
        expect(RaqimMotion.ambient(normal), isTrue);

        // …but disableAnimations (remove animations) always wins.
        expect(RaqimMotion.ambient(reduced), isFalse);
        expect(RaqimMotion.reduced(reduced), isTrue);
        expect(RaqimMotion.ambient(bothReduced), isFalse);
        expect(RaqimMotion.reduced(bothReduced), isTrue);

        // …while accessibleNavigation alone is NOT reduced motion: on Android
        // it is true whenever any accessibility service is enabled, even with
        // animations fully on, so motion must keep running.
        expect(RaqimMotion.reduced(accessibleOnly), isFalse);
        expect(
          RaqimMotion.duration(accessibleOnly, RaqimMotion.t3),
          RaqimMotion.t3,
        );
        expect(RaqimMotion.ambient(accessibleOnly), isTrue);

        // Turning the flag back off restores the test gate.
        RaqimMotion.debugAmbientInTests = false;
        expect(RaqimMotion.ambient(normal), isFalse);
        expect(RaqimMotion.ambient(accessibleOnly), isFalse);
      },
    );
  });
}
