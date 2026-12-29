import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_identity/mosque_app_icon.dart';
import '../core/theme/app_theme.dart';

/// Account avatar used in the account switcher.
///
/// Mosque accounts with a dedicated launcher icon (`aby`, `razi`) show that
/// icon inside a circle; every other account falls back to the initial letter
/// of its display name.
class MosqueAccountAvatar extends StatelessWidget {
  const MosqueAccountAvatar({
    super.key,
    required this.displayName,
    this.mosqueCode,
    this.mosqueName,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
  });

  /// Name shown by the account row; also the semantics fallback and the
  /// source of the initial letter.
  final String displayName;

  /// Backend mosque code (`aby`, `razi`, ...), authoritative for the icon.
  final String? mosqueCode;

  /// Mosque name, only used when the code is missing on old cached profiles.
  final String? mosqueName;

  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final icon = MosqueAppIcon.forMosque(code: mosqueCode, name: mosqueName);
    final tokens = Theme.of(context).extension<AppTokens>();
    final background =
        backgroundColor ??
        tokens?.surfaceSubtle ??
        Theme.of(context).colorScheme.surfaceContainerHighest;
    final foreground =
        foregroundColor ??
        tokens?.textSecondary ??
        Theme.of(context).colorScheme.onSurfaceVariant;

    final hasMosqueIcon = icon != MosqueAppIcon.raqim;

    final avatar = hasMosqueIcon
        ? CircleAvatar(
            radius: radius,
            backgroundColor: background,
            child: ClipOval(
              child: Image.asset(
                icon.asset,
                width: 2 * radius,
                height: 2 * radius,
                fit: BoxFit.cover,
                cacheWidth: math.max(64, (radius * 3).round()),
                errorBuilder: (context, error, stackTrace) =>
                    _InitialAvatar(
                      displayName: displayName,
                      radius: radius,
                      background: background,
                      foreground: foreground,
                    ),
              ),
            ),
          )
        : _InitialAvatar(
            displayName: displayName,
            radius: radius,
            background: background,
            foreground: foreground,
          );

    return Semantics(
      label: hasMosqueIcon ? icon.arabicLabel : displayName,
      image: true,
      child: ExcludeSemantics(child: avatar),
    );
  }
}

class _InitialAvatar extends StatelessWidget {
  const _InitialAvatar({
    required this.displayName,
    required this.radius,
    required this.background,
    required this.foreground,
  });

  final String displayName;
  final double radius;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final trimmed = displayName.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.substring(0, 1);
    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      child: Text(
        initial,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
