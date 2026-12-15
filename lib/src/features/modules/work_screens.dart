import 'package:flutter/material.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui/kit.dart';
import 'kryvo_review.dart';
import 'voice_task.dart';

const _priorities = [('LOW', 'Low'), ('MEDIUM', 'Medium'), ('HIGH', 'High')];
const _projectStatuses = [
  ('PLANNING', 'Planning'),
  ('IN_PROGRESS', 'In progress'),
  ('ON_HOLD', 'On hold'),
  ('COMPLETED', 'Completed'),
];

bool _isOpenTask(Json t) =>
    const {'PENDING', 'IN_PROGRESS'}.contains(str(t['status']));

// ═════════════════════════════════════════════════════════════
// Task management (Super Admin / Admin)
// ═════════════════════════════════════════════════════════════

class ManageTasksScreen extends StatefulWidget {
  const ManageTasksScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<ManageTasksScreen> createState() => _ManageTasksScreenState();
}

class _ManageTasksScreenState extends State<ManageTasksScreen> {
  String _filter = 'OPEN';
  String _query = '';
  String _person = '';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('tasks', forceRefresh: force),
    builder: (context, data, reload) {
      final tasks = listOf(data['tasks']);
      final people = listOf(data['employeeOptions']);
      final canAssign = boolOf(data['canAssign']);
      bool match(Json t, String filter) => switch (filter) {
        'OPEN' => _isOpenTask(t),
        'OVERDUE' => _isOpenTask(t) && boolOf(t['isOverdue']),
        'REVIEW' => str(t['status']) == 'COMPLETED',
        'CLOSED' => const {
          'CLOSED',
          'REJECTED',
          'FAILED',
        }.contains(str(t['status'])),
        _ => true,
      };
      const filters = ['OPEN', 'OVERDUE', 'REVIEW', 'CLOSED', 'ALL'];
      final counts = {
        for (final f in filters) f: tasks.where((t) => match(t, f)).length,
      };
      final q = _query.toLowerCase();
      final visible =
          tasks.where((t) {
            if (!match(t, _filter)) return false;
            if (_person.isNotEmpty && str(t['assignedUserId']) != _person)
              return false;
            return q.isEmpty ||
                str(t['title']).toLowerCase().contains(q) ||
                str(t['assignedUserName']).toLowerCase().contains(q);
          }).toList()..sort(
            (a, b) => str(
              a['deadlineAt'],
              str(a['dueDate']),
            ).compareTo(str(b['deadlineAt'], str(b['dueDate']))),
          );
      return PageList(
        children: [
          StatGrid(cards: listOf(data['summaryCards'])),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SearchInput(
                  hint: 'Search task or person',
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              if (widget.client.currentUser?.role == 'SUPER_ADMIN') ...[
                const SizedBox(width: 10),
                SizedBox(
                  height: 48,
                  child: IconButton.filledTonal(
                    tooltip: 'Voice task',
                    onPressed: () async {
                      if (await showVoiceTaskSheet(context, widget.client)) {
                        reload();
                      }
                    },
                    icon: const Icon(Icons.mic_rounded),
                  ),
                ),
              ],
              if (canAssign) ...[
                const SizedBox(width: 10),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () async {
                      if (await assignTaskForm(context, widget.client, people))
                        reload();
                    },
                    icon: const Icon(Icons.add_task_rounded),
                    label: const Text('Assign'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (people.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: _person,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.person_outline_rounded),
                contentPadding: EdgeInsets.symmetric(vertical: 10),
              ),
              items: [
                const DropdownMenuItem(value: '', child: Text('Everyone')),
                for (final p in people)
                  DropdownMenuItem(
                    value: str(p['id']),
                    child: Text(
                      str(p['label']),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _person = v ?? ''),
            ),
          const SizedBox(height: 12),
          FilterBar(
            options: filters,
            selected: _filter,
            counts: counts,
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            const EmptyState(
              title: 'No tasks here',
              icon: Icons.task_alt_rounded,
            ),
          for (final task in visible)
            TaskCard(
              task: task,
              onTap: () =>
                  showTaskDetail(context, widget.client, task, data, reload),
            ),
        ],
      );
    },
  );
}

Future<bool> assignTaskForm(
  BuildContext context,
  MindaptixV1ApiClient client,
  List<Json> people,
) => showActionForm(
  context,
  client: client,
  title: 'Assign a task',
  subtitle: 'The employee gets a notification now and reminders as the deadline gets close.',
  action: 'task.create',
  submitLabel: 'Assign task',
  fields: [
    const FieldSpec('title', 'Title', required: true),
    const FieldSpec(
      'description',
      'What needs to be done',
      kind: FieldKind.multiline,
      required: true,
    ),
    FieldSpec(
      'assignedUserId',
      'Assign to',
      kind: FieldKind.select,
      required: true,
      options: [
        for (final p in people)
          (
            str(p['id']),
            '${str(p['label'])}${str(p['role']).isEmpty ? '' : ' · ${labelize(p['role'])}'}',
          ),
      ],
    ),
    FieldSpec(
      'dueDate',
      'Due date',
      kind: FieldKind.date,
      required: true,
      initial: todayKey(),
    ),
    const FieldSpec(
      'dueTime',
      'Due time',
      kind: FieldKind.time,
      required: true,
      initial: '19:00',
    ),
    const FieldSpec(
      'priority',
      'Priority',
      kind: FieldKind.select,
      options: _priorities,
      initial: 'MEDIUM',
      required: true,
    ),
  ],
);

class TaskCard extends StatelessWidget {
  const TaskCard({required this.task, this.onTap, super.key});
  final Json task;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final overdue = _isOpenTask(task) && boolOf(task['isOverdue']);
    final deadline = str(task['deadlineAt']);
    return EntityTile(
      onTap: onTap,
      leading: Avatar(
        str(task['assignedUserName'], '?'),
        size: 38,
        imageUrl: str(task['assignedUserPhotoUrl']),
      ),
      title: str(task['title']),
      subtitle: str(task['description']),
      meta: [
        str(task['assignedUserName']),
        deadline.isNotEmpty
            ? 'Due ${fmtDate(deadline, withTime: true)}'
            : 'Due ${fmtDate(task['dueDate'])}',
        labelize(task['priority']),
      ].where((e) => e.isNotEmpty).join(' · '),
      status: overdue ? 'OVERDUE' : str(task['status']),
    );
  }
}

Future<void> showTaskDetail(
  BuildContext context,
  MindaptixV1ApiClient client,
  Json task,
  Json data,
  Future<void> Function() reload,
) {
  final status = str(task['status']);
  final canLifecycle = boolOf(data['canManageLifecycle']);
  final comments = listOf(task['comments']);
  final verification = mapOf(task['verification']);
  final proofs = stringsOf(task['proofUrls']);
  Future<void> act(
    String action,
    Map<String, dynamic> fields, {
    String? confirm,
    bool destructive = false,
  }) async {
    final ok = await runCrmAction(
      context,
      client,
      action,
      fields,
      confirmTitle: confirm,
      confirmMessage: confirm == null ? null : 'This cannot be undone easily.',
      destructive: destructive,
    );
    if (ok && context.mounted) {
      Navigator.of(context).maybePop();
      reload();
    }
  }

  return showDetailSheet(
    context,
    title: str(task['title']),
    subtitle:
        '${str(task['assignedUserName'])} · assigned by ${str(task['assignedByName'])}',
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          Pill(status),
          Pill(labelize(task['priority']), status: str(task['priority'])),
          if (_isOpenTask(task) && boolOf(task['isOverdue']))
            const Pill('OVERDUE'),
          for (final label in stringsOf(task['labels']))
            Pill(label, status: 'INFO'),
        ],
      ),
      const SizedBox(height: 12),
      Text(str(task['description']), style: const TextStyle(height: 1.45)),
      const SizedBox(height: 10),
      KeyValue(
        'Deadline',
        str(task['deadlineAt']).isNotEmpty
            ? fmtDate(task['deadlineAt'], withTime: true)
            : fmtDate(task['dueDate']),
      ),
      if (str(task['completionNote']).isNotEmpty)
        KeyValue('Completion note', str(task['completionNote'])),
      if (proofs.isNotEmpty) KeyValue('Proof', proofs.join('\n')),
      if (verification.isNotEmpty) ...[
        const SizedBox(height: 8),
        TaskVerificationPanel(
          verification: verification,
          onRecheck: canLifecycle && status == 'COMPLETED'
              ? () => act('task.reverify', {'taskId': str(task['id'])})
              : null,
        ),
      ],
      const SizedBox(height: 10),
      ActionRow(
        children: [
          if (status == 'COMPLETED') ...[
            if (canLifecycle)
              SmallButton(
                label: 'Accept & close',
                icon: Icons.verified_rounded,
                color: AppColors.success,
                filled: true,
                onPressed: () => act('task.review', {
                  'taskId': str(task['id']),
                  'action': 'ACCEPT',
                }),
              ),
            SmallButton(
              label: 'Send back',
              icon: Icons.undo_rounded,
              color: AppColors.warning,
              onPressed: () => act('task.review', {
                'taskId': str(task['id']),
                'action': 'REJECT',
              }),
            ),
          ],
          if (canLifecycle && status != 'CLOSED')
            SmallButton(
              label: 'Close',
              icon: Icons.lock_rounded,
              onPressed: () => act('task.close', {
                'taskId': str(task['id']),
              }, confirm: 'Close this task?'),
            ),
          if (canLifecycle)
            SmallButton(
              label: 'Delete',
              icon: Icons.delete_outline_rounded,
              color: AppColors.danger,
              onPressed: () => act(
                'task.delete',
                {'taskId': str(task['id'])},
                confirm: 'Delete this task?',
                destructive: true,
              ),
            ),
          SmallButton(
            label: 'Comment',
            icon: Icons.chat_bubble_outline_rounded,
            onPressed: () async {
              final ok = await showActionForm(
                context,
                client: client,
                title: 'Add a comment',
                action: 'task.comment',
                hidden: {'taskId': str(task['id'])},
                submitLabel: 'Post',
                fields: const [
                  FieldSpec(
                    'message',
                    'Comment',
                    kind: FieldKind.multiline,
                    required: true,
                  ),
                ],
              );
              if (ok && context.mounted) {
                Navigator.of(context).maybePop();
                reload();
              }
            },
          ),
        ],
      ),
      SectionTitle('Comments', count: comments.length),
      if (comments.isEmpty)
        const Text(
          'No comments yet.',
          style: TextStyle(color: AppColors.textMuted),
        ),
      for (final c in comments)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Avatar(str(c['userName']), size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${str(c['userName'])} · ${fmtDate(c['createdAt'], withTime: true)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(str(c['message'])),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

// ═════════════════════════════════════════════════════════════
// Projects (leadership manage view)
// ═════════════════════════════════════════════════════════════

class ManageProjectsScreen extends StatefulWidget {
  const ManageProjectsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<ManageProjectsScreen> createState() => _ManageProjectsScreenState();
}

class _ManageProjectsScreenState extends State<ManageProjectsScreen> {
  String _filter = 'ALL';
  String _query = '';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('projects', forceRefresh: force),
    builder: (context, data, reload) {
      final active = listOf(data['projects']);
      final archived = listOf(data['archivedProjects']);
      final people = listOf(data['employeeOptions']);
      final isSuper = widget.client.currentUser?.role == 'SUPER_ADMIN';
      final source = _filter == 'ARCHIVED' ? archived : active;
      final q = _query.toLowerCase();
      final visible = source.where((p) {
        final statusOk =
            _filter == 'ALL' ||
            _filter == 'ARCHIVED' ||
            str(p['status']) == _filter;
        return statusOk &&
            (q.isEmpty ||
                str(p['name']).toLowerCase().contains(q) ||
                str(p['clientName']).toLowerCase().contains(q));
      }).toList();
      return PageList(
        children: [
          StatGrid(cards: listOf(data['summaryCards'])),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SearchInput(
                  hint: 'Search project or client',
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              if (isSuper) ...[
                const SizedBox(width: 10),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () async {
                      if (await _projectForm(context, null)) reload();
                    },
                    icon: const Icon(Icons.create_new_folder_rounded),
                    label: const Text('New'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          FilterBar(
            options: const [
              'ALL',
              'PLANNING',
              'IN_PROGRESS',
              'ON_HOLD',
              'COMPLETED',
              'ARCHIVED',
            ],
            selected: _filter,
            counts: {'ALL': active.length, 'ARCHIVED': archived.length},
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            const EmptyState(
              title: 'No projects',
              icon: Icons.folder_off_rounded,
            ),
          for (final p in visible)
            EntityTile(
              leading: const IconBubble(
                Icons.folder_rounded,
                color: AppColors.info,
              ),
              title: str(p['name']),
              subtitle: str(p['summary']),
              meta: [
                if (str(p['clientName']).isNotEmpty) str(p['clientName']),
                if (str(p['dueDate']).isNotEmpty)
                  'Due ${fmtDate(p['dueDate'])}',
                '${stringsOf(p['assignedUserNames']).length} member(s)',
              ].join(' · '),
              status: str(p['status']),
              onTap: () => _projectSheet(
                context,
                p,
                people,
                archived.contains(p),
                reload,
              ),
            ),
        ],
      );
    },
  );

  Future<bool> _projectForm(BuildContext context, Json? p) => showActionForm(
    context,
    client: widget.client,
    title: p == null ? 'New project' : 'Edit project',
    action: p == null ? 'project.create' : 'project.update',
    hidden: p == null ? {} : {'projectId': str(p['id'])},
    fields: [
      FieldSpec('name', 'Project name', required: true, initial: p?['name']),
      FieldSpec(
        'summary',
        'Summary',
        kind: FieldKind.multiline,
        initial: p?['summary'],
      ),
      FieldSpec(
        'techStackCsv',
        'Tech stack (comma separated)',
        required: true,
        initial: stringsOf(p?['techStack']).join(', '),
      ),
      FieldSpec(
        'status',
        'Status',
        kind: FieldKind.select,
        options: _projectStatuses,
        initial: p?['status'] ?? 'PLANNING',
        required: true,
      ),
      FieldSpec(
        'priority',
        'Priority',
        kind: FieldKind.select,
        options: _priorities,
        initial: p?['priority'] ?? 'MEDIUM',
        required: true,
      ),
      FieldSpec(
        'dueDate',
        'Due date',
        kind: FieldKind.date,
        initial: p?['dueDate'],
      ),
      FieldSpec('clientName', 'Client', initial: p?['clientName']),
      FieldSpec(
        'clientBudget',
        'Client budget (₹)',
        kind: FieldKind.number,
        initial: p == null ? null : numOf(p['clientBudget']),
      ),
    ],
  );

  void _projectSheet(
    BuildContext context,
    Json p,
    List<Json> people,
    bool archived,
    Future<void> Function() reload,
  ) {
    final isSuper = widget.client.currentUser?.role == 'SUPER_ADMIN';
    Future<void> act(
      String action,
      Map<String, dynamic> fields, {
      String? confirm,
      bool destructive = false,
    }) async {
      final ok = await runCrmAction(
        context,
        widget.client,
        action,
        fields,
        confirmTitle: confirm,
        confirmMessage: confirm == null ? null : 'Please confirm.',
        destructive: destructive,
      );
      if (ok && context.mounted) {
        Navigator.of(context).maybePop();
        reload();
      }
    }

    showDetailSheet(
      context,
      title: str(p['name']),
      subtitle: str(p['clientName']),
      children: [
        Wrap(
          spacing: 6,
          children: [
            Pill(str(p['status'])),
            Pill(labelize(p['priority']), status: str(p['priority'])),
          ],
        ),
        const SizedBox(height: 12),
        Text(str(p['summary']), style: const TextStyle(height: 1.45)),
        const SizedBox(height: 8),
        KeyValue('Due', fmtDate(p['dueDate'])),
        KeyValue('Tech stack', stringsOf(p['techStack']).join(', ')),
        KeyValue('Team', stringsOf(p['assignedUserNames']).join(', ')),
        if (isSuper) KeyValue('Budget', fmtMoney(p['clientBudget'])),
        KeyValue('Repositories', stringsOf(p['repositoryUrls']).join('\n')),
        const SizedBox(height: 12),
        ActionRow(
          children: [
            SmallButton(
              label: 'Full details',
              icon: Icons.open_in_new_rounded,
              filled: true,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ProjectDetailScreen(
                    client: widget.client,
                    projectId: str(p['id']),
                    name: str(p['name']),
                  ),
                ),
              ),
            ),
            if (isSuper && !archived) ...[
              SmallButton(
                label: 'Edit',
                icon: Icons.edit_rounded,
                onPressed: () async {
                  if (await _projectForm(context, p) && context.mounted) {
                    Navigator.of(context).maybePop();
                    reload();
                  }
                },
              ),
              SmallButton(
                label: 'Add member',
                icon: Icons.person_add_rounded,
                onPressed: () async {
                  final ok = await showActionForm(
                    context,
                    client: widget.client,
                    title: 'Add team member',
                    action: 'project.assign',
                    hidden: {'projectId': str(p['id'])},
                    fields: [
                      FieldSpec(
                        'userId',
                        'Employee',
                        kind: FieldKind.select,
                        required: true,
                        options: [
                          for (final e in people)
                            (str(e['id']), str(e['label'])),
                        ],
                      ),
                    ],
                  );
                  if (ok && context.mounted) {
                    Navigator.of(context).maybePop();
                    reload();
                  }
                },
              ),
              SmallButton(
                label: 'Add repo',
                icon: Icons.code_rounded,
                onPressed: () async {
                  final ok = await showActionForm(
                    context,
                    client: widget.client,
                    title: 'Link a GitHub repository',
                    action: 'project.add-repository',
                    hidden: {'projectId': str(p['id'])},
                    fields: const [
                      FieldSpec(
                        'repositoryUrl',
                        'Repository URL',
                        required: true,
                        hint: 'https://github.com/org/repo',
                      ),
                    ],
                  );
                  if (ok && context.mounted) {
                    Navigator.of(context).maybePop();
                    reload();
                  }
                },
              ),
            ],
            if (boolOf(p['canArchive']) || isSuper)
              archived
                  ? SmallButton(
                      label: 'Restore',
                      icon: Icons.unarchive_rounded,
                      onPressed: () =>
                          act('project.restore', {'projectId': str(p['id'])}),
                    )
                  : SmallButton(
                      label: 'Archive',
                      icon: Icons.archive_rounded,
                      color: AppColors.warning,
                      onPressed: () => act('project.archive', {
                        'projectId': str(p['id']),
                      }, confirm: 'Archive this project?'),
                    ),
            if (isSuper)
              SmallButton(
                label: 'Delete',
                icon: Icons.delete_outline_rounded,
                color: AppColors.danger,
                onPressed: () => act(
                  'project.delete',
                  {'projectId': str(p['id'])},
                  confirm: 'Delete ${p['name']}?',
                  destructive: true,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class ProjectDetailScreen extends StatelessWidget {
  const ProjectDetailScreen({
    required this.client,
    required this.projectId,
    required this.name,
    super.key,
  });
  final MindaptixV1ApiClient client;
  final String projectId;
  final String name;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(name)),
    body: ModuleView(
      load: (force) => client.getDetail('project', projectId),
      builder: (context, data, reload) {
        final team = listOf(data['assignedEmployees']);
        final payments = listOf(data['payments']);
        return PageList(
          children: [
            HeroHeader(
              eyebrow: labelize(data['status']),
              title: str(data['name']),
              subtitle: str(data['summary'], 'No summary yet.'),
            ),
            const SectionTitle('Overview'),
            Panel(
              child: Column(
                children: [
                  KeyValue('Client', str(data['clientName'])),
                  KeyValue('Priority', labelize(data['priority'])),
                  KeyValue('Due', fmtDate(data['dueDate'])),
                  KeyValue(
                    'Tech stack',
                    stringsOf(data['techStack']).join(', '),
                  ),
                  KeyValue('Created by', str(data['createdByName'])),
                  KeyValue('DSR updates', '${numOf(data['dsrTotalCount'])}'),
                ],
              ),
            ),
            if (payments.isNotEmpty || numOf(data['totalPayment']) > 0) ...[
              const SectionTitle('Payments'),
              StatGrid(
                cards: [
                  {
                    'label': 'Invoiced',
                    'value': fmtMoney(data['totalPayment']),
                    'detail': '',
                  },
                  {
                    'label': 'Received',
                    'value': fmtMoney(data['totalReceived']),
                    'detail': '',
                  },
                  {
                    'label': 'Balance',
                    'value': fmtMoney(data['totalBalance']),
                    'detail': '',
                  },
                ],
              ),
              const SizedBox(height: 10),
              for (final pay in payments)
                EntityTile(
                  title:
                      '${str(pay['invoiceNumber'], 'Invoice')} · ${fmtMoney(pay['totalAmount'])}',
                  subtitle:
                      'Received ${fmtMoney(pay['receivedAmount'])} · Balance ${fmtMoney(pay['balanceDue'])}',
                  meta: 'Due ${fmtDate(pay['dueDate'])}',
                  status: str(pay['status']),
                ),
            ],
            SectionTitle('Team', count: team.length),
            for (final member in team)
              EntityTile(
                leading: Avatar(str(member['fullName'])),
                title: str(member['fullName']),
                subtitle: str(member['designation'], labelize(member['role'])),
                meta:
                    '${listOf(member['dsrEntries']).length} DSR update(s) on this project',
                status: str(member['todayStatus']),
                onTap: () => showDetailSheet(
                  context,
                  title: str(member['fullName']),
                  subtitle: 'Recent DSR updates',
                  children: [
                    for (final dsr in listOf(member['dsrEntries']))
                      EntityTile(
                        title: str(dsr['summary']),
                        subtitle: str(dsr['accomplishments']),
                        meta: fmtDate(dsr['workDate']),
                      ),
                    if (listOf(member['dsrEntries']).isEmpty)
                      const EmptyState(title: 'No DSR updates yet'),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}

// ═════════════════════════════════════════════════════════════
// DSR review (leadership)
// ═════════════════════════════════════════════════════════════

class DsrReviewScreen extends StatefulWidget {
  const DsrReviewScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<DsrReviewScreen> createState() => _DsrReviewScreenState();
}

class _DsrReviewScreenState extends State<DsrReviewScreen> {
  String _tab = 'Submitted';
  String _query = '';

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('dsr', forceRefresh: force),
    builder: (context, data, reload) {
      final updates = listOf(data['updates']);
      final missing = listOf(data['missingEmployees']);
      final q = _query.toLowerCase();
      final visible = updates
          .where(
            (u) =>
                q.isEmpty ||
                str(u['employeeName']).toLowerCase().contains(q) ||
                str(u['projectName']).toLowerCase().contains(q),
          )
          .toList();
      return PageList(
        children: [
          StatGrid(cards: listOf(data['summaryCards'])),
          if (str(data['reminderMessage']).isNotEmpty) ...[
            const SizedBox(height: 12),
            Panel(
              child: Row(
                children: [
                  const IconBubble(
                    Icons.info_outline_rounded,
                    color: AppColors.info,
                    size: 34,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      str(data['reminderMessage']),
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilterBar(
            options: const ['Submitted', 'Missing today'],
            selected: _tab,
            counts: {
              'Submitted': updates.length,
              'Missing today': missing.length,
            },
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 12),
          if (_tab == 'Submitted') ...[
            SearchInput(
              hint: 'Search employee or project',
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            if (visible.isEmpty)
              const EmptyState(
                title: 'No DSR updates',
                icon: Icons.summarize_rounded,
              ),
            for (final u in visible)
              EntityTile(
                leading: Avatar(str(u['employeeName'])),
                title: '${str(u['employeeName'])} · ${fmtDate(u['workDate'])}',
                subtitle: str(u['summary']),
                meta: str(u['projectName']),
                onTap: () => showDetailSheet(
                  context,
                  title: str(u['summary'], 'Daily status report'),
                  subtitle:
                      '${str(u['employeeName'])} · ${fmtDate(u['workDate'])} · ${str(u['projectName'])}',
                  children: [
                    const SectionTitle('What was done'),
                    Text(
                      str(u['accomplishments'], '—'),
                      style: const TextStyle(height: 1.45),
                    ),
                    const SectionTitle('Blockers'),
                    Text(
                      str(u['blockers'], 'None'),
                      style: const TextStyle(height: 1.45),
                    ),
                    const SectionTitle('Plan for next day'),
                    Text(
                      str(u['nextPlan'], '—'),
                      style: const TextStyle(height: 1.45),
                    ),
                    if (stringsOf(u['githubRepoUrls']).isNotEmpty) ...[
                      const SectionTitle('GitHub'),
                      Text(
                        '${stringsOf(u['githubRepoUrls']).join('\n')}\nBranch: ${str(u['githubBranch'], '—')}',
                      ),
                    ],
                    if (listOf(u['attachments']).isNotEmpty) ...[
                      const SectionTitle('Attachments'),
                      for (final a in listOf(u['attachments']))
                        Text(str(a['name'])),
                    ],
                    const SectionTitle('AI review'),
                    DsrKryvoReview(client: widget.client, dsrId: str(u['id'])),
                  ],
                ),
              ),
          ],
          if (_tab == 'Missing today') ...[
            if (missing.isEmpty)
              const EmptyState(
                title: 'Everyone has submitted',
                icon: Icons.celebration_rounded,
              ),
            for (final m in missing)
              EntityTile(
                leading: Avatar(str(m['employeeName'])),
                title: str(m['employeeName']),
                subtitle: str(m['employeeEmail']),
                status: 'MISSING',
              ),
          ],
        ],
      );
    },
  );
}

// ═════════════════════════════════════════════════════════════
// Reports (leadership)
// ═════════════════════════════════════════════════════════════

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int _month = 0;

  @override
  Widget build(BuildContext context) => ModuleView(
    load: (force) => widget.client.getModule('reports', forceRefresh: force),
    builder: (context, data, reload) {
      final months = listOf(data['reportMonths']);
      final selected = months.isEmpty
          ? data
          : months[_month.clamp(0, months.length - 1)];
      final rows = listOf(selected['monthlyEmployeeRows']);
      final performance = listOf(data['performanceRows']);
      return PageList(
        children: [
          if (months.length > 1)
            FilterBar(
              options: [for (final m in months) str(m['label'])],
              selected: str(selected['label']),
              onChanged: (label) => setState(
                () =>
                    _month = months.indexWhere((m) => str(m['label']) == label),
              ),
            ),
          if (months.length > 1) const SizedBox(height: 12),
          StatGrid(
            cards: listOf(selected['summaryCards']).isEmpty
                ? listOf(data['summaryCards'])
                : listOf(selected['summaryCards']),
          ),
          if (performance.isNotEmpty) ...[
            const SectionTitle('Performance score'),
            Panel(
              child: Column(
                children: [
                  for (final row in performance)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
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
                          Text(
                            'Attendance ${numOf(row['attendanceRate']).round()}% · Tasks ${numOf(row['taskCompletionRate']).round()}% · DSR ${numOf(row['dsrConsistencyRate']).round()}%',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          SectionTitle(
            'Employees · ${str(selected['label'], str(data['monthLabel']))}',
            count: rows.length,
          ),
          for (final r in rows)
            EntityTile(
              leading: Avatar(str(r['employeeName'])),
              title: str(r['employeeName']),
              subtitle:
                  '${numOf(r['attendanceDays'])} days present · ${numOf(r['leaveDays'])} leave day(s)',
              meta:
                  'Tasks ${numOf(r['completedTaskCount'])}/${numOf(r['taskCount'])} done · ${numOf(r['missedDeadlineCount'])} missed deadline(s)',
              status: numOf(r['missedDeadlineCount']) > 0 ? 'Late tasks' : null,
            ),
        ],
      );
    },
  );
}
