import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/presentation/widgets/common/clay_nav_list.dart';
import 'package:frontend/presentation/widgets/common/collapsible_sidebar.dart';

class AdminSidebar extends ConsumerWidget {
  final String currentPath;
  const AdminSidebar({super.key, required this.currentPath});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CollapsibleSidebar(
      rail: 'admin',
      selectedIndex: _routes.indexWhere((route) => route.path == currentPath),
      onLogout: () {
        ref.read(authProvider.notifier).logout();
        context.go('/login');
      },
      links: [
        for (final route in _routes)
          ClayNavLink(
            label: route.label,
            icon: route.icon,
            selectedIcon: route.selectedIcon,
            onTap: () => context.go(route.path),
          ),
      ],
    );
  }

  /// Sidebar routes, in order. The pill needs a row NUMBER, so the active row
  /// is derived from [currentPath] here rather than per item; a route matching
  /// none (the thesis editor under `/admin/thesis/...`) yields -1 and the pill
  /// fades out instead of highlighting the wrong row.
  static const List<
    ({String label, IconData icon, IconData selectedIcon, String path})
  >
  _routes = [
    (
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      path: '/admin/dashboard',
    ),
    (
      label: 'Theses / Capstone',
      icon: Icons.article_outlined,
      selectedIcon: Icons.article,
      path: '/admin/thesis/management',
    ),
    (
      label: 'Users',
      icon: Icons.people_outline,
      selectedIcon: Icons.people,
      path: '/admin/users',
    ),
    (
      label: 'Programs',
      icon: Icons.school_outlined,
      selectedIcon: Icons.school,
      path: '/admin/programs',
    ),
    (
      label: 'Activity & Logs',
      icon: Icons.history_outlined,
      selectedIcon: Icons.history,
      path: '/admin/activity',
    ),
    (
      label: 'Analytics',
      // Same glyph as the faculty rail: "Analytics" must not point at two
      // different symbols depending on who is signed in.
      icon: Icons.analytics_outlined,
      selectedIcon: Icons.analytics,
      path: '/admin/analytics',
    ),
    (
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      path: '/admin/settings',
    ),
  ];
}
