import 'package:flutter/material.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui/kit.dart';

const _expenseCategories = [
  'TRAVEL',
  'FOOD',
  'ACCOMMODATION',
  'EQUIPMENT',
  'CLIENT_ENTERTAINMENT',
  'MOBILE',
  'INTERNET',
  'OTHER',
];
const _rewardTypes = [
  ('CLIENT_FEEDBACK', 'Client feedback'),
  ('CANDIDATE_REFERRAL', 'Candidate referral'),
  ('PUBLIC_REVIEW', 'Public review'),
];

// ═════════════════════════════════════════════════════════════
// Payroll (Super Admin)
// ═════════════════════════════════════════════════════════════

class PayrollScreen extends StatefulWidget {
  const PayrollScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  String _tab = 'Payslips';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('payroll', forceRefresh: force),
    builder: (context, data, reload) {
      final structures = listOf(data['salaryStructures']);
      final payslips = listOf(data['payslips']);
      final people = listOf(data['employeeOptions']);
      final deductions = listOf(data['manualDeductions']);
      final canManage = boolOf(data['canManage']);
      final peopleOptions = [
        for (final p in people) (str(p['id']), str(p['label'])),
      ];
      return PageList(
        children: [
          StatGrid(cards: listOf(data['summaryCards'])),
          if (canManage) ...[
            const SizedBox(height: 12),
            ActionRow(
              children: [
                SmallButton(
                  label: 'Generate payslip',
                  icon: Icons.receipt_long_rounded,
                  filled: true,
                  onPressed: () async {
                    final ok = await showActionForm(
                      context,
                      client: widget.client,
                      title: 'Generate payslip',
                      action: 'payroll.generate-payslip',
                      subtitle: 'Uses attendance, leaves, late marks and approved rewards for the month.',
                      submitLabel: 'Generate',
                      fields: [
                        FieldSpec(
                          'userId',
                          'Employee',
                          kind: FieldKind.select,
                          options: peopleOptions,
                          required: true,
                        ),
                        FieldSpec(
                          'monthKey',
                          'Month',
                          kind: FieldKind.month,
                          required: true,
                          initial: str(data['selectedMonthKey']),
                        ),
                        const FieldSpec(
                          'workingDays',
                          'Working days (optional)',
                          kind: FieldKind.number,
                        ),
                        const FieldSpec('note', 'Note'),
                      ],
                    );
                    if (ok) reload();
                  },
                ),
                SmallButton(
                  label: 'Salary structure',
                  icon: Icons.tune_rounded,
                  onPressed: () async {
                    final ok = await showActionForm(
                      context,
                      client: widget.client,
                      title: 'Set salary structure',
                      action: 'payroll.set-structure',
                      fields: [
                        FieldSpec(
                          'userId',
                          'Employee',
                          kind: FieldKind.select,
                          options: peopleOptions,
                          required: true,
                        ),
                        const FieldSpec(
                          'basicSalary',
                          'Basic salary',
                          kind: FieldKind.number,
                          required: true,
                        ),
                        const FieldSpec('hra', 'HRA', kind: FieldKind.number),
                        const FieldSpec(
                          'transportAllowance',
                          'Transport allowance',
                          kind: FieldKind.number,
                        ),
                        const FieldSpec(
                          'medicalAllowance',
                          'Medical allowance',
                          kind: FieldKind.number,
                        ),
                        const FieldSpec(
                          'otherAllowances',
                          'Other allowances',
                          kind: FieldKind.number,
                        ),
                        const FieldSpec('tds', 'TDS', kind: FieldKind.number),
                        const FieldSpec(
                          'providentFund',
                          'Provident fund',
                          kind: FieldKind.number,
                        ),
                        const FieldSpec(
                          'otherDeductions',
                          'Other deductions',
                          kind: FieldKind.number,
                        ),
                        FieldSpec(
                          'effectiveFrom',
                          'Effective from',
                          kind: FieldKind.date,
                          required: true,
                          initial: todayKey(),
                        ),
                        const FieldSpec('note', 'Note'),
                      ],
                    );
                    if (ok) reload();
                  },
                ),
                SmallButton(
                  label: 'Deduction',
                  icon: Icons.remove_circle_outline_rounded,
                  color: AppColors.warning,
                  onPressed: () async {
                    final ok = await showActionForm(
                      context,
                      client: widget.client,
                      title: 'Add manual deduction',
                      action: 'payroll.add-deduction',
                      fields: [
                        FieldSpec(
                          'userId',
                          'Employee',
                          kind: FieldKind.select,
                          options: peopleOptions,
                          required: true,
                        ),
                        const FieldSpec(
                          'amount',
                          'Amount (₹)',
                          kind: FieldKind.number,
                          required: true,
                        ),
                        FieldSpec(
                          'effectiveDate',
                          'Date',
                          kind: FieldKind.date,
                          required: true,
                          initial: todayKey(),
                        ),
                        const FieldSpec(
                          'reason',
                          'Reason',
                          kind: FieldKind.multiline,
                          required: true,
                        ),
                      ],
                    );
                    if (ok) reload();
                  },
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          FilterBar(
            options: const ['Payslips', 'Salary structures', 'Deductions'],
            selected: _tab,
            counts: {
              'Payslips': payslips.length,
              'Salary structures': structures.length,
              'Deductions': deductions.length,
            },
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 12),
          if (_tab == 'Payslips') ...[
            if (payslips.isEmpty)
              const EmptyState(
                title: 'No payslips yet',
                icon: Icons.receipt_long_rounded,
              ),
            for (final slip in payslips)
              EntityTile(
                leading: Avatar(str(slip['employeeName'])),
                title:
                    '${str(slip['employeeName'])} · ${str(slip['monthKey'])}',
                subtitle:
                    'Net ${fmtMoney(slip['netSalary'])} of ${fmtMoney(slip['grossSalary'])}',
                meta:
                    '${numOf(slip['presentDays'])}/${numOf(slip['workingDays'])} days · Deductions ${fmtMoney(slip['totalDeductions'])}',
                status: str(slip['status']),
                onTap: () => _payslipSheet(slip, canManage, reload),
              ),
          ],
          if (_tab == 'Salary structures') ...[
            if (structures.isEmpty)
              const EmptyState(title: 'No salary structures yet'),
            for (final s in structures)
              EntityTile(
                leading: Avatar(str(s['employeeName'])),
                title: str(s['employeeName']),
                subtitle:
                    'Gross ${fmtMoney(s['grossSalary'])} · Net ${fmtMoney(s['netSalary'])}',
                meta: 'Effective ${fmtDate(s['effectiveFrom'])}',
                status: str(s['status']),
              ),
          ],
          if (_tab == 'Deductions') ...[
            if (deductions.isEmpty)
              const EmptyState(title: 'No manual deductions'),
            for (final d in deductions)
              EntityTile(
                leading: const IconBubble(
                  Icons.remove_circle_outline_rounded,
                  color: AppColors.warning,
                  size: 36,
                ),
                title: '${str(d['employeeName'])} · ${fmtMoney(d['amount'])}',
                subtitle: str(d['reason']),
                meta: fmtDate(d['effectiveDate']),
              ),
          ],
        ],
      );
    },
  );

  void _payslipSheet(
    Json slip,
    bool canManage,
    Future<void> Function() reload,
  ) {
    showDetailSheet(
      context,
      title: '${str(slip['employeeName'])} · ${str(slip['monthKey'])}',
      subtitle: labelize(slip['status']),
      children: [
        PayslipBreakdown(slip: slip),
        if (canManage && str(slip['status']) != 'PAID') ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () async {
              final ok = await showActionForm(
                context,
                client: widget.client,
                title: 'Mark payslip paid',
                action: 'payroll.mark-paid',
                hidden: {'payslipId': str(slip['id'])},
                submitLabel: 'Mark paid',
                fields: [
                  FieldSpec(
                    'paidOn',
                    'Paid on',
                    kind: FieldKind.date,
                    required: true,
                    initial: todayKey(),
                  ),
                ],
              );
              if (ok && mounted) {
                Navigator.of(context).maybePop();
                reload();
              }
            },
            icon: const Icon(Icons.verified_rounded),
            label: const Text('Mark as paid'),
          ),
        ],
      ],
    );
  }
}

class PayslipBreakdown extends StatelessWidget {
  const PayslipBreakdown({required this.slip, super.key});
  final Json slip;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Panel(
        child: Column(
          children: [
            KeyValue('Basic', fmtMoney(slip['basicSalary'])),
            KeyValue('HRA', fmtMoney(slip['hra'])),
            KeyValue(
              'Allowances',
              fmtMoney(
                numOf(slip['transportAllowance']) +
                    numOf(slip['medicalAllowance']) +
                    numOf(slip['otherAllowances']),
              ),
            ),
            KeyValue('Rewards', fmtMoney(slip['rewardAmount'])),
            KeyValue('Gross', fmtMoney(slip['grossSalary'])),
          ],
        ),
      ),
      Panel(
        child: Column(
          children: [
            KeyValue(
              'Leave (${numOf(slip['leaveDays'])}d)',
              fmtMoney(slip['leaveDeduction']),
            ),
            KeyValue(
              'Absent (${numOf(slip['absentDays'])}d)',
              fmtMoney(slip['absentDeduction']),
            ),
            KeyValue(
              'Late (${numOf(slip['lateDays'])}d)',
              fmtMoney(slip['lateDeduction']),
            ),
            KeyValue('Overdue tasks', fmtMoney(slip['overdueTaskDeduction'])),
            KeyValue(
              'TDS + PF',
              fmtMoney(numOf(slip['tds']) + numOf(slip['providentFund'])),
            ),
            KeyValue(
              'Other',
              fmtMoney(
                numOf(slip['otherDeductions']) + numOf(slip['manualDeduction']),
              ),
            ),
            KeyValue('Total deductions', fmtMoney(slip['totalDeductions'])),
          ],
        ),
      ),
      Panel(
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Net salary',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
            Text(
              fmtMoney(slip['netSalary']),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: AppColors.success,
              ),
            ),
          ],
        ),
      ),
      if (str(slip['paidOn']).isNotEmpty)
        KeyValue('Paid on', fmtDate(slip['paidOn'])),
    ],
  );
}

