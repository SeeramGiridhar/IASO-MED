import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../patient/patient_models.dart';
import '../patient/reports_tab.dart';

/// Doctor Shared Reports Review tab:
/// Loads reports assigned directly or shared via `appointments.reports_shared`,
/// shows AI Summary + biomarkers, and lets doctors save clinical review notes.
class DoctorReportsTab extends StatefulWidget {
  final String? userId;

  const DoctorReportsTab({super.key, required this.userId});

  @override
  State<DoctorReportsTab> createState() => _DoctorReportsTabState();
}

class _DoctorReportsTabState extends State<DoctorReportsTab> {
  bool _loading = false;
  List<Map<String, dynamic>> _rows = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSharedReports();
  }

  Future<void> _loadSharedReports() async {
    final uid = widget.userId;
    if (uid == null || uid.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      // Fetch shared appointment IDs and directly assigned reports in parallel
      final initial = await Future.wait<dynamic>([
        client
            .from('appointments')
            .select('reports_shared')
            .eq('doctor_id', uid),
        client
            .from('reports')
            .select('id, title, category, report_type, hospital_clinic, status, report_date, created_at, notes, ai_summary, ai_analysis')
            .eq('doctor_id', uid)
            .order('created_at', ascending: false),
      ]);

      final appts = initial[0];
      final direct = initial[1];

      final sharedIds = <String>{};
      for (final row in (appts as List<dynamic>).whereType<Map<String, dynamic>>()) {
        final list = row['reports_shared'];
        if (list is List) {
          for (final id in list) {
            sharedIds.add(id.toString());
          }
        }
      }

      final byId = <String, Map<String, dynamic>>{};
      for (final r in (direct as List<dynamic>).whereType<Map<String, dynamic>>()) {
        byId[r['id'].toString()] = r;
      }

      if (sharedIds.isNotEmpty) {
        final missing = sharedIds.where((id) => !byId.containsKey(id)).toList();
        if (missing.isNotEmpty) {
          final extra = await client
              .from('reports')
              .select('id, title, category, report_type, hospital_clinic, status, report_date, created_at, notes, ai_summary, ai_analysis')
              .inFilter('id', missing);
          for (final r in (extra as List<dynamic>).whereType<Map<String, dynamic>>()) {
            byId[r['id'].toString()] = r;
          }
        }
      }

      if (!mounted) return;
      setState(() => _rows = byId.values.toList());
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Failed to load shared reports. Pull to retry.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadSharedReports,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (widget.userId == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Sign in with a Doctor account to review shared reports.'),
              ),
            )
          else if (_loading && _rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_rows.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No patient reports have been shared with you yet.'),
              ),
            )
          else
            for (final raw in _rows)
              Builder(builder: (context) {
                final report = MedicalReport.fromJson(raw);
                final existingNote = (raw['notes'] ?? '').toString();
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const Icon(Icons.assignment_outlined),
                    title: Text(report.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      existingNote.isNotEmpty
                          ? '${report.category} • Note saved'
                          : '${report.category} • ${report.reportDate}',
                    ),
                    trailing: ReportSeverityChip(status: report.status),
                    onTap: () async {
                      final updated = await Navigator.of(context).push<bool>(
                        MaterialPageRoute<bool>(
                          builder: (_) => _DoctorReportReviewScreen(
                            report: report,
                            initialNote: existingNote,
                          ),
                        ),
                      );
                      if (updated == true) _loadSharedReports();
                    },
                  ),
                );
              }),
        ],
      ),
    );
  }
}

class _DoctorReportReviewScreen extends StatefulWidget {
  final MedicalReport report;
  final String initialNote;

  const _DoctorReportReviewScreen({
    required this.report,
    required this.initialNote,
  });

  @override
  State<_DoctorReportReviewScreen> createState() => _DoctorReportReviewScreenState();
}

class _DoctorReportReviewScreenState extends State<_DoctorReportReviewScreen> {
  late final TextEditingController _noteController =
      TextEditingController(text: widget.initialNote);
  bool _saving = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _saveNote() async {
    setState(() => _saving = true);
    try {
      await Supabase.instance.client
          .from('reports')
          .update({'notes': _noteController.text.trim()})
          .eq('id', widget.report.id);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clinical note saved!')),
      );
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save clinical note.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = widget.report;

    return Scaffold(
      appBar: AppBar(title: Text(report.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: Text('${report.category} • ${report.reportDate}')),
              ReportSeverityChip(status: report.status),
            ],
          ),
          const SizedBox(height: 14),
          if (report.summary.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('AI Summary', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(report.summary),
                  ],
                ),
              ),
            ),
          if (report.markers.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Biomarkers', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            for (final m in report.markers)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.name,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            if (m.range.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Range: ${m.range}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          '${m.value} ${m.unit}'.trim(),
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          Text('Clinical Review Notes', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _noteController,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Add observations, follow-up instructions, or prescription advice…',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _saving ? null : _saveNote,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: const Text('Save Clinical Note'),
          ),
        ],
      ),
    );
  }
}
