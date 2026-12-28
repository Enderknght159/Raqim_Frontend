import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/raqim_icons.dart';
import '../../../core/widgets/responsive_shell.dart';

/// One teacher root tab (label + routes + icons).
typedef TeacherTab = ({
  IconData icon,
  IconData selectedIcon,
  String iconName,
  String selectedIconName,
  String label,
  String path,
});

/// The three teacher root tabs, in dock order (prototype `docks.teacher`).
const List<TeacherTab> teacherTabs = <TeacherTab>[
  (
    icon: Icons.today_outlined,
    selectedIcon: Icons.today,
    iconName: RaqimIcons.calendar,
    selectedIconName: RaqimIcons.calendarCheck,
    label: 'اليوم',
    path: '/teacher/today',
  ),
  (
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups,
    iconName: RaqimIcons.users,
    selectedIconName: RaqimIcons.users,
    label: 'طلابي',
    path: '/teacher/students',
  ),
  (
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    iconName: RaqimIcons.user,
    selectedIconName: RaqimIcons.user,
    label: 'حسابي',
    path: '/teacher/account',
  ),
];

/// [teacherTabs] as shell destinations.
List<ResponsiveDestination> get teacherDestinations =>
    <ResponsiveDestination>[
      for (final t in teacherTabs)
        ResponsiveDestination(
          icon: t.icon,
          selectedIcon: t.selectedIcon,
          iconName: t.iconName,
          selectedIconName: t.selectedIconName,
          label: t.label,
          path: t.path,
        ),
    ];

/// Index of the tab whose prefix matches [path] (0 = اليوم).
int teacherIndexForPath(String path) {
  if (path.startsWith('/teacher/students')) return 1;
  if (path.startsWith('/teacher/account')) return 2;
  return 0;
}

/// Floating dock shown inside each teacher root screen's
/// `RaqimCoverScaffold.bottomBar` on compact windows.
class TeacherDock extends StatelessWidget {
  const TeacherDock({super.key, required this.selectedIndex});

  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    return RaqimDock(
      destinations: teacherDestinations,
      selectedIndex: selectedIndex,
      onDestinationSelected: (i) => context.go(teacherTabs[i].path),
    );
  }
}
