import 'package:flutter/material.dart';

/// One CRM module. Keys match the web dashboard's navigation keys so the app and the web
/// stay in step (see mindaptix-crm src/features/dashboard/config.ts).
class AppModule {
  const AppModule(
    this.key,
    this.label,
    this.icon,
    this.group,
    this.roles, {
    this.shortLabel,
  });

  final String key;
  final String label;
  final IconData icon;
  final String group;
  final Set<String> roles;
  final String? shortLabel;

  String get tabLabel => shortLabel ?? label;
}

const _all = {'SUPER_ADMIN', 'MANAGER', 'EMPLOYEE', 'SALES'};
const _leaders = {'SUPER_ADMIN', 'MANAGER'};

/// Same items and role access as the web sidebar.
const List<AppModule> appModules = [
  AppModule(
    'dashboard',
    'Dashboard',
    Icons.space_dashboard_rounded,
    'Overview',
    _all,
    shortLabel: 'Home',
  ),
  AppModule(
    'employees',
    'Employee Management',
    Icons.groups_rounded,
    'People',
    {'SUPER_ADMIN', 'MANAGER', 'SALES'},
    shortLabel: 'Team',
  ),
  AppModule(
    'attendance',
    'Attendance',
    Icons.fingerprint_rounded,
    'People',
    _all,
  ),
  AppModule(
    'ai-attendance',
    'AI Attendance',
    Icons.videocam_rounded,
    'People',
    _leaders,
  ),
  AppModule('leaves', 'Leaves', Icons.beach_access_rounded, 'People', {
    'SUPER_ADMIN',
    'MANAGER',
    'EMPLOYEE',
  }),
  AppModule('regularize', 'Regularize', Icons.fact_check_rounded, 'People', {
    'SUPER_ADMIN',
    'EMPLOYEE',
  }),
  AppModule('holidays', 'Holidays', Icons.celebration_rounded, 'People', _all),
  AppModule('tasks', 'Tasks', Icons.task_alt_rounded, 'Work', _all),
  AppModule('projects', 'Projects', Icons.folder_rounded, 'Work', {
    'SUPER_ADMIN',
    'MANAGER',
    'EMPLOYEE',
  }),
  AppModule('dsr', 'DSR', Icons.summarize_rounded, 'Work', {
    'SUPER_ADMIN',
    'MANAGER',
    'EMPLOYEE',
  }),
  AppModule('reports', 'Reports', Icons.insights_rounded, 'Work', _leaders),
  AppModule(
    'portfolio',
    'Project Portfolio',
    Icons.dashboard_customize_rounded,
    'Work',
    _leaders,
  ),
  AppModule(
    'client-pitches',
    'Client Pitch Tracker',
    Icons.campaign_rounded,
    'Sales & clients',
    _leaders,
  ),
  AppModule(
    'meetings',
    'Meetings',
    Icons.event_rounded,
    'Sales & clients',
    _leaders,
  ),
  AppModule('clients', 'Clients', Icons.business_rounded, 'Sales & clients', {
    'SUPER_ADMIN',
  }),
  AppModule('payroll', 'Salaries', Icons.payments_rounded, 'Money', {
    'SUPER_ADMIN',
  }),
  AppModule(
    'salary',
    'My Salary',
    Icons.account_balance_wallet_rounded,
    'Money',
    {'EMPLOYEE'},
  ),
  AppModule('earn-more', 'Earn More', Icons.emoji_events_rounded, 'Money', {
    'SUPER_ADMIN',
    'EMPLOYEE',
  }),
  AppModule('expenses', 'Expenses', Icons.receipt_long_rounded, 'Money', {
    'SUPER_ADMIN',
    'MANAGER',
    'EMPLOYEE',
  }),
  AppModule(
    'payments',
    'Payments & P&L',
    Icons.account_balance_rounded,
    'Money',
    {'SUPER_ADMIN'},
  ),
  AppModule('assets', 'Assets', Icons.devices_other_rounded, 'Company', {
    'SUPER_ADMIN',
    'MANAGER',
    'SALES',
  }),
  AppModule('documents', 'My Documents', Icons.description_rounded, 'Company', {
    'EMPLOYEE',
    'SALES',
  }),
  AppModule(
    'alldocs',
    'All Documents',
    Icons.folder_shared_rounded,
    'Company',
    _leaders,
  ),
  AppModule(
    'announcements',
    'Announcements',
    Icons.campaign_outlined,
    'Company',
    _all,
  ),
  AppModule('settings', 'Settings', Icons.settings_rounded, 'Company', _all),
];

AppModule? moduleByKey(String key) {
  for (final module in appModules) {
    if (module.key == key) return module;
  }
  return null;
}

List<AppModule> modulesForRole(String role, {List<String>? serverKeys}) {
  final allowed = appModules.where((m) => m.roles.contains(role)).toList();
  if (serverKeys == null || serverKeys.isEmpty) return allowed;
  // Prefer the server's list (it is the web's source of truth) but never show unknown keys.
  final known = {for (final m in appModules) m.key: m};
  final fromServer = [
    for (final key in serverKeys)
      if (known.containsKey(key)) known[key]!,
  ];
  return fromServer.isEmpty ? allowed : fromServer;
}

/// Bottom navigation for each role. The last tab is always "More".
List<String> bottomTabsForRole(String role) => switch (role) {
  'SUPER_ADMIN' ||
  'MANAGER' => const ['dashboard', 'employees', 'tasks', 'leaves'],
  'SALES' => const ['dashboard', 'employees', 'attendance', 'tasks'],
  _ => const ['dashboard', 'tasks', 'attendance', 'leaves'],
};

String roleDisplayName(String role) => switch (role) {
  'SUPER_ADMIN' => 'Super Admin',
  'MANAGER' => 'Admin',
  'EMPLOYEE' => 'Employee',
  'SALES' => 'Sales',
  _ => role,
};
