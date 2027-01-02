import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Allowed status actions a doctor can apply to an appointment.
List<String> allowedDoctorActions(String status) {
  switch (status.toLowerCase()) {
    case 'pending':
      return const ['confirmed', 'cancelled'];
    case 'confirmed':
      return const ['completed', 'cancelled'];
    default:
      return const [];
  }
}

String actionLabel(String nextStatus) {
  switch (nextStatus) {
    case 'confirmed':
      return 'Accept';
    case 'completed':
      return 'Complete';
    case 'cancelled':
      return 'Cancel';
    default:
      return nextStatus;
  }
}

/// Fast Doctor Home Dashboard loading stats and appointments in parallel (`Future.wait`),
/// with direct Accept / Complete / Cancel controls.
class DoctorHomeTab extends StatefulWidget {
  final String userName;
  final String? userId;
  final VoidCallback onOpenReview;
  final VoidCallback onOpenMessages;

  const DoctorHomeTab({
    super.key,
    required this.userName,
    required this.userId,
    required this.onOpenReview,
    required this.onOpenMessages,
  });

  @override
  State<DoctorHomeTab> createState() => _DoctorHomeTabState();
}

class _DoctorHomeTabState extends State<DoctorHomeTab> {
  bool _loading = false;
  int _todayCount = 0;
  int _pendingCount = 0;
  int _sharedReportsCount = 0;
  List<Map<String, dynamic>> _appointments = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    final uid = widget.userId;
    if (uid == null || uid.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
      final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59).toUtc().toIso8601String();

      final results = await Future.wait<dynamic>([
        client
            .from('appointments')
            .select('id, patient_id, appointment_date, reason, status, reports_shared')
            .eq('doctor_id', uid)
            .order('appointment_date', ascending: true)
            .limit(20),
        client
            .from('appointments')
            .select('id')
            .eq('doctor_id', uid)
            .gte('appointment_date', startOfDay)
            .lte('appointment_date', endOfDay)
            .count(CountOption.exact),
        client
            .from('appointments')
            .select('id')
            .eq('doctor_id', uid)
            .eq('status', 'pending')
            .count(CountOption.exact),
        client
            .from('reports')
            .select('id')
            .eq('doctor_id', uid)
            .count(CountOption.exact),
      ]);

      final rows = (results[0] as List<dynamic>).whereType<Map<String, dynamic>>().toList();
      final todayRes = results[1] as PostgrestResponse;
      final pendingRes = results[2] as PostgrestResponse;
      final reportsRes = results[3] as PostgrestResponse;

      if (!mounted) return;
      setState(() {
        _appointments = rows;
        _todayCount = todayRes.count;
        _pendingCount = pendingRes.count;
        _sharedReportsCount = reportsRes.count;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Failed to load doctor dashboard. Pull to retry.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateStatus(String appointmentId, String nextStatus) async {
    try {
      await Supabase.instance.client
          .from('appointments')
          .update({'status': nextStatus})
          .eq('id', appointmentId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Appointment marked as $nextStatus.')),
      );
      _loadDashboard();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update appointment status.')),
        );
      }
    }
  }

  String _formatDate(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month}/${dt.year} • $hh:$mm';
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final doctorName = widget.userName.replaceFirst(RegExp(r'^Dr\.?\s*', caseSensitive: false), '');
    final hasPending = _pendingCount > 0;
    const amber = Color(0xFFD97706);

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Deep teal hero card matching Option A Doctor Home mockup
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_greeting()}, Dr. $doctorName',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _loading
                      ? 'Refreshing your schedule…'
                      : '$_todayCount visit${_todayCount == 1 ? '' : 's'} today • $_pendingCount pending request${_pendingCount == 1 ? '' : 's'}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ),
          Row(
            children: [
              Expanded(
                child: _DoctorStat(
                  label: 'Today',
                  value: _loading ? '…' : '$_todayCount',
                  icon: Icons.today,
                  accent: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DoctorStat(
                  label: 'Pending',
                  value: _loading ? '…' : '$_pendingCount',
                  icon: Icons.hourglass_top,
                  accent: hasPending ? amber : theme.colorScheme.primary,
                  highlighted: hasPending,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DoctorStat(
                  label: 'Reports',
                  value: _loading ? '…' : '$_sharedReportsCount',
                  icon: Icons.assignment_outlined,
                  accent: theme.colorScheme.secondary,
                  onTap: widget.onOpenReview,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.tonalIcon(
                onPressed: widget.onOpenReview,
                icon: const Icon(Icons.description_outlined, size: 18),
                label: const Text('Review Reports'),
              ),
              OutlinedButton.icon(
                onPressed: widget.onOpenMessages,
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Messages'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Appointments', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_loading && _appointments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_appointments.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No appointments scheduled yet.'),
              ),
            )
          else
            for (final appt in _appointments)
              _AppointmentActionCard(
                dateLabel: _formatDate((appt['appointment_date'] ?? '').toString()),
                reason: (appt['reason'] ?? 'Consultation').toString(),
                status: (appt['status'] ?? 'pending').toString(),
                sharedCount: (appt['reports_shared'] is List) ? (appt['reports_shared'] as List).length : 0,
                onAction: (next) => _updateStatus(appt['id'].toString(), next),
              ),
        ],
      ),
    );
  }
}

class _DoctorStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final bool highlighted;
  final VoidCallback? onTap;

  const _DoctorStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    this.highlighted = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: highlighted ? accent.withValues(alpha: 0.08) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: highlighted ? accent.withValues(alpha: 0.35) : theme.colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: accent.withValues(alpha: 0.14),
                child: Icon(icon, color: accent, size: 19),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppointmentActionCard extends StatelessWidget {
  final String dateLabel;
  final String reason;
  final String status;
  final int sharedCount;
  final void Function(String nextStatus) onAction;

  const _AppointmentActionCard({
    required this.dateLabel,
    required this.reason,
    required this.status,
    required this.sharedCount,
    required this.onAction,
  });

  Color _statusColor(BuildContext context) {
    switch (status.toLowerCase()) {
      case 'pending':
        return const Color(0xFFD97706);
      case 'confirmed':
        return Theme.of(context).colorScheme.primary;
      case 'completed':
        return const Color(0xFF059669);
      case 'cancelled':
        return Theme.of(context).colorScheme.error;
      default:
        return Theme.of(context).colorScheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    final actions = allowedDoctorActions(status);
    final badgeColor = _statusColor(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    reason,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: badgeColor.withValues(alpha: 0.28)),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(dateLabel, style: Theme.of(context).textTheme.bodySmall),
            if (sharedCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '$sharedCount shared report(s)',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
                ),
              ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final next in actions)
                    next == 'cancelled'
                        ? OutlinedButton(
                            onPressed: () => onAction(next),
                            child: Text(actionLabel(next)),
                          )
                        : FilledButton(
                            onPressed: () => onAction(next),
                            child: Text(actionLabel(next)),
                          ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
