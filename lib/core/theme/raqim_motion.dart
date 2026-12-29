import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Motion tokens for Raqim «حركة ز» (see `docs/MOTION.md`).
///
/// Rules:
/// - base tokens [t1]..[t5] cover generic UI transitions (120 / 200 / 320 /
///   480 / 720 ms); the named prototype durations below are the literal
///   timings of the cover/identity prototype (`docs/COVER_SYSTEM.md` §2.7) for
///   the component that owns that motion;
/// - all motion respects the system "remove animations" switch through
///   [reduced] / [duration];
/// - ambient/decorative loops (character bob, idle pulses…) must also check
///   [ambient] so widget tests stay deterministic;
/// - no looping/decorative animation on scroll paths; UI motion is feedback.
abstract final class RaqimMotion {
  static const Duration t1 = Duration(milliseconds: 120);
  static const Duration t2 = Duration(milliseconds: 200);
  static const Duration t3 = Duration(milliseconds: 320);
  static const Duration t4 = Duration(milliseconds: 480);
  static const Duration t5 = Duration(milliseconds: 720);

  // ── Named prototype durations (literal ms from `ui-lab` / COVER_SYSTEM) ──

  /// Page reveal: opacity fade (500 ms, [out]).
  static const Duration revealOpacity = Duration(milliseconds: 500);

  /// Page reveal: translate/scale settle (580 ms, [soft]).
  static const Duration revealMove = Duration(milliseconds: 580);

  /// Stagger step per revealed item (`min(index, 5) * 42 ms`).
  static const Duration stagger = Duration(milliseconds: 42);

  /// Tab-switch entrance (`.pa-page` tab, 380 ms [soft]).
  static const Duration tab = Duration(milliseconds: 380);

  /// Push/pop page transition (500 ms [soft]).
  static const Duration page = Duration(milliseconds: 500);

  /// Count-up numbers (`[data-count]`, easeOutCubic).
  static const Duration countUp = Duration(milliseconds: 900);

  /// Bar/ring growth (`[data-grow]`, scaleX on [soft]).
  static const Duration grow = Duration(milliseconds: 780);

  /// Delay before growth starts.
  static const Duration growDelay = Duration(milliseconds: 100);

  /// Progress ring sweep.
  static const Duration ring = Duration(milliseconds: 950);

  /// Delay before the ring sweep starts.
  static const Duration ringDelay = Duration(milliseconds: 120);

  /// SVG path/line draw (`stroke-dashoffset`).
  static const Duration draw = Duration(milliseconds: 900);

  /// Delay before line drawing starts.
  static const Duration drawDelay = Duration(milliseconds: 160);

  /// Fade-pop entrance of small floating tokens (bubble/badge).
  static const Duration fadePop = Duration(milliseconds: 450);

  /// Character hop / tilt gesture (820 ms, [spring]).
  static const Duration shake = Duration(milliseconds: 420);

  /// Per-step interval of a multi-step shake.
  static const Duration shakeStep = Duration(milliseconds: 60);

  /// Bottom sheet enter.
  static const Duration sheetIn = Duration(milliseconds: 560);

  /// Bottom sheet exit.
  static const Duration sheetOut = Duration(milliseconds: 280);

  /// Backdrop dim fade-in behind sheets/dialogs.
  static const Duration backdropIn = Duration(milliseconds: 300);

  /// Dialog/overlay enter.
  static const Duration dialogIn = Duration(milliseconds: 460);

  /// Dialog scrim fade.
  static const Duration dialogFade = Duration(milliseconds: 220);

  /// App bar colour/border transition to `is-solid` (0.28 s in cover CSS).
  static const Duration appBarSolid = Duration(milliseconds: 280);

  /// Press feedback: translate/scale.
  static const Duration press = Duration(milliseconds: 90);

  /// Press feedback: colour/overlay fade.
  static const Duration pressColor = Duration(milliseconds: 120);

  /// Character hop (`charHop`, 0.82 s [spring]).
  static const Duration hop = Duration(milliseconds: 820);

  /// Character bubble pop (`char-bubble` enter, spring).
  static const Duration charPop = Duration(milliseconds: 450);

