import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'api_client.dart';
import 'config.dart';

enum UploadStatus { queued, uploading, paused, analyzing, completed, failed }

/// Vercel serverless JSON body limit is 4.5 MB; base64 adds ~33% overhead.
const int kMaxAnalyzeFileBytes = 3 * 1024 * 1024; // 3.0 MB raw file limit

class UploadTaskItem {
  final String id;
  final String filePath;
  final String fileName;
  final String mimeType;
  final String title;
  final String category;
  final String hospitalClinic;
  final String notes;
  final String preferredLanguage;
  final int totalBytes;

  UploadStatus status;
  int uploadedBytes;
  double bytesPerSecond;
  String? sha256Hex;
  String? errorMessage;

  UploadTaskItem({
    required this.id,
    required this.filePath,
    required this.fileName,
    required this.mimeType,
    required this.title,
    required this.category,
    this.hospitalClinic = '',
    this.notes = '',
    this.preferredLanguage = 'en',
    required this.totalBytes,
    this.status = UploadStatus.queued,
    this.uploadedBytes = 0,
    this.bytesPerSecond = 0,
    this.sha256Hex,
    this.errorMessage,
  });

  double get fraction =>
      totalBytes > 0 ? (uploadedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;

  int get percent => (fraction * 100).round().clamp(0, 100);

  String get formattedProgress {
    final upMb = (uploadedBytes / (1024 * 1024)).toStringAsFixed(2);
    final totMb = (totalBytes / (1024 * 1024)).toStringAsFixed(2);
    return '$upMb / $totMb MB ($percent%)';
  }

  String get formattedSpeed {
    if (bytesPerSecond <= 0) return 'Preparing…';
    if (bytesPerSecond >= 1024 * 1024) {
      return '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} MB/s';
    }
    return '${(bytesPerSecond / 1024).toStringAsFixed(0)} KB/s';
  }

  String get statusLabel {
    switch (status) {
      case UploadStatus.queued:
        return 'Queued';
      case UploadStatus.uploading:
        return '$formattedProgress • $formattedSpeed';
      case UploadStatus.paused:
        return 'Paused at $percent% (Resume restarts from 0%)';
      case UploadStatus.analyzing:
        return 'Analyzing with IASO AI…';
      case UploadStatus.completed:
        return 'Completed & saved';
      case UploadStatus.failed:
        return errorMessage ?? 'Upload failed — tap Retry';
    }
  }
}

/// Computes lowercase hex SHA-256 checksum for any byte list.
String computeBytesSha256(List<int> bytes) {
  return sha256.convert(bytes).toString().toLowerCase();
}

/// Manages medical report uploads with live MB / % / speed, SHA-256 verification,
/// Pause/Resume/Retry controls, private Supabase Storage (`medical-reports`),
/// AI analysis (`/api/analyze`), and DB insert (`public.reports`).
class ReportUploadQueue extends ChangeNotifier {
  final String userId;
  final IasoApiClient _api;
  final VoidCallback? onReportSaved;

  final List<UploadTaskItem> _tasks = [];
  final Set<String> _pausedIds = {};
  bool _processing = false;

  ReportUploadQueue({
    required this.userId,
    IasoApiClient? apiClient,
    this.onReportSaved,
  }) : _api = apiClient ?? IasoApiClient.shared;

  List<UploadTaskItem> get tasks => List.unmodifiable(_tasks);

  void enqueue(UploadTaskItem task) {
    _tasks.insert(0, task);
    notifyListeners();
    _processNext();
  }

  void pauseTask(String id) {
    final task = _find(id);
    if (task == null) return;
    if (task.status == UploadStatus.uploading || task.status == UploadStatus.queued) {
      _pausedIds.add(id);
      task.status = UploadStatus.paused;
      task.bytesPerSecond = 0;
      notifyListeners();
    }
  }

  void resumeOrRetryTask(String id) {
    final task = _find(id);
    if (task == null) return;
    if (task.status == UploadStatus.paused || task.status == UploadStatus.failed) {
      _pausedIds.remove(id);
      task.status = UploadStatus.queued;
      task.errorMessage = null;
      notifyListeners();
      _processNext();
    }
  }

  void removeTask(String id) {
    _pausedIds.add(id);
    _tasks.removeWhere((t) => t.id == id);
    notifyListeners();
  }

