import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:frontend/core/layout/main_shell.dart';
import 'package:frontend/features/auth/providers/auth_state_provider.dart';
import 'package:frontend/features/auth/presentation/login_screen.dart';
import 'package:frontend/features/auth/presentation/activate_staff_screen.dart';
import 'package:frontend/features/admin/presentation/test_catalog_screen.dart';
import 'package:frontend/features/admin/presentation/staff_management_screen.dart';
import 'package:frontend/features/dashboard/presentation/admin_dashboard_screen.dart';
import 'package:frontend/features/reports/presentation/lab_reports_screen.dart';
import 'package:frontend/features/reports/presentation/lab_bills_screen.dart';
import 'package:frontend/features/profile/presentation/profile_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/login',
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final role = authState.asData?.value?.role;
      final currentPath = state.uri.path;

      // Wait until saved authentication is restored.
      if (authState.isLoading) {
        return null;
      }

      // User is not logged in.
      if (role == null) {
        return currentPath == '/login' || currentPath == '/activate-staff'
            ? null
            : '/login';
      }

      // Logged-in users should not remain on login.
      if (currentPath == '/login') {
        return role == 'admin' ? '/admin/dashboard' : '/billing';
      }

      // Staff cannot access Admin routes.
      if (currentPath.startsWith('/admin') && role != 'admin') {
        return '/billing';
      }

      // Admin should not use the Staff home route.
      if (currentPath == '/staff/home' && role == 'admin') {
        return '/admin/dashboard';
      }

      // Staff home now opens Billing.
      if (currentPath == '/staff/home') {
        return '/billing';
      }

      // The bills list now lives at /billing (it is the Billing home page).
      // Keep old /bills links working.
      if (currentPath == '/bills') {
        return '/billing';
      }

      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/activate-staff',
        builder: (context, state) => ActivateStaffScreen(
          token: state.uri.queryParameters['token'] ?? '',
        ),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return _AuthenticatedShell(child: child);
        },
        routes: [
          GoRoute(
            path: '/admin/dashboard',
            builder: (context, state) => const AdminDashboardScreen(),
          ),
          GoRoute(
            path: '/staff/home',
            builder: (context, state) =>
                const _PlaceholderPage(title: 'Staff Home'),
          ),
          // Billing home: list of bills. "New bill" opens the Create Bill
          // form as a modal (see showCreateBillDialog).
          GoRoute(
            path: '/billing',
            builder: (context, state) => const LabBillsScreen(),
          ),
          GoRoute(
            path: '/reports',
            builder: (context, state) => const LabReportsScreen(),
          ),
          GoRoute(
            path: '/bills',
            builder: (context, state) => const LabBillsScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/admin/tests',
            builder: (context, state) => const TestCatalogScreen(),
          ),
          GoRoute(
            path: '/admin/staff',
            builder: (context, state) => const StaffManagementScreen(),
          ),
        ],
      ),
    ],
  );

  // Keep this GoRouter instance stable while login state changes. Recreating the
  // router disposes the login screen and loses its form/error feedback.
  ref.listen(authStateProvider, (previous, next) {
    final previousRole = previous?.asData?.value?.role;
    final nextRole = next.asData?.value?.role;

    // Route guards depend on authentication and role, not profile fields such
    // as the display name. Avoid rebuilding the active route when a profile
    // edit updates the cached user but leaves access unchanged.
    if (previousRole != nextRole) {
      router.refresh();
    }
  });

  ref.onDispose(router.dispose);

  return router;
});

class _AuthenticatedShell extends ConsumerWidget {
  const _AuthenticatedShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    // Do not build a role-specific shell (or its protected child) until the
    // saved session has been restored and its role is known.
    if (authState.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final user = authState.asData?.value;
    if (user == null) {
      return const SizedBox.shrink();
    }

    return MainShell(role: user.role, child: child);
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Center(child: Text(title)));
  }
}
