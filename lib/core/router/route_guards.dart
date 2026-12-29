import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/models/app_mode.dart';
import '../../features/auth/domain/models/app_role.dart';
import '../../features/auth/domain/models/user_profile.dart';
import '../../features/auth/presentation/cubits/auth_cubit.dart';
import '../../features/auth/presentation/cubits/auth_state.dart';
import '../../features/excel/domain/excel_access.dart';

AuthCubit? _authCubitOf(BuildContext context) {
  try {
    return context.read<AuthCubit>();
  } catch (_) {
    // Router/gates can be used in isolation (tests) without an AuthCubit.
    return null;
  }
}

/// Top-level auth redirect: keeps the splash while the session is restoring;
/// unauthenticated users are sent to `/welcome`; authenticated users who land
/// on the splash (`/`) go to the landing of their active surface (which
/// derives from `firstSectionPath` until a mode is chosen).
FutureOr<String?> authRedirect(BuildContext context, GoRouterState state) {
  final path = state.uri.path;

  // Shared group links are public: the landing screen only shows an opaque
  // token and asks the visitor to sign in. Everything else stays guarded.
  if (path == '/g' || path.startsWith('/g/')) return null;

  final cubit = _authCubitOf(context);
  if (cubit == null) return null;
  final auth = cubit.state;
  final isPublic = path == '/welcome' || path == '/login';

  if (auth is AuthRestoring) {
    // Session restore in progress — leave the splash visible.
    return null;
  }

  if (auth is AuthAuthenticated) {
    if (path == '/') {
      return landingPathForActiveMode(auth.profile, auth.activeMode);
    }
    return isPublic ? '/' : null;
  }
  if (auth is AuthUnauthenticated || auth is AuthLoggedOut) {
    return isPublic ? null : '/welcome';
  }
  // Unknown state — keep the splash.
  return null;
}

/// Landing route for the active surface (`/` redirect).
///
/// Accounts without a usable surface keep their profile + logout page.
String landingPathForActiveMode(UserProfile profile, AppMode mode) {
  if (profile.hasNoAccess) return '/admin/account';
  final resolved = profile.supportsMode(mode) ? mode : profile.defaultMode;
  return profile.landingPathForMode(resolved);
}

/// Path of the supervisor surface landing for [profile]. Uses the supervisor
/// capability map only (never teacher grants on a dual account).
String adminLandingPath(UserProfile profile) =>
    profile.landingPathForMode(AppMode.supervisor);

String firstSectionPath(UserProfile profile) {
  // An account with no usable surface still gets a profile + logout page.
  if (profile.hasNoAccess) return '/admin/account';
  // A full admin lands on the admin surface; a dual-role student/supervisor
  // lands on their student surface first and can switch via the role button.
  if (profile.isAdmin) return '/admin/courses';
  if (profile.hasStudentSection) return '/my-progress';
  if (profile.isSupervisor) return adminLandingPath(profile);
  if (profile.hasTeacherSection || profile.isTeacher) return '/teacher/today';
  if (profile.isStudent || profile.isDemo) return '/my-progress';
  return '/my-progress';
}

/// Account page for the current surface. Accounts without permissions still
/// reach it, because the profile/logout must never depend on a module grant.
String accountPathFor(UserProfile profile) {
  if (profile.hasNoAccess) return '/admin/account';
  if (profile.isAdmin || profile.isSupervisor) return '/admin/account';
  if (profile.hasTeacherSection || profile.isTeacher) return '/teacher/account';
  return '/my-progress/profile';
}

/// UI-only guard for the teacher surface. The server still enforces scopes.
FutureOr<String?> teacherOnlyRedirect(
  BuildContext context,
  GoRouterState state,
) {
  final auth = _authCubitOf(context)?.state;
  if (auth is AuthAuthenticated &&
      !auth.profile.supportsMode(AppMode.teacher)) {
    return '/not-allowed';
  }
  return null;
}

