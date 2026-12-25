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
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/welcome',
        name: 'welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) {
          final extra = state.extra;
          return LoginScreen(
            username: state.uri.queryParameters['username'] ?? '',
            initialLookup: extra is UsernameLookup ? extra : null,
          );
        },
      ),
      // ── Public mosque onboarding (F2): reachable without a session ──
      GoRoute(
        path: '/register-mosque',
        name: 'registerMosque',
        builder: (context, state) => const MosqueRegisterScreen(),
      ),
      GoRoute(
        path: '/application-status',
        name: 'applicationStatus',
        builder: (context, state) {
          final extra = state.extra;
          if (extra is ApplicationStatusQuery) {
            return ApplicationStatusScreen(
              initialApplicationId: extra.applicationId,
              initialEmail: extra.email,
            );
          }
          return const ApplicationStatusScreen();
        },
      ),
      GoRoute(
        path: '/not-allowed',
        name: 'notAllowed',
        builder: (context, state) => const NoAccessScreen(),
      ),
      GoRoute(
        path: '/teacher-soon',
        name: 'teacherSoon',
        redirect: (context, state) => '/teacher/today',
        builder: (context, state) => const TeacherSoonScreen(),
      ),
      // ── Shared group links: public, outside the role shells ──
      GoRoute(
        path: '/g/:token',
        name: 'deepLink',
        builder: (context, state) =>
            DeepLinkScreen(token: state.pathParameters['token'] ?? ''),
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
            builder: (context, state) => CourseDetailScreen(
              courseId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/my-progress/courses/:id/points',
            name: 'studentPoints',
            builder: (context, state) => StudentPointsScreen(
              courseId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/my-progress/notifications',
            name: 'notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: '/admin/notifications',
            name: 'adminNotifications',
            builder: (context, state) => const AdminNotificationsScreen(),
          ),
          // ── Admin detail pages ──
          GoRoute(
            path: '/admin/courses/:id',
            name: 'adminCourseDetail',
            builder: (context, state) => AdminCourseDetailScreen(
              courseId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/admin/sessions/:id',
            name: 'adminSession',
            builder: (context, state) => AdminSessionScreen(
              sessionId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/admin/courses/:courseId/exams/:examId',
            name: 'adminExam',
            builder: (context, state) => AdminExamScreen(
              courseId: int.parse(state.pathParameters['courseId']!),
              examId: int.parse(state.pathParameters['examId']!),
            ),
          ),
          GoRoute(
            path: '/admin/sessions/:sessionId/attendance',
            name: 'adminSessionAttendance',
            builder: (context, state) => SessionAttendanceScreen(
              sessionId: int.parse(state.pathParameters['sessionId']!),
            ),
          ),
          GoRoute(
            path: '/admin/scan-student',
            name: 'adminScanStudent',
            builder: (context, state) => const StudentBarcodeScanScreen(),
          ),
          GoRoute(
            path: '/admin/students',
            name: 'adminStudents',
            builder: (context, state) => const AdminStudentsScreen(),
          ),
          GoRoute(
            path: '/admin/students/:id',
            name: 'adminStudentProfile',
            builder: (context, state) => AdminStudentProfileScreen(
              studentId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/admin/teams',
            name: 'adminTeams',
            builder: (context, state) => const AdminTeamsScreen(),
          ),
          GoRoute(
            path: '/admin/teams/:id',
            name: 'adminTeam',
            builder: (context, state) =>
                AdminTeamScreen(teamId: int.parse(state.pathParameters['id']!)),
          ),
          GoRoute(
            path: '/admin/teachers',
            name: 'adminTeachers',
            redirect: _adminTeachersRedirect,
            builder: (context, state) => const AdminTeachersScreen(),
          ),
          GoRoute(
            path: '/admin/teachers/:name',
            name: 'adminTeacher',
            // go_router already percent-decodes path parameters — do not decode
            // again (double-decoding non-ASCII names throws).
            builder: (context, state) =>
                AdminTeacherScreen(teacherName: state.pathParameters['name']!),
          ),
          GoRoute(
            path: '/admin/students/:id/courses/:courseId',
            name: 'adminStudentCourse',
            builder: (context, state) => AdminStudentCourseScreen(
              studentId: int.parse(state.pathParameters['id']!),
              courseId: int.parse(state.pathParameters['courseId']!),
            ),
          ),
          GoRoute(
            path: '/admin/students/:id/courses/:courseId/points',
            name: 'adminStudentPoints',
            builder: (context, state) => AdminStudentPointsScreen(
              studentId: int.parse(state.pathParameters['id']!),
              courseId: int.parse(state.pathParameters['courseId']!),
            ),
          ),
          GoRoute(
            path: '/admin/assets',
            name: 'adminAssets',
            builder: (context, state) => const AdminAssetsScreen(),
          ),
          GoRoute(
            path: '/admin/users',
            name: 'adminUsers',
            builder: (context, state) => const AdminUsersScreen(),
          ),
          GoRoute(
            path: '/admin/users/:userId/teaching',
            name: 'adminUserTeaching',
            builder: (context, state) => AdminUserTeachingScreen(
              userId: int.parse(state.pathParameters['userId']!),
              initialName: state.uri.queryParameters['name'],
              initialUsername: state.uri.queryParameters['username'],
              initialTeacherId: int.tryParse(
                state.uri.queryParameters['teacherId'] ?? '',
              ),
            ),
          ),
          // Legacy demo import route → the Excel center replaces it.
          GoRoute(
            path: '/admin/import',
            name: 'adminImport',
            redirect: (context, state) => '/admin/excel',
            builder: (context, state) => const ExcelCenterScreen(),
          ),
          // Excel import/export center (admin or `excelImportExport` ability).
          GoRoute(
            path: '/admin/excel',
            name: 'adminExcel',
            redirect: adminExcelRedirect,
            builder: (context, state) => const ExcelCenterScreen(),
          ),
          GoRoute(
            path: '/admin/audit',
            name: 'adminAudit',
            builder: (context, state) => const AdminAuditScreen(),
          ),
          GoRoute(
            path: '/admin/change-requests',
            name: 'adminChangeRequests',
            builder: (context, state) => const AdminChangeRequestsScreen(),
          ),
          GoRoute(
            path: '/admin/tools',
            name: 'adminTools',
            builder: (context, state) => const AdminToolsScreen(),
          ),
          GoRoute(
            path: '/admin/sync-kiosk',
            name: 'adminSyncKiosk',
            builder: (context, state) => const AdminSyncKioskScreen(),
          ),
          GoRoute(
            path: '/admin/settings',
            name: 'adminSettings',
            redirect: adminOnlyRedirect,
            builder: (context, state) => const AdminSettingsScreen(),
          ),
          // ── Student tabs ──
          GoRoute(
            path: '/my-progress',
            name: 'myProgress',
            builder: (context, state) => const MyCoursesScreen(),
          ),
          GoRoute(
            path: '/my-progress/quran',
            name: 'quran',
            builder: (context, state) => const QuranScreen(),
          ),
          GoRoute(
            path: '/my-progress/achievement',
            name: 'achievement',
            builder: (context, state) => const AchievementScreen(),
          ),
          GoRoute(
            path: '/my-progress/teams',
            name: 'myTeams',
            builder: (context, state) => const MyTeamsScreen(),
          ),
          GoRoute(
            path: '/my-progress/profile',
            name: 'profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          // ── Teacher tabs ──
          GoRoute(
            path: '/teacher',
            redirect: (context, state) => '/teacher/today',
            builder: (context, state) => const TeacherTodayScreen(),
          ),
          GoRoute(
            path: '/teacher/today',
            name: 'teacherToday',
            redirect: teacherOnlyRedirect,
            builder: (context, state) => const TeacherTodayScreen(),
          ),
          GoRoute(
            path: '/teacher/students',
            name: 'teacherStudents',
            redirect: teacherOnlyRedirect,
            builder: (context, state) => const TeacherStudentsScreen(),
          ),
          GoRoute(
            path: '/teacher/students/:id',
            name: 'teacherStudentProfile',
            redirect: teacherOnlyRedirect,
            builder: (context, state) => AdminStudentProfileScreen(
              studentId: int.parse(state.pathParameters['id']!),
              teacherMode: true,
            ),
          ),
          GoRoute(
            path: '/teacher/account',
            name: 'teacherAccount',
            redirect: teacherOnlyRedirect,
            builder: (context, state) => const TeacherAccountScreen(),
          ),
          // ── Admin tabs ──
          GoRoute(
            path: '/admin/courses',
            name: 'adminCourses',
            builder: (context, state) => const AdminCoursesScreen(),
          ),
          GoRoute(
            path: '/admin/content',
            name: 'adminContent',
            builder: (context, state) => const AdminContentScreen(),
          ),
          GoRoute(
            path: '/admin/system',
            name: 'adminSystem',
            builder: (context, state) => const AdminSystemScreen(),
          ),
          GoRoute(
            path: '/admin/account',
            name: 'adminAccount',
            builder: (context, state) => const AdminAccountScreen(),
          ),
          // ── WhatsApp follow-up screens (reached from send sheets) ──
          GoRoute(
            path: '/admin/whatsapp-queue',
            name: 'adminWhatsAppQueue',
            builder: (context, state) {
              final extra = state.extra;
              return WhatsAppQueueScreen(
                recipients: extra is List<WhatsAppRecipient> ? extra : const [],
              );
            },
          ),
          GoRoute(
            path: '/admin/whatsapp-log',
            name: 'adminWhatsAppLog',
            builder: (context, state) => const WhatsAppLogScreen(),
          ),
          GoRoute(
            path: '/admin/whatsapp-settings',
            name: 'adminWhatsAppSettings',
            builder: (context, state) => const WhatsAppSettingsScreen(),
          ),
        ],
      ),
    ],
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
  return authRedirect(context, state);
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
    if (auth is AuthAuthenticated && !canView(auth.profile, 'teams')) {
      return '/not-allowed';
    }
  } catch (_) {
    // Router can be used in isolation (tests) without an AuthCubit.
  }
  return null;
}
