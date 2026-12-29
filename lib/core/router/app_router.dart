import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/models/username_lookup.dart';
import '../../features/auth/presentation/cubits/auth_cubit.dart';
import '../../features/auth/presentation/cubits/auth_state.dart';

import '../../features/admin/presentation/admin_shell.dart';
import '../../features/admin/presentation/screens/admin_account_screen.dart';
import '../../features/admin/presentation/screens/admin_assets_screen.dart';
import '../../features/admin/presentation/screens/admin_audit_screen.dart';
import '../../features/admin/presentation/screens/admin_change_requests_screen.dart';
import '../../features/admin/presentation/screens/admin_content_screen.dart';
import '../../features/admin/presentation/screens/admin_course_detail_screen.dart';
import '../../features/admin/presentation/screens/admin_courses_screen.dart';
import '../../features/admin/presentation/screens/admin_exam_screen.dart';
import '../../features/admin/presentation/screens/admin_notifications_screen.dart';
import '../../features/admin/presentation/screens/admin_session_screen.dart';
import '../../features/admin/presentation/screens/admin_settings_screen.dart';
import '../../features/admin/presentation/screens/admin_student_course_screen.dart';
import '../../features/admin/presentation/screens/admin_student_points_screen.dart';
import '../../features/admin/presentation/screens/admin_student_profile_screen.dart';
import '../../features/admin/presentation/screens/admin_students_screen.dart';
import '../../features/admin/presentation/screens/admin_sync_kiosk_screen.dart';
import '../../features/admin/presentation/screens/admin_system_screen.dart';
import '../../features/admin/presentation/screens/admin_teacher_screen.dart';
import '../../features/admin/presentation/screens/admin_teachers_screen.dart';
import '../../features/admin/presentation/screens/admin_team_screen.dart';
import '../../features/admin/presentation/screens/admin_teams_screen.dart';
import '../../features/admin/presentation/screens/admin_tools_screen.dart';
import '../../features/admin/presentation/screens/admin_user_teaching_screen.dart';
import '../../features/admin/presentation/screens/admin_users_screen.dart';
import '../../features/admin/presentation/screens/student_barcode_scan_screen.dart';
import '../../features/attendance/presentation/screens/session_attendance_screen.dart';
import '../../features/auth/presentation/screens/application_status_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/mosque_register_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/excel/domain/excel_access.dart';
import '../../features/excel/presentation/excel_center_screen.dart';
import '../../features/links/presentation/deep_link_screen.dart';
import '../../features/student/presentation/screens/achievement_screen.dart';
import '../../features/student/presentation/screens/course_detail_screen.dart';
import '../../features/student/presentation/screens/my_courses_screen.dart';
import '../../features/student/presentation/screens/my_teams_screen.dart';
import '../../features/student/presentation/screens/notifications_screen.dart';
import '../../features/student/presentation/screens/points_screen.dart';
import '../../features/student/presentation/screens/profile_screen.dart';
import '../../features/student/presentation/screens/quran_screen.dart';
import '../../features/student/presentation/student_shell.dart';
import '../../features/teacher/presentation/screens/teacher_account_screen.dart';
import '../../features/teacher/presentation/screens/teacher_students_screen.dart';
import '../../features/teacher/presentation/screens/teacher_today_screen.dart';
import '../../features/teacher/presentation/teacher_shell.dart';
import '../../features/whatsapp/domain/whatsapp_recipient.dart';
import '../../features/whatsapp/presentation/screens/whatsapp_log_screen.dart';
import '../../features/whatsapp/presentation/screens/whatsapp_queue_screen.dart';
import '../../features/whatsapp/presentation/screens/whatsapp_settings_screen.dart';
import '../../shared/no_access_screen.dart';
import '../../shared/splash_screen.dart';
import '../../shared/teacher_soon_screen.dart';
import '../widgets/raqim_page_transitions.dart';
import 'route_guards.dart';

/// Central go_router configuration with auth + section guards.
///
/// Student and admin routes live inside one [ShellRoute] so the role shell
/// (bottom navigation on phones, rail on landscape/tablet/web) stays available
/// on detail pages as well.
class AppRouter {
  AppRouter({Listenable? refreshListenable})
    : _refreshListenable = refreshListenable;

  final Listenable? _refreshListenable;

