import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'mosque_app_icon.dart';

/// Applies the signed-in mosque's embedded launcher icon.
///
/// Android switches between `activity-alias` components, which also carries the
/// launcher label (the mosque name). iOS switches the alternate app icon from
/// the asset catalog; iOS does not allow changing the display name, so only the
/// icon changes there. On desktop/web this is a safe no-op.
///
/// Never throws: a missing plugin (tests, unsupported platform) or a rejected
/// switch must not break authentication.
class AppIconService {
  AppIconService({MethodChannel? channel, TargetPlatform Function()? platform})
    : _channel = channel ?? const MethodChannel(channelName),
      _platform = platform ?? (() => defaultTargetPlatform);

  static const String channelName = 'raqim/app_icon';

  static final AppIconService instance = AppIconService();

  final MethodChannel _channel;
  final TargetPlatform Function() _platform;

  MosqueAppIcon? _lastRequested;
  bool _missingPluginLogged = false;

  bool get _supported =>
      !kIsWeb &&
      (_platform() == TargetPlatform.android ||
          _platform() == TargetPlatform.iOS);

  /// Applies the icon for [mosqueCode]/[mosqueName] when it differs from the
  /// last request. Safe to call on every auth-state change.
  Future<void> sync({String? mosqueCode, String? mosqueName}) async {
    final icon = MosqueAppIcon.forMosque(code: mosqueCode, name: mosqueName);
    if (icon == _lastRequested) return;
    await apply(icon);
  }

  /// Applies [icon] and returns whether the platform accepted the switch.
  Future<bool> apply(MosqueAppIcon icon) async {
    if (!_supported) {
      _lastRequested = icon;
      return false;
    }
    try {
      final applied = await _channel.invokeMethod<bool>('setIcon', {
        'alias': icon.alias,
        'iosIcon': icon.iosIconName,
        'label': icon.arabicLabel,
      });
      _lastRequested = icon;
      return applied ?? false;
    } on MissingPluginException {
      _lastRequested = icon;
      if (!_missingPluginLogged) {
        _missingPluginLogged = true;
        debugPrint(
          'AppIconService: native channel unavailable; keeping the current icon.',
        );
      }
      return false;
    } on PlatformException catch (error) {
      _lastRequested = icon;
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
    _lastRequested = null;
    _missingPluginLogged = false;
  }
}
