import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../shared/medical_disclaimer.dart';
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

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstName = widget.userName.split(' ').first;
    final hasFlagged = _attentionReports > 0;
    const amber = Color(0xFFD97706);

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Hero welcome card (Option A: Calm Clinical Teal gradient)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0D9488), Color(0xFF0EA5E9)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_greeting()}, $firstName',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _loading
                      ? 'Refreshing your health overview…'
                      : '$_totalReports reports • $_upcomingVisits upcoming visit${_upcomingVisits == 1 ? '' : 's'}',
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
                child: _StatCard(
                  label: 'Reports',
                  value: _loading ? '…' : '$_totalReports',
                  icon: Icons.description_outlined,
                  accent: theme.colorScheme.primary,
                  onTap: widget.onOpenReports,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  label: 'Flagged',
                  value: _loading ? '…' : '$_attentionReports',
                  icon: Icons.warning_amber_rounded,
                  accent: hasFlagged ? amber : theme.colorScheme.primary,
                  highlighted: hasFlagged,
                  onTap: widget.onOpenReports,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  label: 'Visits',
                  value: _loading ? '…' : '$_upcomingVisits',
                  icon: Icons.event_available_outlined,
                  accent: theme.colorScheme.secondary,
                  onTap: widget.onOpenDoctors,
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
                label: const Text('Reports'),
              ),
              FilledButton.tonalIcon(
                onPressed: widget.onOpenChat,
                icon: Icon(Icons.auto_awesome_rounded, size: 18, color: theme.colorScheme.secondary),
                label: const Text('Ask AI'),
              ),
              OutlinedButton.icon(
                onPressed: widget.onOpenDoctors,
                icon: const Icon(Icons.medical_services_outlined, size: 18),
                label: const Text('Doctors'),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Recent Reports',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('No medical reports yet. Upload your first report to get AI insights.'),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: widget.onOpenReports,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Open Reports'),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final report in _recentReports)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: CircleAvatar(
                    backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
                    child: Icon(Icons.assignment_outlined, color: theme.colorScheme.primary, size: 20),
                  ),
                  title: Text(
                    report.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${report.category} • ${report.reportDate}'),
                  trailing: ReportSeverityChip(status: report.status),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReportAnalysisScreen(report: report),
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 16),
          const MedicalDisclaimerBanner(),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final bool highlighted;
  final VoidCallback? onTap;

  const _StatCard({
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
