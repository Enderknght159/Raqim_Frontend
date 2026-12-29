import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/raqim_icons.dart';
import '../../../core/widgets/responsive_shell.dart';

/// One student root tab (label + routes + icons).
typedef StudentTab = ({
  IconData icon,
  IconData selectedIcon,
  String iconName,
  String selectedIconName,
  String label,
  String path,
});

/// The five student root tabs, in dock order.
const List<StudentTab> studentTabs = <StudentTab>[
  (
    icon: Icons.auto_stories_outlined,
    selectedIcon: Icons.auto_stories,
    iconName: RaqimIcons.book,
    selectedIconName: RaqimIcons.book,
    label: 'دوراتي',
    path: '/my-progress',
  ),
  (
    icon: Icons.menu_book_outlined,
    selectedIcon: Icons.menu_book,
    iconName: RaqimIcons.scroll,
    selectedIconName: RaqimIcons.scroll,
    label: 'القرآن',
    path: '/my-progress/quran',
  ),
  (
    icon: Icons.emoji_events_outlined,
    selectedIcon: Icons.emoji_events,
    iconName: RaqimIcons.medal,
    selectedIconName: RaqimIcons.medal,
    label: 'التحصيل',
    path: '/my-progress/achievement',
  ),
  (
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups,
    iconName: RaqimIcons.team,
    selectedIconName: RaqimIcons.team,
    label: 'حلقاتي',
    path: '/my-progress/teams',
  ),
  (
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    iconName: RaqimIcons.user,
    selectedIconName: RaqimIcons.user,
    label: 'الملف',
    path: '/my-progress/profile',
  ),
];

/// [studentTabs] as shell destinations.
List<ResponsiveDestination> get studentDestinations => <ResponsiveDestination>[
  for (final t in studentTabs)
    ResponsiveDestination(
      icon: t.icon,
      selectedIcon: t.selectedIcon,
      iconName: t.iconName,
      selectedIconName: t.selectedIconName,
      label: t.label,
      path: t.path,
    ),
];

/// Index of the tab whose prefix matches [path] (0 = دوراتي).
int studentIndexForPath(String path) {
  if (path.startsWith('/my-progress/quran')) return 1;
  if (path.startsWith('/my-progress/achievement')) return 2;
  if (path.startsWith('/my-progress/teams')) return 3;
  if (path.startsWith('/my-progress/profile')) return 4;
  return 0;
}

/// Index of the tab whose root path exactly matches [path] (an optional
/// trailing slash is ignored), or `null` for detail pages such as
/// `/my-progress/courses/1`.
///
/// Unlike [studentIndexForPath] (which falls back to tab 0 for the rail on
/// detail pages), this only matches the five root tabs, so the persistent
/// compact dock is hosted on root tabs only.
int? studentRootIndexForPath(String path) {
  final normalized = path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
  for (var i = 0; i < studentTabs.length; i++) {
    if (studentTabs[i].path == normalized) return i;
  }
  return null;
}

/// Floating dock shown inside each student root screen's
/// `RaqimCoverScaffold.bottomBar` on compact windows.
class StudentDock extends StatelessWidget {
  const StudentDock({super.key, required this.selectedIndex});

  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    return RaqimDock(
      destinations: studentDestinations,
      selectedIndex: selectedIndex,
      onDestinationSelected: (i) => context.go(studentTabs[i].path),
    );
  }
}
