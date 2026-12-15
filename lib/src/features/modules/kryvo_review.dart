import 'package:flutter/material.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui/kit.dart';

/// Kryvo is the CRM's AI reviewer. It checks completed tasks automatically (commits, proof
/// links, red flags) and, on request, checks a DSR's claims against GitHub commits.
/// Its verdict is advisory: the Super Admin still accepts or rejects.

String _verdictLabel(String status) => switch (status) {
  'VERIFIED' => 'Verified by Kryvo',
  'NEEDS_REVIEW' => 'Needs your review',
  'SUSPICIOUS' => 'Suspicious',
  'RUNNING' || 'PENDING' => 'Kryvo is checking…',
  'ERROR' => 'Check failed',
  _ => labelize(status),
};

class _KryvoHeader extends StatelessWidget {
  const _KryvoHeader({required this.title, required this.status, this.score});
  final String title;
  final String status;
  final num? score;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = AppColors.forStatus(status);
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _verdictLabel(status),
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
        if (score != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${score!.round()}/100',
              style: TextStyle(color: fg, fontWeight: FontWeight.w800),
            ),
          ),
      ],
    );
  }
}

/// Task completion check (shown to Super Admin and Admin on a task's detail sheet).
class TaskVerificationPanel extends StatelessWidget {
  const TaskVerificationPanel({
    required this.verification,
    this.onRecheck,
    super.key,
  });
  final Json verification;

  /// Super Admin only, for tasks waiting for closure.
  final VoidCallback? onRecheck;

  @override
  Widget build(BuildContext context) {
    final status = str(verification['status'], 'PENDING');
    final flags = listOf(verification['flags']);
    final findings = stringsOf(verification['findings']);
    final commits = listOf(verification['commits']);
    final urls = listOf(verification['urlsChecked']);
    final score = verification['score'] == null
        ? null
        : numOf(verification['score']);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _KryvoHeader(title: 'Kryvo task check', status: status, score: score),
          if (str(verification['summary']).isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              str(verification['summary']),
              style: const TextStyle(height: 1.45),
            ),
          ],
          if (flags.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final flag in flags)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.flag_rounded,
                      size: 16,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        str(flag['message']),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (findings.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final finding in findings)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $finding',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
          if (commits.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${commits.length} commit(s) found',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            for (final c in commits.take(5))
              Text(
                '${str(c['sha']).length > 7 ? str(c['sha']).substring(0, 7) : str(c['sha'])} · ${str(c['message']).split('\n').first}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
          ],
          if (urls.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final u in urls)
              Text(
                '${boolOf(u['ok']) ? '✓' : '✗'} ${str(u['title'], str(u['url']))}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
          ],
          if (str(verification['error']).isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              str(verification['error']),
              style: const TextStyle(color: AppColors.danger, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            [
              if (!boolOf(verification['aiAvailable']) &&
                  status != 'PENDING' &&
                  status != 'RUNNING')
                'Kryvo was unavailable, rules only',
              if (str(verification['checkedAt']).isNotEmpty)
                'Checked ${fmtDate(verification['checkedAt'], withTime: true)}',
              'Advisory: you still accept or reject',
            ].join(' · '),
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
          if (onRecheck != null) ...[
            const SizedBox(height: 10),
            SmallButton(
              label: 'Re-check with Kryvo',
              icon: Icons.refresh_rounded,
              onPressed: onRecheck,
            ),
          ],
        ],
      ),
    );
  }
}

/// Kryvo evidence review of a DSR (Super Admin / Admin). Compares the DSR's claims with the
/// GitHub commits from that day.
class DsrKryvoReview extends StatefulWidget {
  const DsrKryvoReview({required this.client, required this.dsrId, super.key});
  final MindaptixV1ApiClient client;
  final String dsrId;

  @override
  State<DsrKryvoReview> createState() => _DsrKryvoReviewState();
}

