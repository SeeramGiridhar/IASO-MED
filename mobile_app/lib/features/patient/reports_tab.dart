import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/upload_queue.dart';
import '../shared/medical_disclaimer.dart';
import 'patient_models.dart';
import 'report_upload_sheet.dart';

/// Color-coded status pill for report severity (`normal`, `warning`, `critical`).
class ReportSeverityChip extends StatelessWidget {
  final String status;

  const ReportSeverityChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final Color color = switch (s) {
      'critical' => Colors.red.shade700,
      'warning' => Colors.orange.shade800,
      'normal' => Colors.green.shade700,
      _ => Colors.blueGrey,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        s.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// Separate Reports Tab with search, status filter chips, and tap-to-open AI Analysis.
class ReportsTab extends StatefulWidget {
  final String? userId;

  const ReportsTab({super.key, required this.userId});

  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> {
  bool _loading = false;
  String _search = '';
  String _filter = 'all';
  List<MedicalReport> _reports = const [];
  String? _error;
  ReportUploadQueue? _uploadQueue;

  @override
  void initState() {
    super.initState();
    if (widget.userId != null && widget.userId!.isNotEmpty) {
      _uploadQueue = ReportUploadQueue(
        userId: widget.userId!,
        onReportSaved: _loadReports,
      )..addListener(_onQueueChanged);
    }
    _loadReports();
  }

  void _onQueueChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _uploadQueue?.removeListener(_onQueueChanged);
    _uploadQueue?.dispose();
    super.dispose();
  }

  void _openUploadSheet() {
    final queue = _uploadQueue;
    if (queue == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReportUploadSheet(queue: queue),
    );
  }

  Future<void> _loadReports() async {
    final uid = widget.userId;
    if (uid == null || uid.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final rows = await Supabase.instance.client
          .from('reports')
          .select('id, title, category, report_type, hospital_clinic, status, report_date, created_at, ai_summary, ai_analysis')
          .eq('patient_id', uid)
          .order('created_at', ascending: false);

      final parsed = (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(MedicalReport.fromJson)
          .toList();

      if (!mounted) return;
      setState(() => _reports = parsed);
    } catch (_) {
      if (mounted) setState(() => _error = 'Failed to load reports. Pull to retry.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<MedicalReport> get _filteredReports {
    final q = _search.trim().toLowerCase();
    return _reports.where((r) {
      if (_filter != 'all' && r.status != _filter) return false;
      if (q.isEmpty) return true;
      return r.title.toLowerCase().contains(q) ||
          r.category.toLowerCase().contains(q) ||
          r.hospitalClinic.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredReports;
    final activeTasks = _uploadQueue?.tasks ?? const <UploadTaskItem>[];

    return RefreshIndicator(
      onRefresh: _loadReports,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.userId != null) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _openUploadSheet,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Upload Report (Camera / Gallery / PDF)'),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (activeTasks.isNotEmpty) ...[
            for (final task in activeTasks)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              task.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (task.status == UploadStatus.uploading ||
                              task.status == UploadStatus.queued)
                            IconButton(
                              tooltip: 'Pause upload',
                              icon: const Icon(Icons.pause_circle_outline),
                              onPressed: () => _uploadQueue?.pauseTask(task.id),
                            ),
                          if (task.status == UploadStatus.paused ||
                              task.status == UploadStatus.failed)
                            IconButton(
                              tooltip: task.status == UploadStatus.paused ? 'Resume' : 'Retry',
                              icon: const Icon(Icons.play_circle_outline),
                              onPressed: () => _uploadQueue?.resumeOrRetryTask(task.id),
                            ),
                          if (task.status == UploadStatus.completed ||
                              task.status == UploadStatus.failed)
                            IconButton(
                              tooltip: 'Dismiss',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => _uploadQueue?.removeTask(task.id),
                            ),
                        ],
                      ),
                      if (task.status == UploadStatus.uploading ||
                          task.status == UploadStatus.analyzing) ...[
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: task.status == UploadStatus.analyzing ? null : task.fraction,
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        task.statusLabel,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
          ],
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search reports or clinics…',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in ['all', 'normal', 'warning', 'critical'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f.toUpperCase()),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (widget.userId == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Sign in to sync and view your medical reports.'),
              ),
            )
          else if (_loading && _reports.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No matching reports found.'),
              ),
            )
          else
            for (final report in filtered)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(report.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    [report.category, if (report.hospitalClinic.isNotEmpty) report.hospitalClinic, report.reportDate]
                        .join(' • '),
                  ),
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

/// Detailed AI Report Analysis screen with biomarker table & medical disclaimer.
class ReportAnalysisScreen extends StatelessWidget {
  final MedicalReport report;

  const ReportAnalysisScreen({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(report.title)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${report.category} • ${report.reportDate}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ReportSeverityChip(status: report.status),
            ],
          ),
          const SizedBox(height: 16),
          if (report.summary.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('AI Summary', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(report.summary),
                  ],
                ),
              ),
            ),
          if (report.markers.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Biomarkers', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            for (final marker in report.markers)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              marker.name,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            if (marker.range.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Normal range: ${marker.range}',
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
                        flex: 2,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${marker.value} ${marker.unit}'.trim(),
                              textAlign: TextAlign.end,
                              softWrap: true,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            ReportSeverityChip(status: marker.status),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (report.keyFindings.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Key Findings', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    for (final f in report.keyFindings)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $f'),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (report.recommendations.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Recommendations', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    for (final r in report.recommendations)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $r'),
                      ),
                  ],
                ),
              ),
            ),
          ],
              ],
            ),
          ),
          const SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: MedicalDisclaimerBanner(),
            ),
          ),
        ],
      ),
    );
  }
}
