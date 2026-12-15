import 'dart:async';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:geolocator/geolocator.dart';

import '../../models/crm_models.dart';
import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_skeleton.dart';
import 'live_employee_screens.dart';

class V1TasksScreen extends StatefulWidget {
  const V1TasksScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;
  @override
  State<V1TasksScreen> createState() => _V1TasksScreenState();
}

class _V1TasksScreenState extends State<V1TasksScreen> {
  List<Map<String, dynamic>> tasks = [];
  String status = '';
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    final result = await widget.client.getTasks(
      status: status.isEmpty ? null : status,
      limit: 50,
    );
    if (!mounted) return;
    setState(() {
      loading = false;
      tasks = result.data ?? [];
      error = result.error;
    });
  }

  Future<void> _create() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final assigned = TextEditingController();
    final labels = TextEditingController();
    DateTime date = DateTime.now().add(const Duration(days: 1));
    String priority = 'MEDIUM';
    final submit = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 22,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Create task',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: description,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 10),
                if (widget.client.currentUser?.role != 'EMPLOYEE') ...[
                  TextField(
                    controller: assigned,
                    decoration: const InputDecoration(
                      labelText: 'Assigned user ID',
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<String>(
                  initialValue: priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: ['LOW', 'MEDIUM', 'HIGH']
                      .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (v) => priority = v ?? 'MEDIUM',
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: labels,
                  decoration: const InputDecoration(
                    labelText: 'Labels (comma separated)',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 730)),
                      initialDate: date,
                    );
                    if (picked != null) setModal(() => date = picked);
                  },
                  icon: const Icon(Icons.event),
                  label: Text(_date(date)),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Create task'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (submit == true) {
      final result = await widget.client.createTask(
        title: title.text.trim(),
        description: description.text.trim(),
        assignedUserId: assigned.text.trim().isEmpty
            ? null
            : assigned.text.trim(),
        dueDate: _date(date),
        priority: priority,
        labels: labels.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
      );
      if (!mounted) return;
      _message(result.error ?? 'Task created.');
      if (result.isSuccess) _load();
    }
    title.dispose();
    description.dispose();
    assigned.dispose();
    labels.dispose();
  }

  Future<void> _status(String id, String value) async {
    final result = await widget.client.updateTaskStatus(id, value);
    if (!mounted) return;
    _message(result.error ?? 'Task updated.');
    if (result.isSuccess) _load();
  }

  Future<void> _comment(String id) async {
    final input = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add task comment'),
        content: TextField(
          controller: input,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(hintText: 'Write an update…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (send == true) {
      final result = await widget.client.addTaskComment(id, input.text.trim());
      if (mounted) _message(result.error ?? 'Comment added.');
    }
    input.dispose();
  }

  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
  );

  void _showTaskDetails(Map<String, dynamic> task) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      task['title']?.toString() ?? 'Task details',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _Badge(task['priority']?.toString() ?? 'MEDIUM'),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Description',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 7),
              SelectableText(
                (task['description']?.toString().trim().isNotEmpty ?? false)
                    ? task['description'].toString()
                    : 'No description provided.',
                style: const TextStyle(fontSize: 15, height: 1.5),
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 12),
              _DetailRow(
                Icons.flag_outlined,
                'Status',
                task['status']?.toString().replaceAll('_', ' ') ?? '—',
              ),
              _DetailRow(
                Icons.event_outlined,
                'Due date',
                '${task['dueDate'] ?? '—'} ${task['dueTime'] ?? ''}'.trim(),
              ),
              if ((task['labels'] as List<dynamic>?)?.isNotEmpty == true)
                _DetailRow(
                  Icons.sell_outlined,
                  'Labels',
                  (task['labels'] as List<dynamic>).join(', '),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.paddingOf(context).bottom + 130,
      ),
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tasks',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
                  ),
                  Text('Live tasks from the CRM v1 API'),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: const Text('Task'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: status,
          decoration: const InputDecoration(labelText: 'Status filter'),
          items: const [
            DropdownMenuItem(value: '', child: Text('All open tasks')),
            DropdownMenuItem(value: 'PENDING', child: Text('Pending')),
            DropdownMenuItem(value: 'IN_PROGRESS', child: Text('In progress')),
          ],
          onChanged: (v) {
            status = v ?? '';
            _load();
          },
        ),
        const SizedBox(height: 12),
        if (loading)
          Column(
            children: List.generate(
              4,
              (index) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppSkeleton.box(
                  width: double.infinity,
                  height: 96,
                  borderRadius: 16,
                ),
              ),
            ),
          )
        else if (error != null)
          _ErrorCard(error!, _load)
        else if (tasks.isEmpty)
          const _EmptyCard('No tasks match this filter.')
        else
          ...tasks.map(
            (task) => Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _showTaskDetails(task),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              task['title']?.toString() ?? '',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          _Badge(task['priority']?.toString() ?? 'MEDIUM'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        task['description']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFF525252)),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Due ${task['dueDate'] ?? '—'} ${task['dueTime'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue:
                                  [
                                    'PENDING',
                                    'IN_PROGRESS',
                                    'COMPLETED',
                                  ].contains(task['status'])
                                  ? task['status'].toString()
                                  : 'PENDING',
                              isDense: true,
                              decoration: const InputDecoration(
                                labelText: 'Status',
                              ),
                              items: ['PENDING', 'IN_PROGRESS', 'COMPLETED']
                                  .map(
                                    (v) => DropdownMenuItem(
                                      value: v,
                                      child: Text(v.replaceAll('_', ' ')),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  _status(task['id'].toString(), v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            onPressed: () => _comment(task['id'].toString()),
                            icon: const Icon(Icons.comment_outlined),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class V1ProjectsScreen extends StatefulWidget {
  const V1ProjectsScreen({required this.client, super.key});

  final MindaptixV1ApiClient client;

  @override
  State<V1ProjectsScreen> createState() => _V1ProjectsScreenState();
}

class _V1ProjectsScreenState extends State<V1ProjectsScreen> {
  List<Map<String, dynamic>> projects = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    final result = await widget.client.getProjects();
    if (!mounted) return;
    setState(() {
      projects = result.data ?? [];
      error = result.error;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Projects',
          style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
        ),
        const Text('Your active projects from the live CRM'),
        const SizedBox(height: 16),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (error != null)
          _ErrorCard(error!, _load)
        else if (projects.isEmpty)
          const _EmptyCard('No active projects assigned.')
        else
          ...projects.map((project) {
            final stack = (project['techStack'] as List<dynamic>? ?? const [])
                .map((item) => item.toString())
                .join(' • ');
            final dueDate = project['dueDate']?.toString().split('T').first;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            project['name']?.toString() ?? '',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        _Badge(project['status']?.toString() ?? 'PLANNING'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(project['summary']?.toString() ?? ''),
                    if (stack.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        stack,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (dueDate != null && dueDate.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Due $dueDate'),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    ),
  );
}

class V1AttendanceScreen extends StatefulWidget {
  const V1AttendanceScreen({
    required this.client,
    this.employees = const [],
    this.onNavigateToRegularize,
    super.key,
  });

  final MindaptixV1ApiClient client;
  final List<EmployeeItem> employees;
  final VoidCallback? onNavigateToRegularize;

  @override
  State<V1AttendanceScreen> createState() => _V1AttendanceScreenState();
}

class _V1AttendanceScreenState extends State<V1AttendanceScreen> {
  String mode = 'OFFICE';
  bool loading = true;
  bool busy = false;
  bool checkedIn = false;
  bool checkedOut = false;
  String? checkInTime;
  String? checkInDate;
  String? checkOutTime;
  String? checkOutDate;
  String? detail;
  String? geoError;
  bool undoVisible = false;
  Timer? _undoTimer;

  late Timer _clockTimer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _loadTodayAttendance();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  Future<void> _loadTodayAttendance() async {
    final result = await widget.client.getTodayAttendance();
    if (!mounted) return;
    setState(() => loading = false);
    final attendance = result.data;
    if (!result.isSuccess) {
      setState(() => geoError = result.error);
      return;
    }
    if (attendance == null) return;

    final checkedInAt = DateTime.tryParse(
      attendance['checkInAt']?.toString() ?? '',
    )?.toLocal();
    final checkedOutAt = DateTime.tryParse(
      attendance['checkOutAt']?.toString() ?? '',
    )?.toLocal();
    setState(() {
      checkedIn = checkedInAt != null;
      checkedOut = attendance['status'] == 'COMPLETED';
      mode = attendance['workMode']?.toString() ?? 'OFFICE';
      checkInTime = checkedInAt == null ? null : _formatTime12(checkedInAt);
      checkInDate = checkedInAt == null ? null : _formatDateShort(checkedInAt);
      checkOutTime = checkedOutAt == null
          ? 'Not marked'
          : _formatTime12(checkedOutAt);
      checkOutDate = checkedOutAt == null
          ? null
          : _formatDateShort(checkedOutAt);
    });
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    _undoTimer?.cancel();
    super.dispose();
  }

  String _formatLiveTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final second = dt.second.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'pm' : 'am';
    return '${hour.toString().padLeft(2, '0')}:$minute:$second $period';
  }

  String _formatDateYMD(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  String _formatDateShort(DateTime dt) {
    const months = [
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
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _formatTime12(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  Future<Position> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Turn on GPS/location services.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission is required.');
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }

  Future<void> _checkIn() async {
    if (checkedIn && !checkedOut) return;
    setState(() {
      busy = true;
      geoError = null;
      detail = null;
    });
    try {
      final p = await _position();
      final result = await widget.client.checkIn(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracy: p.accuracy,
        workMode: mode,
      );
      if (!mounted) return;
      if (result.isSuccess) {
        setState(() {
          checkedIn = true;
          checkedOut = false;
          checkInTime = _formatTime12(_now);
          checkInDate = _formatDateShort(_now);
          checkOutTime = 'Not marked';
          checkOutDate = null;
          detail = 'Check-in recorded successfully.';
        });
      } else {
        setState(() {
          geoError = result.error ?? 'Check-in failed.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => geoError = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _checkOut() async {
    if (!checkedIn || checkedOut) return;
    setState(() {
      busy = true;
      geoError = null;
      detail = null;
    });
    try {
      String reason = '';
      final pending = await widget.client.getCheckoutPendingTasks();
      final tasks = (pending.data?['tasks'] as List<dynamic>?) ?? [];
      if (tasks.isNotEmpty && mounted) {
        var draftReason = '';
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('${tasks.length} incomplete task(s) today'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Please provide a reason before checkout (minimum 10 characters):',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (value) => draftReason = value.trim(),
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      hintText:
                          'Explain why today\'s tasks could not be completed…',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (draftReason.length >= 10) {
                    Navigator.pop(context, true);
                  }
                },
                child: const Text('Confirm Checkout'),
              ),
            ],
          ),
        );
        reason = draftReason;
        if (ok != true) {
          setState(() => busy = false);
          return;
        }
      }

      final p = await _position();
      final result = await widget.client.checkOut(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracy: p.accuracy,
        pendingTaskReason: reason,
      );
      if (!mounted) return;
      if (result.isSuccess) {
        setState(() {
          checkedOut = true;
          checkOutTime = _formatTime12(_now);
          checkOutDate = _formatDateShort(_now);
          detail = 'Check-out recorded successfully.';
          undoVisible = true;
        });
        _undoTimer?.cancel();
        _undoTimer = Timer(const Duration(minutes: 15), () {
          if (mounted) setState(() => undoVisible = false);
        });
      } else {
        setState(() {
          geoError = result.error ?? 'Check-out failed.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => geoError = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _undo() async {
    setState(() => busy = true);
    try {
      final result = await widget.client.cancelCheckout();
      if (!mounted) return;
      if (result.isSuccess) {
        setState(() {
          checkedOut = false;
          checkOutTime = 'Not marked';
          checkOutDate = null;
          undoVisible = false;
          detail = 'Check-out cancelled.';
        });
      } else {
        setState(() => detail = result.error ?? 'Undo failed.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFFAFAFA),
        body: SafeArea(child: AppSkeleton.attendance()),
      );
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.paddingOf(context).bottom + 120,
      ),
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Attendance',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Manage your workday and attendance',
                    style: TextStyle(color: Color(0xFF525252)),
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      V1AttendanceHistoryScreen(client: widget.client),
                ),
              ),
              icon: const Icon(Icons.history_rounded),
              label: const Text('History'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _buildAttendanceCard(),
        if (widget.employees.isNotEmpty) ...[
          const SizedBox(height: 20),
          _buildRosterSection(),
        ],
      ],
    );
  }

  Widget _buildAttendanceCard() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE5E5E5)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.calendar_today_rounded,
                color: Color(0xFF6D28D9),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatDateYMD(_now),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatLiveTime(_now),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF6D28D9),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: checkedIn && !checkedOut
                    ? const Color(0xFF6D28D9)
                    : const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                checkedOut
                    ? 'CHECKED OUT'
                    : checkedIn
                    ? 'CHECKED IN'
                    : 'NOT CHECKED IN',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: checkedIn && !checkedOut
                      ? Colors.white
                      : const Color(0xFF6D28D9),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _attendanceTimeBox(
                'CHECK IN',
                checkInTime ?? 'Not marked',
                checkInDate ?? '—',
                Icons.login_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _attendanceTimeBox(
                'CHECK OUT',
                checkOutTime ?? 'Not marked',
                checkOutDate ?? '—',
                Icons.logout_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'WORK MODE',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w800,
            color: Color(0xFF525252),
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(
              value: 'OFFICE',
              icon: Icon(Icons.apartment_rounded),
              label: Text('Office'),
            ),
            ButtonSegment(
              value: 'WFH',
              icon: Icon(Icons.home_rounded),
              label: Text('WFH'),
            ),
            ButtonSegment(
              value: 'FIELD',
              icon: Icon(Icons.directions_car_rounded),
              label: Text('Field'),
            ),
          ],
          selected: {mode},
          onSelectionChanged: busy
              ? null
              : (value) => setState(() => mode = value.first),
          showSelectedIcon: false,
        ),
        if (busy || geoError != null || detail != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F3FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFDDD6FE)),
            ),
            child: Row(
              children: [
                if (busy)
                  const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    geoError != null
                        ? Icons.info_outline_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 19,
                    color: const Color(0xFF6D28D9),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    busy ? 'Verifying GPS location…' : geoError ?? detail ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF4C1D95),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (undoVisible) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : _undo,
            icon: const Icon(Icons.undo_rounded),
            label: const Text('Undo accidental checkout'),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: busy || checkedIn ? null : _checkIn,
          icon: const Icon(Icons.login_rounded),
          label: Text(checkedIn ? 'Checked In' : 'Check In'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: busy || !checkedIn || checkedOut ? null : _checkOut,
          icon: const Icon(Icons.logout_rounded),
          label: Text(checkedOut ? 'Checked Out' : 'Check Out'),
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: widget.onNavigateToRegularize,
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Request attendance correction'),
        ),
      ],
    ),
  );

  Widget _attendanceTimeBox(
    String label,
    String time,
    String date,
    IconData icon,
  ) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFFAFAFA),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE5E5E5)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: const Color(0xFF6D28D9)),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Color(0xFF525252),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          time,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 3),
        Text(
          date,
          style: const TextStyle(fontSize: 11, color: Color(0xFF737373)),
        ),
      ],
    ),
  );

  // Kept temporarily for compatibility with older attendance layouts.
  // ignore: unused_element
  Widget _buildTopStatCards() {
    final presentCount = checkedIn ? 1 : 0;
    final absentCount = checkedIn ? 0 : 1;
    const lateCount = 0;
    final wfhCount = (checkedIn && mode == 'WFH') ? 1 : 0;

    return Row(
      children: [
        _buildStatTile(
          icon: Icons.check_rounded,
          value: presentCount.toString(),
          iconBg: const Color(0xFFF5F3FF),
          iconColor: const Color(0xFF6D28D9),
          cardBg: const Color(0xFFF5F3FF),
          cardBorder: const Color(0xFFDDD6FE),
        ),
        const SizedBox(width: 8),
        _buildStatTile(
          icon: Icons.close_rounded,
          value: absentCount.toString(),
          iconBg: const Color(0xFFF5F5F4),
          iconColor: const Color(0xFF525252),
          cardBg: const Color(0xFFFAFAFA),
          cardBorder: const Color(0xFFE7E5E4),
        ),
        const SizedBox(width: 8),
        _buildStatTile(
          icon: Icons.timer_outlined,
          value: lateCount.toString(),
          iconBg: const Color(0xFFF5F3FF),
          iconColor: const Color(0xFF6D28D9),
          cardBg: const Color(0xFFF5F3FF),
          cardBorder: const Color(0xFFDDD6FE),
        ),
        const SizedBox(width: 8),
        _buildStatTile(
          icon: Icons.home_outlined,
          value: wfhCount.toString(),
          iconBg: const Color(0xFFF5F3FF),
          iconColor: const Color(0xFF6D28D9),
          cardBg: const Color(0xFFF5F3FF),
          cardBorder: const Color(0xFFDDD6FE),
        ),
      ],
    );
  }

  Widget _buildStatTile({
    required IconData icon,
    required String value,
    required Color iconBg,
    required Color iconColor,
    required Color cardBg,
    required Color cardBorder,
  }) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 14, color: iconColor),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    ),
  );

  // Kept temporarily for compatibility with older attendance layouts.
  // ignore: unused_element
  Widget _buildHeroCard() => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF111111), Color(0xFF6D28D9), Color(0xFF6D28D9)],
      ),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF111111).withValues(alpha: 0.35),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Clock strip
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TODAY',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.2,
                      color: Colors.white38,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _formatDateYMD(_now),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatLiveTime(_now),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      fontFamily: 'monospace',
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'CURRENT TIME',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      color: Colors.white38,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Thin divider
        Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),

        // Status badge
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _buildStatusPill(),
          ),
        ),

        // Check In and Check Out time boxes
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CHECK IN',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: Colors.white38,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        checkInTime ?? 'Not marked',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: checkedIn
                              ? const Color(0xFF6D28D9)
                              : Colors.white38,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        checkInDate ??
                            (checkedIn ? _formatDateShort(_now) : '—'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white38,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CHECK OUT',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: Colors.white38,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        checkOutTime ?? 'Not marked',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: checkedOut
                              ? const Color(0xFF6D28D9)
                              : Colors.white38,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        checkOutDate ??
                            (checkedOut ? _formatDateShort(_now) : '—'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white38,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Work mode title
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          child: const Text(
            'WORK MODE',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
              color: Colors.white38,
            ),
          ),
        ),

        // 3 Work mode selection tiles
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              _buildWorkModeTile('OFFICE', Icons.apartment_rounded, 'OFFICE'),
              const SizedBox(width: 8),
              _buildWorkModeTile('WFH', Icons.home_rounded, 'WFH'),
              const SizedBox(width: 8),
              _buildWorkModeTile(
                'FIELD',
                Icons.directions_car_rounded,
                'FIELD',
              ),
            ],
          ),
        ),

        // Feedback / Status
        if (busy)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF6D28D9).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF6D28D9).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: const [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF6D28D9),
                    ),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Verifying GPS location…',
                    style: TextStyle(color: Color(0xFF6D28D9), fontSize: 12),
                  ),
                ],
              ),
            ),
          ),

        if (geoError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF4C1D95).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF4C1D95).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_off_rounded,
                    size: 16,
                    color: Color(0xFFDDD6FE),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      geoError!,
                      style: const TextStyle(
                        color: Color(0xFFDDD6FE),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        if (detail != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF6D28D9).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF6D28D9).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 16,
                    color: Color(0xFF6D28D9),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      detail!,
                      style: const TextStyle(
                        color: Color(0xFF6D28D9),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        if (undoVisible)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF6D28D9).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF6D28D9).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: Color(0xFF6D28D9),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Checked out by mistake?',
                      style: TextStyle(
                        color: Color(0xFF6D28D9),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : _undo,
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFF6D28D9)
                          .withValues(alpha: 0.3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                    ),
                    child: const Text(
                      'Undo',
                      style: TextStyle(
                        color: Color(0xFF6D28D9),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Action Buttons: Checked In / Check Out
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            children: [
              // Check In Button
              InkWell(
                onTap: (busy || (checkedIn && !checkedOut)) ? null : _checkIn,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6D28D9), Color(0xFF6D28D9)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6D28D9).withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (checkedIn && !checkedOut) ...[
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        checkedIn && !checkedOut ? 'Checked In' : 'Check In',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Check Out Button
              InkWell(
                onTap: (busy || !checkedIn || checkedOut) ? null : _checkOut,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: (!checkedIn || checkedOut)
                          ? [const Color(0xFF404040), const Color(0xFF262626)]
                          : [const Color(0xFF6D28D9), const Color(0xFF6D28D9)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: (!checkedIn || checkedOut)
                        ? null
                        : [
                            BoxShadow(
                              color: const Color(0xFF6D28D9)
                                  .withValues(alpha: 0.35),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    checkedOut ? 'Checked Out' : 'Check Out',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: (!checkedIn || checkedOut)
                          ? Colors.white38
                          : Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Regularization nudge link
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: InkWell(
            onTap: widget.onNavigateToRegularize,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('📋', style: TextStyle(fontSize: 16)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Missed attendance on a previous day?',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Submit a regularization request for admin review.',
                          style: TextStyle(fontSize: 10, color: Colors.white38),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Request →',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6D28D9),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildStatusPill() {
    if (checkedOut) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF525252).withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: const Color(0xFF8A8A8A).withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.circle, size: 8, color: Color(0xFF8A8A8A)),
            SizedBox(width: 8),
            Text(
              'CHECKED OUT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: Color(0xFFD4D4D4),
              ),
            ),
          ],
        ),
      );
    }

    if (checkedIn) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF6D28D9).withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: const Color(0xFF6D28D9).withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.circle, size: 8, color: Color(0xFF6D28D9)),
            SizedBox(width: 8),
            Text(
              'CHECKED IN',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: Color(0xFF6D28D9),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF4C1D95).withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: const Color(0xFF4C1D95).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.circle, size: 8, color: Color(0xFF4C1D95)),
          SizedBox(width: 8),
          Text(
            'NOT CHECKED IN',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: Color(0xFFDDD6FE),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkModeTile(String modeKey, IconData icon, String label) {
    final active = mode == modeKey;
    return Expanded(
      child: InkWell(
        onTap: busy ? null : () => setState(() => mode = modeKey),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: active
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.18),
                      Colors.white.withValues(alpha: 0.08),
                    ],
                  )
                : null,
            color: active ? null : Colors.white.withValues(alpha: 0.05),
            border: Border.all(
              color: active
                  ? Colors.white.withValues(alpha: 0.3)
                  : Colors.white.withValues(alpha: 0.08),
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 22,
                color: active ? Colors.white : Colors.white54,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: active ? Colors.white : Colors.white54,
                ),
              ),
              const SizedBox(height: 6),
              if (active)
                Container(
                  height: 2.5,
                  width: 22,
                  decoration: BoxDecoration(
                    color: const Color(0xFF6D28D9),
                    borderRadius: BorderRadius.circular(2),
                  ),
                )
              else
                const SizedBox(height: 2.5),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRosterSection() {
    final team = widget.employees;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'LIVE ATTENDANCE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: Color(0xFF6D28D9),
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Today\'s team roster',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF6D28D9).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF6D28D9).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.circle, size: 7, color: Color(0xFF6D28D9)),
                    SizedBox(width: 5),
                    Text(
                      'Live Roster',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF6D28D9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...team.map((emp) => _buildRosterItem(emp)),
        ],
      ),
    );
  }

  Widget _buildRosterItem(EmployeeItem emp) {
    final isPresent =
        emp.status.toLowerCase().contains('present') ||
        emp.status.toLowerCase().contains('active');
    final isWfh = emp.status.toLowerCase().contains('wfh');

    Color badgeBg;
    Color badgeText;
    String badgeLabel;

    if (isPresent) {
      badgeBg = const Color(0xFFF5F3FF);
      badgeText = const Color(0xFF6D28D9);
      badgeLabel = 'Present';
    } else if (isWfh) {
      badgeBg = const Color(0xFFF5F3FF);
      badgeText = const Color(0xFF6D28D9);
      badgeLabel = 'WFH';
    } else {
      badgeBg = const Color(0xFFF5F5F4);
      badgeText = const Color(0xFF525252);
      badgeLabel = 'Not marked';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFF6D28D9).withValues(alpha: 0.12),
            child: Text(
              emp.name.isNotEmpty ? emp.name[0].toUpperCase() : 'U',
              style: const TextStyle(
                color: Color(0xFF6D28D9),
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  emp.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${emp.designation.isNotEmpty ? emp.designation : emp.role} • ${emp.email}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              badgeLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: badgeText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class V1DsrScreen extends StatefulWidget {
  const V1DsrScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;
  @override
  State<V1DsrScreen> createState() => _V1DsrScreenState();
}

class _V1DsrScreenState extends State<V1DsrScreen> {
  final summary = TextEditingController(),
      accomplishments = TextEditingController(),
      blockers = TextEditingController(),
      nextPlan = TextEditingController(),
      repos = TextEditingController(),
      githubUser = TextEditingController(),
      branch = TextEditingController(text: 'main');
  bool busy = false, loading = true;
  String? error, selectedProjectId;
  DateTime workDate = DateTime.now();
  List<Map<String, dynamic>> projects = [], updates = [];
  List<String> attachmentPaths = [];
  String policy = '';
  bool hasTodayDsr = false;
  int totalDsr = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await widget.client.getDsrData();
    if (!mounted) return;
    setState(() {
      loading = false;
      error = result.error;
      final data = result.data;
      projects = (data?['projects'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      updates = (data?['updates'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      policy = data?['submissionPolicyMessage']?.toString() ?? '';
      hasTodayDsr = data?['hasTodayDsr'] == true;
      totalDsr = (data?['totalDsr'] as num?)?.toInt() ?? updates.length;
    });
  }

  @override
  void dispose() {
    for (final c in [
      summary,
      accomplishments,
      blockers,
      nextPlan,
      repos,
      githubUser,
      branch,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (summary.text.trim().length < 6 ||
        accomplishments.text.trim().length < 8) {
      _message('Add a summary and completed-work details before submitting.');
      return;
    }
    setState(() => busy = true);
    final result = await widget.client.submitDsr(
      workDate: _date(workDate),
      projectId: selectedProjectId,
      summary: summary.text.trim(),
      accomplishments: accomplishments.text.trim(),
      blockers: blockers.text.trim(),
      nextPlan: nextPlan.text.trim(),
      githubRepoUrls: repos.text
          .split(RegExp(r'[,\n]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      githubUsername: githubUser.text.trim(),
      githubBranch: branch.text.trim(),
      attachmentPaths: attachmentPaths,
    );
    if (!mounted) return;
    setState(() => busy = false);
    _message(result.error ?? 'DSR submitted successfully.');
    if (result.isSuccess) _load();
  }

  void _message(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );

  String _prettyDate(DateTime date) {
    const months = [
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Future<void> _pickScreenshots() async {
    final result = await FilePicker.pickFiles(type: FileType.image);
    if (result.isEmpty) return;
    setState(() {
      attachmentPaths = result
          .map((file) => file.path)
          .whereType<String>()
          .take(5)
          .toList();
    });
  }

  Widget _stat(IconData icon, String label, String value) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(height: 10),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    int lines = 1,
    IconData? icon,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 7),
      TextField(
        controller: controller,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 2,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: icon == null ? null : Icon(icon),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [_ErrorCard(error!, _load)],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'DSR',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
        ),
        Text(
          _prettyDate(DateTime.now()),
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _stat(Icons.folder_outlined, 'Projects', '${projects.length}'),
            const SizedBox(width: 8),
            _stat(Icons.schedule, 'Today', hasTodayDsr ? 'Done' : 'Pending'),
            const SizedBox(width: 8),
            _stat(Icons.description_outlined, 'Total', '$totalDsr'),
          ],
        ),
        const SizedBox(height: 18),
        if (projects.isNotEmpty) ...[
          const Text(
            'ASSIGNED PROJECTS',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 12,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 9),
          SizedBox(
            height: 142,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: projects.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, index) {
                final project = projects[index];
                return Container(
                  width: 260,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 4,
                        width: double.infinity,
                        child: ColoredBox(color: Color(0xFF6D28D9)),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _Badge(
                                    project['status']?.toString() ?? 'PLANNING',
                                  ),
                                  const SizedBox(width: 7),
                                  _Badge(
                                    project['priority']?.toString() ?? 'MEDIUM',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                project['name']?.toString() ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                project['summary']?.toString() ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Submit DSR',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const Text(
                  'What you did, blockers, and tomorrow’s plan.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 15),
                if (policy.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F3FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF6D28D9)),
                    ),
                    child: Text('DSR deadline: $policy'),
                  ),
                const SizedBox(height: 15),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      firstDate: DateTime.now().subtract(
                        const Duration(days: 7),
                      ),
                      lastDate: DateTime.now(),
                      initialDate: workDate,
                    );
                    if (picked != null) setState(() => workDate = picked);
                  },
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text('Work date: ${_date(workDate)}'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedProjectId,
                  decoration: const InputDecoration(labelText: 'Project'),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('General Update'),
                    ),
                    ...projects.map(
                      (project) => DropdownMenuItem(
                        value: project['id'].toString(),
                        child: Text(project['name'].toString()),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => selectedProjectId = value),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFAFA),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Work evidence *',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Add repository URLs or attach screenshots for non-code work.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      _field(
                        repos,
                        'GitHub repository URLs',
                        'One URL per line',
                        lines: 2,
                        icon: Icons.link,
                      ),
                      const SizedBox(height: 12),
                      _field(
                        githubUser,
                        'GitHub username',
                        'Commit author username',
                      ),
                      const SizedBox(height: 12),
                      _field(
                        branch,
                        'Branch (optional)',
                        'Default branch if blank',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _field(
                  summary,
                  'What did you do today? (Summary)',
                  'Short heading — e.g. Completed API integration',
                  icon: Icons.notes,
                ),
                const SizedBox(height: 14),
                _field(
                  accomplishments,
                  '✅ Completed Work',
                  'List everything you finished today…',
                  lines: 4,
                ),
                const SizedBox(height: 14),
                _field(
                  blockers,
                  '⚠️ Blockers / Dependencies',
                  'Anything slowing you down or needing resolution…',
                  lines: 3,
                ),
                const SizedBox(height: 14),
                _field(
                  nextPlan,
                  '📅 Tomorrow’s Plan',
                  'What will you work on next?',
                  lines: 3,
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: busy ? null : _pickScreenshots,
                  icon: const Icon(Icons.attach_file),
                  label: Text(
                    attachmentPaths.isEmpty
                        ? 'Attach screenshots of completed work'
                        : '${attachmentPaths.length} screenshot(s) selected',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: busy ? null : _submit,
                  icon: const Icon(Icons.check),
                  label: Text(busy ? 'Submitting…' : 'Submit DSR'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'RECENT DSR',
          style: TextStyle(
            color: AppColors.primary,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (updates.isEmpty)
          const _EmptyCard('No DSR history yet.')
        else
          ...updates.map(
            (update) => Card(
              child: ListTile(
                leading: const Icon(
                  Icons.description_outlined,
                  color: AppColors.primary,
                ),
                title: Text(update['summary']?.toString() ?? ''),
                subtitle: Text(
                  '${update['workDate'] ?? ''} • ${update['projectName'] ?? 'General Update'}',
                ),
              ),
            ),
          ),
      ],
    );
  }
}

Future<void> showV1Notifications(
  BuildContext context,
  MindaptixV1ApiClient client,
) => Navigator.of(context).push(
  MaterialPageRoute(builder: (_) => V1NotificationsScreen(client: client)),
);

class V1NotificationsScreen extends StatefulWidget {
  const V1NotificationsScreen({
    required this.client,
    this.onNavigate,
    super.key,
  });

  final MindaptixV1ApiClient client;
  final ValueChanged<int>? onNavigate;

  @override
  State<V1NotificationsScreen> createState() => _V1NotificationsScreenState();
}

class _V1NotificationsScreenState extends State<V1NotificationsScreen> {
  List<CrmNotificationItem> _items = [];
  bool _loading = true;
  String? _error;
  int _selectedFilter = 0; // 0 = All, 1 = Unread

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.client.getNotifications(limit: 50);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = result.error;
      _items = result.data ?? [];
    });
  }

  Future<void> _markAllRead() async {
    final unread = _items
        .where((e) => e.readAt == null)
        .map((e) => e.id)
        .toList();
    if (unread.isEmpty) return;

    // Optimistic update
    setState(() {
      _items = _items.map((item) {
        if (item.readAt == null) {
          return CrmNotificationItem(
            id: item.id,
            type: item.type,
            title: item.title,
            message: item.message,
            actionUrl: item.actionUrl,
            createdAt: item.createdAt,
            readAt: DateTime.now().toIso8601String(),
          );
        }
        return item;
      }).toList();
    });

    await widget.client.markNotificationsAsRead(unread);
  }

  Future<void> _markSingleRead(CrmNotificationItem item) async {
    if (item.readAt != null) return;

    setState(() {
      final index = _items.indexWhere((e) => e.id == item.id);
      if (index != -1) {
        _items[index] = CrmNotificationItem(
          id: item.id,
          type: item.type,
          title: item.title,
          message: item.message,
          actionUrl: item.actionUrl,
          createdAt: item.createdAt,
          readAt: DateTime.now().toIso8601String(),
        );
      }
    });

    await widget.client.markNotificationsAsRead([item.id]);
  }

  String _formatRelativeTime(String dateStr) {
    if (dateStr.isEmpty) return '';
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      final diff = DateTime.now().difference(dt);
      if (diff.inSeconds < 60) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays == 1) return 'Yesterday';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day} ${_monthName(dt.month)} ${dt.year}';
    } catch (_) {
      return dateStr;
    }
  }

  String _monthName(int month) {
    const m = [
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
    return (month >= 1 && month <= 12) ? m[month - 1] : '';
  }

  IconData _iconForType(String type) {
    final lower = type.toLowerCase();
    if (lower.contains('task')) return Icons.task_alt_rounded;
    if (lower.contains('attend')) return Icons.schedule_rounded;
    if (lower.contains('dsr')) return Icons.summarize_rounded;
    if (lower.contains('leave')) return Icons.event_busy_rounded;
    return Icons.notifications_rounded;
  }

  Color _colorForType(String type) {
    final lower = type.toLowerCase();
    if (lower.contains('task')) return const Color(0xFF6D28D9);
    if (lower.contains('attend')) return const Color(0xFF6D28D9);
    if (lower.contains('dsr')) return const Color(0xFF6D28D9);
    if (lower.contains('leave')) return const Color(0xFF6D28D9);
    return const Color(0xFF6D28D9);
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _items.where((e) => e.readAt == null).length;
    final displayedItems = _selectedFilter == 1
        ? _items.where((e) => e.readAt == null).toList()
        : _items;

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: const Text(
          'Notifications',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: Color(0xFF111111),
          ),
        ),
        actions: [
          if (unreadCount > 0)
            TextButton.icon(
              onPressed: _markAllRead,
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: const Text(
                'Mark all read',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Filter Tabs
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _buildFilterChip(0, 'All (${_items.length})'),
                const SizedBox(width: 8),
                _buildFilterChip(1, 'Unread ($unreadCount)'),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE7E5E4)),

          // Body
          Expanded(
            child: _loading
                ? AppSkeleton.notifications()
                : _error != null
                ? _ErrorCard(_error!, _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: displayedItems.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            itemCount: displayedItems.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final n = displayedItems[i];
                              final isUnread = n.readAt == null;
                              final icon = _iconForType(n.type);
                              final iconColor = _colorForType(n.type);

                              return InkWell(
                                onTap: () => _markSingleRead(n),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isUnread
                                        ? const Color(0xFFF5F3FF)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isUnread
                                          ? const Color(0xFFDDD6FE)
                                          : const Color(0xFFE7E5E4),
                                      width: isUnread ? 1.5 : 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.03,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Left Icon badge
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: iconColor.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Icon(
                                          icon,
                                          color: iconColor,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 14),

                                      // Content
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    n.title,
                                                    style: TextStyle(
                                                      fontSize: 15,
                                                      fontWeight: isUnread
                                                          ? FontWeight.w800
                                                          : FontWeight.w700,
                                                      color: const Color(
                                                        0xFF111111,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                if (isUnread) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    decoration:
                                                        const BoxDecoration(
                                                          color: Color(
                                                            0xFF6D28D9,
                                                          ),
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 5),
                                            Text(
                                              n.message,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Color(0xFF525252),
                                                height: 1.35,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.access_time_rounded,
                                                  size: 13,
                                                  color: Colors.grey.shade400,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  _formatRelativeTime(
                                                    n.createdAt,
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.grey.shade500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(int index, String label) {
    final active = _selectedFilter == index;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = index),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF111111) : const Color(0xFFF5F5F4),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF525252),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() => ListView(
    children: [
      const SizedBox(height: 100),
      Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFFF5F5F4),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.notifications_none_rounded,
                size: 48,
                color: Color(0xFF8A8A8A),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'No notifications yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF262626),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'We\'ll notify you when something important arrives.',
              style: TextStyle(fontSize: 13, color: Color(0xFF525252)),
            ),
          ],
        ),
      ),
    ],
  );
}

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

class V1DashboardScreen extends StatefulWidget {
  const V1DashboardScreen({
    required this.client,
    required this.onNavigate,
    super.key,
  });
  final MindaptixV1ApiClient client;
  final ValueChanged<int> onNavigate;
  @override
  State<V1DashboardScreen> createState() => _V1DashboardScreenState();
}

class _V1DashboardScreenState extends State<V1DashboardScreen> {
  List<Map<String, dynamic>> tasks = [];
  List<Map<String, dynamic>> projects = [];
  List<CrmNotificationItem> notifications = [];
  Map<String, dynamic>? attendance;
  Map<String, dynamic>? dsr;
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final taskFuture = widget.client.getTasks(limit: 50);
    final projectFuture = widget.client.getProjects();
    final attendanceFuture = widget.client.getTodayAttendance();
    final dsrFuture = widget.client.getDsrData();
    final notificationFuture = widget.client.getNotifications(limit: 8);
    final taskResult = await taskFuture;
    final projectResult = await projectFuture;
    final attendanceResult = await attendanceFuture;
    final dsrResult = await dsrFuture;
    final notificationResult = await notificationFuture;
    if (!mounted) return;
    setState(() {
      tasks = taskResult.data ?? [];
      projects = projectResult.data ?? [];
      attendance = attendanceResult.data;
      dsr = dsrResult.data;
      notifications = notificationResult.data ?? [];
      error = taskResult.error;
      loading = false;
    });
  }

  bool _isToday(Map<String, dynamic> task) {
    final today = _date(DateTime.now());
    final dueDate = task['dueDate']?.toString() ?? '';
    if (dueDate.startsWith(today)) return true;
    final deadline = DateTime.tryParse(task['deadlineAt']?.toString() ?? '')
        ?.toLocal();
    return deadline != null && _date(deadline) == today;
  }

  String _deadlineLabel(Map<String, dynamic> task) {
    final deadline = DateTime.tryParse(task['deadlineAt']?.toString() ?? '')
        ?.toLocal();
    if (deadline == null) return task['dueDate']?.toString() ?? 'No deadline';
    final hour = deadline.hour % 12 == 0 ? 12 : deadline.hour % 12;
    final minute = deadline.minute.toString().padLeft(2, '0');
    final period = deadline.hour >= 12 ? 'PM' : 'AM';
    return '${_date(deadline)} · $hour:$minute $period';
  }

  String _remaining(Map<String, dynamic> task) {
    final deadline = DateTime.tryParse(task['deadlineAt']?.toString() ?? '')
        ?.toLocal();
    if (deadline == null) return task['dueDate']?.toString() ?? 'No deadline';
    final difference = deadline.difference(DateTime.now());
    if (difference.isNegative) return 'Overdue';
    if (difference.inDays > 0) {
      return '${difference.inDays}d ${difference.inHours.remainder(24)}h';
    }
    return '${difference.inHours.toString().padLeft(2, '0')}:${difference.inMinutes.remainder(60).toString().padLeft(2, '0')}';
  }

  Widget _summaryTile(String label, String value, Color color) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.1,
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              color: color,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFFAFAFA),
        body: SafeArea(child: AppSkeleton.dashboard()),
      );
    }
    final user = widget.client.currentUser;
    final todayTasks = tasks.where(_isToday).toList();
    final upcoming = tasks.where((task) => !_isToday(task)).take(3).toList();
    final overdue = tasks.where((task) => _remaining(task) == 'Overdue').length;
    final unread = notifications.where((item) => item.readAt == null).length;
    final attendanceStatus = attendance?['status']?.toString() ?? 'Not marked';
    final dsrDone = dsr?['hasTodayDsr'] == true;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F1FF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE3DCFF)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MY WORKDAY',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Focus on what needs to move today',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Hello ${user?.fullName ?? 'User'}. Deadlines and progress update from the live CRM.',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _summaryTile(
                      'Due today',
                      '${todayTasks.length}',
                      const Color(0xFF6D28D9),
                    ),
                    const SizedBox(width: 8),
                    _summaryTile(
                      'Overdue',
                      '$overdue',
                      const Color(0xFF6D28D9),
                    ),
                    const SizedBox(width: 8),
                    _summaryTile(
                      'Projects',
                      '${projects.length}',
                      const Color(0xFF6D28D9),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: CircularProgressIndicator(),
              ),
            )
          else if (error != null)
            _ErrorCard(error!, _load)
          else ...[
            Row(
              children: [
                _LiveMetric(
                  'Attendance',
                  attendanceStatus == 'COMPLETED'
                      ? 'Checked out'
                      : attendanceStatus,
                  Icons.calendar_today_outlined,
                  const Color(0xFF6D28D9),
                  onTap: () => widget.onNavigate(2),
                ),
                const SizedBox(width: 10),
                _LiveMetric(
                  'DSR today',
                  dsrDone ? 'Submitted' : 'Pending',
                  Icons.summarize_outlined,
                  Colors.purple,
                  onTap: () => widget.onNavigate(11),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _LiveMetric(
                  'Open tasks',
                  '${tasks.length}',
                  Icons.task_alt_outlined,
                  const Color(0xFF6D28D9),
                  onTap: () => widget.onNavigate(10),
                ),
                const SizedBox(width: 10),
                _LiveMetric(
                  'Unread alerts',
                  '$unread',
                  Icons.notifications_none,
                  const Color(0xFF6D28D9),
                  onTap: () => showV1Notifications(context, widget.client),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              const Text(
                'Tasks due today',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFFF5F5F4),
                child: Text(
                  '${todayTasks.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!loading && todayTasks.isEmpty)
            const _EmptyCard('No open tasks are due today.')
          else
            ...todayTasks.map(
              (task) => Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => widget.onNavigate(10),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _Badge(task['priority']?.toString() ?? 'MEDIUM'),
                            const SizedBox(width: 8),
                            Text(
                              task['status']?.toString().replaceAll('_', ' ') ??
                                  '',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF5F3FF),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: const Color(0xFF6D28D9),
                                ),
                              ),
                              child: Text(
                                _remaining(task),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF6D28D9),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          task['title']?.toString() ?? '',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          task['description']?.toString() ?? '',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule_outlined,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                'Due ${_deadlineLabel(task)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 13,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (upcoming.isNotEmpty) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Coming up',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                TextButton(
                  onPressed: () => widget.onNavigate(10),
                  child: const Text('View all'),
                ),
              ],
            ),
            ...upcoming.map(
              (task) => Card(
                child: ListTile(
                  onTap: () => widget.onNavigate(10),
                  title: Text(
                    task['title']?.toString() ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(_remaining(task)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                ),
              ),
            ),
          ],
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class V1AccountScreen extends StatelessWidget {
  const V1AccountScreen({
    required this.user,
    required this.onLogout,
    required this.onNavigate,
    super.key,
  });
  final AuthUser user;
  final VoidCallback onLogout;
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: AppColors.primaryLight,
            child: Text(
              user.fullName.isEmpty ? 'U' : user.fullName[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  user.email,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                Text(
                  user.role.replaceAll('_', ' '),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      const Text(
        'MY WORKSPACE',
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 1.5,
          fontWeight: FontWeight.w800,
          color: AppColors.textSecondary,
        ),
      ),
      const SizedBox(height: 8),
      for (final item in const [
        (3, 'Leaves', Icons.event_busy_outlined),
        (9, 'Projects', Icons.folder_outlined),
        (10, 'Tasks', Icons.task_alt_outlined),
        (11, 'DSR', Icons.summarize_outlined),
        (14, 'My Salaries', Icons.account_balance_wallet_outlined),
        (19, 'My Documents', Icons.description_outlined),
      ])
        Card(
          child: ListTile(
            onTap: () => onNavigate(item.$1),
            leading: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(item.$3, color: AppColors.primary),
            ),
            title: Text(
              item.$2,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
          ),
        ),
      const SizedBox(height: 14),
      FilledButton.tonalIcon(
        onPressed: onLogout,
        icon: const Icon(Icons.logout),
        label: const Text('Log out'),
      ),
    ],
  );
}

// ─────────────────────────────────────────────────────────────
// Leaves Screen (Leave Balance, Metrics, Apply Form, History)
// ─────────────────────────────────────────────────────────────
class V1LeavesScreen extends StatefulWidget {
  const V1LeavesScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<V1LeavesScreen> createState() => _V1LeavesScreenState();
}

class _V1LeavesScreenState extends State<V1LeavesScreen> {
  bool loading = true;
  bool submitting = false;
  String? error;
  String? successMessage;

  int pendingCount = 0;
  int approvedCount = 0;
  int rejectedCount = 0;
  int historyCount = 0;
  List<Map<String, dynamic>> leaves = [];

  String leaveType = 'PAID';
  DateTime startDate = DateTime.now();
  DateTime endDate = DateTime.now();
  final reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    reasonController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    final result = await widget.client.getLeavesData();
    if (!mounted) return;

    if (result.isSuccess && result.data != null) {
      final data = result.data!;
      final leavesList = (data['leaves'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();

      final summaryList = data['summaryCards'] as List<dynamic>?;
      int p = 0, a = 0, r = 0, h = leavesList.length;

      if (summaryList != null) {
        for (final item in summaryList) {
          final m = item as Map<String, dynamic>;
          final label = m['label']?.toString().toLowerCase();
          final val = int.tryParse(m['value']?.toString() ?? '0') ?? 0;
          if (label == 'pending') p = val;
          if (label == 'approved') a = val;
          if (label == 'rejected') r = val;
          if (label == 'history') h = val;
        }
      } else {
        p = leavesList.where((item) => item['status'] == 'PENDING').length;
        a = leavesList.where((item) => item['status'] == 'APPROVED').length;
        r = leavesList.where((item) => item['status'] == 'REJECTED').length;
      }

      setState(() {
        loading = false;
        leaves = leavesList;
        pendingCount = p;
        approvedCount = a;
        rejectedCount = r;
        historyCount = h;
      });
    } else {
      setState(() {
        loading = false;
        error = result.error;
      });
    }
  }

  Future<void> _applyLeave() async {
    final reason = reasonController.text.trim();
    if (reason.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please write a proper reason (minimum 6 characters).'),
          backgroundColor: Color(0xFF6D28D9),
        ),
      );
      return;
    }

    if (endDate.isBefore(startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('End date cannot be earlier than start date.'),
          backgroundColor: Color(0xFF6D28D9),
        ),
      );
      return;
    }

    setState(() {
      submitting = true;
      error = null;
      successMessage = null;
    });

    final startStr = _formatYMD(startDate);
    final endStr = _formatYMD(endDate);

    final result = await widget.client.applyLeave(
      leaveType: leaveType,
      startDate: startStr,
      endDate: endStr,
      reason: reason,
    );

    if (!mounted) return;

    if (result.isSuccess) {
      reasonController.clear();
      setState(() {
        submitting = false;
        successMessage = 'Leave request submitted successfully.';
        pendingCount += 1;
        historyCount += 1;
        leaves.insert(0, {
          'id': 'temp_${DateTime.now().millisecondsSinceEpoch}',
          'leaveType': leaveType,
          'startDate': startStr,
          'endDate': endStr,
          'reason': reason,
          'status': 'PENDING',
          'requestedDays': endDate.difference(startDate).inDays + 1,
        });
      });
      _load();
    } else {
      setState(() {
        submitting = false;
        error = result.error;
      });
    }
  }

  String _formatYMD(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  String _formatDMY(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  String _formatHeaderDate(DateTime dt) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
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
    return '${weekdays[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]}, ${dt.year}';
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        startDate = picked;
        if (endDate.isBefore(startDate)) {
          endDate = startDate;
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: endDate.isBefore(startDate) ? startDate : endDate,
      firstDate: startDate,
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => endDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFFAFAFA),
        body: SafeArea(child: AppSkeleton.leaves()),
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          children: [
            // Top Header Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE7E5E4)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F3FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.description_outlined,
                          color: Color(0xFF6D28D9),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Leaves',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF111111),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F4),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE7E5E4)),
                    ),
                    child: Text(
                      _formatHeaderDate(DateTime.now()),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF525252),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Top Stat Cards (2 x 2)
            Row(
              children: [
                Expanded(
                  child: _buildLeaveStatCard(
                    label: 'PENDING',
                    value: pendingCount.toString(),
                    detail: 'Leave requests awaiting review.',
                    labelColor: const Color(0xFF6D28D9),
                    valueColor: const Color(0xFF6D28D9),
                    icon: Icons.schedule_rounded,
                    iconColor: const Color(0xFF6D28D9),
                    cardBg: const Color(0xFFF5F3FF),
                    cardBorder: const Color(0xFFDDD6FE),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildLeaveStatCard(
                    label: 'APPROVED',
                    value: approvedCount.toString(),
                    detail: 'Approved leave requests.',
                    labelColor: const Color(0xFF6D28D9),
                    valueColor: const Color(0xFF6D28D9),
                    icon: Icons.check_circle_outline_rounded,
                    iconColor: const Color(0xFF6D28D9),
                    cardBg: const Color(0xFFF5F3FF),
                    cardBorder: const Color(0xFFDDD6FE),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildLeaveStatCard(
                    label: 'REJECTED',
                    value: rejectedCount.toString(),
                    detail: 'Rejected leave requests.',
                    labelColor: const Color(0xFF4C1D95),
                    valueColor: const Color(0xFF4C1D95),
                    icon: Icons.cancel_outlined,
                    iconColor: const Color(0xFF4C1D95),
                    cardBg: const Color(0xFFF5F3FF),
                    cardBorder: const Color(0xFFDDD6FE),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildLeaveStatCard(
                    label: 'HISTORY',
                    value: historyCount.toString(),
                    detail: 'Total leave requests in your current scope.',
                    labelColor: const Color(0xFF6D28D9),
                    valueColor: const Color(0xFF6D28D9),
                    icon: Icons.calendar_month_outlined,
                    iconColor: const Color(0xFF6D28D9),
                    cardBg: const Color(0xFFF5F3FF),
                    cardBorder: const Color(0xFFDDD6FE),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Leave Form Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE7E5E4)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'LEAVE FORM',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: Color(0xFF6D28D9),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Apply Leave',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111111),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Apply for paid or sick leave with a reason and date range. Admins can review company leave requests from the same page.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF525252),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),

                  if (successMessage != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F3FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFDDD6FE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Color(0xFF6D28D9),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              successMessage!,
                              style: const TextStyle(
                                color: Color(0xFF6D28D9),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (error != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F3FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFDDD6FE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Color(0xFF4C1D95),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              error!,
                              style: const TextStyle(
                                color: Color(0xFF4C1D95),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Leave Type
                  const Text(
                    'Leave Type',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF404040),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFD4D4D4)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: leaveType,
                        isExpanded: true,
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Color(0xFF525252),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'PAID',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.description_outlined,
                                  color: Color(0xFF6D28D9),
                                  size: 18,
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Paid Leave',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF262626),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'SICK',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.healing_outlined,
                                  color: Color(0xFF6D28D9),
                                  size: 18,
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Sick Leave',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF262626),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => leaveType = val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Start Date
                  const Text(
                    'Start Date',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF404040),
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: _pickStartDate,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFD4D4D4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: Color(0xFF6D28D9),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _formatDMY(startDate),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF262626),
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.calendar_month_outlined,
                            size: 18,
                            color: Color(0xFF525252),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // End Date
                  const Text(
                    'End Date',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF404040),
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: _pickEndDate,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFD4D4D4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: Color(0xFF6D28D9),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _formatDMY(endDate),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF262626),
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.calendar_month_outlined,
                            size: 18,
                            color: Color(0xFF525252),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Reason
                  const Text(
                    'Reason',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF404040),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: reasonController,
                    minLines: 3,
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText: 'Write a short reason for the leave request',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF8A8A8A),
                      ),
                      prefixIcon: const Padding(
                        padding: EdgeInsets.only(bottom: 40),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: Color(0xFF6D28D9),
                        ),
                      ),
                      contentPadding: const EdgeInsets.all(14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFD4D4D4)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFD4D4D4)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Color(0xFF6D28D9),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Apply Leave Button
                  InkWell(
                    onTap: submitting ? null : _applyLeave,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF6D28D9), Color(0xFF6D28D9)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF6D28D9)
                                .withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (submitting) ...[
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            submitting ? 'Submitting...' : 'Apply Leave',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Leave History Section
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE7E5E4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'LEAVE HISTORY',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                              color: Color(0xFF6D28D9),
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'My Requests',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF111111),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F5F4),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE7E5E4)),
                        ),
                        child: Text(
                          '${leaves.length} total request${leaves.length == 1 ? '' : 's'}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF525252),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (leaves.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: const [
                          Icon(
                            Icons.event_available_outlined,
                            size: 36,
                            color: Color(0xFF8A8A8A),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'No leave requests yet',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF525252),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: leaves.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final item = leaves[i];
                        final status = (item['status']?.toString() ?? 'PENDING')
                            .toUpperCase();
                        final type = item['leaveType']?.toString() ?? 'PAID';
                        final start = item['startDate']?.toString() ?? '';
                        final end = item['endDate']?.toString() ?? '';
                        final reason = item['reason']?.toString() ?? '';

                        Color statusBg;
                        Color statusColor;
                        switch (status) {
                          case 'APPROVED':
                            statusBg = const Color(0xFFF5F3FF);
                            statusColor = const Color(0xFF6D28D9);
                            break;
                          case 'REJECTED':
                            statusBg = const Color(0xFFF5F3FF);
                            statusColor = const Color(0xFF4C1D95);
                            break;
                          default:
                            statusBg = const Color(0xFFF5F3FF);
                            statusColor = const Color(0xFF6D28D9);
                        }

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFAFAFA),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE7E5E4)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF5F3FF),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      type == 'PAID'
                                          ? 'Paid Leave'
                                          : 'Sick Leave',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF6D28D9),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusBg,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: statusColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.date_range_outlined,
                                    size: 14,
                                    color: Color(0xFF525252),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '$start → $end',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF111111),
                                    ),
                                  ),
                                ],
                              ),
                              if (reason.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  reason,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF525252),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _buildLeaveStatCard({
    required String label,
    required String value,
    required String detail,
    required Color labelColor,
    required Color valueColor,
    required IconData icon,
    required Color iconColor,
    required Color cardBg,
    required Color cardBorder,
  }) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: cardBg,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: labelColor,
              ),
            ),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: cardBorder),
              ),
              child: Icon(icon, size: 16, color: iconColor),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          detail,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF525252),
            height: 1.3,
          ),
        ),
      ],
    ),
  );
}

class LiveDataUnavailableScreen extends StatelessWidget {
  const LiveDataUnavailableScreen({required this.moduleName, super.key});
  final String moduleName;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 48,
            color: Color(0xFF8A8A8A),
          ),
          const SizedBox(height: 15),
          Text(
            '$moduleName is not connected yet',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'No static or sample records are shown. This screen will populate when its live /api/v1 endpoint is available.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF525252), height: 1.45),
          ),
        ],
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: const Color(0xFF6D28D9)),
        const SizedBox(width: 11),
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF525252),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _LiveMetric extends StatelessWidget {
  const _LiveMetric(
    this.label,
    this.value,
    this.icon,
    this.color, {
    this.onTap,
  });
  final String label, value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 122),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, color: color),
                    if (onTap != null)
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 12,
                        color: color.withValues(alpha: 0.6),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFF5F3FF),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: const Color(0xFF4C1D95),
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Center(child: Text(text)),
    ),
  );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard(this.text, this.retry);
  final String text;
  final Future<void> Function() retry;
  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFFF5F3FF),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Text(text, style: const TextStyle(color: Color(0xFF4C1D95))),
          TextButton.icon(
            onPressed: retry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}
