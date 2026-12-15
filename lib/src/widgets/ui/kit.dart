import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/mindaptix_v1_api.dart';
import '../../theme/app_colors.dart';
import '../common/app_skeleton.dart';

// ─────────────────────────────────────────────────────────────
// Data helpers for the loosely-typed JSON the CRM API returns.
// ─────────────────────────────────────────────────────────────

typedef Json = Map<String, dynamic>;

String str(Object? value, [String fallback = '']) {
  if (value == null) return fallback;
  final text = value.toString();
  return text.isEmpty || text == 'null' ? fallback : text;
}

num numOf(Object? value) =>
    value is num ? value : num.tryParse(str(value)) ?? 0;

bool boolOf(Object? value) => value == true || str(value) == 'true';

List<Json> listOf(Object? value) =>
    (value as List<dynamic>? ?? const []).whereType<Json>().toList();

List<String> stringsOf(Object? value) =>
    (value as List<dynamic>? ?? const []).map((e) => e.toString()).toList();

Json mapOf(Object? value) => value is Json ? value : <String, dynamic>{};

/// PAID_LEAVE → Paid Leave
String labelize(Object? raw) {
  final text = str(raw);
  if (text.isEmpty) return '';
  return text
      .replaceAll('_', ' ')
      .toLowerCase()
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

const _months = [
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

/// "2026-12-15" or ISO → "15 Dec 2026" (local time for ISO timestamps).
String fmtDate(Object? raw, {bool withTime = false}) {
  final text = str(raw);
  if (text.isEmpty) return '—';
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return text;
  final date = text.length > 10 ? parsed.toLocal() : parsed;
  final base = '${date.day} ${_months[date.month - 1]} ${date.year}';
  if (!withTime || text.length <= 10) return base;
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '$base, $hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
}

String fmtTime(Object? raw) {
  final text = str(raw);
  if (text.isEmpty) return '—';
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return text;
  final date = parsed.toLocal();
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  return '$hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'}';
}

/// Indian-grouped rupee amount: 125000 → ₹1,25,000
String fmtMoney(Object? raw) {
  final value = numOf(raw).round();
  final negative = value < 0;
  final digits = value.abs().toString();
  String grouped;
  if (digits.length <= 3) {
    grouped = digits;
  } else {
    final last3 = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    grouped = '${parts.join(',')},$last3';
  }
  return '${negative ? '-' : ''}₹$grouped';
}

String fmtMinutes(Object? raw) {
  final minutes = numOf(raw).round();
  if (minutes <= 0) return '0m';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return h == 0 ? '${m}m' : (m == 0 ? '${h}h' : '${h}h ${m}m');
}

String todayKey() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
}

// ─────────────────────────────────────────────────────────────
// Feedback
// ─────────────────────────────────────────────────────────────

void showToast(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: error ? AppColors.danger : AppColors.brandDark,
        content: Row(
          children: [
            Icon(
              error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Runs a CRM action with optional confirmation, shows the server's message, returns success.
Future<bool> runCrmAction(
  BuildContext context,
  MindaptixV1ApiClient client,
  String action,
  Map<String, dynamic> fields, {
  String? confirmTitle,
  String? confirmMessage,
  bool destructive = false,
}) async {
  if (confirmTitle != null) {
    final ok = await confirmDialog(
      context,
      title: confirmTitle,
      message: confirmMessage ?? 'Are you sure?',
      confirmLabel: destructive ? 'Delete' : 'Confirm',
      destructive: destructive,
    );
    if (!ok) return false;
  }
  final result = await client.runAction(action, fields);
  if (!context.mounted) return result.isSuccess;
  showToast(
    context,
    result.isSuccess ? result.data ?? 'Done.' : result.error ?? 'Failed',
    error: !result.isSuccess,
  );
  return result.isSuccess;
}

// ─────────────────────────────────────────────────────────────
// Module loader: fetch, skeleton, error, pull-to-refresh.
// ─────────────────────────────────────────────────────────────

class ModuleView extends StatefulWidget {
  const ModuleView({
    required this.load,
    required this.builder,
    this.skeleton,
    super.key,
  });

  final Future<ApiResult<Json>> Function(bool force) load;
  final Widget Function(
    BuildContext context,
    Json data,
    Future<void> Function() reload,
  )
  builder;
  final Widget? skeleton;

  @override
  State<ModuleView> createState() => _ModuleViewState();
}

class _ModuleViewState extends State<ModuleView> {
  Json? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch(false);
  }

  Future<void> _fetch(bool force) async {
    if (_data == null) setState(() => _loading = true);
    final result = await widget.load(force);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.isSuccess) {
        _data = result.data ?? {};
        _error = null;
      } else {
        _error = result.error ?? 'Something went wrong';
      }
    });
  }

  Future<void> _reload() => _fetch(true);

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) {
      return widget.skeleton ?? AppSkeleton.list();
    }
    if (_data == null) {
      return ErrorState(message: _error ?? 'Could not load', onRetry: _reload);
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _reload,
      child: widget.builder(context, _data!, _reload),
    );
  }
}

