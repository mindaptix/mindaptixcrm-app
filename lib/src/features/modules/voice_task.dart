import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui/kit.dart';

/// Super Admin: speak a task ("Vishal ke liye ABC project par login page fix karne ka
/// task banao, kal shaam 6 baje tak"). Kryvo AI fills in the person, project, title and
/// deadline; the admin checks it once and taps Assign. Returns true when a task was created.
Future<bool> showVoiceTaskSheet(
  BuildContext context,
  MindaptixV1ApiClient client,
) async {
  final created = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _VoiceTaskSheet(client: client),
  );
  return created == true;
}

enum _Phase { speak, reading, review, saving }

class _VoiceTaskSheet extends StatefulWidget {
  const _VoiceTaskSheet({required this.client});
  final MindaptixV1ApiClient client;

  @override
  State<_VoiceTaskSheet> createState() => _VoiceTaskSheetState();
}

class _VoiceTaskSheetState extends State<_VoiceTaskSheet> {
  final _speech = SpeechToText();
  final _command = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();

  _Phase _phase = _Phase.speak;
  bool _speechReady = false;
  bool _listening = false;
  String _locale = 'hi_IN';
  String? _error;

  List<Json> _people = [];
  List<Json> _projects = [];
  List<String> _warnings = [];
  List<String> _labels = [];
  String _employeeId = '';
  String _projectId = '';
  String _priority = 'MEDIUM';
  String _dueDate = '';
  String _dueTime = '19:00';

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  @override
  void dispose() {
    _speech.cancel();
    _command.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    try {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          final listening = status == SpeechToText.listeningStatus;
          if (listening != _listening) setState(() => _listening = listening);
        },
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            if (error.errorMsg != 'error_speech_timeout' &&
                error.errorMsg != 'error_no_match') {
              _error =
                  'Mic error: ${error.errorMsg}. You can type the task too.';
            }
          });
        },
      );
    } catch (_) {
      _speechReady = false;
    }
    if (!mounted) return;
    if (!_speechReady) {
      setState(
        () => _error = 'Voice is not available on this phone (mic permission or speech service). Type the task below.',
      );
      return;
    }
    setState(() {});
    _startListening();
  }

  Future<void> _startListening() async {
    if (!_speechReady) return;
    setState(() => _error = null);
    final before = _command.text.trim();
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: _locale,
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 4),
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
      ),
      onResult: (SpeechRecognitionResult result) {
        if (!mounted) return;
        final words = result.recognizedWords.trim();
        _command.text = before.isEmpty ? words : '$before $words';
        _command.selection = TextSelection.collapsed(
          offset: _command.text.length,
        );
        setState(() {});
      },
    );
    if (mounted) setState(() => _listening = true);
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (mounted) setState(() => _listening = false);
  }

  Future<void> _read() async {
    final text = _command.text.trim();
    if (text.length < 5) {
      setState(() => _error = 'Say who the task is for and what to do.');
      return;
    }
    if (_listening) await _stopListening();
    setState(() {
      _phase = _Phase.reading;
      _error = null;
    });
    final result = await widget.client.voiceTask({'text': text});
    if (!mounted) return;
    if (!result.isSuccess) {
      setState(() {
        _phase = _Phase.speak;
        _error = result.error;
      });
      return;
    }
    final draft = mapOf(result.data?['draft']);
    _people = listOf(draft['people']);
    _projects = listOf(draft['projects']);
    _employeeId = str(mapOf(draft['employee'])['id']);
    _projectId = str(mapOf(draft['project'])['id']);
    _title.text = str(draft['title']);
    _description.text = str(draft['description']);
    _dueDate = str(draft['dueDate']);
    _dueTime = str(draft['dueTime'], '19:00');
    _priority = str(draft['priority'], 'MEDIUM');
    _labels = stringsOf(draft['labels']);
    _warnings = stringsOf(draft['warnings']);
    setState(() => _phase = _Phase.review);
  }

  Future<void> _assign() async {
    if (_employeeId.isEmpty) {
      setState(() => _error = 'Pick the employee.');
      return;
    }
    setState(() {
      _phase = _Phase.saving;
      _error = null;
    });
    final result = await widget.client.voiceTask({
      'create': true,
      'employeeId': _employeeId,
      'projectId': _projectId,
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'dueDate': _dueDate,
      'dueTime': _dueTime,
      'priority': _priority,
      'labels': _labels,
    });
    if (!mounted) return;
    if (!result.isSuccess) {
      setState(() {
        _phase = _Phase.review;
        _error = result.error;
      });
      return;
    }
    showToast(context, str(result.data?['success'], 'Task assigned.'));
    Navigator.of(context).pop(true);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_dueDate) ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 730)),
    );
    if (picked == null) return;
    setState(
      () => _dueDate =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}',
    );
  }

  Future<void> _pickTime() async {
    final parts = _dueTime.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 19,
        minute: int.tryParse(parts.last) ?? 0,
      ),
    );
    if (picked == null) return;
    setState(
      () => _dueTime =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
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
          Row(
            children: [
              const Icon(Icons.graphic_eq_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Voice task',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                ),
              ),
              if (_phase == _Phase.review || _phase == _Phase.saving)
                TextButton.icon(
                  onPressed: _phase == _Phase.saving
                      ? null
                      : () => setState(() => _phase = _Phase.speak),
                  icon: const Icon(Icons.mic_none_rounded, size: 18),
                  label: const Text('Speak again'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (_phase == _Phase.speak || _phase == _Phase.reading)
            ..._speakView()
          else
            ..._reviewView(),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(color: AppColors.danger, fontSize: 13),
            ),
          ],
        ],
      ),
    ),
  );

  List<Widget> _speakView() {
    final reading = _phase == _Phase.reading;
    return [
      const Text(
        'Bolo: "Vishal ke liye ABC project par login page fix karne ka task, kal shaam 6 baje tak"',
        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
      ),
      const SizedBox(height: 14),
      Center(
        child: SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'hi_IN', label: Text('हिंदी')),
            ButtonSegment(value: 'en_IN', label: Text('English')),
          ],
          selected: {_locale},
          onSelectionChanged: reading
              ? null
              : (value) async {
                  final wasListening = _listening;
                  if (wasListening) await _stopListening();
                  setState(() => _locale = value.first);
                  if (wasListening) _startListening();
                },
        ),
      ),
      const SizedBox(height: 18),
      Center(
        child: GestureDetector(
          onTap: reading || !_speechReady
              ? null
              : (_listening ? _stopListening : _startListening),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: _listening ? 92 : 80,
            height: _listening ? 92 : 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _listening
                  ? AppColors.danger
                  : (_speechReady ? AppColors.primary : Colors.grey),
              boxShadow: [
                if (_listening)
                  BoxShadow(
                    color: AppColors.danger.withValues(alpha: 0.35),
                    blurRadius: 24,
                    spreadRadius: 6,
                  ),
              ],
            ),
            child: Icon(
              _listening ? Icons.stop_rounded : Icons.mic_rounded,
              color: Colors.white,
              size: 38,
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Center(
        child: Text(
          _listening
              ? 'Listening… tap to stop'
              : (_speechReady ? 'Tap the mic to speak' : 'Type the task'),
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _command,
        minLines: 2,
        maxLines: 5,
        enabled: !reading,
        decoration: const InputDecoration(
          labelText: 'What you said (you can edit)',
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: reading || _command.text.trim().length < 5 ? null : _read,
        icon: reading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.auto_awesome_rounded),
        label: Text(reading ? 'Kryvo is reading…' : 'Make task'),
      ),
    ];
  }

  List<Widget> _reviewView() {
    final saving = _phase == _Phase.saving;
    return [
      Text(
        '"${_command.text.trim()}"',
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12.5,
          fontStyle: FontStyle.italic,
        ),
      ),
      for (final warning in _warnings)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            warning,
            style: const TextStyle(color: AppColors.warning, fontSize: 12.5),
          ),
        ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: _employeeId.isEmpty ? null : _employeeId,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Assign to',
          prefixIcon: Icon(Icons.person_outline_rounded),
        ),
        items: [
          for (final p in _people)
            DropdownMenuItem(
              value: str(p['id']),
              child: Text(str(p['fullName']), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: saving ? null : (v) => setState(() => _employeeId = v ?? ''),
      ),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: _projectId,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Project',
          prefixIcon: Icon(Icons.folder_outlined),
        ),
        items: [
          const DropdownMenuItem(value: '', child: Text('No project')),
          for (final p in _projects)
            DropdownMenuItem(
              value: str(p['id']),
              child: Text(str(p['name']), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: saving ? null : (v) => setState(() => _projectId = v ?? ''),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _title,
        enabled: !saving,
        decoration: const InputDecoration(labelText: 'Title'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _description,
        enabled: !saving,
        minLines: 3,
        maxLines: 6,
        decoration: const InputDecoration(labelText: 'What needs to be done'),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: saving ? null : _pickDate,
              icon: const Icon(Icons.event_rounded, size: 18),
              label: Text(fmtDate(_dueDate)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: saving ? null : _pickTime,
              icon: const Icon(Icons.schedule_rounded, size: 18),
              label: Text(_dueTime),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'LOW', label: Text('Low')),
          ButtonSegment(value: 'MEDIUM', label: Text('Medium')),
          ButtonSegment(value: 'HIGH', label: Text('High')),
        ],
        selected: {_priority},
        onSelectionChanged: saving
            ? null
            : (value) => setState(() => _priority = value.first),
      ),
      if (_labels.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (final label in _labels)
              Chip(
                label: Text(label),
                visualDensity: VisualDensity.compact,
                onDeleted: saving
                    ? null
                    : () => setState(() => _labels.remove(label)),
              ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: saving ? null : _assign,
        icon: saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.send_rounded),
        label: Text(saving ? 'Assigning…' : 'Assign task'),
      ),
    ];
  }
}