/// `/admin/*` paths reachable from other surfaces. They never change the
/// active mode; their own screens keep enforcing capabilities.
bool _isSharedAdminPath(String path) {
  return path == '/admin/whatsapp-queue' ||
      path == '/admin/whatsapp-log' ||
      path == '/admin/whatsapp-settings';
}

/// Surface guard + active-mode synchronisation for the three role surfaces
/// (`/my-progress` student, `/admin` supervisor, `/teacher` teacher).
///
/// UI-only and tolerant of routers mounted without an [AuthCubit] (isolated
/// tests stay permissive). Hitting another *available* surface selects it as
/// the active mode so the switcher highlight and the `/` landing agree with
/// where the user is; an unavailable surface redirects to `/not-allowed`.
FutureOr<String?> surfaceRedirect(
  BuildContext context,
  GoRouterState state,
) {
  final cubit = _authCubitOf(context);
  final auth = cubit?.state;
  if (cubit == null || auth is! AuthAuthenticated) return null;
  final profile = auth.profile;
  final path = state.uri.path;
  final surface = AppMode.modeForPath(path);
  if (surface == null) return null;

  if (surface == AppMode.supervisor &&
      !profile.supportsMode(AppMode.supervisor)) {
    // Non-supervisor accounts still reach a few shared `/admin/*` pages:
    // messaging follow-up screens (opened from teacher messaging sheets),
    // the Excel center when granted `excelImportExport`, and the no-access
    // profile/logout page. None of them changes the active mode.
    if (_isSharedAdminPath(path)) return null;
    if (profile.hasNoAccess && path == '/admin/account') return null;
    if ((path == '/admin/excel' || path == '/admin/import') &&
        profileCanAccessExcel(profile)) {
      return null;
    }
    return '/not-allowed';
  }

  if (!profile.supportsMode(surface)) return '/not-allowed';

  if (auth.activeMode != surface) {
    cubit.syncModeForSurface(surface);
  }
  return null;
}

/// Role-section redirect used per-route-group. Returns a redirect location or
/// null to allow the route.
FutureOr<String?> sectionRedirect(
  BuildContext context,
  GoRouterState state, {
  String? section,
}) {
  final auth = context.read<AuthCubit>().state;
  if (auth is! AuthAuthenticated) return null;
  final profile = auth.profile;

  if (profile.isAdmin) return null;

  final sectionName = section ?? sectionOf(state.uri.path);
  final ownsSection = profile.sections.any((s) => s.value == sectionName);
  final defaultAccess = _defaultRoleAccess(profile.role, state.uri.path);
  return (ownsSection || defaultAccess) ? null : '/not-allowed';
}

/// Route-level guard for screens that the plan reserves to the mosque admin
/// (mosque identity/settings, full export). UI-only; the server enforces.
FutureOr<String?> adminOnlyRedirect(BuildContext context, GoRouterState state) {
  final auth = _authCubitOf(context)?.state;
  if (auth is AuthAuthenticated && !auth.profile.isAdmin) {
    return '/not-allowed';
  }
  return null;
}

/// Path → section name (e.g. `/courses/3` → `courses`).
String sectionOf(String path) {
  final parts = path.split('/').where((p) => p.isNotEmpty).toList();
  return parts.isEmpty ? 'more' : parts.first;
}

bool _defaultRoleAccess(AppRole role, String path) {
  switch (role) {
    case AppRole.teacher:
      return path.startsWith('/courses') || path.startsWith('/students');
    case AppRole.student:
    case AppRole.parent:
      return path.startsWith('/my-progress') || path == '/';
    default:
      return false;
  }
}

/// Pure permission helpers on a profile (UI-only; server enforces).
bool canView(UserProfile profile, String module) =>
    profile.isAdmin || profile.canView(module);

bool canEdit(UserProfile profile, String module) =>
    profile.isAdmin || profile.canEdit(module);

bool canDelete(UserProfile profile, String module) =>
    profile.isAdmin || profile.canDelete(module);

bool canExport(UserProfile profile, String module) =>
    profile.isAdmin || profile.canExport(module);
