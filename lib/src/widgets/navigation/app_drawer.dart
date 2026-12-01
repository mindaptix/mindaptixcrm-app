import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../common/crm_widgets.dart';

class NavDestinationItem {
  const NavDestinationItem({
    required this.index,
    required this.label,
    required this.group,
    required this.icon,
  });

  final int index;
  final String label;
  final String group;
  final IconData icon;
}

const List<NavDestinationItem> allNavDestinations = [
  // Overview
  NavDestinationItem(
    index: 0,
    label: 'Dashboard',
    group: 'OVERVIEW',
    icon: Icons.grid_view_rounded,
  ),

  // People
  NavDestinationItem(
    index: 1,
    label: 'Employee Management',
    group: 'PEOPLE',
    icon: Icons.groups_2_outlined,
  ),
  NavDestinationItem(
    index: 2,
    label: 'Attendance',
    group: 'PEOPLE',
    icon: Icons.calendar_today_outlined,
  ),
  NavDestinationItem(
    index: 3,
    label: 'Leaves',
    group: 'PEOPLE',
    icon: Icons.event_busy_outlined,
  ),
  NavDestinationItem(
    index: 4,
    label: 'Regularize',
    group: 'PEOPLE',
    icon: Icons.fact_check_outlined,
  ),

  // Sales & Schedule
  NavDestinationItem(
    index: 5,
    label: 'Client Pitch Tracker',
    group: 'SALES & SCHEDULE',
    icon: Icons.campaign_outlined,
  ),
  NavDestinationItem(
    index: 6,
    label: 'Clients',
    group: 'SALES & SCHEDULE',
    icon: Icons.handshake_outlined,
  ),
  NavDestinationItem(
    index: 7,
    label: 'Meetings',
    group: 'SALES & SCHEDULE',
    icon: Icons.video_call_outlined,
  ),

  // Work
  NavDestinationItem(
    index: 8,
    label: 'Project Portfolio',
    group: 'WORK',
    icon: Icons.dashboard_customize_outlined,
  ),
  NavDestinationItem(
    index: 9,
    label: 'Projects',
    group: 'WORK',
    icon: Icons.folder_copy_outlined,
  ),
  NavDestinationItem(
    index: 10,
    label: 'Tasks',
    group: 'WORK',
    icon: Icons.task_alt_outlined,
  ),
  NavDestinationItem(
    index: 11,
    label: 'DSR',
    group: 'WORK',
    icon: Icons.summarize_outlined,
  ),

  // Finance
  NavDestinationItem(
    index: 12,
    label: 'Reports',
    group: 'FINANCE',
    icon: Icons.analytics_outlined,
  ),
  NavDestinationItem(
    index: 13,
    label: 'Salaries',
    group: 'FINANCE',
    icon: Icons.account_balance_wallet_outlined,
  ),
  NavDestinationItem(
    index: 14,
    label: 'My Salary',
    group: 'FINANCE',
    icon: Icons.payments_outlined,
  ),
  NavDestinationItem(
    index: 15,
    label: 'Earn More',
    group: 'FINANCE',
    icon: Icons.trending_up_rounded,
  ),
  NavDestinationItem(
    index: 16,
    label: 'Expenses',
    group: 'FINANCE',
    icon: Icons.receipt_long_outlined,
  ),
  NavDestinationItem(
    index: 17,
    label: 'Payments',
    group: 'FINANCE',
    icon: Icons.credit_card_outlined,
  ),

  // Resources
  NavDestinationItem(
    index: 18,
    label: 'Assets',
    group: 'RESOURCES',
    icon: Icons.devices_other_outlined,
  ),
  NavDestinationItem(
    index: 19,
    label: 'My Documents',
    group: 'RESOURCES',
    icon: Icons.description_outlined,
  ),
  NavDestinationItem(
    index: 20,
    label: 'All Documents',
    group: 'RESOURCES',
    icon: Icons.folder_shared_outlined,
  ),

  // Communication
  NavDestinationItem(
    index: 21,
    label: 'Announcements',
    group: 'COMMUNICATION',
    icon: Icons.notifications_active_outlined,
  ),
  NavDestinationItem(
    index: 22,
    label: 'Holidays',
    group: 'COMMUNICATION',
    icon: Icons.celebration_outlined,
  ),

  // Account
  NavDestinationItem(
    index: 23,
    label: 'Settings',
    group: 'ACCOUNT',
    icon: Icons.settings_outlined,
  ),
];

class AppDrawer extends StatelessWidget {
  const AppDrawer({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onLogout,
    required this.userName,
    required this.userRole,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onLogout;
  final String userName;
  final String userRole;

  String get initials => userName
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part[0])
      .join()
      .toUpperCase();

  String get roleLabel => switch (userRole) {
    'SUPER_ADMIN' => 'Super Admin',
    'MANAGER' => 'Manager',
    'SALES' => 'Sales',
    _ => 'Employee',
  };

  @override
  Widget build(BuildContext context) => Drawer(
    width: 290,
    backgroundColor: AppColors.brandDark,
    child: SafeArea(
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Row(
              children: [
                const BrandLogo(size: 38),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Mindaptix CRM',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      'Enterprise Suite',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),

          // Destinations List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              itemCount: allNavDestinations.length,
              itemBuilder: (context, i) {
                final item = allNavDestinations[i];
                final isSelected = selectedIndex == item.index;
                final isFirstInGroup =
                    i == 0 || allNavDestinations[i - 1].group != item.group;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isFirstInGroup)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                        child: Text(
                          item.group,
                          style: const TextStyle(
                            color: Color(0xFF525252),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ListTile(
                      dense: true,
                      selected: isSelected,
                      onTap: () {
                        onDestinationSelected(item.index);
                        Navigator.maybePop(context);
                      },
                      leading: Icon(item.icon, size: 20),
                      title: Text(
                        item.label,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      textColor: isSelected
                          ? AppColors.textPrimary
                          : const Color(0xFFD4D4D4),
                      iconColor: isSelected
                          ? AppColors.primary
                          : const Color(0xFFD4D4D4),
                      selectedTileColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Footer Profile & Logout
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.brandDarkSecondary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    initials.isEmpty ? 'U' : initials,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        roleLabel,
                        style: TextStyle(
                          color: Color(0xFF6D28D9),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onLogout,
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                  tooltip: 'Log out',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