/// Standard scrollable page body with consistent padding and bottom inset for the nav bar.
class PageList extends StatelessWidget {
  const PageList({required this.children, this.padding, super.key});
  final List<Widget> children;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: padding ?? const EdgeInsets.fromLTRB(16, 14, 16, 110),
    children: children,
  );
}

// ─────────────────────────────────────────────────────────────
// Building blocks
// ─────────────────────────────────────────────────────────────

class HeroHeader extends StatelessWidget {
  const HeroHeader({
    required this.title,
    required this.subtitle,
    this.eyebrow,
    this.trailing,
    this.bottom,
    super.key,
  });

  final String title;
  final String subtitle;
  final String? eyebrow;
  final Widget? trailing;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: AppColors.heroGradient,
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.16),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (eyebrow != null)
                    Text(
                      eyebrow!.toUpperCase(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 11,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (eyebrow != null) const SizedBox(height: 6),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
        if (bottom != null) ...[const SizedBox(height: 16), bottom!],
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.title, {
    this.action,
    this.onAction,
    this.count,
    super.key,
  });
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final int? count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
        const Spacer(),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
            ),
            child: Text(action!),
          ),
      ],
    ),
  );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {this.status, this.icon, super.key});
  final String text;
  final String? status;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = AppColors.forStatus(status ?? text);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            labelize(text),
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, {this.size = 42, this.imageUrl, super.key});
  final String name;
  final double size;
  final String? imageUrl;

  static const _palette = [
    Color(0xFF6D28D9),
    Color(0xFF2563EB),
    Color(0xFF0891B2),
    Color(0xFF15803D),
    Color(0xFFB45309),
    Color(0xFFDB2777),
  ];

  @override
  Widget build(BuildContext context) {
    final color = _palette[name.hashCode.abs() % _palette.length];
    final url = imageUrl ?? '';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.32),
        image: url.startsWith('http')
            ? DecorationImage(image: NetworkImage(url), fit: BoxFit.cover)
            : null,
      ),
      alignment: Alignment.center,
      child: url.startsWith('http')
          ? null
          : Text(
              initials(name),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: size * 0.36,
              ),
            ),
    );
  }
}

class IconBubble extends StatelessWidget {
  const IconBubble(
    this.icon, {
    this.color = AppColors.primary,
    this.size = 40,
    super.key,
  });
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Icon(icon, color: color, size: size * 0.5),
  );
}

/// A white rounded card with a hairline border.
class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding,
    this.onTap,
    this.margin,
    super.key,
  });
  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin ?? const EdgeInsets.only(bottom: 10),
    child: Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: padding ?? const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// List row used across modules: leading avatar/icon, title, subtitle, meta line and trailing pill.
class EntityTile extends StatelessWidget {
  const EntityTile({
    required this.title,
    this.subtitle,
    this.meta,
    this.leading,
    this.status,
    this.trailing,
    this.onTap,
    this.footer,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? meta;
  final Widget? leading;
  final String? status;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (str(subtitle).isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (str(meta).isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      meta!,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (status != null && status!.isNotEmpty) ...[
              const SizedBox(width: 8),
              Pill(status!),
            ],
            if (trailing != null) ...[const SizedBox(width: 4), trailing!],
          ],
        ),
        if (footer != null) ...[const SizedBox(height: 12), footer!],
      ],
    ),
  );
}

