import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/models/app_mode.dart';
import '../features/auth/domain/models/module_permission.dart';
import '../features/auth/domain/models/user_profile.dart';
import '../features/auth/presentation/cubits/auth_cubit.dart';
import '../features/auth/presentation/cubits/auth_state.dart';

/// Current profile, or null in standalone tests without an AuthCubit.
UserProfile? currentProfile(BuildContext context) {
  try {
    final auth = context.read<AuthCubit>().state;
    return auth is AuthAuthenticated ? auth.profile : null;
  } catch (_) {
    return null;
  }
}

/// Current auth state, or null in standalone tests without an AuthCubit.
AuthState? _authStateOf(BuildContext context) {
  try {
    return context.read<AuthCubit>().state;
  } catch (_) {
    return null;
  }
}

/// The surface the widget is rendering on.
///
/// Resolution order:
/// 1. the current route path (`/teacher/*`, `/admin/*`, `/my-progress/*`);
/// 2. the active mode stored in [AuthCubit] (`AuthAuthenticated.activeMode`);
/// 3. the profile's derived default mode.
AppMode activeModeOf(BuildContext context) {
  try {
    final surface = AppMode.modeForPath(GoRouterState.of(context).uri.path);
    if (surface != null) return surface;
  } catch (_) {
    // Standalone widget tests mount screens without a GoRouter.
  }
  final auth = _authStateOf(context);
  if (auth is AuthAuthenticated) return auth.activeMode;
  return currentProfile(context)?.defaultMode ?? AppMode.student;
}

/// Capability map for the surface currently on screen.
///
/// Supervisor/admin widgets read the supervisor map; teacher widgets read the
/// teacher map; the student surface keeps the effective union. Legacy profiles
/// whose mode maps are empty fall back to the union inside
/// [UserProfile.capabilitiesForMode].
Map<String, ModulePermission> surfaceCapabilities(BuildContext context) {
  final profile = currentProfile(context);
  if (profile == null) return const {};
  return profile.capabilitiesForSurface(activeModeOf(context));
}

/// Explicit capability check for [mode] on the current profile (for screens
/// that need to know what another surface may do regardless of the route).
bool canViewModuleInMode(BuildContext context, String module, AppMode mode) {
  final profile = currentProfile(context);
  if (profile == null) return true;
  if (profile.isAdmin && mode != AppMode.teacher) return true;
  return profile.capabilitiesForMode(
        teacher: mode == AppMode.teacher,
      )[module]?.canView ??
      false;
}

/// UI-only guards; the server remains the security boundary.
///
/// Capabilities are resolved from the surface on screen (see [activeModeOf]),
/// so a dual supervisor + teacher account never sees teacher-only grants in
/// the admin UI (and vice versa).
bool canViewModule(BuildContext context, String module) =>
    surfaceCapabilities(context)[module]?.canView == true ||
    _adminBypass(context);

bool canEditModule(BuildContext context, String module) =>
    surfaceCapabilities(context)[module]?.canEdit == true ||
    _adminBypass(context);

bool canDeleteModule(BuildContext context, String module) =>
    surfaceCapabilities(context)[module]?.canDelete == true ||
    _adminBypass(context);

bool canExportModule(BuildContext context, String module) =>
    surfaceCapabilities(context)[module]?.canExport == true ||
    _adminBypass(context);

/// Permissive in standalone tests (no profile), full access for an admin on
/// the supervisor surface, and never a bypass for the isolated teacher surface.
bool _adminBypass(BuildContext context) {
  final profile = currentProfile(context);
  if (profile == null) return true;
  if (!profile.isAdmin) return false;
  return activeModeOf(context) != AppMode.teacher;
}

bool isAdminProfile(BuildContext context) =>
    currentProfile(context)?.isAdmin ?? false;

bool hasAnyAbility(BuildContext context, Iterable<String> abilities) {
  final profile = currentProfile(context);
  if (profile == null || profile.isAdmin) return true;
  return abilities.any(profile.specialAbilities.contains);
}
