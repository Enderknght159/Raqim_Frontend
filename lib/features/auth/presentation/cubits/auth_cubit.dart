import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/logging/app_logger.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/screen_cache.dart';
import '../../../../core/storage/secure_storage.dart';
import '../../data/auth_repository.dart';
import '../../domain/models/app_mode.dart';
import '../../domain/models/stored_account.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/models/username_lookup.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(
    this._repository, {
    VoidCallback? onAuthChanged,
    Future<void> Function(UserProfile profile)? onAuthenticated,
    ActiveModeStore? modeStore,
  }) : _onAuthChanged = onAuthChanged,
       _onAuthenticated = onAuthenticated,
       _modeStore = modeStore ?? InMemoryActiveModeStore(),
       super(const AuthRestoring());

  static final _log = AppLogger.forTag('Auth');

  final AuthRepository _repository;

  /// Persists the chosen surface per account. Defaults to in-memory storage so
  /// widget tests never block on platform channels; the app wires
  /// `SecureStorage` so the choice survives restarts.
  final ActiveModeStore _modeStore;

  /// Called whenever the auth state meaningfully changes (login/logout/restore)
  /// so `GoRouter` (via its `refreshListenable`) re-evaluates redirects.
  final VoidCallback? _onAuthChanged;

  /// Warm the read-only cache after a successful login/restore.
  final Future<void> Function(UserProfile profile)? _onAuthenticated;

  void _notify() => _onAuthChanged?.call();

  void _warmCache(UserProfile profile) {
    final callback = _onAuthenticated;
    if (callback == null) return;
    unawaited(callback(profile).catchError((_) {}));
  }

  // ── Active surface (mode) ────────────────────────────────────────────────

  AppMode? _validMode(UserProfile profile, AppMode? mode) =>
      mode != null && profile.supportsMode(mode) ? mode : null;

  /// Last saved surface for [userId], best-effort (storage may be unavailable
  /// on some platforms/tests; the derived default is used then).
  Future<AppMode?> _savedModeFor(int userId) async {
    try {
      return AppMode.fromValue(await _modeStore.readActiveMode(userId));
    } catch (_) {
      return null;
    }
  }

  Future<void> _persistMode(int userId, AppMode mode) async {
    try {
      await _modeStore.writeActiveMode(userId, mode.value);
    } catch (_) {
      // Best-effort persistence; the in-memory mode remains authoritative.
    }
  }

  AuthAuthenticated _authenticated(UserProfile profile, {AppMode? mode}) =>
      AuthAuthenticated(profile, mode: _validMode(profile, mode));

  /// Switches the active client-side surface (`student` / `supervisor` /
  /// `teacher`). No-op when [mode] is not available for the signed-in profile.
  ///
  /// The backend has no switch-role endpoint: this only changes which UI
  /// surface and capability map are active (the server stays the boundary).
  /// Mirrors the other auth mutations: clears the in-memory screen cache,
  /// emits the new state, notifies the router and persists best-effort.
  bool switchMode(AppMode mode) {
    final auth = state;
    if (auth is! AuthAuthenticated) return false;
    final profile = auth.profile;
    if (!profile.supportsMode(mode)) return false;
    if (auth.activeMode == mode) {
      // Already on this surface; persist the explicit choice when the mode
      // was still derived, without emitting a redundant state.
      if (auth.mode != mode) {
        unawaited(_persistMode(profile.id, mode));
      }
      return false;
    }
    ScreenCache.instance.clear();
    emit(AuthAuthenticated(profile, mode: mode));
    unawaited(_persistMode(profile.id, mode));
    _notify();
    return true;
  }

  /// Aligns the active mode with the surface a route guard just allowed
  /// (deep link, dock tap, back navigation). Emits a new state so the
  /// switcher highlight updates without calling [_onAuthChanged] — that would
  /// re-enter the router redirect that is currently running.
  bool syncModeForSurface(AppMode mode) {
    final auth = state;
    if (auth is! AuthAuthenticated) return false;
    final profile = auth.profile;
    if (!profile.supportsMode(mode)) return false;
    if (auth.activeMode == mode) {
      if (auth.mode != mode) {
        // Normalize so later comparisons stay stable.
        emit(AuthAuthenticated(profile, mode: mode));
        unawaited(_persistMode(profile.id, mode));
      }
      return false;
    }
    ScreenCache.instance.clear();
    emit(AuthAuthenticated(profile, mode: mode));
    unawaited(_persistMode(profile.id, mode));
    return true;
  }

  /// Explicit mode of the current state when it still belongs to [profileId].
  AppMode? _explicitModeFor(int profileId) {
    final current = state;
    if (current is! AuthAuthenticated) return null;
    if (current.profile.id != profileId) return null;
    return current.mode;
  }

  /// Called at app startup: restores the session, or routes to login.
  Future<void> restoreSession() async {
    emit(const AuthRestoring());

    // Fast path: the saved account profile lets the UI render immediately,
    // even before (or without) a network round-trip.
    UserProfile? cached;
    try {
      cached = await _repository.cachedProfile();
    } catch (_) {
      cached = null;
    }
    if (cached != null) {
      _log.info('Cached session restored for user #${cached.id}');
      final saved = await _savedModeFor(cached.id);
      emit(_authenticated(cached, mode: saved));
      _notify();
      _warmCache(cached);
    }

    try {
      final profile = await _repository.restoreSession();
      _log.info(
        'Session restored for user #${profile.id} (${profile.role.value})'
        '${profile.isDemo ? ' [demo]' : ''}',
      );
      final saved =
          _explicitModeFor(profile.id) ?? await _savedModeFor(profile.id);
      emit(_authenticated(profile, mode: saved));
      _warmCache(profile);
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        _log.debug('Session expired');
        emit(const AuthUnauthenticated());
      } else if (state is! AuthAuthenticated) {
        _log.debug('No restoreable session');
        emit(const AuthUnauthenticated());
      }
    } catch (e) {
      _log.warning('Session restore failed unexpectedly: $e');
      if (state is! AuthAuthenticated) {
        emit(const AuthUnauthenticated());
      }
    }
    _notify();
  }

  /// Public username lookup for the welcome/login screens (no state change,
  /// no token stored).
  Future<UsernameLookup> lookup(String username) => _repository.lookup(username);

  Future<void> login(String username, String password) async {
    ScreenCache.instance.clear();
    _log.debug('Login attempt for "$username"');
    emit(const AuthLoginLoading());
    try {
      final profile = await _repository.login(username, password);
      _log.info(
        'Login success: user #${profile.id} (${profile.role.value})'
        '${profile.isDemo ? ' [demo]' : ''}',
      );
      final saved = await _savedModeFor(profile.id);
      emit(_authenticated(profile, mode: saved));
      _warmCache(profile);
    } on ApiException catch (e) {
      _log.warning('Login failed: ${e.code} ${e.message(arabic: false)}');
      emit(AuthLoginFailure(e));
    } catch (e) {
      _log.error('Login failed unexpectedly', error: e);
      emit(
        AuthLoginFailure(
          ApiException(
            code: 'UNEXPECTED',
            messageAr: 'حدث خطأ غير متوقع، حاول مرة أخرى',
            messageEn: 'An unexpected error occurred, please try again',
          ),
        ),
      );
    }
    _notify();
  }

  /// Re-reads `/me` so permission changes applied by an admin become visible
  /// without signing out (account switch, app resume, or self-edit).
  ///
  /// Deliberately does **not** re-run the cache warmer: an app resume must not
  /// fire dozens of background reads while the user is navigating.
  Future<UserProfile?> refreshProfile() async {
    final current = state;
    if (current is! AuthAuthenticated) return null;
    try {
      final profile = await _repository.me();
      // Respect the current surface while the refreshed profile still
      // supports it; otherwise fall back to the profile's derived default.
      final mode = _validMode(profile, current.activeMode);
      emit(_authenticated(profile, mode: mode));
      _notify();
      return profile;
    } on ApiException catch (e) {
      _log.debug('Profile refresh failed: ${e.code}');
      return null;
    } catch (e) {
      _log.warning('Profile refresh failed unexpectedly: $e');
      return null;
    }
  }

  Future<void> updateProfile({
    String? name,
    String? username,
    String? email,
    String? phone,
  }) async {
    final current = state;
    final profile = await _repository.updateMe(
      name: name,
      username: username,
      email: email,
      phone: phone,
    );
    // Cached screens embed the account name; drop them so the new identity
    // appears without a manual refresh.
    ScreenCache.instance.clear();
    final mode = current is AuthAuthenticated
        ? _validMode(profile, current.activeMode)
        : null;
    emit(_authenticated(profile, mode: mode));
    _notify();
    _warmCache(profile);
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) {
    return _repository.changePassword(
      oldPassword: oldPassword,
      newPassword: newPassword,
      newPasswordConfirmation: newPasswordConfirmation,
    );
  }

  Future<List<StoredAccount>> accounts() => _repository.accounts();

  Future<List<StoredAccount>> accountsWithNames() =>
      _repository.accountsWithNames();

  Future<UserProfile?> switchAccount(int userId) async {
    ScreenCache.instance.clear();
    final profile = await _repository.switchAccount(userId);
    if (profile != null) {
      // Each account restores its own last surface (or its derived default).
      final saved = await _savedModeFor(profile.id);
      emit(_authenticated(profile, mode: saved));
      _notify();
      _warmCache(profile);
    }
    return profile;
  }

  Future<void> addAccount(String username, String password) async {
    ScreenCache.instance.clear();
    final profile = await _repository.login(username, password);
    final saved = await _savedModeFor(profile.id);
    emit(_authenticated(profile, mode: saved));
    _notify();
    _warmCache(profile);
  }

  Future<UserProfile?> logout() async {
    ScreenCache.instance.clear();
    _log.info('Logout');
    final next = await _repository.logout();
    if (next != null) {
      final saved = await _savedModeFor(next.id);
      emit(_authenticated(next, mode: saved));
      _notify();
      _warmCache(next);
    } else {
      emit(const AuthLoggedOut());
      _notify();
    }
    return next;
  }
}
