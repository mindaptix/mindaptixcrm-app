import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/navigation/app_drawer.dart';
import '../../widgets/navigation/modern_bottom_nav_bar.dart';
import '../v1/v1_api_screens.dart';
import '../v1/live_employee_screens.dart';

class WorkspaceShell extends StatefulWidget {
  const WorkspaceShell({
    required this.onLogout,
    required this.apiClient,
    super.key,
  });
  final VoidCallback onLogout;
  final MindaptixV1ApiClient apiClient;
  @override
  State<WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends State<WorkspaceShell> {
  int currentIndex = 0;
  DateTime? _lastBackPressTime;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  AuthUser get user =>
      widget.apiClient.currentUser ??
      const AuthUser(id: '', fullName: 'User', email: '', role: 'EMPLOYEE');

  void navigate(int index) => setState(() => currentIndex = index);
  int get bottomIndex => switch (currentIndex) {
    0 => 0,
    10 => 1,
    2 => 2,
    3 => 3,
    23 => 4,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) {
    final destination = _destinationFor(currentIndex);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (_scaffoldKey.currentState?.isDrawerOpen == true) {
          _scaffoldKey.currentState?.closeDrawer();
          return;
        }

        if (currentIndex != 0) {
          setState(() => currentIndex = 0);
          return;
        }

        final now = DateTime.now();
        if (_lastBackPressTime == null ||
            now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Are you sure you want to exit? Press back again.',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              duration: const Duration(seconds: 2),
            ),
          );
          return;
        }

        SystemNavigator.pop();
      },
      child: Scaffold(
        key: _scaffoldKey,
        extendBody: true,
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  destination.icon,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(destination.label, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          actions: [
            IconButton(
              onPressed: () => showV1Notifications(context, widget.apiClient),
              icon: const Icon(Icons.notifications_none_rounded),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.025, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(key: ValueKey(currentIndex), child: _content()),
        ),
        bottomNavigationBar: ModernFloatingNavBar(
          selectedIndex: bottomIndex,
          onItemSelected: (index) {
            if (index == 0) {
              navigate(0);
            } else if (index == 1) {
              navigate(10);
            } else if (index == 2) {
              navigate(2);
            } else if (index == 3) {
              navigate(3);
            } else if (index == 4) {
              navigate(23);
            }
          },
        ),
      ),
    );
  }

  Widget _content() => switch (currentIndex) {
    0 => V1DashboardScreen(client: widget.apiClient, onNavigate: navigate),
    2 => V1AttendanceScreen(
      client: widget.apiClient,
      onNavigateToRegularize: () => navigate(4),
    ),
    3 => V1LeavesScreen(client: widget.apiClient),
    4 => V1RegularizationsScreen(client: widget.apiClient),
    10 => V1TasksScreen(client: widget.apiClient),
    9 => V1ProjectsScreen(client: widget.apiClient),
    11 => V1DsrScreen(client: widget.apiClient),
    14 => V1SalaryScreen(client: widget.apiClient),
    19 => V1DocumentsScreen(client: widget.apiClient),
    23 => V1AccountScreen(
      user: user,
      onLogout: widget.onLogout,
      onNavigate: navigate,
    ),
    _ => LiveDataUnavailableScreen(
      moduleName: allNavDestinations[currentIndex].label,
    ),
  };

  NavDestinationItem _destinationFor(int index) =>
      allNavDestinations.firstWhere(
        (item) => item.index == index,
        orElse: () => allNavDestinations.first,
      );
}
