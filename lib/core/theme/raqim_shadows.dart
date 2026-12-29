import 'package:flutter/material.dart';

/// Light shadow tokens «الظل الخفيف» — Raqim identity «و».
///
/// Source: the `data-sh="soft"` preset in `ui-lab/calm.css`
/// (`--sh-card` … `--sh-dot`, "خفيفة"). Each token is the Flutter conversion
/// of that CSS `box-shadow` (`0 Ypx blur -spread rgba(...)`), with the blur
/// already converted to Flutter's sigma-based `blurRadius`, so the values are
/// used as-is.
///
/// Owner decision (2026-12-28): the light shadow is now part of the visual
/// identity, overriding the earlier "no shadows" rule in `docs/COVER_SYSTEM.md`
/// and `docs/MOTION.md` for the elements below. Rings/hairlines stay as they
/// are; this file only supplies the soft drop shadows.
///
/// Every token is a single-element `const` list so it can be passed directly
/// to `BoxDecoration(boxShadow: …)` / `ShapeDecoration(shadows: …)` or spread
/// (`...RaqimShadows.card`) into a list with rings.
abstract final class RaqimShadows {
  /// Rows and course cards (`.ms-row`, `.ms-course`) — `--sh-card`.
  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(
      color: Color(0x470E2E3A),
      offset: Offset(0, 10),
      blurRadius: 16.5,
      spreadRadius: -18,
    ),
  ];

  /// Floating stat cards (`.ms-stats.float .ms-stat`) — `--sh-stat`.
  static const List<BoxShadow> stat = <BoxShadow>[
    BoxShadow(
      color: Color(0x4D08382A),
      offset: Offset(0, 8),
      blurRadius: 13.0,
      spreadRadius: -14,
    ),
  ];

  /// Tickets (`.ms-ticket`) — `--sh-ticket`.
  static const List<BoxShadow> ticket = <BoxShadow>[
    BoxShadow(
      color: Color(0x6B083626),
      offset: Offset(0, 12),
      blurRadius: 18.0,
      spreadRadius: -18,
    ),
  ];

  /// Bottom sheets and work forms (`.rg-sheet`, `.rg-wform`) — `--sh-sheet`.
  static const List<BoxShadow> sheet = <BoxShadow>[
    BoxShadow(
      color: Color(0x80023626),
      offset: Offset(0, -10),
      blurRadius: 16.5,
      spreadRadius: -22,
    ),
  ];

  /// Bottom dock (`.rg-dk.dk2`) — `--sh-dock`.
  static const List<BoxShadow> dock = <BoxShadow>[
    BoxShadow(
      color: Color(0x5208382A),
      offset: Offset(0, 12),
      blurRadius: 20.0,
      spreadRadius: -18,
    ),
  ];

  /// Active dock item (`.dk2 a.on`) — `--sh-dockon`.
  static const List<BoxShadow> dockOn = <BoxShadow>[
    BoxShadow(
      color: Color(0x73006E4C),
      offset: Offset(0, 6),
      blurRadius: 10.0,
      spreadRadius: -8,
    ),
  ];

  /// Floating action button (`.ms-fab`) — `--sh-fab`.
  static const List<BoxShadow> fab = <BoxShadow>[
    BoxShadow(
      color: Color(0x8000805A),
      offset: Offset(0, 10),
      blurRadius: 15.0,
      spreadRadius: -10,
    ),
  ];

  /// Primary CTA button (`.rg-cta`) — `--sh-cta`.
  static const List<BoxShadow> cta = <BoxShadow>[
    BoxShadow(
      color: Color(0x8000364E),
      offset: Offset(0, 10),
      blurRadius: 13.0,
      spreadRadius: -10,
    ),
  ];

  /// Small CTA button (`.rg-cta-sm`) — `--sh-ctasm`.
  static const List<BoxShadow> ctaSm = <BoxShadow>[
    BoxShadow(
      color: Color(0x80002C40),
      offset: Offset(0, 8),
      blurRadius: 11.0,
      spreadRadius: -10,
    ),
  ];

  /// Note sticker (`.sh-sticker`) — `--sh-sticker`.
  static const List<BoxShadow> sticker = <BoxShadow>[
    BoxShadow(
      color: Color(0x406E4600),
      offset: Offset(0, 6),
      blurRadius: 8.0,
      spreadRadius: -8,
    ),
  ];

  /// Notification bell (`.sh-bell`) — `--sh-bell`.
  static const List<BoxShadow> bell = <BoxShadow>[
    BoxShadow(
      color: Color(0x40000000),
      offset: Offset(0, 6),
      blurRadius: 10.0,
      spreadRadius: -8,
    ),
  ];

  /// Wordmark tile (`.sh-wlogo`) — `--sh-wlogo`.
  static const List<BoxShadow> wordmark = <BoxShadow>[
    BoxShadow(
      color: Color(0x52042836),
      offset: Offset(0, 10),
      blurRadius: 15.0,
      spreadRadius: -12,
    ),
  ];

  /// Small status dot (`.ms-dot`) — `--sh-dot`.
  static const List<BoxShadow> dot = <BoxShadow>[
    BoxShadow(
      color: Color(0x380E2E3A),
      offset: Offset(0, 2),
      blurRadius: 2.5,
      spreadRadius: -2,
    ),
  ];

  /// All soft tokens keyed by their CSS custom property name.
  static const Map<String, List<BoxShadow>> all = <String, List<BoxShadow>>{
    '--sh-card': card,
    '--sh-stat': stat,
    '--sh-ticket': ticket,
    '--sh-sheet': sheet,
    '--sh-dock': dock,
    '--sh-dockon': dockOn,
    '--sh-fab': fab,
    '--sh-cta': cta,
    '--sh-ctasm': ctaSm,
    '--sh-sticker': sticker,
    '--sh-bell': bell,
    '--sh-wlogo': wordmark,
    '--sh-dot': dot,
  };
}