  /// Long sheet drag-to-close timing (1500 ms); also the 1500 ms dwell a
  /// character speech bubble stays on screen.
  static const Duration sheetDragClose = Duration(milliseconds: 1500);

  /// Barcode / QR scan line sweep period.
  static const Duration scan = Duration(milliseconds: 2200);

  /// Standard exit/enter ease (`--e-out`).
  static const Curve out = Cubic(0.22, 1, 0.36, 1);

  /// Soft sheet/cover ease (`--e-soft`).
  static const Curve soft = Cubic(0.32, 1.25, 0.5, 1);

  /// Accelerating exit (`--e-in`).
  static const Curve inCurve = Cubic(0.5, 0, 0.75, 0);

  /// Gentle overshoot for badges/checks (`--e-spring`), capped at ~4.5% UI /
  /// 10% hero so it never looks bouncy.
  static const Curve spring = Cubic(0.34, 1.56, 0.64, 1);

  /// Press/pop ease (`--e-snap`).
  static const Curve snap = Cubic(0.2, 0, 0, 1);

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

  /// True when the `FLUTTER_TEST` compile-time define is set (`-D`).
  ///
  /// Note: `flutter test` passes `FLUTTER_TEST` as a process environment
  /// variable, not a `-D` define, so this is usually `false` under plain
  /// `flutter test`. [ambient] therefore also checks the test binding (below);
  /// this const is kept as a cheap extra signal for runners that do pass `-D`.
  static const bool isFlutterTest = bool.fromEnvironment('FLUTTER_TEST');

  /// Test-only opt-in for ambient motion.
  ///
  /// Ambient/decorative loops are off inside `flutter test` so
  /// `pumpAndSettle` and golden timing stay deterministic. A test that must
  /// exercise the ambient path sets this to `true` (and resets it to `false`
  /// in `addTearDown`). Reduced motion still wins over this flag. Never set it
  /// in production code.
  static bool debugAmbientInTests = false;

  /// True when running under `flutter test` / `integration_test`.
  ///
  /// `flutter test` installs a `TestWidgetsFlutterBinding` whose
  /// `platformDispatcher` is a `TestPlatformDispatcher` wrapper, while in a
  /// real app `WidgetsBinding.instance.platformDispatcher` is identical to
  /// `ui.PlatformDispatcher.instance`. Uses only `dart:ui` (web-safe) and is
  /// evaluated at call time, so no compile-time define is required.
  static bool get _underTest {
    if (isFlutterTest) return true;
    final binding = WidgetsBinding.instance;
    return !identical(
      binding.platformDispatcher,
      ui.PlatformDispatcher.instance,
    );
  }

  /// True when the platform/user asked for reduced motion.
  ///
  /// Follows the platform's remove-animations signal only
  /// (`MediaQuery.disableAnimations`: Android `animator_duration_scale == 0`,
  /// iOS/macOS Reduce Motion, web `prefers-reduced-motion: reduce`).
  ///
  /// Deliberately ignores `MediaQuery.accessibleNavigation`: on Android that
  /// flag turns true merely because *any* accessibility service is enabled,
  /// even while animations are fully on (`animator_duration_scale == 1.0`).
  /// Treating it as reduced motion silently disabled every Raqim animation
  /// for those users, so accessibility services that do not remove
  /// animations must not lose motion.
  static bool reduced(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    if (mq == null) return false;
    return mq.disableAnimations;
  }

  /// [base] duration, or [Duration.zero] under reduced motion.
  static Duration duration(BuildContext context, Duration base) =>
      reduced(context) ? Duration.zero : base;

  /// Whether ambient/decorative motion (character bob/sway, idle loops,
  /// scan sweeps) may run in [context].
  ///
  /// Returns `false` when [reduced] is true, and also `false` under
  /// `flutter test` unless [debugAmbientInTests] is set. Pure-Dart constants
  /// stay usable without a context; one-shot/feedback animations only need
  /// [reduced] / [duration].
  static bool ambient(BuildContext context) {
    if (reduced(context)) return false;
    return !_underTest || debugAmbientInTests;
  }
}