/// Grid of the web's summary cards ({label, value, detail}).
class StatGrid extends StatelessWidget {
  const StatGrid({required this.cards, super.key});
  final List<Json> cards;

  static const _icons = <String, IconData>{
    'attend': Icons.how_to_reg_rounded,
    'present': Icons.how_to_reg_rounded,
    'leave': Icons.beach_access_rounded,
    'task': Icons.task_alt_rounded,
    'project': Icons.folder_rounded,
    'dsr': Icons.summarize_rounded,
    'employee': Icons.groups_rounded,
    'staff': Icons.groups_rounded,
    'salary': Icons.payments_rounded,
    'payroll': Icons.payments_rounded,
    'expense': Icons.receipt_long_rounded,
    'pending': Icons.hourglass_top_rounded,
    'overdue': Icons.warning_amber_rounded,
    'late': Icons.schedule_rounded,
    'absent': Icons.person_off_rounded,
    'paid': Icons.verified_rounded,
    'revenue': Icons.trending_up_rounded,
    'asset': Icons.devices_other_rounded,
  };

  static const _colors = [
    AppColors.primary,
    AppColors.info,
    AppColors.success,
    AppColors.warning,
    AppColors.cyan,
    AppColors.danger,
  ];

  IconData _iconFor(String label) {
    final lower = label.toLowerCase();
    for (final entry in _icons.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return Icons.insights_rounded;
  }

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 560 ? 3 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < cards.length; i++)
              SizedBox(
                width: width,
                child: _StatCard(
                  label: str(cards[i]['label']),
                  value: str(cards[i]['value'], '0'),
                  detail: str(cards[i]['detail']),
                  icon: _iconFor(str(cards[i]['label'])),
                  color: _colors[i % _colors.length],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String detail;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconBubble(icon, color: color, size: 34),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textMuted,
              height: 1.3,
            ),
          ),
        ],
      ],
    ),
  );
}

/// Horizontal filter chips.
class FilterBar extends StatelessWidget {
  const FilterBar({
    required this.options,
    required this.selected,
    required this.onChanged,
    this.counts,
    super.key,
  });

  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;
  final Map<String, int>? counts;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: options.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final option = options[index];
        final active = option == selected;
        final count = counts?[option];
        return ChoiceChip(
          label: Text(
            count == null ? labelize(option) : '${labelize(option)}  $count',
          ),
          selected: active,
          showCheckmark: false,
          onSelected: (_) => onChanged(option),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : AppColors.textSecondary,
          ),
          selectedColor: AppColors.primary,
          backgroundColor: AppColors.surface,
          side: BorderSide(
            color: active ? AppColors.primary : AppColors.border,
          ),
        );
      },
    ),
  );
}

class SearchInput extends StatelessWidget {
  const SearchInput({required this.onChanged, this.hint = 'Search', super.key});
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) => TextField(
    onChanged: onChanged,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted),
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    this.message = '',
    this.icon = Icons.inbox_rounded,
    super.key,
  });
  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
    child: Column(
      children: [
        IconBubble(icon, color: AppColors.textMuted, size: 56),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        if (message.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
        ],
      ],
    ),
  );
}

class ErrorState extends StatelessWidget {
  const ErrorState({required this.message, required this.onRetry, super.key});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      const SizedBox(height: 60),
      const IconBubble(
        Icons.cloud_off_rounded,
        color: AppColors.danger,
        size: 64,
      ),
      const SizedBox(height: 16),
      const Text(
        'Could not load this page',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 18),
      Center(
        child: FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Try again'),
        ),
      ),
    ],
  );
}

/// Label / value row inside detail sheets.
class KeyValue extends StatelessWidget {
  const KeyValue(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
        ),
      ],
    ),
  );
}

