import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'patient_models.dart';
import 'reports_tab.dart';

/// Fast Patient Home Dashboard loading stats, upcoming appointments, and recent reports
/// in parallel (`Future.wait`) to avoid sequential round-trip waterfalls.
class PatientHomeTab extends StatefulWidget {
  final String userName;
  final String? userId;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenDoctors;

  const PatientHomeTab({
    super.key,
    required this.userName,
    required this.userId,
    required this.onOpenReports,
    required this.onOpenChat,
    required this.onOpenDoctors,
  });

  @override
  State<PatientHomeTab> createState() => _PatientHomeTabState();
}

class _PatientHomeTabState extends State<PatientHomeTab> {
  bool _loading = false;
  int _totalReports = 0;
  int _attentionReports = 0;
  int _upcomingVisits = 0;
  List<MedicalReport> _recentReports = const [];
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
      final nowIso = DateTime.now().toUtc().toIso8601String();

      final results = await Future.wait<dynamic>([
        client
            .from('reports')
            .select('id, title, category, report_type, hospital_clinic, status, report_date, created_at, ai_summary, ai_analysis')
            .eq('patient_id', uid)
            .order('created_at', ascending: false)
            .limit(3),
        client
            .from('reports')
            .select('id')
            .eq('patient_id', uid)
            .count(CountOption.exact),
        client
            .from('reports')
            .select('id')
            .eq('patient_id', uid)
            .inFilter('status', ['warning', 'critical'])
            .count(CountOption.exact),
        client
            .from('appointments')
            .select('id')
            .eq('patient_id', uid)
            .gte('appointment_date', nowIso)
            .count(CountOption.exact),
      ]);

      final recentRows = (results[0] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(MedicalReport.fromJson)
          .toList();
      final totalRes = results[1] as PostgrestResponse;
      final attentionRes = results[2] as PostgrestResponse;
      final visitsRes = results[3] as PostgrestResponse;

      if (!mounted) return;
      setState(() {
        _recentReports = recentRows;
        _totalReports = totalRes.count;
        _attentionReports = attentionRes.count;
        _upcomingVisits = visitsRes.count;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load dashboard right now. Pull to refresh.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstName = widget.userName.split(' ').first;

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Welcome, $firstName',
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Your AI health overview and recent reports at a glance.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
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
                child: _StatCard(
                  label: 'Reports',
                  value: _loading ? '…' : '$_totalReports',
                  icon: Icons.description_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  label: 'Flagged',
                  value: _loading ? '…' : '$_attentionReports',
                  icon: Icons.warning_amber_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  label: 'Visits',
                  value: _loading ? '…' : '$_upcomingVisits',
                  icon: Icons.event_available_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Quick Actions',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: widget.onOpenReports,
                icon: const Icon(Icons.description_rounded, size: 18),
                label: const Text('View Reports'),
              ),
              FilledButton.tonalIcon(
                onPressed: widget.onOpenChat,
                icon: const Icon(Icons.smart_toy_rounded, size: 18),
                label: const Text('Ask IASO AI'),
              ),
              OutlinedButton.icon(
                onPressed: widget.onOpenDoctors,
                icon: const Icon(Icons.medical_services_outlined, size: 18),
                label: const Text('Find Doctors'),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent Reports',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              TextButton(
                onPressed: widget.onOpenReports,
                child: const Text('See all'),
              ),
            ],
          ),
          if (widget.userId == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Sign in with Supabase enabled to view your live health reports.'),
              ),
            )
          else if (_loading && _recentReports.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_recentReports.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No medical reports yet. Upload your first report from the web or Reports tab.'),
              ),
            )
          else
            for (final report in _recentReports)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(Icons.assignment_outlined),
                  title: Text(report.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${report.category} • ${report.reportDate}'),
                  trailing: ReportSeverityChip(status: report.status),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReportAnalysisScreen(report: report),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Column(
          children: [
            Icon(icon, color: theme.colorScheme.primary, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