  UploadTaskItem? _find(String id) {
    for (final t in _tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> _processNext() async {
    if (_processing) return;
    UploadTaskItem? next;
    for (final t in _tasks) {
      if (t.status == UploadStatus.queued && !_pausedIds.contains(t.id)) {
        next = t;
        break;
      }
    }
    if (next == null) return;

    _processing = true;
    try {
      await _runTask(next);
    } finally {
      _processing = false;
      _processNext();
    }
  }

  Future<void> _runTask(UploadTaskItem task) async {
    try {
      final file = File(task.filePath);
      if (!await file.exists()) {
        throw Exception('Selected file is no longer available.');
      }

      task.status = UploadStatus.uploading;
      task.uploadedBytes = 0;
      task.errorMessage = null;
      notifyListeners();

      final bytes = await file.readAsBytes();
      task.sha256Hex = computeBytesSha256(bytes);

      // Stream upload to Supabase Storage `medical-reports` with live byte/speed progress
      final client = Supabase.instance.client;
      final token = client.auth.currentSession?.accessToken;
      if (token == null || token.isEmpty) {
        throw Exception('Session expired. Please sign in again.');
      }

      final safeName = task.fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final storagePath = '$userId/${DateTime.now().millisecondsSinceEpoch}_$safeName';
      final uploadUri = Uri.parse(
        '${AppConfig.supabaseUrl}/storage/v1/object/medical-reports/$storagePath',
      );

      final request = http.StreamedRequest('POST', uploadUri);
      request.headers['Authorization'] = 'Bearer $token';
      request.headers['apikey'] = AppConfig.supabaseAnonKey;
      request.headers['Content-Type'] = task.mimeType;
      // `medical-reports` bucket has INSERT/SELECT/DELETE RLS only (no UPDATE policy).
      request.headers['x-upsert'] = 'false';
      request.contentLength = bytes.length;

      final sw = Stopwatch()..start();
      const chunkSize = 32 * 1024;
      var offset = 0;
      var lastEmitMs = 0;

      // Feed chunks so we can track MB/%/speed and pause cleanly
      final responseFuture = request.send();
      while (offset < bytes.length) {
        if (_pausedIds.contains(task.id)) {
          request.sink.addError(Exception('Paused by user'));
          await request.sink.close();
          return;
        }
        final end = (offset + chunkSize < bytes.length) ? offset + chunkSize : bytes.length;
        request.sink.add(bytes.sublist(offset, end));
        offset = end;

        final elapsedMs = sw.elapsedMilliseconds;
        if (elapsedMs - lastEmitMs >= 150 || offset == bytes.length) {
          lastEmitMs = elapsedMs;
          final elapsedSec = elapsedMs > 0 ? elapsedMs / 1000.0 : 0.001;
          task.uploadedBytes = offset;
          task.bytesPerSecond = offset / elapsedSec;
          notifyListeners();
        }
      }
      await request.sink.close();

      final streamedRes = await responseFuture;
      if (streamedRes.statusCode < 200 || streamedRes.statusCode >= 300) {
        final errBody = await streamedRes.stream.bytesToString();
        throw Exception('Storage upload failed (${streamedRes.statusCode}): $errBody');
      }

      if (_pausedIds.contains(task.id)) return;

      // Guard against Vercel's 4.5 MB serverless JSON body limit (base64 expands by ~33%).
      if (bytes.length > kMaxAnalyzeFileBytes) {
        final mb = (bytes.length / (1024 * 1024)).toStringAsFixed(1);
        throw Exception(
          'File uploaded to Storage, but $mb MB exceeds the 3.0 MB AI analysis limit. Please upload a smaller PDF or photo.',
        );
      }

      // Run AI analysis via authenticated Vercel API
      task.status = UploadStatus.analyzing;
      task.bytesPerSecond = 0;
      notifyListeners();

      final analysis = await _api.analyzeReport(
        base64Data: base64Encode(bytes),
        mimeType: task.mimeType,
        preferredLanguage: task.preferredLanguage,
      );

      final severity = (analysis['severity'] ?? 'normal').toString();
      final summary = (analysis['summary'] ?? '').toString();

      await client.from('reports').insert({
        'patient_id': userId,
        'title': task.title.trim().isNotEmpty ? task.title.trim() : task.fileName,
        'category': task.category,
        'report_type': task.category,
        'hospital_clinic': task.hospitalClinic.trim().isNotEmpty ? task.hospitalClinic.trim() : null,
        'patient_notes': task.notes.trim().isNotEmpty ? task.notes.trim() : null,
        'report_date': DateTime.now().toIso8601String().split('T').first,
        'file_url': storagePath,
        'file_urls': [storagePath],
        'ai_summary': summary,
        'ai_analysis': analysis,
        'status': (severity == 'warning' || severity == 'critical') ? severity : 'normal',
      });

      task.status = UploadStatus.completed;
      notifyListeners();
      onReportSaved?.call();
    } catch (e) {
      if (_pausedIds.contains(task.id)) {
        task.status = UploadStatus.paused;
      } else {
        task.status = UploadStatus.failed;
        task.errorMessage = e.toString().replaceFirst('Exception: ', '');
      }
      notifyListeners();
    }
  }
}