  late final GoRouter router = GoRouter(
    initialLocation: '/',
    redirect: _appRedirect,
    refreshListenable: _refreshListenable,
    routes: [
      GoRoute(
        path: '/',
        name: 'splash',
        pageBuilder: (context, state) =>
            _raqimPage(state, const SplashScreen()),
      ),
      GoRoute(
        path: '/welcome',
        name: 'welcome',
        pageBuilder: (context, state) =>
            _raqimPage(state, const WelcomeScreen()),
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        pageBuilder: (context, state) {
          final extra = state.extra;
          return _raqimPage(
            state,
            LoginScreen(
              username: state.uri.queryParameters['username'] ?? '',
              initialLookup: extra is UsernameLookup ? extra : null,
            ),
          );
        },
      ),
      // ── Public mosque onboarding (F2): reachable without a session ──
      GoRoute(
        path: '/register-mosque',
        name: 'registerMosque',
        pageBuilder: (context, state) =>
            _raqimPage(state, const MosqueRegisterScreen()),
      ),
      GoRoute(
        path: '/application-status',
        name: 'applicationStatus',
        pageBuilder: (context, state) {
          final extra = state.extra;
          if (extra is ApplicationStatusQuery) {
            return _raqimPage(
              state,
              ApplicationStatusScreen(
                initialApplicationId: extra.applicationId,
                initialEmail: extra.email,
              ),
            );
          }
          return _raqimPage(state, const ApplicationStatusScreen());
        },
      ),
      GoRoute(
        path: '/not-allowed',
        name: 'notAllowed',
        pageBuilder: (context, state) =>
            _raqimPage(state, const NoAccessScreen()),
      ),
      GoRoute(
        path: '/teacher-soon',
        name: 'teacherSoon',
        redirect: (context, state) => '/teacher/today',
        pageBuilder: (context, state) =>
            _raqimPage(state, const TeacherSoonScreen()),
      ),
      // ── Shared group links: public, outside the role shells ──
      GoRoute(
        path: '/g/:token',
        name: 'deepLink',
        pageBuilder: (context, state) => _raqimPage(
          state,
          DeepLinkScreen(token: state.pathParameters['token'] ?? ''),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) {
          int? userId;
          try {
            final auth = context.watch<AuthCubit>().state;
            userId = auth is AuthAuthenticated ? auth.profile.id : null;
          } catch (_) {
            // Router can be used in isolation (tests) without an AuthCubit.
          }
          final key = ValueKey<int?>(userId);
          if (state.uri.path.startsWith('/my-progress')) {
            return StudentShell(key: key, child: child);
          }
          if (state.uri.path.startsWith('/admin')) {
            return AdminShell(key: key, child: child);
          }
          if (state.uri.path.startsWith('/teacher')) {
            return TeacherShell(key: key, child: child);
          }
          return child;
        },
        routes: [
          // ── Student detail pages (keep the shell on wide windows) ──
          GoRoute(
            path: '/my-progress/courses/:id',
            name: 'studentCourseDetail',
            pageBuilder: (context, state) => _raqimPage(
              state,
              CourseDetailScreen(
                courseId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ),
          GoRoute(
            path: '/my-progress/courses/:id/points',
            name: 'studentPoints',
            pageBuilder: (context, state) => _raqimPage(
              state,
              StudentPointsScreen(
                courseId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ),
          GoRoute(
            path: '/my-progress/notifications',
            name: 'notifications',
            pageBuilder: (context, state) =>
                _raqimPage(state, const NotificationsScreen()),
          ),
          GoRoute(
            path: '/admin/notifications',
            name: 'adminNotifications',
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminNotificationsScreen()),
          ),
          // ── Admin detail pages ──
          GoRoute(
            path: '/admin/courses/:id',
            name: 'adminCourseDetail',
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminCourseDetailScreen(
                courseId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ),
          GoRoute(
            path: '/admin/sessions/:id',
            name: 'adminSession',
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminSessionScreen(
                sessionId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ),
          GoRoute(
            path: '/admin/courses/:courseId/exams/:examId',
            name: 'adminExam',
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminExamScreen(
                courseId: int.parse(state.pathParameters['courseId']!),
                examId: int.parse(state.pathParameters['examId']!),
              ),
            ),
          ),
          GoRoute(
            path: '/admin/sessions/:sessionId/attendance',
            name: 'adminSessionAttendance',
            pageBuilder: (context, state) => _raqimPage(
              state,
              SessionAttendanceScreen(
                sessionId: int.parse(state.pathParameters['sessionId']!),
              ),
            ),
          ),
          GoRoute(
            path: '/admin/scan-student',
            name: 'adminScanStudent',
            pageBuilder: (context, state) =>
                _raqimPage(state, const StudentBarcodeScanScreen()),
          ),
          GoRoute(
            path: '/admin/students',
            name: 'adminStudents',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const AdminStudentsScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/admin/students/:id',
            name: 'adminStudentProfile',
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminStudentProfileScreen(
                studentId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ),
          GoRoute(
            path: '/admin/teams',
            name: 'adminTeams',
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminTeamsScreen()),
          ),
          GoRoute(
            path: '/admin/teams/:id',
            name: 'adminTeam',
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminTeamScreen(teamId: int.parse(state.pathParameters['id']!)),
            ),
          ),
          GoRoute(
            path: '/admin/teachers',
            name: 'adminTeachers',
            redirect: _adminTeachersRedirect,
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminTeachersScreen()),
          ),
          GoRoute(
            path: '/admin/teachers/:name',
            name: 'adminTeacher',
            // go_router already percent-decodes path parameters — do not decode
            // again (double-decoding non-ASCII names throws).
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminTeacherScreen(teacherName: state.pathParameters['name']!),
            ),
          ),
          GoRoute(
            path: '/admin/students/:id/courses/:courseId',
            name: 'adminStudentCourse',
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminStudentCourseScreen(
                studentId: int.parse(state.pathParameters['id']!),
                courseId: int.parse(state.pathParameters['courseId']!),
              ),
            ),
          ),
          GoRoute(
            path: '/admin/students/:id/courses/:courseId/points',
            name: 'adminStudentPoints',
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminStudentPointsScreen(
                studentId: int.parse(state.pathParameters['id']!),
                courseId: int.parse(state.pathParameters['courseId']!),
              ),
            ),
          ),
          GoRoute(
            path: '/admin/assets',
            name: 'adminAssets',
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminAssetsScreen()),
          ),
          GoRoute(
            path: '/admin/users',
            name: 'adminUsers',
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminUsersScreen()),
          ),
          GoRoute(
            path: '/admin/users/:userId/teaching',
            name: 'adminUserTeaching',
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminUserTeachingScreen(
                userId: int.parse(state.pathParameters['userId']!),
                initialName: state.uri.queryParameters['name'],
                initialUsername: state.uri.queryParameters['username'],
                initialTeacherId: int.tryParse(
                  state.uri.queryParameters['teacherId'] ?? '',
                ),
              ),
            ),
          ),
          // Legacy demo import route → the Excel center replaces it.
          GoRoute(
            path: '/admin/import',
            name: 'adminImport',
            redirect: (context, state) => '/admin/excel',
            pageBuilder: (context, state) =>
                _raqimPage(state, const ExcelCenterScreen()),
          ),
          // Excel import/export center (admin or `excelImportExport` ability).
          GoRoute(
            path: '/admin/excel',
            name: 'adminExcel',
            redirect: adminExcelRedirect,
            pageBuilder: (context, state) =>
                _raqimPage(state, const ExcelCenterScreen()),
          ),
          GoRoute(
            path: '/admin/audit',
            name: 'adminAudit',
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminAuditScreen()),
          ),
          GoRoute(
            path: '/admin/change-requests',
            name: 'adminChangeRequests',
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminChangeRequestsScreen()),
          ),
          GoRoute(
            path: '/admin/tools',
            name: 'adminTools',
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminToolsScreen()),
          ),
          GoRoute(
            path: '/admin/sync-kiosk',
            name: 'adminSyncKiosk',
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminSyncKioskScreen()),
          ),
          GoRoute(
            path: '/admin/settings',
            name: 'adminSettings',
            redirect: adminOnlyRedirect,
            pageBuilder: (context, state) =>
                _raqimPage(state, const AdminSettingsScreen()),
          ),
          // ── Student tabs (dock roots: 380ms tab transition) ──
          GoRoute(
            path: '/my-progress',
            name: 'myProgress',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const MyCoursesScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/my-progress/quran',
            name: 'quran',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const QuranScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/my-progress/achievement',
            name: 'achievement',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const AchievementScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/my-progress/teams',
            name: 'myTeams',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const MyTeamsScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/my-progress/profile',
            name: 'profile',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const ProfileScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          // ── Teacher tabs ──
          GoRoute(
            path: '/teacher',
            redirect: (context, state) => '/teacher/today',
            pageBuilder: (context, state) =>
                _raqimPage(state, const TeacherTodayScreen()),
          ),
          GoRoute(
            path: '/teacher/today',
            name: 'teacherToday',
            redirect: teacherOnlyRedirect,
            pageBuilder: (context, state) => _raqimPage(
              state,
              const TeacherTodayScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/teacher/students',
            name: 'teacherStudents',
            redirect: teacherOnlyRedirect,
            pageBuilder: (context, state) => _raqimPage(
              state,
              const TeacherStudentsScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/teacher/students/:id',
            name: 'teacherStudentProfile',
            redirect: teacherOnlyRedirect,
            pageBuilder: (context, state) => _raqimPage(
              state,
              AdminStudentProfileScreen(
                studentId: int.parse(state.pathParameters['id']!),
                teacherMode: true,
              ),
            ),
          ),
          GoRoute(
            path: '/teacher/account',
            name: 'teacherAccount',
            redirect: teacherOnlyRedirect,
            pageBuilder: (context, state) => _raqimPage(
              state,
              const TeacherAccountScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          // ── Admin tabs (dock roots: 380ms tab transition) ──
          GoRoute(
            path: '/admin/courses',
            name: 'adminCourses',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const AdminCoursesScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/admin/content',
            name: 'adminContent',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const AdminContentScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/admin/system',
            name: 'adminSystem',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const AdminSystemScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          GoRoute(
            path: '/admin/account',
            name: 'adminAccount',
            pageBuilder: (context, state) => _raqimPage(
              state,
              const AdminAccountScreen(),
              mode: RaqimPageTransitionMode.tab,
            ),
          ),
          // ── WhatsApp follow-up screens (reached from send sheets) ──
          GoRoute(
            path: '/admin/whatsapp-queue',
            name: 'adminWhatsAppQueue',
            pageBuilder: (context, state) {
              final extra = state.extra;
              return _raqimPage(
                state,
                WhatsAppQueueScreen(
                  recipients: extra is List<WhatsAppRecipient>
                      ? extra
                      : const [],
                ),
              );
            },
          ),
          GoRoute(
            path: '/admin/whatsapp-log',
            name: 'adminWhatsAppLog',
            pageBuilder: (context, state) =>
                _raqimPage(state, const WhatsAppLogScreen()),
          ),
          GoRoute(
            path: '/admin/whatsapp-settings',
            name: 'adminWhatsAppSettings',
            pageBuilder: (context, state) =>
                _raqimPage(state, const WhatsAppSettingsScreen()),
          ),
        ],
      ),
    ],
  );
}

/// Builds a route page with the prototype `.pa-page.is-entering` motion for
/// [mode]:
///
/// * [RaqimPageTransitionMode.push] (default) — detail pages: 500 ms
///   [RaqimPageTransitionsBuilder] (slide `-26` + scale .984 + fade).
/// * [RaqimPageTransitionMode.tab] — dock-root tab switches: 380 ms
///   [RaqimTabTransitionsBuilder] (rise 14 + scale .988 + fade).
///
/// Every [GoRoute] uses this through `pageBuilder` instead of `builder` (which
/// would give a 300 ms [MaterialPage]).
Page<void> _raqimPage(
  GoRouterState state,
  Widget child, {
  RaqimPageTransitionMode mode = RaqimPageTransitionMode.push,
}) {
  final builder = raqimPageTransitionsBuilderFor(mode);
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: mode.duration,
    reverseTransitionDuration: mode.duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        builder.buildTransitions(
          null,
          context,
          animation,
          secondaryAnimation,
          child,
        ),
    child: child,
  );
}

