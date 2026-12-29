import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

/// Persistence hook for the active surface ("mode") per user id.
///
/// [SecureStorage] is the production implementation; tests (or platforms
/// where secure storage is unavailable) can pass [InMemoryActiveModeStore].
abstract class ActiveModeStore {
  Future<String?> readActiveMode(int userId);
  Future<void> writeActiveMode(int userId, String mode);
}

/// In-memory fallback for the active surface. Modes still survive account
/// switches within one app session, but not an app restart.
class InMemoryActiveModeStore implements ActiveModeStore {
  final Map<int, String> _modes = {};

  @override
  Future<String?> readActiveMode(int userId) async => _modes[userId];

  @override
  Future<void> writeActiveMode(int userId, String mode) async {
    _modes[userId] = mode;
  }
}

/// Token/PIN storage.
///
/// Primary store: [FlutterSecureStorage] (secure, Android/iOS). Because the
/// trial may also run on Windows/web dev where the plugin can be unavailable,
/// every value is mirrored to a local file in the app-support directory so a
/// session survives app restarts on any supported platform.
class SecureStorage implements ActiveModeStore {
  SecureStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _accessTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _pinKey = 'kiosk_pin';
  static const _accountsKey = 'saved_accounts';
  static const _activeAccountKey = 'active_account';
  static const _activeModesKey = 'active_modes';

  final FlutterSecureStorage _storage;

  Future<File> _fallbackFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}session.json');
  }

  Future<Map<String, String>> _readFallback() async {
    try {
      final file = await _fallbackFile();
      if (!await file.exists()) return const {};
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return const {};
      return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      return const {};
    }
  }

  Future<void> _writeFallback(Map<String, String> entries) async {
    try {
      final current = await _readFallback();
      current.addAll(entries);
      final file = await _fallbackFile();
      await file.writeAsString(jsonEncode(current), flush: true);
    } catch (_) {
      // Best-effort; secure storage remains the primary path on mobile.
    }
  }

  Future<String?> _secureRead(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _secureWrite(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {
      // Ignored; the file mirror is the fallback.
    }
  }

  Future<void> _secureDelete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }

  Future<String?> readAccessToken() async {
    final secure = await _secureRead(_accessTokenKey);
    if (secure != null && secure.isNotEmpty) return secure;
    return (await _readFallback())[_accessTokenKey];
  }

  Future<void> writeAccessToken(String token) async {
    await _secureWrite(_accessTokenKey, token);
    await _writeFallback({_accessTokenKey: token});
  }

  Future<String?> readRefreshToken() async {
    final secure = await _secureRead(_refreshTokenKey);
    if (secure != null && secure.isNotEmpty) return secure;
    return (await _readFallback())[_refreshTokenKey];
  }

  Future<void> writeRefreshToken(String token) async {
    await _secureWrite(_refreshTokenKey, token);
    await _writeFallback({_refreshTokenKey: token});
  }

  Future<String?> readAccountsJson() async {
    final secure = await _secureRead(_accountsKey);
    if (secure != null && secure.isNotEmpty) return secure;
    return (await _readFallback())[_accountsKey];
  }

  Future<void> writeAccountsJson(String json) async {
    await _secureWrite(_accountsKey, json);
    await _writeFallback({_accountsKey: json});
  }

  Future<String?> readActiveAccountId() async {
    final secure = await _secureRead(_activeAccountKey);
    if (secure != null && secure.isNotEmpty) return secure;
    return (await _readFallback())[_activeAccountKey];
  }

  Future<void> writeActiveAccountId(String? id) async {
    if (id == null) {
      await _secureDelete(_activeAccountKey);
      try {
        final file = await _fallbackFile();
        if (await file.exists()) {
          final current = await _readFallback();
          current.remove(_activeAccountKey);
          await file.writeAsString(jsonEncode(current), flush: true);
        }
      } catch (_) {}
      return;
    }
    await _secureWrite(_activeAccountKey, id);
    await _writeFallback({_activeAccountKey: id});
  }

  Future<Map<String, String>> _readActiveModes() async {
    final secure = await _secureRead(_activeModesKey);
    final raw = (secure != null && secure.isNotEmpty)
        ? secure
        : (await _readFallback())[_activeModesKey];
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {for (final e in decoded.entries) '${e.key}': '${e.value}'};
    } catch (_) {
      return const {};
    }
  }

  /// Last active surface (`student` / `supervisor` / `teacher`) saved for
  /// [userId], or null when the account never chose one.
  @override
  Future<String?> readActiveMode(int userId) async {
    return (await _readActiveModes())['$userId'];
  }

  /// Best-effort per-account active surface (kept across restarts and account
  /// switches; the in-memory mode stays authoritative if this fails).
  @override
  Future<void> writeActiveMode(int userId, String mode) async {
    final current = Map<String, String>.from(await _readActiveModes());
    current['$userId'] = mode;
    final json = jsonEncode(current);
    await _secureWrite(_activeModesKey, json);
    await _writeFallback({_activeModesKey: json});
  }

  /// Removes only the active access/refresh tokens (keeps saved accounts).
  Future<void> clearActiveTokens() async {
    await _secureDelete(_accessTokenKey);
    await _secureDelete(_refreshTokenKey);
    try {
      final file = await _fallbackFile();
      if (!await file.exists()) return;
      final current = await _readFallback();
      current.remove(_accessTokenKey);
      current.remove(_refreshTokenKey);
      await file.writeAsString(jsonEncode(current), flush: true);
    } catch (_) {}
  }

  Future<String?> readPin() async {
    final secure = await _secureRead(_pinKey);
    if (secure != null && secure.isNotEmpty) return secure;
    return (await _readFallback())[_pinKey];
  }

  Future<void> writePin(String pin) async {
    await _secureWrite(_pinKey, pin);
    await _writeFallback({_pinKey: pin});
  }

  /// Clears all auth-related data (used on logout).
  Future<void> clear() async {
    await _secureDelete(_accessTokenKey);
    await _secureDelete(_refreshTokenKey);
    await _secureDelete(_pinKey);
    await _secureDelete(_accountsKey);
    await _secureDelete(_activeAccountKey);
    await _secureDelete(_activeModesKey);
    try {
      final file = await _fallbackFile();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
