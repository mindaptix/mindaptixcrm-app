import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/mindaptix_v1_api.dart';

const _purple = Color(0xFF6D28D9);
const _lightPurple = Color(0xFFF5F3FF);

class V1AttendanceHistoryScreen extends StatefulWidget {
  const V1AttendanceHistoryScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<V1AttendanceHistoryScreen> createState() =>
      _V1AttendanceHistoryScreenState();
}

class _V1AttendanceHistoryScreenState extends State<V1AttendanceHistoryScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, dynamic>? data;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final result = await widget.client.getAttendanceHistory(
      month: '${month.year}-${month.month.toString().padLeft(2, '0')}',
    );
    if (!mounted) return;
    setState(() {
      data = result.data;
      error = result.error;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final summary = data?['summary'] as Map<String, dynamic>?;
    final records = (data?['records'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance history')),
      body: _Page(
        title: '${_monthName(month.month)} ${month.year}',
        action: IconButton(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: month,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
              helpText: 'Select any day in the month',
            );
            if (picked != null) {
              month = DateTime(picked.year, picked.month);
              await _load();
            }
          },
          icon: const Icon(Icons.calendar_month_outlined),
        ),
        child: _AsyncBody(
          loading: loading,
          error: error,
          onRetry: _load,
          empty: data == null,
          emptyText: 'No attendance data is available.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (summary != null)
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _Metric('Marked days', '${summary['markedDays'] ?? 0}'),
                    _Metric('Completed', '${summary['completedDays'] ?? 0}'),
                    _Metric('Late days', '${summary['lateDays'] ?? 0}'),
                    _Metric('Half days', '${summary['halfDays'] ?? 0}'),
                  ],
                ),
              const SizedBox(height: 18),
              if (records.isEmpty)
                const _EmptyText('No attendance records for this month.')
              else
                ...records.map(
                  (item) => _DataCard(
                    icon: Icons.calendar_today_outlined,
                    title: item['dateKey']?.toString() ?? 'Attendance',
                    subtitle:
                        '${_time(item['checkInAt'])} – ${_time(item['checkOutAt'])} • ${item['workMode'] ?? ''}',
                    trailing: item['status']?.toString() ?? '',
                    detail:
                        '${item['workedMinutes'] ?? 0} minutes worked${item['isLate'] == true ? ' • Late' : ''}',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class V1RegularizationsScreen extends StatefulWidget {
  const V1RegularizationsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<V1RegularizationsScreen> createState() =>
      _V1RegularizationsScreenState();
}

class _V1RegularizationsScreenState extends State<V1RegularizationsScreen> {
  List<Map<String, dynamic>> requests = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await widget.client.getRegularizations();
    if (!mounted) return;
    setState(() {
      requests = result.data ?? [];
      error = result.error;
      loading = false;
    });
  }

  Future<void> _create() async {
    var date = DateTime.now();
    var workMode = 'OFFICE';
    final checkIn = TextEditingController(text: '09:30');
    final checkOut = TextEditingController(text: '18:30');
    final reason = TextEditingController();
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
            MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Request attendance correction',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_outlined),
                  label: Text(_date(date)),
                  onPressed: () async {
                    final value = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime.now().subtract(
                        const Duration(days: 90),
                      ),
                      lastDate: DateTime.now(),
                    );
                    if (value != null) setModal(() => date = value);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: checkIn,
                        decoration: const InputDecoration(
                          labelText: 'Check-in (HH:mm)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: checkOut,
                        decoration: const InputDecoration(
                          labelText: 'Check-out (HH:mm)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: workMode,
                  decoration: const InputDecoration(labelText: 'Work mode'),
                  items: const ['OFFICE', 'WFH', 'FIELD']
                      .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (value) => workMode = value ?? 'OFFICE',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reason,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Reason'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Submit request'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (submit != true || !mounted) return;
    final result = await widget.client.submitRegularization(
      dateKey: _date(date),
      requestedCheckIn: checkIn.text.trim(),
      requestedCheckOut: checkOut.text.trim(),
      workMode: workMode,
      reason: reason.text.trim(),
    );
    if (!mounted) return;
    _message(result.error ?? 'Attendance correction requested.');
    if (result.isSuccess) {
      setState(() => loading = true);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Attendance corrections',
    action: FilledButton.icon(
      onPressed: _create,
      icon: const Icon(Icons.add),
      label: const Text('New request'),
    ),
    child: _AsyncBody(
      loading: loading,
      error: error,
      onRetry: _load,
      empty: requests.isEmpty,
      emptyText: 'No attendance correction requests yet.',
      child: Column(
        children: requests
            .map(
              (item) => _DataCard(
                icon: Icons.fact_check_outlined,
                title: item['dateKey']?.toString() ?? 'Attendance correction',
                subtitle:
                    '${item['requestedCheckIn'] ?? '--'} – ${item['requestedCheckOut'] ?? '--'} • ${item['workMode'] ?? ''}',
                trailing: item['status']?.toString() ?? 'PENDING',
                detail: item['reason']?.toString() ?? '',
              ),
            )
            .toList(),
      ),
    ),
  );

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
  );
}

class V1SalaryScreen extends StatefulWidget {
  const V1SalaryScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<V1SalaryScreen> createState() => _V1SalaryScreenState();
}

class _V1SalaryScreenState extends State<V1SalaryScreen> {
  Map<String, dynamic>? data;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await widget.client.getSalary();
    if (!mounted) return;
    setState(() {
      data = result.data;
      error = result.error;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final salary = data?['salary'] as Map<String, dynamic>?;
    final projection = data?['projection'] as Map<String, dynamic>?;
    final payslips = (data?['payslips'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return _Page(
      title: 'My salary',
      child: _AsyncBody(
        loading: loading,
        error: error,
        onRetry: _load,
        empty: data == null,
        emptyText: 'Salary details are not available yet.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SalaryHero(
              month:
                  projection?['monthKey']?.toString() ??
                  data?['selectedMonthKey']?.toString() ??
                  'Current month',
              net: _money(
                projection?['projectedNetSalary'] ?? salary?['netSalary'],
              ),
              gross: _money(salary?['grossSalary']),
            ),
            const SizedBox(height: 12),
            if (salary != null)
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _Metric('Basic', _money(salary['basicSalary'])),
                  _Metric('HRA', _money(salary['hra'])),
                  _Metric('Allowances', _money(salary['otherAllowances'])),
                  _Metric('Deductions', _money(salary['otherDeductions'])),
                ],
              ),
            const SizedBox(height: 20),
            const Text(
              'Payslips',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (payslips.isEmpty)
              const _EmptyText('No payslips have been generated yet.')
            else
              ...payslips.map(
                (item) => _DataCard(
                  icon: Icons.receipt_long_outlined,
                  title: item['monthKey']?.toString() ?? 'Payslip',
                  subtitle: _money(item['netSalary'] ?? item['netPay']),
                  trailing: item['status']?.toString() ?? '',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class V1DocumentsScreen extends StatefulWidget {
  const V1DocumentsScreen({required this.client, super.key});
  final MindaptixV1ApiClient client;

  @override
  State<V1DocumentsScreen> createState() => _V1DocumentsScreenState();
}

class _V1DocumentsScreenState extends State<V1DocumentsScreen> {
  List<Map<String, dynamic>> documents = [];
  bool loading = true;
  String? error;

  static const types = [
    'OFFER_LETTER',
    'APPOINTMENT_LETTER',
    'RELIEVING_LETTER',
    'PAN_CARD',
    'AADHAAR_CARD',
    'BANK_DETAILS',
    'EDUCATIONAL_CERTIFICATE',
    'EXPERIENCE_LETTER',
    'AGREEMENT',
    'NDA',
    'OTHER',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await widget.client.getDocuments();
    if (!mounted) return;
    setState(() {
      documents = (result.data?['documents'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      error = result.error;
      loading = false;
    });
  }

  Future<void> _upload() async {
    final picked = await FilePicker.pickFiles();
    final path = picked.isEmpty ? null : picked.single.path;
    if (path == null || !mounted) return;
    var type = 'OTHER';
    final note = TextEditingController();
    final submit = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: StatefulBuilder(
          builder: (context, setModal) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Upload document',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              Text(picked.single.name),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Document type'),
                items: types
                    .map(
                      (v) => DropdownMenuItem(value: v, child: Text(_label(v))),
                    )
                    .toList(),
                onChanged: (value) => setModal(() => type = value ?? 'OTHER'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Upload'),
              ),
            ],
          ),
        ),
      ),
    );
    if (submit != true || !mounted) return;
    final result = await widget.client.uploadDocument(
      documentType: type,
      filePath: path,
      note: note.text.trim(),
    );
    if (!mounted) return;
    _message(result.error ?? 'Document uploaded successfully.');
    if (result.isSuccess) {
      setState(() => loading = true);
      await _load();
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete document?'),
        content: Text(item['fileName']?.toString() ?? 'This document'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final result = await widget.client.deleteDocument(item['id'].toString());
    if (!mounted) return;
    _message(result.error ?? 'Document deleted.');
    if (result.isSuccess) await _load();
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'My documents',
    action: FilledButton.icon(
      onPressed: _upload,
      icon: const Icon(Icons.upload_file_outlined),
      label: const Text('Upload'),
    ),
    child: _AsyncBody(
      loading: loading,
      error: error,
      onRetry: _load,
      empty: documents.isEmpty,
      emptyText: 'No documents uploaded yet.',
      child: Column(
        children: documents
            .map(
              (item) => _DataCard(
                icon: Icons.description_outlined,
                title: item['fileName']?.toString() ?? 'Document',
                subtitle: _label(item['documentType']?.toString() ?? 'OTHER'),
                detail: item['note']?.toString() ?? '',
                trailing: item['expiryDate']?.toString() ?? '',
                onDelete: () => _delete(item),
              ),
            )
            .toList(),
      ),
    ),
  );

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
  );
}

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.child, this.action});
  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async {},
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            ?action,
          ],
        ),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

class _AsyncBody extends StatelessWidget {
  const _AsyncBody({
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.empty,
    required this.emptyText,
    required this.child,
  });
  final bool loading, empty;
  final String? error;
  final VoidCallback onRetry;
  final String emptyText;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Column(
          children: [
            Text(error!, textAlign: TextAlign.center),
            TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      );
    }
    if (empty) return _EmptyText(emptyText);
    return child;
  }
}

class _DataCard extends StatelessWidget {
  const _DataCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.detail = '',
    this.trailing = '',
    this.onDelete,
  });
  final IconData icon;
  final String title, subtitle, detail, trailing;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _lightPurple,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _purple),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: Color(0xFF525252)),
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(detail),
                ],
              ],
            ),
          ),
          if (trailing.isNotEmpty)
            Text(
              trailing,
              style: const TextStyle(
                color: _purple,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (onDelete != null)
            IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
    ),
  );
}

class _SalaryHero extends StatelessWidget {
  const _SalaryHero({
    required this.month,
    required this.net,
    required this.gross,
  });
  final String month, net, gross;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: _purple,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(month, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        Text(
          net,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          'Projected net pay • Gross $gross',
          style: const TextStyle(color: Colors.white70),
        ),
      ],
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
    width: (MediaQuery.sizeOf(context).width - 42) / 2,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFE5E5E5)),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF525252))),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class _EmptyText extends StatelessWidget {
  const _EmptyText(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFE5E5E5)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(text, textAlign: TextAlign.center),
  );
}

String _date(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String _money(dynamic value) {
  final amount = num.tryParse(value?.toString() ?? '') ?? 0;
  return '₹${amount.toStringAsFixed(0)}';
}

String _label(String value) => value
    .toLowerCase()
    .split('_')
    .map(
      (part) =>
          part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}',
    )
    .join(' ');

String _time(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return '--';
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${date.hour >= 12 ? 'PM' : 'AM'}';
}

String _monthName(int month) => const [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
][month - 1];
