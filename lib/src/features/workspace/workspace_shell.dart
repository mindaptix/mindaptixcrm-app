import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui/kit.dart';
import '../modules/company_screens.dart';
import '../modules/finance_screens.dart';
import '../modules/leadership_screens.dart';
import '../modules/people_screens.dart';
import '../modules/work_screens.dart';
import '../v1/live_employee_screens.dart';
import '../v1/v1_api_screens.dart';
import 'app_modules.dart';

/// Role-aware app shell. Super Admin, Admin, Employee and Sales each get their own home,
/// bottom tabs and menu, matching what they see in the web CRM.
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
  String _current = 'dashboard';
  DateTime? _lastBackPress;
  List<String>? _serverKeys;

  MindaptixV1ApiClient get _client => widget.apiClient;
  AuthUser get _user =>
      _client.currentUser ??
      const AuthUser(id: '', fullName: 'User', email: '', role: 'EMPLOYEE');
  String get _role => _user.role;
  bool get _isLeader => _role == 'SUPER_ADMIN' || _role == 'MANAGER';

  List<AppModule> get _modules =>
      modulesForRole(_role, serverKeys: _serverKeys);
  List<String> get _tabs {
    final allowed = _modules.map((m) => m.key).toSet();
    return bottomTabsForRole(_role).where(allowed.contains).toList();
  }

  @override
  void initState() {
    super.initState();
    _client.getNavigationKeys().then((result) {
      if (mounted && result.isSuccess && (result.data?.isNotEmpty ?? false)) {
        setState(() => _serverKeys = result.data);
      }
    });
  }

  void _open(String key) {
    if (key == 'more') {
      setState(() => _current = 'more');
      return;
    }
    final allowed = _modules.any((m) => m.key == key);
    setState(() => _current = allowed ? key : 'dashboard');
  }

  /// The original employee screens navigate with numeric ids.
  void _openLegacy(int index) => _open(switch (index) {
    1 => 'employees',
    2 => 'attendance',
    3 => 'leaves',
    4 => 'regularize',
    9 => 'projects',
    10 => 'tasks',
    11 => 'dsr',
    14 => 'salary',
    19 => 'documents',
    23 => 'more',
    _ => 'dashboard',
  });

  void _onBack() {
    if (_current != 'dashboard') {
      setState(() => _current = 'dashboard');
      return;
    }
    final now = DateTime.now();
    if (_lastBackPress == null ||
        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
      _lastBackPress = now;
      showToast(context, 'Press back again to exit');
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    final tabIndex = tabs.contains(_current)
        ? tabs.indexOf(_current)
        : tabs.length;
    final module = moduleByKey(_current);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          titleSpacing: 16,
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: AppColors.heroGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  module?.icon ?? Icons.apps_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _current == 'more'
                          ? 'Menu'
                          : (module?.label ?? 'Mindaptix CRM'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Mindaptix CRM · ${roleDisplayName(_role)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => showV1Notifications(context, _client),
              icon: const Icon(Icons.notifications_none_rounded),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _open('settings'),
                child: Avatar(_user.fullName, size: 36),
              ),
            ),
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
                begin: const Offset(0, 0.015),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey('$_current:$_role'),
            child: _screenFor(_current),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.borderLight)),
          ),
          child: NavigationBar(
            selectedIndex: tabIndex,
            onDestinationSelected: (index) =>
                _open(index < tabs.length ? tabs[index] : 'more'),
            destinations: [
              for (final key in tabs)
                NavigationDestination(
                  icon: Icon(moduleByKey(key)!.icon),
                  label: _tabLabel(key),
                ),
              const NavigationDestination(
                icon: Icon(Icons.grid_view_rounded),
                label: 'More',
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _tabLabel(String key) {
    if (key == 'leaves' && _isLeader) return 'Approvals';
    if (key == 'employees' && _role == 'SALES') return 'Leads';
    return moduleByKey(key)!.tabLabel;
  }

  Widget _screenFor(String key) {
    final c = _client;
    switch (key) {
      case 'more':
        return _MoreMenu(
          user: _user,
          modules: _modules,
          onOpen: _open,
          onLogout: widget.onLogout,
        );
      case 'dashboard':
        return _isLeader
            ? LeadershipDashboardScreen(client: c, onOpen: _open)
            : V1DashboardScreen(client: c, onNavigate: _openLegacy);
      case 'employees':
        return EmployeesScreen(client: c);
      case 'portfolio':
      case 'meetings':
      case 'client-pitches':
        return ExecutiveSectionScreen(client: c, moduleKey: key);
      case 'clients':
        return ClientsScreen(client: c);
      case 'projects':
        return _isLeader
            ? ManageProjectsScreen(client: c)
            : V1ProjectsScreen(client: c);
      case 'attendance':
        return _isLeader
            ? TeamAttendanceScreen(
                client: c,
                onMyAttendance: () => _push('My attendance', _myAttendance()),
              )
            : _myAttendance();
      case 'ai-attendance':
        return AiAttendanceScreen(client: c);
      case 'leaves':
        return _isLeader
            ? LeaveApprovalsScreen(client: c)
            : V1LeavesScreen(client: c);
      case 'regularize':
        return _isLeader
            ? RegularizationReviewScreen(client: c)
            : V1RegularizationsScreen(client: c);
      case 'tasks':
        return _isLeader
            ? ManageTasksScreen(client: c)
            : V1TasksScreen(client: c);
      case 'dsr':
        return _isLeader ? DsrReviewScreen(client: c) : V1DsrScreen(client: c);
      case 'reports':
        return ReportsScreen(client: c);
      case 'payroll':
        return PayrollScreen(client: c);
      case 'salary':
        return V1SalaryScreen(client: c);
      case 'earn-more':
        return EarnMoreScreen(client: c);
      case 'expenses':
        return ExpensesScreen(client: c);
      case 'payments':
        return PaymentsScreen(client: c);
      case 'assets':
        return AssetsScreen(client: c);
      case 'documents':
        return V1DocumentsScreen(client: c);
      case 'alldocs':
        return AllDocumentsScreen(client: c);
      case 'announcements':
        return AnnouncementsScreen(client: c);
      case 'holidays':
        return HolidaysScreen(client: c);
      case 'settings':
        return SettingsScreen(client: c, onLogout: widget.onLogout);
      default:
        return const EmptyState(title: 'Not available');
    }
  }

  Widget _myAttendance() => V1AttendanceScreen(
    client: _client,
    onNavigateToRegularize: _modules.any((m) => m.key == 'regularize')
        ? () => _open('regularize')
        : null,
  );

  void _push(String title, Widget child) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: child,
      ),
    ),
  );
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({
    required this.user,
    required this.modules,
    required this.onOpen,
    required this.onLogout,
  });

  final AuthUser user;
  final List<AppModule> modules;
  final ValueChanged<String> onOpen;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<AppModule>>{};
    for (final module in modules) {
      if (module.key == 'dashboard') continue;
      groups.putIfAbsent(module.group, () => []).add(module);
    }
    return PageList(
      children: [
        HeroHeader(
          eyebrow: roleDisplayName(user.role),
          title: user.fullName,
          subtitle: user.email,
          trailing: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              initials(user.fullName),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        for (final entry in groups.entries) ...[
          SectionTitle(entry.key),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth > 520 ? 4 : 3;
              final width =
                  (constraints.maxWidth - (columns - 1) * 10) / columns;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final module in entry.value)
                    SizedBox(
                      width: width,
                      child: Material(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => onOpen(module.key),
                          child: Container(
                            height: 98,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconBubble(module.icon, size: 36),
                                Text(
                                  module.label,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        const SizedBox(height: 22),
        SizedBox(
          height: 50,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.dangerLight),
            ),
            onPressed: () async {
              if (await confirmDialog(
                context,
                title: 'Log out?',
                message: 'You will need to sign in again.',
                confirmLabel: 'Log out',
              )) {
                onLogout();
              }
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Log out'),
          ),
        ),
      ],
    );
  }
}
