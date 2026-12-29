import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/raqim_icons.dart';
import '../../../core/widgets/responsive_shell.dart';
import '../../auth/domain/models/user_profile.dart';
import '../../auth/presentation/cubits/auth_cubit.dart';
import '../../auth/presentation/cubits/auth_state.dart';

/// One admin/staff root tab (label + route + icons).
typedef AdminTab = ({
  IconData icon,
  IconData selectedIcon,
  String iconName,
  String selectedIconName,
  String label,
  String path,
});

/// All staff root tabs in dock order (prototype `docks.staff`).
const List<AdminTab> adminTabs = <AdminTab>[
  (
    icon: Icons.grid_view_outlined,
    selectedIcon: Icons.grid_view,
    iconName: RaqimIcons.grid,
    selectedIconName: RaqimIcons.grid,
    label: 'الدورات',
    path: '/admin/courses',
  ),
  (
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups,
    iconName: RaqimIcons.users,
    selectedIconName: RaqimIcons.users,
    label: 'الطلاب',
    path: '/admin/students',
  ),
  (
    icon: Icons.folder_outlined,
    selectedIcon: Icons.folder,
    iconName: RaqimIcons.folder,
    selectedIconName: RaqimIcons.layers,
    label: 'المحتوى',
    path: '/admin/content',
  ),
  (
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    iconName: RaqimIcons.sliders,
    selectedIconName: RaqimIcons.shield,
    label: 'النظام',
    path: '/admin/system',
  ),
  (
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    iconName: RaqimIcons.user,
    selectedIconName: RaqimIcons.user,
    label: 'حسابي',
    path: '/admin/account',
  ),
];

/// The admin tabs visible to [profile] (capability-filtered).
///
/// Reads the supervisor-mode capability map only
/// (`capabilitiesForMode(teacher: false)`): a dual supervisor + teacher
/// account never surfaces teacher-only grants in the admin dock. Legacy
/// profiles whose mode maps are empty fall back to the union inside
/// [UserProfile.capabilitiesForMode].
List<AdminTab> adminTabsFor(UserProfile? profile) {
  if (profile == null) return adminTabs;
  final caps = profile.capabilitiesForMode(teacher: false);
  bool canView(String module) => caps[module]?.canView ?? false;
  return adminTabs.where((tab) {
    switch (tab.path) {
      case '/admin/courses':
        return profile.isAdmin || canView('courses');
      case '/admin/students':
        // People are a primary destination for anyone who browses students
        // or teams; a teams-only supervisor keeps access to «الحلقات».
        return profile.isAdmin || canView('students') || canView('teams');
      case '/admin/content':
        return profile.isAdmin ||
            canView('matn') ||
            canView('exams') ||
            canView('distributions') ||
            canView('imports');
      case '/admin/system':
        // Teams-only supervisors still need النظام to reach the teachers
        // screen, so team visibility keeps the tab reachable.
        return profile.isAdmin ||
            canView('teams') ||
            profile.specialAbilities.any(
              (ability) => const {
                'auditView',
                'userManagement',
                'permissionManagement',
                'messagesExport',
                'barcodeExport',
                'phoneSearch',
                'dataChangeApproval',
              }.contains(ability),
            );
      default:
        return true; // account
    }
  }).toList();
}

/// [tabs] as shell destinations.
List<ResponsiveDestination> adminDestinations(List<AdminTab> tabs) => [
  for (final t in tabs)
    ResponsiveDestination(
      icon: t.icon,
      selectedIcon: t.selectedIcon,
      iconName: t.iconName,
      selectedIconName: t.selectedIconName,
      label: t.label,
      path: t.path,
    ),
];

/// Index of the tab whose path matches [path], or -1 for detail pages.
int adminIndexForPath(String path, List<AdminTab> tabs) {
  for (var i = 0; i < tabs.length; i++) {
    if (path == tabs[i].path) return i;
  }
  return -1;
}

/// Current auth profile, tolerating widget tests without an [AuthCubit].
UserProfile? adminProfileOf(BuildContext context) {
  try {
    final auth = context.watch<AuthCubit>().state;
    return auth is AuthAuthenticated ? auth.profile : null;
  } catch (_) {
    return null;
  }
}

/// Floating dock shown inside each admin root screen's
/// `RaqimCoverScaffold.bottomBar` on compact windows. Tabs are filtered by the
/// signed-in profile's capabilities, and [selectedPath] selects the active tab.
class AdminDock extends StatelessWidget {
  const AdminDock({super.key, required this.selectedPath});

  final String selectedPath;

  @override
  Widget build(BuildContext context) {
    final tabs = adminTabsFor(adminProfileOf(context));
    final index = adminIndexForPath(selectedPath, tabs);
    return RaqimDock(
      destinations: adminDestinations(tabs),
      selectedIndex: index < 0 ? 0 : index,
      onDestinationSelected: (i) => context.go(tabs[i].path),
    );
  }
}