class ActionRow extends StatelessWidget {
  const ActionRow({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: children);
}

class SmallButton extends StatelessWidget {
  const SmallButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = AppColors.primary,
    this.filled = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      visualDensity: VisualDensity.compact,
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
      ),
    );
    final child = icon == null
        ? Text(label)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16),
              const SizedBox(width: 5),
              Text(label),
            ],
          );
    return filled
        ? FilledButton(
            onPressed: onPressed,
            style: style.copyWith(
              backgroundColor: WidgetStatePropertyAll(color),
            ),
            child: child,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: style.copyWith(
              foregroundColor: WidgetStatePropertyAll(color),
              side: WidgetStatePropertyAll(
                BorderSide(color: color.withValues(alpha: 0.35)),
              ),
            ),
            child: child,
          );
  }
}

/// Simple horizontal bar for percentages / breakdowns.
class ProgressRow extends StatelessWidget {
  const ProgressRow({
    required this.label,
    required this.value,
    required this.max,
    this.color = AppColors.primary,
    this.trailing,
    super.key,
  });
  final String label;
  final num value;
  final num max;
  final Color color;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final ratio = max <= 0 ? 0.0 : (value / max).clamp(0, 1).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                trailing ?? '$value',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              color: color,
              backgroundColor: color.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

Color parseHexColor(String hex, {Color fallback = AppColors.primary}) {
  final cleaned = hex.replaceAll('#', '');
  if (cleaned.length != 6) return fallback;
  final value = int.tryParse(cleaned, radix: 16);
  return value == null ? fallback : Color(0xFF000000 | value);
}

// ─────────────────────────────────────────────────────────────
// Declarative forms in a bottom sheet.
// ─────────────────────────────────────────────────────────────

enum FieldKind {
  text,
  multiline,
  number,
  email,
  phone,
  password,
  date,
  time,
  month,
  select,
  toggle,
  file,
}

class FieldSpec {
  const FieldSpec(
    this.name,
    this.label, {
    this.kind = FieldKind.text,
    this.required = false,
    this.options = const [],
    this.initial,
    this.hint,
  });

  final String name;
  final String label;
  final FieldKind kind;
  final bool required;

  /// For select: (value, label) pairs.
  final List<(String, String)> options;
  final Object? initial;
  final String? hint;
}

List<(String, String)> enumOptions(List<String> values) => [
  for (final v in values) (v, labelize(v)),
];

/// Shows a form and calls [action] with the values. Returns true when the server accepted it.
Future<bool> showActionForm(
  BuildContext context, {
  required MindaptixV1ApiClient client,
  required String title,
  required String action,
  required List<FieldSpec> fields,
  Map<String, dynamic> hidden = const {},
  String submitLabel = 'Save',
  String? subtitle,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _ActionFormSheet(
      client: client,
      title: title,
      subtitle: subtitle,
      action: action,
      fields: fields,
      hidden: hidden,
      submitLabel: submitLabel,
    ),
  );
  return result ?? false;
}

class _ActionFormSheet extends StatefulWidget {
  const _ActionFormSheet({
    required this.client,
    required this.title,
    required this.action,
    required this.fields,
    required this.hidden,
    required this.submitLabel,
    this.subtitle,
  });

  final MindaptixV1ApiClient client;
  final String title;
  final String? subtitle;
  final String action;
  final List<FieldSpec> fields;
  final Map<String, dynamic> hidden;
  final String submitLabel;

