import 'package:flutter/material.dart';

/// Motion tokens for Raqim Â«Ø­Ø±ÙƒØ© Ø²Â» (see `docs/MOTION.md`).
///
/// Rules:
/// - five durations only: 120 / 200 / 320 / 480 / 720 ms;
/// - all motion respects the system "remove animations" switch through
///   [reduced] / [duration];
/// - no looping/decorative animation on scroll paths; UI motion is feedback.
abstract final class RaqimMotion {
  static const Duration t1 = Duration(milliseconds: 120);
  static const Duration t2 = Duration(milliseconds: 200);
  static const Duration t3 = Duration(milliseconds: 320);
  static const Duration t4 = Duration(milliseconds: 480);
  static const Duration t5 = Duration(milliseconds: 720);

  /// Standard exit/enter ease (`--e-out`).
  static const Curve out = Cubic(0.22, 1, 0.36, 1);

  /// Soft sheet/cover ease (`--e-soft`).
  static const Curve soft = Cubic(0.32, 0.72, 0.2, 1);

  /// Accelerating exit (`--e-in`).
  static const Curve inCurve = Cubic(0.55, 0, 0.85, 0.45);

  /// Gentle overshoot for badges/checks (`--e-spring`), capped at ~4.5% UI /
  /// 10% hero so it never looks bouncy.
  static const Curve spring = Cubic(0.34, 1.3, 0.64, 1);

  /// Press/pop ease (`--e-snap`).
  static const Curve snap = Cubic(0.2, 0.9, 0.3, 1);

  // Spring presets (stiffness / damping, mass 1) used where physics-driven
  // motion is needed (sheets, expanding pills).
  static const SpringDescription snapSpring = SpringDescription(
    mass: 1,
    stiffness: 600,
    damping: 38,
  );
  static const SpringDescription popSpring = SpringDescription(
    mass: 1,
    stiffness: 420,
    damping: 26,
  );
  static const SpringDescription settleSpring = SpringDescription(
    mass: 1,
    stiffness: 260,
    damping: 28,
  );
  static const SpringDescription hopSpring = SpringDescription(
    mass: 1,
    stiffness: 340,
    damping: 20,
  );

  /// True when the platform/user asked for reduced motion.
  static bool reduced(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    if (mq == null) return false;
    return mq.disableAnimations || mq.accessibleNavigation;
  }

  /// [base] duration, or [Duration.zero] under reduced motion.
  static Duration duration(BuildContext context, Duration base) =>
      reduced(context) ? Duration.zero : base;
}
