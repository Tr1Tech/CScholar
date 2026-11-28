import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:frontend/core/providers/providers.dart';
import 'package:frontend/presentation/widgets/common/clay_nav_list.dart';
import 'package:frontend/presentation/widgets/common/collapsible_sidebar.dart';

/// Shared faculty sidebar — same look, same fold behaviour as the admin rail.
class FacultySidebar extends ConsumerWidget {
  final String currentPath;
  const FacultySidebar({super.key, required this.currentPath});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CollapsibleSidebar(
      rail: 'faculty',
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
  /// none yields -1 and the pill fades out (same contract as the admin rail).
  static const List<
    ({String label, IconData icon, IconData selectedIcon, String path})
  >
  _routes = [
    (
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      path: '/faculty/dashboard',
    ),
    (
      label: 'My Theses',
      icon: Icons.article_outlined,
      selectedIcon: Icons.article,
      path: '/faculty/theses',
    ),
    (
      label: 'My Students',
      icon: Icons.people_outlined,
      selectedIcon: Icons.people,
      path: '/faculty/students',
    ),
    (
      // One program per adviser, so "Programs" was a list of one. This is a
      // department view: output, years, and the advisers behind it.
      label: 'My Program',
      icon: Icons.school_outlined,
      selectedIcon: Icons.school,
      path: '/faculty/programs',
    ),
    (
      label: 'Analytics',
      icon: Icons.analytics_outlined,
      selectedIcon: Icons.analytics,
      path: '/faculty/analytics',
    ),
    (
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      path: '/faculty/settings',
    ),
  ];
}