  @override
  State<_ActionFormSheet> createState() => _ActionFormSheetState();
}

class _ActionFormSheetState extends State<_ActionFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _text = {};
  final Map<String, Object?> _values = {};
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final field in widget.fields) {
      switch (field.kind) {
        case FieldKind.select:
          final initial = str(field.initial);
          _values[field.name] = initial.isNotEmpty
              ? initial
              : (field.required && field.options.isNotEmpty
                    ? field.options.first.$1
                    : null);
        case FieldKind.toggle:
          _values[field.name] = boolOf(field.initial);
        case FieldKind.file:
          _values[field.name] = null;
        default:
          _text[field.name] = TextEditingController(text: str(field.initial));
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate(FieldSpec field) async {
    final controller = _text[field.name]!;
    final current = DateTime.tryParse(controller.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    final key =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    controller.text = field.kind == FieldKind.month ? key.substring(0, 7) : key;
  }

  Future<void> _pickTime(FieldSpec field) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (picked == null) return;
    _text[field.name]!.text =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _pickFile(FieldSpec field) async {
    final result = await FilePicker.pickFiles();
    final path = result.isEmpty ? null : result.single.path;
    if (path != null) setState(() => _values[field.name] = path);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final fields = <String, dynamic>{...widget.hidden};
    final files = <String, String>{};
    for (final field in widget.fields) {
      if (field.kind == FieldKind.file) {
        final path = _values[field.name];
        if (path is String) files[field.name] = path;
        if (field.required && path == null) {
          setState(() => _error = '${field.label} is required.');
          return;
        }
      } else if (_text.containsKey(field.name)) {
        fields[field.name] = _text[field.name]!.text.trim();
      } else {
        fields[field.name] = _values[field.name];
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.client.runAction(
      widget.action,
      fields,
      files: files,
    );
    if (!mounted) return;
    if (result.isSuccess) {
      showToast(context, result.data ?? 'Saved.');
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = result.error;
      });
    }
  }

  Widget _field(FieldSpec field) {
    String? validator(String? value) =>
        field.required && (value == null || value.trim().isEmpty)
        ? '${field.label} is required'
        : null;
    switch (field.kind) {
      case FieldKind.select:
        return DropdownButtonFormField<String>(
          initialValue: _values[field.name] as String?,
          isExpanded: true,
          decoration: InputDecoration(labelText: field.label),
          items: [
            for (final option in field.options)
              DropdownMenuItem(
                value: option.$1,
                child: Text(option.$2, overflow: TextOverflow.ellipsis),
              ),
          ],
          validator: (value) =>
              field.required && (value == null || value.isEmpty)
              ? '${field.label} is required'
              : null,
          onChanged: (value) => setState(() => _values[field.name] = value),
        );
      case FieldKind.toggle:
        return SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(
            field.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          value: _values[field.name] == true,
          activeThumbColor: AppColors.primary,
          onChanged: (value) => setState(() => _values[field.name] = value),
        );
      case FieldKind.file:
        final path = _values[field.name] as String?;
        return OutlinedButton.icon(
          onPressed: () => _pickFile(field),
          icon: Icon(
            path == null
                ? Icons.attach_file_rounded
                : Icons.check_circle_rounded,
          ),
          label: Text(
            path == null ? field.label : path.split('/').last,
            overflow: TextOverflow.ellipsis,
          ),
        );
      case FieldKind.date:
      case FieldKind.month:
      case FieldKind.time:
        final isTime = field.kind == FieldKind.time;
        return TextFormField(
          controller: _text[field.name],
          readOnly: true,
          validator: validator,
          onTap: () => isTime ? _pickTime(field) : _pickDate(field),
          decoration: InputDecoration(
            labelText: field.label,
            hintText:
                field.hint ??
                (isTime
                    ? 'HH:MM'
                    : (field.kind == FieldKind.month
                          ? 'YYYY-MM'
                          : 'YYYY-MM-DD')),
            suffixIcon: Icon(
              isTime ? Icons.schedule_rounded : Icons.calendar_month_rounded,
            ),
          ),
        );
      default:
        return TextFormField(
          controller: _text[field.name],
          validator: validator,
          obscureText: field.kind == FieldKind.password,
          minLines: field.kind == FieldKind.multiline ? 3 : 1,
          maxLines: field.kind == FieldKind.multiline ? 6 : 1,
          keyboardType: switch (field.kind) {
            FieldKind.number => const TextInputType.numberWithOptions(
              decimal: true,
            ),
            FieldKind.email => TextInputType.emailAddress,
            FieldKind.phone => TextInputType.phone,
            FieldKind.multiline => TextInputType.multiline,
            _ => TextInputType.text,
          },
          decoration: InputDecoration(
            labelText: field.label,
            hintText: field.hint,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Form(
      key: _formKey,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(
            widget.title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          if (widget.subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              widget.subtitle!,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: 18),
          for (final field in widget.fields) ...[
            _field(field),
            const SizedBox(height: 12),
          ],
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(widget.submitLabel),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Bottom sheet with a title and arbitrary content (detail views).
Future<void> showDetailSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<Widget> children,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.7,
    minChildSize: 0.4,
    maxChildSize: 0.95,
    builder: (context, controller) => ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  ),
);
