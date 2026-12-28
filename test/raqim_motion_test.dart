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
  });
}
