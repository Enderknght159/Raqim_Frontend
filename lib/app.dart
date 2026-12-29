import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/app_identity/app_icon_service.dart';
import 'core/config/app_config.dart';
import 'core/localization/app_localizations.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/raqim_type.dart';
import 'features/admin/data/admin_repository.dart';
import 'features/admin/presentation/admin_shell.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/domain/models/user_profile.dart';
import 'features/auth/presentation/cubits/auth_cubit.dart';
import 'features/auth/presentation/cubits/auth_state.dart';
import 'features/student/data/student_repository.dart';
import 'features/student/presentation/student_shell.dart';

/// App dependencies shared across the tree.
class AppDependencies {
  const AppDependencies({
    required this.authRepository,
    required this.studentRepository,
    required this.adminRepository,
    required this.warmCache,
    required this.sessionTick,
    required this.router,
  });

  final AuthRepository authRepository;
  final StudentRepository studentRepository;
  final AdminRepository adminRepository;
  final Future<void> Function(UserProfile profile) warmCache;
  final ValueNotifier<int> sessionTick;
  final GoRouter router;
}

/// Root widget: theme, localization, router and global providers.
class RaqimApp extends StatelessWidget {
  const RaqimApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>(
          create: (_) => AuthCubit(
            dependencies.authRepository,
            onAuthChanged: () => dependencies.sessionTick.value++,
            onAuthenticated: dependencies.warmCache,
            // Persist the chosen surface (student / supervisor / teacher) so
            // it survives app restarts; tests keep the in-memory default.
            modeStore: dependencies.authRepository.storage,
          ),
        ),
      ],
      child: AdminRepositoryScope(
        repository: dependencies.adminRepository,
        child: StudentRepositoryScope(
          repository: dependencies.studentRepository,
          child: _AuthLifecycle(
            child: MaterialApp.router(
              title: 'رقيم',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: ThemeMode.light,
              locale: const Locale(AppConfig.defaultLocale),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: appLocalizationsDelegates(),
              routerConfig: dependencies.router,
              // TYPOGRAPHY.md: the system text scale is clamped app-wide so
              // fixed-px type never collapses or explodes across devices.
              builder: (context, child) {
                final mq = MediaQuery.of(context);
                return MediaQuery(
                  data: mq.copyWith(
                    textScaler: RaqimType.clampScaler(mq.textScaler),
                  ),
                  child: child ?? const SizedBox.shrink(),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Refreshes `/me` when the app returns to the foreground, so grants revoked
/// or added while the app was in the background take effect immediately.
class _AuthLifecycle extends StatefulWidget {
  const _AuthLifecycle({required this.child});

  final Widget child;

  @override
  State<_AuthLifecycle> createState() => _AuthLifecycleState();
}

class _AuthLifecycleState extends State<_AuthLifecycle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android: change the launcher icon only once the user is leaving the app,
    // so the activity-alias switch never restarts the task mid-session.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(AppIconService.instance.flushPending());
    }
    if (state != AppLifecycleState.resumed) return;
    try {
      context.read<AuthCubit>().refreshProfile();
    } catch (_) {
      // Tests may mount the app without an AuthCubit.
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listenWhen: (previous, current) =>
          _iconKey(previous) != _iconKey(current),
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          unawaited(
            AppIconService.instance.sync(
              mosqueCode: state.profile.mosqueCode,
              mosqueName: state.profile.mosqueName,
            ),
          );
        } else if (state is AuthUnauthenticated || state is AuthLoggedOut) {
          unawaited(AppIconService.instance.sync());
        }
      },
      child: widget.child,
    );
  }
}

/// Distinct launcher-icon target for an auth state.
///
/// Restoring/loading/failure return `null` so an in-flight state change never
/// resets the icon the user is currently seeing.
String? _iconKey(AuthState state) {
  if (state is AuthAuthenticated) {
    return '${state.profile.mosqueCode ?? ''}|'
        '${state.profile.mosqueName ?? ''}';
  }
  if (state is AuthUnauthenticated || state is AuthLoggedOut) return '';
  return null;
}
