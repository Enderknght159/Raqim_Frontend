import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'mosque_app_icon.dart';

/// Applies the signed-in mosque's embedded launcher icon.
///
/// Android switches between `activity-alias` components, which also carries the
/// launcher label (the mosque name). Toggling a launcher alias can restart the
/// task on some devices, so the switch is **deferred** until the app leaves the
/// foreground ([flushPending]) and never interrupts the user mid-session.
///
/// iOS switches the alternate app icon from the asset catalog. The system shows
/// a confirmation alert for that API, and it cannot change icons silently in the
/// background, so iOS keeps applying immediately.
///
/// Desktop/web is a safe no-op. This service never throws.
class AppIconService {
  AppIconService({MethodChannel? channel, TargetPlatform Function()? platform})
    : _channel = channel ?? const MethodChannel(channelName),
      _platform = platform ?? (() => defaultTargetPlatform);

  static const String channelName = 'raqim/app_icon';

  static final AppIconService instance = AppIconService();

  final MethodChannel _channel;
  final TargetPlatform Function() _platform;

  /// The icon the current auth state wants. Cleared once it is applied.
  MosqueAppIcon? _pending;

  /// The last icon the platform accepted in this process.
  MosqueAppIcon? _applied;

  /// Whether the current native icon was read once on the first sync.
  bool _hydrated = false;
  bool _missingPluginLogged = false;

  bool get _supported =>
      !kIsWeb &&
      (_platform() == TargetPlatform.android ||
          _platform() == TargetPlatform.iOS);

  /// Android needs the deferred path; iOS must stay immediate because
  /// `setAlternateIconName` presents a system confirmation the OS will not show
  /// for a background app.
  bool get _defersUntilBackground => _platform() == TargetPlatform.android;

  /// Records the icon for [mosqueCode]/[mosqueName].
  ///
  /// Android only queues it; call [flushPending] when the app pauses/detaches.
  /// iOS applies it now (the platform requires an active app and shows its own
  /// alert). Safe to call on every auth-state change.
  Future<void> sync({String? mosqueCode, String? mosqueName}) async {
    _pending = MosqueAppIcon.forMosque(code: mosqueCode, name: mosqueName);

    // Read the icon the OS already has once per process. This avoids
    // re-applying the same alias on every launch (which some launchers treat
    // as a task change) and avoids a redundant iOS confirmation alert.
    if (!_hydrated && _applied == null && _supported) {
      _hydrated = true;
      _applied = await current();
    }

    if (_defersUntilBackground) return;
    await flushPending();
  }

  /// Applies the latest requested icon, if any and if it is not already active.
  ///
  /// Android calls this from the app lifecycle (paused/detached), so the icon
  /// changes after the user leaves the app rather than during account switching.
  Future<bool> flushPending() async {
    final icon = _pending;
    if (icon == null) return false;
    if (icon == _applied) {
      _pending = null;
      return false;
    }
    final applied = await apply(icon);
    if (applied) {
      _applied = icon;
      _pending = null;
    }
    return applied;
  }

  /// Applies [icon] immediately and returns whether the platform accepted it.
  Future<bool> apply(MosqueAppIcon icon) async {
    if (!_supported) return false;
    try {
      final applied = await _channel.invokeMethod<bool>('setIcon', {
        'alias': icon.alias,
        'iosIcon': icon.iosIconName,
        'label': icon.arabicLabel,
      });
      if (applied ?? false) _applied = icon;
      return applied ?? false;
    } on MissingPluginException {
      if (!_missingPluginLogged) {
        _missingPluginLogged = true;
        debugPrint(
          'AppIconService: native channel unavailable; keeping the current icon.',
        );
      }
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'AppIconService: could not apply ${icon.alias}: ${error.code} '
        '${error.message ?? ''}',
      );
      return false;
    }
  }

  /// Reads the currently enabled native icon (diagnostics/tests).
  Future<MosqueAppIcon> current() async {
    if (!_supported) return MosqueAppIcon.raqim;
    try {
      final alias = await _channel.invokeMethod<String>('getIcon');
      return MosqueAppIcon.fromAlias(alias);
    } catch (_) {
      return MosqueAppIcon.raqim;
    }
  }

  @visibleForTesting
  void resetForTest() {
    _pending = null;
    _applied = null;
    _hydrated = false;
    _missingPluginLogged = false;
  }
}