// ═════════════════════════════════════════════════════════════
// Expenses (everyone submits, leadership reviews)
// ═════════════════════════════════════════════════════════════

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String _filter = 'ALL';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('expenses', forceRefresh: force),
    builder: (context, data, reload) {
      final expenses = listOf(data['expenses']);
      final canReview = boolOf(data['canReview']);
      final visible = _filter == 'ALL'
          ? expenses
          : expenses.where((e) => str(e['status']) == _filter).toList();
      return PageList(
        children: [
          StatGrid(cards: listOf(data['summaryCards'])),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: () async {
                final ok = await showActionForm(
                  context,
                  client: widget.client,
                  title: 'Claim an expense',
                  action: 'expense.submit',
                  submitLabel: 'Submit claim',
                  fields: [
                    const FieldSpec('title', 'Title', required: true),
                    FieldSpec(
                      'category',
                      'Category',
                      kind: FieldKind.select,
                      options: enumOptions(_expenseCategories),
                      required: true,
                    ),
                    const FieldSpec(
                      'amount',
                      'Amount (₹)',
                      kind: FieldKind.number,
                      required: true,
                    ),
                    FieldSpec(
                      'expenseDate',
                      'Date',
                      kind: FieldKind.date,
                      required: true,
                      initial: todayKey(),
                    ),
                    const FieldSpec(
                      'description',
                      'Details',
                      kind: FieldKind.multiline,
                    ),
                    const FieldSpec('receiptUrl', 'Receipt link (optional)'),
                  ],
                );
                if (ok) reload();
              },
              icon: const Icon(Icons.add_card_rounded),
              label: const Text('Claim an expense'),
            ),
          ),
          const SizedBox(height: 12),
          FilterBar(
            options: const ['ALL', 'PENDING', 'APPROVED', 'PAID', 'REJECTED'],
            selected: _filter,
            counts: {
              for (final s in ['PENDING', 'APPROVED', 'PAID', 'REJECTED'])
                s: expenses.where((e) => str(e['status']) == s).length,
            },
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            const EmptyState(
              title: 'No expense claims',
              icon: Icons.receipt_long_rounded,
            ),
          for (final e in visible)
            EntityTile(
              leading: const IconBubble(
                Icons.receipt_rounded,
                color: AppColors.cyan,
              ),
              title: '${str(e['title'])} · ${fmtMoney(e['amount'])}',
              subtitle: [
                if (canReview) str(e['employeeName']),
                labelize(e['category']),
                fmtDate(e['expenseDate']),
              ].where((s) => s.isNotEmpty).join(' · '),
              meta: str(e['reviewNote']).isNotEmpty
                  ? 'Note: ${str(e['reviewNote'])}'
                  : str(e['description']),
              status: str(e['status']),
              footer: !canReview
                  ? null
                  : str(e['status']) == 'PENDING'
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
                              'expense.review',
                              {
                                'expenseId': str(e['id']),
                                'action': 'APPROVED',
                                'reviewNote': '',
                              },
                            ))
                              reload();
                          },
                        ),
                        SmallButton(
                          label: 'Reject',
                          icon: Icons.close_rounded,
                          color: AppColors.danger,
                          onPressed: () async {
                            final ok = await showActionForm(
                              context,
                              client: widget.client,
                              title: 'Reject expense',
                              action: 'expense.review',
                              hidden: {
                                'expenseId': str(e['id']),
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
                            if (ok) reload();
                          },
                        ),
                      ],
                    )
                  : str(e['status']) == 'APPROVED'
                  ? ActionRow(
                      children: [
                        SmallButton(
                          label: 'Mark paid',
                          icon: Icons.payments_rounded,
                          onPressed: () async {
                            if (await runCrmAction(
                              context,
                              widget.client,
                              'expense.mark-paid',
                              {'expenseId': str(e['id']), 'paidOn': todayKey()},
                            ))
                              reload();
                          },
                        ),
                      ],
                    )
                  : null,
            ),
        ],
      );
    },
  );
}

