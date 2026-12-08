import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../theme/theme_mode_provider.dart';
import '../../features/auth/providers/auth_state_provider.dart';
import '../../features/reports/providers/lab_report_provider.dart';

enum _ProfileAction { viewProfile, toggleTheme, logout }

class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.role, required this.child});

  final String role;
  final Widget child;

  bool get isAdmin => role == 'admin';

  List<_NavItem> get _navItems {
    if (isAdmin) {
      return const [
        _NavItem(
          label: 'Dashboard',
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          route: '/admin/dashboard',
        ),
        _NavItem(
          label: 'Billing',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
          route: '/billing',
        ),
        _NavItem(
          label: 'Reports',
          icon: Icons.description_outlined,
          selectedIcon: Icons.description,
          route: '/reports',
        ),
        _NavItem(
          label: 'Tests',
          icon: Icons.science_outlined,
          selectedIcon: Icons.science,
          route: '/admin/tests',
        ),
        _NavItem(
          label: 'Staff',
          icon: Icons.groups_outlined,
          selectedIcon: Icons.groups,
          route: '/admin/staff',
        ),
      ];
    }

    return const [
      _NavItem(
        label: 'Billing',
        icon: Icons.receipt_long_outlined,
        selectedIcon: Icons.receipt_long,
        route: '/billing',
      ),
      _NavItem(
        label: 'Reports',
        icon: Icons.description_outlined,
        selectedIcon: Icons.description,
        route: '/reports',
      ),
    ];
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Sign out?'),
          content: const Text('Are you sure you want to sign out of LabFlow?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Sign out'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await ref.read(authStateProvider.notifier).logout();

      if (context.mounted) {
        context.go('/login');
      }
    } catch (_) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to sign out. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentPath = GoRouterState.of(context).uri.path;
    final themeMode = ref.watch(themeModeProvider);
    final user = ref.watch(authStateProvider).asData?.value;
    final isDarkMode = themeMode == ThemeMode.dark;

    final selectedIndex = _navItems.indexWhere(
      (item) => currentPath == item.route,
    );

    final safeSelectedIndex = selectedIndex == -1 ? 0 : selectedIndex;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'LabFlow',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: PopupMenuButton<_ProfileAction>(
              tooltip: 'Account and settings',
              onSelected: (action) {
                switch (action) {
                  case _ProfileAction.toggleTheme:
                    ref.read(themeModeProvider.notifier).toggleTheme();
                    break;

                  case _ProfileAction.viewProfile:
                    context.go('/profile');
                    break;

                  case _ProfileAction.logout:
                    _confirmLogout(context, ref);
                    break;
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem<_ProfileAction>(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name.isNotEmpty == true
                            ? user!.name
                            : isAdmin
                            ? 'Administrator'
                            : 'Staff',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user?.email ??
                            (isAdmin ? 'Admin account' : 'Staff account'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<_ProfileAction>(
                  value: _ProfileAction.viewProfile,
                  child: Row(
                    children: [
                      Icon(Icons.person_outline),
                      SizedBox(width: 12),
                      Text('View profile'),
                    ],
                  ),
                ),
                PopupMenuItem<_ProfileAction>(
                  value: _ProfileAction.toggleTheme,
                  child: Row(
                    children: [
                      Icon(
                        isDarkMode
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        isDarkMode
                            ? 'Switch to Light Mode'
                            : 'Switch to Dark Mode',
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<_ProfileAction>(
                  value: _ProfileAction.logout,
                  child: Row(
                    children: [
                      Icon(Icons.logout),
                      SizedBox(width: 12),
                      Text('Sign out'),
                    ],
                  ),
                ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      child: Icon(
                        isAdmin
                            ? Icons.admin_panel_settings_outlined
                            : Icons.person_outline,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(isAdmin ? 'Admin' : 'Staff'),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 800) {
            return Row(
              children: [
                _DesktopSidebar(
                  items: _navItems,
                  selectedIndex: safeSelectedIndex,
                  onSelect: (route) => _openMenuRoute(context, ref, route),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: child),
              ],
            );
          }

          return child;
        },
      ),
      bottomNavigationBar: MediaQuery.of(context).size.width < 800
          ? NavigationBar(
              selectedIndex: safeSelectedIndex,
              destinations: _navItems.map((item) {
                return NavigationDestination(
                  icon: Icon(item.icon),
                  selectedIcon: Icon(item.selectedIcon),
                  label: item.label,
                );
              }).toList(),
              onDestinationSelected: (index) {
                _openMenuRoute(context, ref, _navItems[index].route);
              },
            )
          : null,
    );
  }
}

/// Menu navigation. Opening Reports from the menu always starts with
/// default filters (All, empty search) instead of the last search used.
void _openMenuRoute(BuildContext context, WidgetRef ref, String route) {
  if (route == '/reports') {
    resetReportFilters(ref);
  }

  context.go(route);
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<_NavItem> items;
  final int selectedIndex;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: 240,
      color: colorScheme.surface,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Text(
              'MAIN MENU',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          ...List.generate(items.length, (index) {
            final item = items[index];
            final isSelected = index == selectedIndex;

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ListTile(
                selected: isSelected,
                leading: Icon(isSelected ? item.selectedIcon : item.icon),
                title: Text(item.label),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onTap: () => onSelect(item.route),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}