/// Central go_router configuration with auth + section guards.
GoRouter createAppRouter({Listenable? refreshListenable}) =>
    AppRouter(refreshListenable: refreshListenable).router;

/// Public mosque-onboarding paths reachable before signing in. They are
/// whitelisted ahead of [authRedirect] so unauthenticated visitors are not
/// bounced back to `/welcome`.
const Set<String> _publicOnboardingPaths = {
  '/register-mosque',
  '/application-status',
};

FutureOr<String?> _appRedirect(BuildContext context, GoRouterState state) {
  if (_publicOnboardingPaths.contains(state.uri.path)) return null;
  final authResult = authRedirect(context, state);
  if (authResult != null) return authResult;
  // Authenticated navigation that passed the auth gate: enforce the role
  // surface (student / supervisor / teacher) and keep the active mode in
  // sync with the surface the user actually reached.
  return surfaceRedirect(context, state);
}

/// Excel center guard: admins or accounts granted `excelImportExport`.
/// Standalone tests without an AuthCubit stay permissive.
String? adminExcelRedirect(BuildContext context, GoRouterState state) {
  try {
    final auth = context.read<AuthCubit>().state;
    if (auth is AuthAuthenticated && !profileCanAccessExcel(auth.profile)) {
      return '/not-allowed';
    }
  } catch (_) {
    // Router can be used in isolation (tests) without an AuthCubit.
  }
  return null;
}

/// Teachers list guard: mirrors the People segment's `teams` visibility.
/// Standalone tests without an AuthCubit stay permissive.
String? _adminTeachersRedirect(BuildContext context, GoRouterState state) {
  try {
    final auth = context.read<AuthCubit>().state;
    if (auth is AuthAuthenticated &&
        !(auth.profile.isAdmin || auth.profile.supervisorCanView('teams'))) {
      return '/not-allowed';
    }
  } catch (_) {
    // Router can be used in isolation (tests) without an AuthCubit.
  }
  return null;
}