class _DsrKryvoReviewState extends State<DsrKryvoReview> {
  Json? _result;
  String _error = '';
  List<String> _missing = const [];
  bool _loading = true;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final response = await widget.client.getDsrAiReview(widget.dsrId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (response.isSuccess) {
        final data = response.data!;
        _result = data['result'] is Json ? data['result'] as Json : null;
        _running = boolOf(data['running']);
        _error = str(data['error']);
        _missing = stringsOf(data['missingConfiguration']);
      } else {
        _error = response.error ?? '';
      }
    });
  }

  Future<void> _run() async {
    final confirmed = await confirmDialog(
      context,
      title: 'Run Kryvo review?',
      message: 'Kryvo will compare this DSR with the GitHub commits from that day. Confirm the GitHub username in the DSR belongs to this employee. This can take up to 3 minutes.',
      confirmLabel: 'Run review',
    );
    if (!confirmed) return;
    setState(() {
      _running = true;
      _error = '';
    });
    final response = await widget.client.runDsrAiReview(
      widget.dsrId,
      refresh: _result != null,
    );
    if (!mounted) return;
    setState(() {
      _running = false;
      if (response.isSuccess) {
        _result = response.data;
      } else {
        _error = response.error ?? 'Review failed';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Panel(
        child: Padding(
          padding: EdgeInsets.all(8),
          child: LinearProgressIndicator(),
        ),
      );
    }
    final result = _result;
    final assessments = listOf(result?['assessments']);
    final assessment = assessments.isEmpty
        ? <String, dynamic>{}
        : assessments.first;
    final status = result == null
        ? (_running ? 'RUNNING' : 'NOT REVIEWED')
        : str(result['status']).toUpperCase();
    final claims = listOf(assessment['claims']);
    final warnings = [
      ...stringsOf(result?['warnings']),
      ...stringsOf(assessment['limitations']),
    ];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _KryvoHeader(
            title: 'Kryvo evidence review',
            status: status,
            score: assessment['score'] == null
                ? null
                : numOf(assessment['score']),
          ),
          if (_missing.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Server setup needed: ${_missing.join(', ')}',
              style: const TextStyle(
                color: AppColors.warning,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: 10),
            Text(
              str(assessment['summary'], 'No summary.'),
              style: const TextStyle(height: 1.45),
            ),
            const SizedBox(height: 8),
            Text(
              '${listOf(result['commits']).length} commit(s) · ${str(result['repository'])}${str(result['branch']).isEmpty ? '' : ' @ ${str(result['branch'])}'} · coverage ${labelize(assessment['coverage'])}',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            if (claims.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final claim in claims)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Pill(
                        switch (str(claim['assessment'])) {
                          'supported' => 'Supported',
                          'partial' => 'Partial',
                          _ => 'Missing',
                        },
                        status: switch (str(claim['assessment'])) {
                          'supported' => 'APPROVED',
                          'partial' => 'PENDING',
                          _ => 'MISSING',
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              str(claim['claim']),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            if (str(claim['evidence']).isNotEmpty)
                              Text(
                                str(claim['evidence']),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            for (final warning in warnings.take(4))
              Text(
                '⚠ $warning',
                style: const TextStyle(fontSize: 12, color: AppColors.warning),
              ),
            const SizedBox(height: 6),
            Text(
              'Reviewed ${fmtDate(result['reviewedAt'], withTime: true)} · A full day of work cannot be proven from commits alone.',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textMuted,
              ),
            ),
          ] else if (!_running) ...[
            const SizedBox(height: 10),
            const Text(
              'Not reviewed yet. Kryvo checks the claims in this DSR against the GitHub commits from that day.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _error,
              style: const TextStyle(color: AppColors.danger, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 12),
          _running
              ? const Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Kryvo is reviewing… this can take a few minutes',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ],
                )
              : SmallButton(
                  label: result == null ? 'Run Kryvo review' : 'Run again',
                  icon: Icons.auto_awesome_rounded,
                  filled: result == null,
                  onPressed: _missing.isNotEmpty ? null : _run,
                ),
        ],
      ),
    );
  }
}