// ═════════════════════════════════════════════════════════════
// Earn more (reward claims)
// ═════════════════════════════════════════════════════════════

class EarnMoreScreen extends StatelessWidget {
  const EarnMoreScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => client.getModule('earn-more', forceRefresh: force),
    builder: (context, data, reload) {
      final claims = listOf(data['claims']);
      final canReview = boolOf(data['canReview']);
      return PageList(
        children: [
          HeroHeader(
            eyebrow: 'Earn more',
            title: canReview
                ? 'Reward claims'
                : 'Earn rewards on top of salary',
            subtitle: canReview
                ? '${numOf(data['pendingCount'])} pending · ${fmtMoney(data['approvedThisMonth'])} approved this month'
                : 'Get paid for client feedback, candidate referrals and public reviews. Approved rewards are added to your payslip.',
            bottom: canReview
                ? null
                : FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primary,
                    ),
                    onPressed: () async {
                      final ok = await showActionForm(
                        context,
                        client: client,
                        title: 'Submit a reward claim',
                        action: 'reward.submit',
                        submitLabel: 'Submit claim',
                        fields: const [
                          FieldSpec(
                            'type',
                            'Type',
                            kind: FieldKind.select,
                            options: _rewardTypes,
                            required: true,
                          ),
                          FieldSpec('title', 'Title', required: true),
                          FieldSpec(
                            'details',
                            'Details',
                            kind: FieldKind.multiline,
                            required: true,
                          ),
                          FieldSpec(
                            'proof',
                            'Attach proof (screenshot or PDF)',
                            kind: FieldKind.file,
                            required: true,
                          ),
                        ],
                      );
                      if (ok) reload();
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('New claim'),
                  ),
          ),
          SectionTitle(
            canReview ? 'All claims' : 'My claims',
            count: claims.length,
          ),
          if (claims.isEmpty)
            const EmptyState(
              title: 'No claims yet',
              icon: Icons.emoji_events_rounded,
            ),
          for (final c in claims)
            EntityTile(
              leading: const IconBubble(
                Icons.emoji_events_rounded,
                color: AppColors.warning,
              ),
              title: '${str(c['title'])} · ${fmtMoney(c['amount'])}',
              subtitle: [
                if (canReview) str(c['employeeName']),
                labelize(c['type']),
              ].where((s) => s.isNotEmpty).join(' · '),
              meta: str(c['reviewNote']).isNotEmpty
                  ? 'Note: ${str(c['reviewNote'])}'
                  : str(c['details']),
              status: str(c['status']),
              footer: canReview && str(c['status']) == 'PENDING'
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
                              'reward.review',
                              {
                                'claimId': str(c['id']),
                                'action': 'APPROVED',
                                'reviewNote': '',
                              },
                            ))
                              reload();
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
                              title: 'Reject claim',
                              action: 'reward.review',
                              hidden: {
                                'claimId': str(c['id']),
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
                            if (ok) reload();
                          },
                        ),
                      ],
                    )
                  : null,
            ),
        ],
      );
    },
  );
}

