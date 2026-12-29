import 'package:equatable/equatable.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/models/app_mode.dart';
import '../../domain/models/user_profile.dart';

sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

/// No session yet — app is on the login screen.
class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

/// Session being restored on app start.
class AuthRestoring extends AuthState {
  const AuthRestoring();
}

/// Authenticated with a loaded profile.
class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.profile, {this.mode});

  final UserProfile profile;

  /// Explicitly chosen active surface; `null` derives [activeMode] from the
  /// profile. Always validated against [UserProfile.supportsMode].
  final AppMode? mode;

  /// Active surface: the explicit [mode] when still supported by [profile],
  /// otherwise the profile's derived default (matching `firstSectionPath`).
  AppMode get activeMode =>
      mode != null && profile.supportsMode(mode!) ? mode! : profile.defaultMode;

  @override
  List<Object?> get props => [profile, mode];
}

/// Login attempt in progress.
class AuthLoginLoading extends AuthState {
  const AuthLoginLoading();
}

/// Login failed.
class AuthLoginFailure extends AuthState {
  const AuthLoginFailure(this.error);

  final ApiException error;

  @override
  List<Object?> get props => [error];
}

/// Logged out cleanly.
class AuthLoggedOut extends AuthState {
  const AuthLoggedOut();
}
