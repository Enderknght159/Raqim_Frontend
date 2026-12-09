import 'package:flutter/material.dart';

import 'app.dart';
import 'core/deep_links/deep_link_service.dart';
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';
import 'core/storage/cache_store.dart';
import 'core/storage/secure_storage.dart';
import 'features/admin/data/admin_api_repository.dart';
import 'features/auth/data/auth_remote_data_source.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/domain/auth_session.dart';
import 'features/auth/domain/models/user_profile.dart';
import 'features/student/data/student_api_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Storage + API client + read-only offline cache.
  final secureStorage = SecureStorage();
  final apiClient = await ApiClient.init(secureStorage);
  final cache = await CacheStore.open();

  // Holds the real `/me` profile so the API repositories know the linked
  // student/teacher ids (no hardcoded demo ids).
  final session = ApiSession();

  // Auth feature.
  final authRepository = AuthRepository(
    remote: AuthRemoteDataSource(dio: apiClient.dio, cache: cache),
    storage: secureStorage,
    session: session,
    cache: cache,
  );

  // Both shells are backed by the live Laravel API through the shared Dio
  // client. The local drift repositories remain available for tests/offline
  // fallback but are no longer the source of truth.
  final studentRepository = StudentApiRepository(
    apiClient.dio,
    session,
    cache: cache,
  );
  final adminRepository = AdminApiRepository(
    apiClient.dio,
    session,
    cache: cache,
  );

  // Screens write their own read cache on every successful GET. A bulk warmer
  // at login would fire 6–7 extra requests at the exact moment the first
  // screen loads, on the same slow link. The hook stays for a future targeted
  // prefetch, but it is intentionally a no-op today.
  Future<void> warmCache(UserProfile profile) async {}

  // Bumped on every auth-state change so go_router re-runs its redirects.
  final sessionTick = ValueNotifier<int>(0);

  // Router (guards read the AuthCubit via context).
  final router = createAppRouter(refreshListenable: sessionTick);

  // Shared group links: read the cold-start link, then keep listening while
  // the app is running.
  final deepLinks = DeepLinkService();
  await deepLinks.init();

  // Opens a group link at most once per distinct location.
  String? openedLink;
  void openGroupLink(Uri? uri) {
    final location = DeepLinkService.locationFor(uri);
    if (location == null || location == openedLink) return;
    openedLink = location;
    router.go(location);
  }

  void onDeepLink() => openGroupLink(deepLinks.link.value);

  runApp(
    RaqimApp(
      dependencies: AppDependencies(
        authRepository: authRepository,
        studentRepository: studentRepository,
        adminRepository: adminRepository,
        warmCache: warmCache,
        sessionTick: sessionTick,
        router: router,
      ),
    ),
  );

  // The Router widget must be mounted before a link can be opened; this also
  // covers a cold-start link that arrived during init().
  WidgetsBinding.instance.addPostFrameCallback((_) {
    openGroupLink(deepLinks.link.value);
    deepLinks.link.addListener(onDeepLink);
  });
}