// ═════════════════════════════════════════════════════════════
// Payments & P&L (Super Admin)
// ═════════════════════════════════════════════════════════════

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  String _filter = 'ALL';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('payments', forceRefresh: force),
    builder: (context, data, reload) {
      final payments = mapOf(data['payments']);
      final rows = listOf(payments['payments']);
      final projects = listOf(payments['projectSuggestions']);
      final finance = listOf(mapOf(data['finance'])['entries']);
      final ceo = mapOf(data['ceo']);
      final monthly = listOf(ceo['monthly']);
      final overdue = listOf(ceo['overdue']);
      final topClients = listOf(ceo['topClients']);
      final revenueByClient = listOf(ceo['revenueByClient']);
      final expenseSplit = listOf(ceo['expenseSplit']);
      final ledger = listOf(ceo['rows']);
      final visible = _filter == 'ALL'
          ? rows
          : rows.where((p) => str(p['status']) == _filter).toList();
      final thisMonth = numOf(ceo['receivedThisMonth']);
      final lastMonth = numOf(ceo['receivedLastMonth']);
      final maxMonthly = monthly.fold<num>(
        0,
        (m, e) => numOf(e['received']) > m ? numOf(e['received']) : m,
      );
      const monthNames = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      String monthLabel(String key) {
        final parts = key.split('-');
        final m = parts.length == 2 ? int.tryParse(parts[1]) ?? 0 : 0;
        return m >= 1 && m <= 12 ? '${monthNames[m - 1]} ${parts[0]}' : key;
      }

      return PageList(
        children: [
          StatGrid(
            cards: [
              {
                'label': 'Monthly revenue',
                'value': fmtMoney(ceo['monthlyRevenue']),
                'detail':
                    'Recurring ${fmtMoney(ceo['recurring'])} · One-time ${fmtMoney(ceo['temporary'])}',
              },
              {
                'label': 'Monthly expenses',
                'value': fmtMoney(ceo['totalExpenses']),
                'detail': 'Salaries, tools and overheads',
              },
              {
                'label': 'Net profit / month',
                'value': fmtMoney(ceo['net']),
                'detail': '${numOf(ceo['margin'])}% margin',
              },
              {
                'label': 'Received this month',
                'value': fmtMoney(thisMonth),
                'detail': 'Last month ${fmtMoney(lastMonth)}',
              },
              {
                'label': 'To collect',
                'value': fmtMoney(ceo['toCollect']),
                'detail': '${numOf(ceo['pendingCount'])} pending invoices',
              },
              {
                'label': 'Active clients',
                'value':
                    '${numOf(ceo['activeClients'] ?? data['activeClients'])}',
                'detail': 'Active or recent accounts',
              },
            ],
          ),
          if (overdue.isNotEmpty) ...[
            SectionTitle('Overdue payments', count: overdue.length),
            for (final o in overdue.take(10))
              EntityTile(
                leading: IconBubble(
                  Icons.warning_amber_rounded,
                  color: AppColors.danger,
                  size: 36,
                ),
                title:
                    '${str(o['client'])} · ${boolOf(o['estimate']) ? '≈ ' : ''}${fmtMoney(o['amountInr'])}',
                subtitle: 'Was due ${fmtDate(o['date'])}',
                status: 'OVERDUE',
              ),
          ],
          if (monthly.isNotEmpty) ...[
            const SectionTitle('Money received by month'),
            Panel(
              child: Column(
                children: [
                  for (final m in monthly)
                    ProgressRow(
                      label: monthLabel(str(m['key'])),
                      value: numOf(m['received']),
                      max: maxMonthly,
                      color: AppColors.success,
                      trailing: fmtMoney(m['received']),
                    ),
                ],
              ),
            ),
          ],
          if (topClients.isNotEmpty) ...[
            const SectionTitle('Top clients (last 6 months)'),
            Panel(
              child: Column(
                children: [
                  for (final c in topClients)
                    KeyValue(str(c['name']), fmtMoney(c['value'])),
                ],
              ),
            ),
          ],
          if (revenueByClient.isNotEmpty) ...[
            SectionTitle(
              'Monthly revenue by client',
              count: revenueByClient.length,
            ),
            Panel(
              child: Column(
                children: [
                  for (final c in revenueByClient)
                    KeyValue(
                      '${str(c['name'])} · ${str(c['category'])}',
                      fmtMoney(c['value']),
                    ),
                ],
              ),
            ),
          ],
          if (expenseSplit.isNotEmpty) ...[
            const SectionTitle('Where the money goes'),
            Panel(
              child: Column(
                children: [
                  for (final e in expenseSplit)
                    ProgressRow(
                      label: str(e['name']),
                      value: numOf(e['value']),
                      max: numOf(ceo['totalExpenses']),
                      color: AppColors.danger,
                      trailing: fmtMoney(e['value']),
                    ),
                ],
              ),
            ),
          ],
          if (ledger.isNotEmpty) ...[
            SectionTitle('All client payments', count: ledger.length),
            for (final r in ledger.take(60))
              EntityTile(
                leading: IconBubble(
                  str(r['kind']) == 'RECEIVED'
                      ? Icons.south_west_rounded
                      : Icons.schedule_rounded,
                  color: str(r['kind']) == 'RECEIVED'
                      ? AppColors.success
                      : (boolOf(r['overdue'])
                            ? AppColors.danger
                            : AppColors.warning),
                  size: 36,
                ),
                title:
                    '${str(r['client'])} · ${boolOf(r['estimate']) ? '≈ ' : ''}${fmtMoney(r['amountInr'])}',
                subtitle: [
                  str(r['project']),
                  str(r['ref']),
                  str(r['source']),
                ].where((e) => e.isNotEmpty && e != '—').join(' · '),
                meta:
                    '${str(r['kind']) == 'RECEIVED' ? 'Received' : 'Due'} ${fmtDate(r['date'])}',
                status: boolOf(r['overdue']) ? 'OVERDUE' : str(r['kind']),
              ),
          ],
          SectionTitle('Manual invoices', count: rows.length),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: () async {
                final ok = await showActionForm(
                  context,
                  client: widget.client,
                  title: 'Record a client payment',
                  action: 'payment.create',
                  fields: [
                    FieldSpec(
                      'projectId',
                      'Project',
                      kind: FieldKind.select,
                      required: true,
                      options: [
                        for (final p in projects)
                          (
                            str(p['id']),
                            '${str(p['projectName'])} · ${str(p['clientName'])}',
                          ),
                      ],
                    ),
                    const FieldSpec(
                      'clientName',
                      'Client name',
                      required: true,
                    ),
                    const FieldSpec('invoiceNumber', 'Invoice number'),
                    const FieldSpec(
                      'amount',
                      'Invoice amount (₹)',
                      kind: FieldKind.number,
                      required: true,
                    ),
                    const FieldSpec(
                      'receivedAmount',
                      'Received so far (₹)',
                      kind: FieldKind.number,
                      initial: '0',
                    ),
                    FieldSpec(
                      'dueDate',
                      'Due date',
                      kind: FieldKind.date,
                      initial: todayKey(),
                    ),
                    FieldSpec(
                      'status',
                      'Status',
                      kind: FieldKind.select,
                      options: enumOptions([
                        'PENDING',
                        'PARTIAL',
                        'PAID',
                        'OVERDUE',
                      ]),
                      initial: 'PENDING',
                    ),
                    const FieldSpec('note', 'Note'),
                  ],
                );
                if (ok) reload();
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Record payment'),
            ),
          ),
          const SizedBox(height: 12),
          FilterBar(
            options: const ['ALL', 'PENDING', 'PARTIAL', 'OVERDUE', 'PAID'],
            selected: _filter,
            counts: {
              for (final s in ['PENDING', 'PARTIAL', 'OVERDUE', 'PAID'])
                s: rows.where((p) => str(p['status']) == s).length,
            },
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            const EmptyState(
              title: 'No payments',
              icon: Icons.account_balance_rounded,
            ),
          for (final p in visible)
            EntityTile(
              leading: Avatar(str(p['clientName'])),
              title: '${str(p['clientName'])} · ${fmtMoney(p['totalAmount'])}',
              subtitle:
                  '${str(p['projectName'])}${str(p['invoiceNumber']).isEmpty ? '' : ' · ${str(p['invoiceNumber'])}'}',
              meta:
                  'Received ${fmtMoney(p['receivedAmount'])} · Balance ${fmtMoney(p['balanceDue'])} · Due ${fmtDate(p['dueDate'])}',
              status: str(p['status']),
              footer: str(p['status']) == 'PAID'
                  ? null
                  : ActionRow(
                      children: [
                        SmallButton(
                          label: 'Add installment',
                          icon: Icons.add_card_rounded,
                          onPressed: () async {
                            final ok = await showActionForm(
                              context,
                              client: widget.client,
                              title: 'Add installment',
                              action: 'payment.add-installment',
                              hidden: {'paymentId': str(p['id'])},
                              fields: [
                                const FieldSpec(
                                  'txAmount',
                                  'Amount received (₹)',
                                  kind: FieldKind.number,
                                  required: true,
                                ),
                                FieldSpec(
                                  'txDate',
                                  'Date',
                                  kind: FieldKind.date,
                                  required: true,
                                  initial: todayKey(),
                                ),
                                const FieldSpec('note', 'Note'),
                              ],
                            );
                            if (ok) reload();
                          },
                        ),
                        SmallButton(
                          label: 'Mark received',
                          icon: Icons.verified_rounded,
                          color: AppColors.success,
                          onPressed: () async {
                            if (await runCrmAction(
                              context,
                              widget.client,
                              'payment.mark-received',
                              {
                                'paymentId': str(p['id']),
                                'receivedAmount': numOf(p['totalAmount']),
                              },
                              confirmTitle: 'Mark fully received?',
                              confirmMessage:
                                  '${fmtMoney(p['totalAmount'])} from ${p['clientName']}.',
                            )) {
                              reload();
                            }
                          },
                        ),
                      ],
                    ),
            ),
          if (finance.isNotEmpty) ...[
            SectionTitle('Monthly P&L lines', count: finance.length),
            for (final f in finance.take(40))
              EntityTile(
                leading: IconBubble(
                  str(f['kind']) == 'EXPENSE'
                      ? Icons.south_west_rounded
                      : Icons.north_east_rounded,
                  color: str(f['kind']) == 'EXPENSE'
                      ? AppColors.danger
                      : AppColors.success,
                  size: 36,
                ),
                title: '${str(f['name'])} · ${fmtMoney(f['amountInr'])}',
                subtitle: '${labelize(f['kind'])} · ${labelize(f['category'])}',
                meta: str(f['notes']),
                status: boolOf(f['active']) ? null : 'INACTIVE',
              ),
          ],
        ],
      );
    },
  );
}

