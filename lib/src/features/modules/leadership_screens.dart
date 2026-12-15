import 'package:flutter/material.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_skeleton.dart';
import '../../widgets/ui/kit.dart';
import 'voice_task.dart';

// ═════════════════════════════════════════════════════════════
// Leadership dashboard (Super Admin / Admin)
// ═════════════════════════════════════════════════════════════

class LeadershipDashboardScreen extends StatefulWidget {
  const LeadershipDashboardScreen({
    required this.client,
    required this.onOpen,
    super.key,
  });

  final MindaptixV1ApiClient client;

  /// Opens another module by its web key (employees, leaves, tasks...).
  final ValueChanged<String> onOpen;

  @override
  State<LeadershipDashboardScreen> createState() =>
      _LeadershipDashboardScreenState();
}

const _voiceKey = '__voice_task';

class _LeadershipDashboardScreenState extends State<LeadershipDashboardScreen> {
  String? _date;

  @override
  Widget build(BuildContext context) {
    final user = widget.client.currentUser;
    final isSuper = user?.role == 'SUPER_ADMIN';
    return ModuleView(
      key: ValueKey(_date),
      skeleton: AppSkeleton.dashboard(),
      load: (force) => widget.client.getModule(
        'overview',
        query: _date == null ? null : {'date': _date!},
        forceRefresh: force,
      ),
      builder: (context, data, reload) {
        final cards = listOf(data['cards']);
        final attendance = listOf(data['attendanceBreakdown']);
        final tasks = listOf(data['taskStatusBreakdown']);
        final projects = listOf(data['projectStatusBreakdown']);
        final performance = listOf(data['performanceRows']);
        final sections = listOf(data['executiveSections']);
        final calendar = listOf(data['calendarItems']);
        final primary = listOf(data['primaryItems']);
        return PageList(
          children: [
            HeroHeader(
              eyebrow: isSuper ? 'Super Admin' : 'Admin',
              title: 'Hello, ${str(user?.fullName, 'there').split(' ').first}',
              subtitle: str(
                data['filterLabel'],
                str(data['description'], 'Company overview for today.'),
              ),
              trailing: IconButton.filledTonal(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.15),
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate:
                        DateTime.tryParse(_date ?? '') ?? DateTime.now(),
                    firstDate: DateTime(2024),
                    lastDate: DateTime.now(),
                  );
                  if (picked == null) return;
                  final key =
                      '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                  setState(() => _date = key == todayKey() ? null : key);
                },
                icon: const Icon(Icons.calendar_month_rounded),
              ),
              bottom: _QuickActions(
                actions: [
                  ('Team', Icons.groups_rounded, 'employees'),
                  ('Leaves', Icons.beach_access_rounded, 'leaves'),
                  ('Tasks', Icons.task_alt_rounded, 'tasks'),
                  ('DSR', Icons.summarize_rounded, 'dsr'),
                  if (isSuper) ('Voice', Icons.mic_rounded, _voiceKey),
                  if (isSuper) ('Payroll', Icons.payments_rounded, 'payroll'),
                  if (!isSuper) ('Reports', Icons.insights_rounded, 'reports'),
                ],
                onOpen: (key) async {
                  if (key != _voiceKey) {
                    widget.onOpen(key);
                  } else if (await showVoiceTaskSheet(context, widget.client)) {
                    reload();
                  }
                },
              ),
            ),
            if (_date != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: InputChip(
                  label: Text('Showing ${fmtDate(_date)}'),
                  onDeleted: () => setState(() => _date = null),
                ),
              ),
            const SectionTitle('Today at a glance'),
            StatGrid(cards: cards),
            if (attendance.isNotEmpty) ...[
              const SectionTitle('Attendance'),
              _BreakdownPanel(slices: attendance),
            ],
            if (tasks.isNotEmpty) ...[
              SectionTitle(
                'Task status',
                action: 'Open',
                onAction: () => widget.onOpen('tasks'),
              ),
              _BreakdownPanel(slices: tasks),
            ],
            if (projects.isNotEmpty) ...[
              SectionTitle(
                'Projects',
                action: 'Open',
                onAction: () => widget.onOpen('projects'),
              ),
              _BreakdownPanel(slices: projects),
            ],
            for (final section in sections) ...[
              SectionTitle(
                str(section['title']),
                count: listOf(section['items']).length,
              ),
              _ExecutiveSection(section: section),
            ],
            if (performance.isNotEmpty) ...[
              SectionTitle(
                'Performance score',
                action: 'Reports',
                onAction: () => widget.onOpen('reports'),
              ),
              Panel(
                child: Column(
                  children: [
                    for (final row in performance.take(8))
                      ProgressRow(
                        label: str(row['employeeName']),
                        value: numOf(row['score']),
                        max: 100,
                        trailing: '${numOf(row['score']).round()}%',
                        color: numOf(row['score']) >= 75
                            ? AppColors.success
                            : numOf(row['score']) >= 50
                            ? AppColors.warning
                            : AppColors.danger,
                      ),
                  ],
                ),
              ),
            ],
            if (primary.isNotEmpty) ...[
              SectionTitle(str(data['primaryListTitle'], 'Recent activity')),
              for (final item in primary.take(6))
                EntityTile(
                  leading: const IconBubble(Icons.bolt_rounded, size: 36),
                  title: str(item['title']),
                  subtitle: str(item['description']),
                  meta: str(item['meta']),
                ),
            ],
            if (calendar.isNotEmpty) ...[
              SectionTitle(str(data['calendarTitle'], 'Upcoming')),
              for (final item in calendar.take(6))
                EntityTile(
                  leading: _DateBadge(date: str(item['date'])),
                  title: str(item['title']),
                  subtitle: str(item['detail']),
                  status: str(item['type']),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.actions, required this.onOpen});
  final List<(String, IconData, String)> actions;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final action in actions)
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onOpen(action.$3),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(action.$2, color: Colors.white, size: 22),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    action.$1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

class _BreakdownPanel extends StatelessWidget {
  const _BreakdownPanel({required this.slices});
  final List<Json> slices;

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<num>(0, (sum, s) => sum + numOf(s['value']));
    return Panel(
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  for (final slice in slices)
                    if (numOf(slice['value']) > 0)
                      Expanded(
                        flex: (numOf(slice['value']) * 100).round(),
                        child: Container(
                          color: parseHexColor(str(slice['color'])),
                        ),
                      ),
                  if (total == 0)
                    Expanded(child: Container(color: AppColors.surfaceMuted)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final slice in slices)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: parseHexColor(str(slice['color'])),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${str(slice['label'])}  ',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    Text(
                      '${numOf(slice['value']).round()}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExecutiveSection extends StatelessWidget {
  const _ExecutiveSection({required this.section});
  final Json section;

  @override
  Widget build(BuildContext context) {
    final metrics = listOf(section['metrics']);
    final items = listOf(section['items']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (str(section['description']).isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              str(section['description']),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        if (metrics.isNotEmpty) ...[
          StatGrid(cards: metrics),
          const SizedBox(height: 10),
        ],
        if (items.isEmpty)
          Panel(
            child: Text(
              str(section['emptyMessage'], 'Nothing here yet.'),
              style: const TextStyle(color: AppColors.textMuted),
            ),
          )
        else
          for (final item in items.take(8))
            EntityTile(
              title: str(item['title']),
              subtitle: str(item['description']),
              meta: str(item['meta']),
            ),
      ],
    );
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.date});
  final String date;

  @override
  Widget build(BuildContext context) {
    final parsed = DateTime.tryParse(date);
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return Container(
      width: 46,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            parsed == null ? '--' : '${parsed.day}',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          Text(
            parsed == null ? '' : months[parsed.month - 1],
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Portfolio, meetings and client pitches: one executive section on its own page.
class ExecutiveSectionScreen extends StatelessWidget {
  const ExecutiveSectionScreen({
    required this.client,
    required this.moduleKey,
    super.key,
  });
  final MindaptixV1ApiClient client;
  final String moduleKey;

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => client.getModule(moduleKey, forceRefresh: force),
    builder: (context, data, reload) {
      final section = mapOf(data['section']);
      final leads = listOf(section['salesLeads']);
      if (section.isEmpty) {
        return const PageList(
          children: [EmptyState(title: 'Nothing to show yet')],
        );
      }
      return PageList(
        children: [
          HeroHeader(
            eyebrow: str(section['badge']),
            title: str(section['title']),
            subtitle: str(section['description']),
          ),
          const SizedBox(height: 6),
          _ExecutiveSection(
            section: {...section, 'description': str(section['note'])},
          ),
          if (leads.isNotEmpty) ...[
            SectionTitle('Leads', count: leads.length),
            for (final lead in leads) LeadTile(lead: lead),
          ],
        ],
      );
    },
  );
}

class LeadTile extends StatelessWidget {
  const LeadTile({required this.lead, super.key});
  final Json lead;

  @override
  Widget build(BuildContext context) => EntityTile(
    leading: Avatar(
      str(lead['companyName'], str(lead['clientName'])),
      size: 40,
    ),
    title: str(lead['companyName'], str(lead['clientName'])),
    subtitle: [
      str(lead['clientName']),
      str(lead['clientPhone']),
    ].where((e) => e.isNotEmpty).join(' · '),
    meta: [
      if (str(lead['salesUserName']).isNotEmpty)
        'Owner: ${str(lead['salesUserName'])}',
      if (numOf(lead['pitchedPrice']) > 0)
        'Pitched ${fmtMoney(lead['pitchedPrice'])}',
      if (str(lead['meetingDate']).isNotEmpty)
        'Meeting ${fmtDate(lead['meetingDate'])}',
    ].join(' · '),
    status: str(lead['status']),
    onTap: () => showDetailSheet(
      context,
      title: str(lead['companyName'], str(lead['clientName'])),
      subtitle: labelize(lead['status']),
      children: [
        KeyValue('Client', str(lead['clientName'])),
        KeyValue('Phone', str(lead['clientPhone'])),
        KeyValue('Email', str(lead['clientEmail'])),
        KeyValue('Source', labelize(lead['source'])),
        KeyValue('Priority', labelize(lead['priority'])),
        KeyValue('Technologies', stringsOf(lead['technologies']).join(', ')),
        KeyValue('Budget', fmtMoney(lead['budget'])),
        KeyValue('Pitched price', fmtMoney(lead['pitchedPrice'])),
        KeyValue(
          'Meeting',
          '${fmtDate(lead['meetingDate'])} ${str(lead['meetingTime'])}',
        ),
        KeyValue('Next follow-up', fmtDate(lead['nextFollowUpDate'])),
        KeyValue('Call status', labelize(lead['callStatus'])),
        KeyValue('Notes', str(lead['notes'])),
      ],
    ),
  );
}
