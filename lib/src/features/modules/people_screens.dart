import 'package:flutter/material.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui/kit.dart';
import 'leadership_screens.dart';

const _staffRoles = [
  ('EMPLOYEE', 'Employee'),
  ('MANAGER', 'Admin'),
  ('SALES', 'Sales'),
];
const _statusOptions = [('ACTIVE', 'Active'), ('SUSPENDED', 'Suspended')];
const _workModes = [
  ('OFFICE', 'Office'),
  ('WFH', 'Work from home'),
  ('FIELD', 'Field'),
];

String roleLabel(String role) => switch (role) {
  'SUPER_ADMIN' => 'Super Admin',
  'MANAGER' => 'Admin',
  'EMPLOYEE' => 'Employee',
  'SALES' => 'Sales',
  _ => labelize(role),
};

// ═════════════════════════════════════════════════════════════
// Employee management
// ═════════════════════════════════════════════════════════════

class EmployeesScreen extends StatefulWidget {
  const EmployeesScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  String _query = '';
  String _filter = 'ALL';

  bool get _isSales => widget.client.currentUser?.role == 'SALES';
  bool get _canManage => const {
    'SUPER_ADMIN',
    'MANAGER',
  }.contains(widget.client.currentUser?.role);

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('employees', forceRefresh: force),
    builder: (context, data, reload) {
      if (_isSales) return _salesView(data, reload);
      final users = listOf(data['users']);
      final managers = listOf(data['managerOptions']);
      final filtered = users.where((user) {
        final matchesFilter = switch (_filter) {
          'ALL' => true,
          'SUSPENDED' => str(user['status']) == 'SUSPENDED',
          _ => str(user['role']) == _filter,
        };
        final q = _query.toLowerCase();
        final matchesQuery =
            q.isEmpty ||
            str(user['fullName']).toLowerCase().contains(q) ||
            str(user['email']).toLowerCase().contains(q) ||
            str(user['designation']).toLowerCase().contains(q);
        return matchesFilter && matchesQuery;
      }).toList();
      return PageList(
        children: [
          StatGrid(cards: listOf(data['summaryCards'])),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SearchInput(
                  hint: 'Search name, email, role',
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              if (_canManage) ...[
                const SizedBox(width: 10),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () => _addEmployee(managers, reload),
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: const Text('Add'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          FilterBar(
            options: const ['ALL', 'EMPLOYEE', 'MANAGER', 'SALES', 'SUSPENDED'],
            selected: _filter,
            onChanged: (v) => setState(() => _filter = v),
          ),
          SectionTitle('Team', count: filtered.length),
          if (filtered.isEmpty)
            const EmptyState(
              title: 'No people match',
              icon: Icons.person_search_rounded,
            ),
          for (final user in filtered)
            EntityTile(
              leading: Avatar(
                str(user['fullName']),
                imageUrl: str(user['profilePhotoUrl']),
              ),
              title: str(user['fullName']),
              subtitle: [
                str(user['designation'], roleLabel(str(user['role']))),
                str(user['department']),
              ].where((e) => e.isNotEmpty).join(' · '),
              meta: str(user['email']),
              status: str(user['status']) == 'SUSPENDED'
                  ? 'Suspended'
                  : str(user['todayStatus']),
              onTap: () => Navigator.of(context)
                  .push(
                    MaterialPageRoute<void>(
                      builder: (_) => EmployeeDetailScreen(
                        client: widget.client,
                        employeeId: str(user['id']),
                        name: str(user['fullName']),
                        managers: managers,
                      ),
                    ),
                  )
                  .then((_) => reload()),
            ),
        ],
      );
    },
  );

  Widget _salesView(Json data, Future<void> Function() reload) {
    final leads = listOf(data['salesLeadRows']);
    final workspace = mapOf(data['salesWorkspace']);
    return PageList(
      children: [
        StatGrid(
          cards: listOf(workspace['summaryCards']).isEmpty
              ? listOf(data['summaryCards'])
              : listOf(workspace['summaryCards']),
        ),
        SectionTitle(
          'My leads',
          count: leads.length,
          action: 'New lead',
          onAction: () async {
            final ok = await showActionForm(
              context,
              client: widget.client,
              title: 'New lead',
              action: 'lead.create',
              fields: [
                const FieldSpec('companyName', 'Company', required: true),
                const FieldSpec('clientName', 'Client name', required: true),
                const FieldSpec('clientPhone', 'Phone', kind: FieldKind.phone),
                const FieldSpec('clientEmail', 'Email', kind: FieldKind.email),
                FieldSpec(
                  'source',
                  'Source',
                  kind: FieldKind.select,
                  options: enumOptions(
                    stringsOf(data['salesLeadSourceOptions']),
                  ),
                ),
                FieldSpec(
                  'status',
                  'Status',
                  kind: FieldKind.select,
                  options: enumOptions(
                    stringsOf(data['salesLeadStatusOptions']),
                  ),
                ),
                FieldSpec(
                  'priority',
                  'Priority',
                  kind: FieldKind.select,
                  options: enumOptions(
                    stringsOf(data['salesLeadPriorityOptions']),
                  ),
                ),
                const FieldSpec('budget', 'Budget (₹)', kind: FieldKind.number),
                const FieldSpec(
                  'nextFollowUpDate',
                  'Next follow-up',
                  kind: FieldKind.date,
                ),
                const FieldSpec('notes', 'Notes', kind: FieldKind.multiline),
              ],
            );
            if (ok) reload();
          },
        ),
        if (leads.isEmpty)
          const EmptyState(title: 'No leads yet', icon: Icons.campaign_rounded),
        for (final lead in leads) LeadTile(lead: lead),
      ],
    );
  }

  Future<void> _addEmployee(
    List<Json> managers,
    Future<void> Function() reload,
  ) async {
    final ok = await showActionForm(
      context,
      client: widget.client,
      title: 'Add team member',
      subtitle:
          'They can sign in to the web CRM and this app with these details.',
      action: 'employee.create',
      submitLabel: 'Create account',
      fields: [
        const FieldSpec('fullName', 'Full name', required: true),
        const FieldSpec(
          'email',
          'Work email',
          kind: FieldKind.email,
          required: true,
        ),
        const FieldSpec('phone', 'Phone', kind: FieldKind.phone),
        const FieldSpec('joiningDate', 'Joining date', kind: FieldKind.date),
        const FieldSpec(
          'password',
          'Temporary password',
          kind: FieldKind.password,
          required: true,
          hint: '8+ chars, upper, lower, number, symbol',
        ),
        const FieldSpec(
          'role',
          'Role',
          kind: FieldKind.select,
          options: _staffRoles,
          required: true,
        ),
        FieldSpec(
          'managerId',
          'Reports to',
          kind: FieldKind.select,
          options: [
            ('', 'No manager'),
            for (final m in managers) (str(m['id']), str(m['label'])),
          ],
        ),
        const FieldSpec(
          'status',
          'Status',
          kind: FieldKind.select,
          options: _statusOptions,
          required: true,
        ),
      ],
    );
    if (ok) reload();
  }
}

class EmployeeDetailScreen extends StatelessWidget {
  const EmployeeDetailScreen({
    required this.client,
    required this.employeeId,
    required this.name,
    this.managers = const [],
    super.key,
  });

  final MindaptixV1ApiClient client;
  final String employeeId;
  final String name;
  final List<Json> managers;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(name)),
    body: ModuleView(
      load: (force) => client.getDetail('employee', employeeId),
      builder: (context, data, reload) {
        final employee = mapOf(data['employee']);
        final attendance = mapOf(data['currentMonthAttendance']);
        final salary = mapOf(data['salary']);
        final balance = mapOf(data['leaveBalance']);
        final projects = listOf(data['projects']);
        final leaves = listOf(data['leaveHistory']);
        final payslips = listOf(data['recentPayslips']);
        final documents = listOf(data['documents']);
        final canEdit = boolOf(data['canEdit']);
        final isSuper = client.currentUser?.role == 'SUPER_ADMIN';
        return PageList(
          children: [
            Panel(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Avatar(
                    str(employee['fullName']),
                    size: 64,
                    imageUrl: str(employee['profilePhotoUrl']),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          str(employee['fullName']),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          str(
                            employee['designation'],
                            roleLabel(str(employee['role'])),
                          ),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Pill(
                              roleLabel(str(employee['role'])),
                              status: 'INFO',
                            ),
                            Pill(str(employee['status'])),
                            if (str(employee['todayStatus']).isNotEmpty)
                              Pill(str(employee['todayStatus'])),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (canEdit)
              ActionRow(
                children: [
                  SmallButton(
                    label: 'Edit profile',
                    icon: Icons.edit_rounded,
                    onPressed: () async {
                      final ok = await _edit(context, employee);
                      if (ok) reload();
                    },
                  ),
                  SmallButton(
                    label: str(employee['status']) == 'ACTIVE'
                        ? 'Suspend'
                        : 'Activate',
                    icon: str(employee['status']) == 'ACTIVE'
                        ? Icons.block_rounded
                        : Icons.check_circle_rounded,
                    color: str(employee['status']) == 'ACTIVE'
                        ? AppColors.warning
                        : AppColors.success,
                    onPressed: () async {
                      final activate = str(employee['status']) != 'ACTIVE';
                      final ok = await runCrmAction(
                        context,
                        client,
                        'employee.update',
                        {
                          ..._employeeFields(employee),
                          'status': activate ? 'ACTIVE' : 'SUSPENDED',
                        },
                        confirmTitle: activate
                            ? 'Activate account?'
                            : 'Suspend account?',
                        confirmMessage: activate
                            ? '${employee['fullName']} will be able to sign in again.'
                            : '${employee['fullName']} will not be able to sign in.',
                      );
                      if (ok) reload();
                    },
                  ),
                  if (isSuper)
                    SmallButton(
                      label: 'Reset password',
                      icon: Icons.key_rounded,
                      onPressed: () => showActionForm(
                        context,
                        client: client,
                        title: 'Set a new password',
                        action: 'employee.update',
                        hidden: _employeeFields(employee),
                        fields: const [
                          FieldSpec(
                            'newPassword',
                            'New password',
                            kind: FieldKind.password,
                            required: true,
                          ),
                          FieldSpec(
                            'confirmNewPassword',
                            'Confirm password',
                            kind: FieldKind.password,
                            required: true,
                          ),
                        ],
                      ),
                    ),
                  if (isSuper)
                    SmallButton(
                      label: 'Delete',
                      icon: Icons.delete_outline_rounded,
                      color: AppColors.danger,
                      onPressed: () async {
                        final ok = await runCrmAction(
                          context,
                          client,
                          'employee.delete',
                          {'userId': employeeId},
                          confirmTitle: 'Delete ${employee['fullName']}?',
                          confirmMessage:
                              'This removes the account permanently.',
                          destructive: true,
                        );
                        if (ok && context.mounted) Navigator.pop(context);
                      },
                    ),
                ],
              ),
            const SectionTitle('This month'),
            StatGrid(
              cards: [
                {
                  'label': 'Days present',
                  'value': '${numOf(attendance['daysPresent'])}',
                  'detail':
                      '${numOf(attendance['totalWorkingDays'])} working days',
                },
                {
                  'label': 'Completed days',
                  'value': '${numOf(attendance['daysCompleted'])}',
                  'detail': str(attendance['monthLabel']),
                },
                {
                  'label': 'On leave',
                  'value': '${numOf(attendance['daysOnLeave'])}',
                  'detail': 'Approved leave days',
                },
                {
                  'label': 'Late check-ins',
                  'value': '${numOf(attendance['lateCount'])}',
                  'detail': 'After grace time',
                },
              ],
            ),
            const SectionTitle('Contact & profile'),
            Panel(
              child: Column(
                children: [
                  KeyValue('Email', str(employee['email'])),
                  KeyValue('Phone', str(employee['phone'])),
                  KeyValue('Employee ID', str(employee['employeeId'])),
                  KeyValue('Department', str(employee['department'])),
                  KeyValue('Reports to', str(employee['managerName'])),
                  KeyValue('Joined', fmtDate(employee['joiningDate'])),
                  KeyValue('Date of birth', fmtDate(employee['dateOfBirth'])),
                  KeyValue('Address', str(employee['address'])),
                  KeyValue('Emergency', str(employee['emergencyContact'])),
                ],
              ),
            ),
            if (balance.isNotEmpty) ...[
              const SectionTitle('Leave balance'),
              Panel(
                child: Column(
                  children: [
                    ProgressRow(
                      label: 'Paid leave',
                      value: numOf(balance['paidLeaveUsed']),
                      max: numOf(balance['paidLeaveTotal']),
                      trailing: '${numOf(balance['paidLeaveRemaining'])} left',
                    ),
                    ProgressRow(
                      label: 'Sick leave',
                      value: numOf(balance['sickLeaveUsed']),
                      max: numOf(balance['sickLeaveTotal']),
                      color: AppColors.info,
                      trailing: '${numOf(balance['sickLeaveRemaining'])} left',
                    ),
                  ],
                ),
              ),
            ],
            if (salary.isNotEmpty && boolOf(data['canViewSensitive'])) ...[
              const SectionTitle('Salary'),
              Panel(
                child: Column(
                  children: [
                    KeyValue('Gross', fmtMoney(salary['grossSalary'])),
                    KeyValue('Net', fmtMoney(salary['netSalary'])),
                    KeyValue('Basic', fmtMoney(salary['basicSalary'])),
                    KeyValue('HRA', fmtMoney(salary['hra'])),
                    KeyValue(
                      'Effective from',
                      fmtDate(salary['effectiveFrom']),
                    ),
                  ],
                ),
              ),
              if (boolOf(data['canViewSensitive']))
                KeyValue(
                  'Bank',
                  '${str(employee['bankName'])} ${str(employee['bankAccountNumber'])}'
                      .trim(),
                ),
            ],
            if (payslips.isNotEmpty) ...[
              SectionTitle('Payslips', count: payslips.length),
              for (final slip in payslips)
                EntityTile(
                  leading: const IconBubble(
                    Icons.receipt_long_rounded,
                    size: 36,
                  ),
                  title: str(slip['monthKey']),
                  subtitle:
                      'Net ${fmtMoney(slip['netSalary'])} · Deductions ${fmtMoney(slip['totalDeductions'])}',
                  meta:
                      '${numOf(slip['presentDays'])}/${numOf(slip['workingDays'])} days present',
                  status: str(slip['status']),
                ),
            ],
            if (projects.isNotEmpty) ...[
              SectionTitle('Projects', count: projects.length),
              for (final project in projects)
                EntityTile(
                  leading: const IconBubble(
                    Icons.folder_rounded,
                    color: AppColors.info,
                    size: 36,
                  ),
                  title: str(project['name']),
                  subtitle: str(project['summary']),
                  meta: stringsOf(project['techStack']).join(' · '),
                  status: str(project['status']),
                ),
            ],
            if (leaves.isNotEmpty) ...[
              SectionTitle('Leave history', count: leaves.length),
              for (final leave in leaves.take(10))
                EntityTile(
                  title:
                      '${labelize(leave['leaveType'])} · ${numOf(leave['requestedDays'])} day(s)',
                  subtitle: str(leave['reason']),
                  meta:
                      '${fmtDate(leave['startDate'])} → ${fmtDate(leave['endDate'])}',
                  status: str(leave['status']),
                ),
            ],
            if (documents.isNotEmpty) ...[
              SectionTitle('Documents', count: documents.length),
              for (final doc in documents)
                EntityTile(
                  leading: const IconBubble(
                    Icons.description_rounded,
                    size: 36,
                  ),
                  title: labelize(doc['documentType']),
                  subtitle: str(doc['fileName']),
                  meta: 'Uploaded ${fmtDate(doc['uploadedAt'])}',
                ),
            ],
          ],
        );
      },
    ),
  );

  Map<String, dynamic> _employeeFields(Json e) => {
    'userId': str(e['id']),
    'fullName': str(e['fullName']),
    'email': str(e['email']),
    'phone': str(e['phone']),
    'joiningDate': str(e['joiningDate']).length >= 10
        ? str(e['joiningDate']).substring(0, 10)
        : '',
    'managerId': str(e['managerId']),
    'role': str(e['role']),
    'status': str(e['status']),
    'employeeId': str(e['employeeId']),
    'department': str(e['department']),
    'designation': str(e['designation']),
    'dateOfBirth': str(e['dateOfBirth']).length >= 10
        ? str(e['dateOfBirth']).substring(0, 10)
        : '',
    'address': str(e['address']),
    'emergencyContact': str(e['emergencyContact']),
    'bankAccountNumber': str(e['bankAccountNumber']),
    'bankName': str(e['bankName']),
    'bankIfscCode': str(e['bankIfscCode']),
    'panNumber': str(e['panNumber']),
  };

  Future<bool> _edit(BuildContext context, Json e) {
    final fields = _employeeFields(e);
    return showActionForm(
      context,
      client: client,
      title: 'Edit ${e['fullName']}',
      action: 'employee.update',
      hidden: {
        'userId': fields['userId'],
        'bankAccountNumber': fields['bankAccountNumber'],
        'bankName': fields['bankName'],
        'bankIfscCode': fields['bankIfscCode'],
        'panNumber': fields['panNumber'],
      },
      fields: [
        FieldSpec(
          'fullName',
          'Full name',
          required: true,
          initial: fields['fullName'],
        ),
        FieldSpec(
          'email',
          'Email',
          kind: FieldKind.email,
          required: true,
          initial: fields['email'],
        ),
        FieldSpec(
          'phone',
          'Phone',
          kind: FieldKind.phone,
          initial: fields['phone'],
        ),
        FieldSpec('designation', 'Designation', initial: fields['designation']),
        FieldSpec('department', 'Department', initial: fields['department']),
        FieldSpec('employeeId', 'Employee ID', initial: fields['employeeId']),
        FieldSpec(
          'joiningDate',
          'Joining date',
          kind: FieldKind.date,
          initial: fields['joiningDate'],
        ),
        FieldSpec(
          'dateOfBirth',
          'Date of birth',
          kind: FieldKind.date,
          initial: fields['dateOfBirth'],
        ),
        FieldSpec(
          'role',
          'Role',
          kind: FieldKind.select,
          options: _staffRoles,
          initial: fields['role'],
          required: true,
        ),
        FieldSpec(
          'managerId',
          'Reports to',
          kind: FieldKind.select,
          initial: fields['managerId'],
          options: [
            ('', 'No manager'),
            for (final m in managers) (str(m['id']), str(m['label'])),
          ],
        ),
        FieldSpec(
          'status',
          'Status',
          kind: FieldKind.select,
          options: _statusOptions,
          initial: fields['status'],
          required: true,
        ),
        FieldSpec(
          'address',
          'Address',
          kind: FieldKind.multiline,
          initial: fields['address'],
        ),
        FieldSpec(
          'emergencyContact',
          'Emergency contact',
          initial: fields['emergencyContact'],
        ),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════
// Team attendance (leadership)
// ═════════════════════════════════════════════════════════════

class TeamAttendanceScreen extends StatefulWidget {
  const TeamAttendanceScreen({
    required this.client,
    this.onMyAttendance,
    super.key,
  });
  final MindaptixV1ApiClient client;
  final VoidCallback? onMyAttendance;

  @override
  State<TeamAttendanceScreen> createState() => _TeamAttendanceScreenState();
}

class _TeamAttendanceScreenState extends State<TeamAttendanceScreen> {
  String _tab = 'Today';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('attendance', forceRefresh: force),
    builder: (context, data, reload) {
      final records = listOf(data['todayRecords']);
      final monthly = listOf(data['monthlyRows']);
      final pending = listOf(data['pendingRegularizations']);
      final canManage = boolOf(data['canManageOthers']);
      return PageList(
        children: [
          StatGrid(cards: listOf(data['summaryCards'])),
          const SizedBox(height: 12),
          ActionRow(
            children: [
              if (boolOf(data['canMarkAttendance']) &&
                  widget.onMyAttendance != null)
                SmallButton(
                  label: 'My check-in',
                  icon: Icons.fingerprint_rounded,
                  filled: true,
                  onPressed: widget.onMyAttendance,
                ),
              if (canManage)
                SmallButton(
                  label: 'Manual entry',
                  icon: Icons.edit_calendar_rounded,
                  onPressed: () async {
                    final ok = await showActionForm(
                      context,
                      client: widget.client,
                      title: 'Manual attendance',
                      subtitle: 'Record attendance for an employee who could not check in.',
                      action: 'attendance.manual',
                      fields: const [
                        FieldSpec(
                          'email',
                          'Employee email',
                          kind: FieldKind.email,
                          required: true,
                        ),
                        FieldSpec(
                          'dateKey',
                          'Date',
                          kind: FieldKind.date,
                          required: true,
                        ),
                        FieldSpec(
                          'checkInTime',
                          'Check-in',
                          kind: FieldKind.time,
                          required: true,
                        ),
                        FieldSpec(
                          'checkOutTime',
                          'Check-out',
                          kind: FieldKind.time,
                        ),
                        FieldSpec(
                          'workMode',
                          'Work mode',
                          kind: FieldKind.select,
                          options: _workModes,
                          required: true,
                        ),
                      ],
                    );
                    if (ok) reload();
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilterBar(
            options: const ['Today', 'This month', 'Corrections'],
            selected: _tab,
            counts: {'Today': records.length, 'Corrections': pending.length},
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 12),
          if (_tab == 'Today') ...[
            if (records.isEmpty)
              const EmptyState(
                title: 'No check-ins yet today',
                icon: Icons.schedule_rounded,
              ),
            for (final r in records)
              EntityTile(
                leading: Avatar(
                  str(r['employeeName']),
                  imageUrl: str(r['profilePhotoUrl']),
                ),
                title: str(r['employeeName']),
                subtitle:
                    'In ${fmtTime(r['checkInAt'])} · Out ${str(r['checkOutAt']).isEmpty ? '—' : fmtTime(r['checkOutAt'])}',
                meta: [
                  labelize(r['workMode']),
                  if (numOf(r['workedMinutes']) > 0)
                    'Worked ${fmtMinutes(r['workedMinutes'])}',
                  if (boolOf(r['isLate']))
                    'Late ${fmtMinutes(r['lateByMinutes'])}',
                ].join(' · '),
                status: boolOf(r['isLate']) ? 'LATE' : str(r['status']),
              ),
          ],
          if (_tab == 'This month') ...[
            if (monthly.isEmpty)
              const EmptyState(title: 'No attendance this month'),
            Panel(
              child: Column(
                children: [
                  for (final row in monthly)
                    ProgressRow(
                      label: str(row['employeeName']),
                      value: numOf(row['daysMarked']),
                      max: numOf(data['monthlyWorkingDays']),
                      trailing:
                          '${numOf(row['daysMarked'])}/${numOf(data['monthlyWorkingDays'])} days',
                    ),
                ],
              ),
            ),
          ],
          if (_tab == 'Corrections')
            RegularizationList(
              client: widget.client,
              requests: pending,
              canReview: true,
              onChanged: reload,
            ),
        ],
      );
    },
  );
}

// ═════════════════════════════════════════════════════════════
// Leave approvals (leadership)
// ═════════════════════════════════════════════════════════════

class LeaveApprovalsScreen extends StatefulWidget {
  const LeaveApprovalsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<LeaveApprovalsScreen> createState() => _LeaveApprovalsScreenState();
}

class _LeaveApprovalsScreenState extends State<LeaveApprovalsScreen> {
  String _filter = 'PENDING';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('leaves', forceRefresh: force),
    builder: (context, data, reload) {
      final leaves = listOf(data['leaves']);
      final counts = <String, int>{
        for (final s in ['PENDING', 'APPROVED', 'REJECTED'])
          s: leaves.where((l) => str(l['status']) == s).length,
        'ALL': leaves.length,
      };
      final visible = _filter == 'ALL'
          ? leaves
          : leaves.where((l) => str(l['status']) == _filter).toList();
      final summaries = listOf(data['employeeSummaries']);
      return PageList(
        children: [
          StatGrid(cards: listOf(data['summaryCards'])),
          const SizedBox(height: 14),
          FilterBar(
            options: const ['PENDING', 'APPROVED', 'REJECTED', 'ALL'],
            selected: _filter,
            counts: counts,
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            EmptyState(
              title: _filter == 'PENDING'
                  ? 'No pending requests'
                  : 'Nothing here',
              message: _filter == 'PENDING' ? 'You are all caught up.' : '',
              icon: Icons.beach_access_rounded,
            ),
          for (final leave in visible)
            EntityTile(
              leading: Avatar(str(leave['employeeName'])),
              title: str(leave['employeeName']),
              subtitle:
                  '${labelize(leave['leaveType'])} leave · ${numOf(leave['requestedDays'])} day(s)\n${str(leave['reason'])}',
              meta:
                  '${fmtDate(leave['startDate'])} → ${fmtDate(leave['endDate'])}',
              status: str(leave['status']),
              footer: str(leave['status']) == 'PENDING'
                  ? ActionRow(
                      children: [
                        SmallButton(
                          label: 'Approve',
                          icon: Icons.check_rounded,
                          color: AppColors.success,
                          filled: true,
                          onPressed: () async {
                            if (await runCrmAction(
                              context,
                              widget.client,
                              'leave.review',
                              {
                                'leaveId': str(leave['id']),
                                'status': 'APPROVED',
                              },
                            )) {
                              reload();
                            }
                          },
                        ),
                        SmallButton(
                          label: 'Reject',
                          icon: Icons.close_rounded,
                          color: AppColors.danger,
                          onPressed: () async {
                            if (await runCrmAction(
                              context,
                              widget.client,
                              'leave.review',
                              {
                                'leaveId': str(leave['id']),
                                'status': 'REJECTED',
                              },
                              confirmTitle: 'Reject leave?',
                              confirmMessage:
                                  '${leave['employeeName']} will be notified.',
                            )) {
                              reload();
                            }
                          },
                        ),
                      ],
                    )
                  : null,
            ),
          if (summaries.isNotEmpty) ...[
            const SectionTitle('By employee'),
            Panel(
              child: Column(
                children: [
                  for (final s in summaries)
                    KeyValue(
                      str(s['employeeName']),
                      '${numOf(s['approvedDays'])} days approved · ${numOf(s['pendingRequests'])} pending',
                    ),
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

// ═════════════════════════════════════════════════════════════
// Attendance corrections (regularization) review
// ═════════════════════════════════════════════════════════════

class RegularizationReviewScreen extends StatelessWidget {
  const RegularizationReviewScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => client.getModule('regularize', forceRefresh: force),
    builder: (context, data, reload) {
      final pending = listOf(data['pendingRequests']);
      final all = listOf(data['allRequests']);
      final mine = listOf(data['myRequests']);
      return PageList(
        children: [
          SectionTitle('Waiting for review', count: pending.length),
          RegularizationList(
            client: client,
            requests: pending,
            canReview: boolOf(data['canReview']),
            onChanged: reload,
          ),
          if (all.isNotEmpty) ...[
            SectionTitle('All requests', count: all.length),
            RegularizationList(
              client: client,
              requests: all
                  .where((r) => str(r['status']) != 'PENDING')
                  .toList(),
              canReview: false,
              onChanged: reload,
            ),
          ],
          if (mine.isNotEmpty) ...[
            SectionTitle('My requests', count: mine.length),
            RegularizationList(
              client: client,
              requests: mine,
              canReview: false,
              onChanged: reload,
            ),
          ],
        ],
      );
    },
  );
}

class RegularizationList extends StatelessWidget {
  const RegularizationList({
    required this.client,
    required this.requests,
    required this.canReview,
    required this.onChanged,
    super.key,
  });

  final MindaptixV1ApiClient client;
  final List<Json> requests;
  final bool canReview;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) {
      return const EmptyState(
        title: 'No correction requests',
        icon: Icons.fact_check_rounded,
      );
    }
    return Column(
      children: [
        for (final r in requests)
          EntityTile(
            leading: Avatar(str(r['employeeName'])),
            title: '${str(r['employeeName'])} · ${fmtDate(r['dateKey'])}',
            subtitle:
                '${str(r['requestedCheckIn'])} – ${str(r['requestedCheckOut'])} · ${labelize(r['workMode'])}\n${str(r['reason'])}',
            meta: str(r['reviewNote']).isNotEmpty
                ? 'Note: ${str(r['reviewNote'])}'
                : null,
            status: str(r['status']),
            footer: canReview && str(r['status']) == 'PENDING'
                ? ActionRow(
                    children: [
                      SmallButton(
                        label: 'Approve',
                        icon: Icons.check_rounded,
                        color: AppColors.success,
                        filled: true,
                        onPressed: () async {
                          if (await runCrmAction(
                            context,
                            client,
                            'regularization.review',
                            {
                              'requestId': str(r['id']),
                              'action': 'APPROVED',
                              'reviewNote': '',
                            },
                          )) {
                            onChanged();
                          }
                        },
                      ),
                      SmallButton(
                        label: 'Reject',
                        icon: Icons.close_rounded,
                        color: AppColors.danger,
                        onPressed: () async {
                          final ok = await showActionForm(
                            context,
                            client: client,
                            title: 'Reject correction',
                            action: 'regularization.review',
                            hidden: {
                              'requestId': str(r['id']),
                              'action': 'REJECTED',
                            },
                            submitLabel: 'Reject',
                            fields: const [
                              FieldSpec(
                                'reviewNote',
                                'Reason',
                                kind: FieldKind.multiline,
                                required: true,
                              ),
                            ],
                          );
                          if (ok) onChanged();
                        },
                      ),
                    ],
                  )
                : null,
          ),
      ],
    );
  }
}