// ═════════════════════════════════════════════════════════════
// Clients (Super Admin)
// ═════════════════════════════════════════════════════════════

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  String _filter = 'ALL';
  String _query = '';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('clients', forceRefresh: force),
    builder: (context, data, reload) {
      final accounts = listOf(data['accounts']);
      final q = _query.toLowerCase();
      final visible = accounts
          .where(
            (a) =>
                (_filter == 'ALL' || str(a['status']) == _filter) &&
                (q.isEmpty || str(a['companyName']).toLowerCase().contains(q)),
          )
          .toList();
      final mrr = accounts
          .where((a) => str(a['status']) == 'ACTIVE')
          .fold<num>(0, (s, a) => s + numOf(a['monthlyValueInr']));
      return PageList(
        children: [
          StatGrid(
            cards: [
              {
                'label': 'Client accounts',
                'value': '${accounts.length}',
                'detail': '',
              },
              {
                'label': 'Active',
                'value':
                    '${accounts.where((a) => str(a['status']) == 'ACTIVE').length}',
                'detail': '',
              },
              {
                'label': 'Monthly value',
                'value': fmtMoney(mrr),
                'detail': 'Active accounts',
              },
              {
                'label': 'Prospects',
                'value':
                    '${accounts.where((a) => str(a['status']) == 'PROSPECT').length}',
                'detail': '',
              },
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SearchInput(
                  hint: 'Search clients',
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: () async {
                    if (await _accountForm(null)) reload();
                  },
                  icon: const Icon(Icons.add_business_rounded),
                  label: const Text('Add'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilterBar(
            options: const [
              'ALL',
              'ACTIVE',
              'RECENT',
              'PROSPECT',
              'COMPLETED',
              'INACTIVE',
            ],
            selected: _filter,
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            const EmptyState(title: 'No clients', icon: Icons.business_rounded),
          for (final a in visible)
            EntityTile(
              leading: Avatar(str(a['companyName'])),
              title: str(a['companyName']),
              subtitle: [for (final c in listOf(a['contacts'])) str(c['name'])]
                  .where((s) => s.isNotEmpty)
                  .join(', '),
              meta: [
                if (numOf(a['monthlyValueInr']) > 0)
                  '${fmtMoney(a['monthlyValueInr'])}/month',
                if (str(a['lastActivity']).isNotEmpty)
                  'Last activity ${fmtDate(a['lastActivity'])}',
              ].join(' · '),
              status: str(a['status']),
              onTap: () => showDetailSheet(
                context,
                title: str(a['companyName']),
                subtitle: labelize(a['status']),
                children: [
                  KeyValue('Source', str(a['source'])),
                  KeyValue('Referral', str(a['referral'])),
                  KeyValue('Monthly value', fmtMoney(a['monthlyValueInr'])),
                  KeyValue('Notes', str(a['notes'])),
                  const SectionTitle('Contacts'),
                  for (final c in listOf(a['contacts']))
                    EntityTile(
                      leading: Avatar(str(c['name']), size: 34),
                      title: str(c['name']),
                      subtitle: [
                        str(c['role']),
                        str(c['phone']),
                        str(c['email']),
                      ].where((s) => s.isNotEmpty).join(' · '),
                    ),
                  const SectionTitle('Engagements'),
                  for (final e in listOf(a['engagements']))
                    EntityTile(
                      title: str(e['project']),
                      subtitle: str(e['whatsappGroup']),
                      status: str(e['status']),
                    ),
                  const SizedBox(height: 10),
                  ActionRow(
                    children: [
                      SmallButton(
                        label: 'Edit',
                        icon: Icons.edit_rounded,
                        onPressed: () async {
                          if (await _accountForm(a) && context.mounted) {
                            Navigator.of(context).maybePop();
                            reload();
                          }
                        },
                      ),
                      SmallButton(
                        label: 'Delete',
                        icon: Icons.delete_outline_rounded,
                        color: AppColors.danger,
                        onPressed: () async {
                          if (await runCrmAction(
                                context,
                                widget.client,
                                'client-account.delete',
                                {'accountId': str(a['id'])},
                                confirmTitle: 'Delete ${a['companyName']}?',
                                destructive: true,
                              ) &&
                              context.mounted) {
                            Navigator.of(context).maybePop();
                            reload();
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Future<bool> _accountForm(Json? a) => showActionForm(
    context,
    client: widget.client,
    title: a == null ? 'Add client account' : 'Edit ${a['companyName']}',
    action: 'client-account.save',
    hidden: {
      if (a != null) 'accountId': str(a['id']),
      if (a != null)
        'contacts': [
          for (final c in listOf(a['contacts']))
            [
              str(c['name']),
              str(c['phone']),
              str(c['email']),
              str(c['role']),
            ].join(' | '),
        ].join('\n'),
      if (a != null)
        'engagements': [
          for (final e in listOf(a['engagements']))
            [
              str(e['project']),
              str(e['status']),
              str(e['lastActivity']),
              str(e['whatsappGroup']),
            ].join(' | '),
        ].join('\n'),
    },
    fields: [
      FieldSpec(
        'companyName',
        'Company',
        required: true,
        initial: a?['companyName'],
      ),
      FieldSpec(
        'status',
        'Status',
        kind: FieldKind.select,
        required: true,
        initial: a?['status'] ?? 'PROSPECT',
        options: enumOptions([
          'ACTIVE',
          'RECENT',
          'PROSPECT',
          'COMPLETED',
          'INACTIVE',
        ]),
      ),
      FieldSpec(
        'monthlyValueInr',
        'Monthly value (₹)',
        kind: FieldKind.number,
        initial: a == null ? null : numOf(a['monthlyValueInr']),
      ),
      FieldSpec(
        'lastActivity',
        'Last activity',
        kind: FieldKind.date,
        initial: a?['lastActivity'],
      ),
      FieldSpec('source', 'Source', initial: a?['source']),
      FieldSpec('referral', 'Referral', initial: a?['referral']),
      FieldSpec(
        'notes',
        'Notes',
        kind: FieldKind.multiline,
        initial: a?['notes'],
      ),
    ],
  );
}
