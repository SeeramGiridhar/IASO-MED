import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'config.dart';

class AppReleaseInfo {
  final String tagName;
  final String title;
  final String body;
  final String? apkUrl;
  final int apkSizeBytes;
  final String? expectedSha256;
  final DateTime? publishedAt;

  const AppReleaseInfo({
    required this.tagName,
    required this.title,
    required this.body,
    required this.apkUrl,
    required this.apkSizeBytes,
    this.expectedSha256,
    this.publishedAt,
  });

  String get formattedSize {
    if (apkSizeBytes <= 0) return 'Unknown size';
    final mb = apkSizeBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  /// Extracts clean bullet lines from the release body for neat display.
  List<String> get changeLines {
    return body
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.startsWith('- ') || line.startsWith('* '))
        .map((line) => line.substring(2).trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  /// Parses a GitHub Releases API JSON object safely.
  factory AppReleaseInfo.fromJson(Map<String, dynamic> json) {
    final assets = (json['assets'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    Map<String, dynamic>? apkAsset;
    for (final asset in assets) {
      final name = (asset['name'] ?? '').toString().toLowerCase();
      if (name.endsWith('.apk')) {
        apkAsset = asset;
        break;
      }
    }

    final body = (json['body'] ?? '').toString();
    final shaMatch = RegExp(r'SHA-?256:\s*([0-9a-fA-F]{64})').firstMatch(body);

    return AppReleaseInfo(
      tagName: (json['tag_name'] ?? '').toString(),
      title: (json['name'] ?? json['tag_name'] ?? 'Release').toString(),
      body: body,
      apkUrl: apkAsset?['browser_download_url']?.toString(),
      apkSizeBytes: (apkAsset?['size'] is num)
          ? (apkAsset!['size'] as num).toInt()
          : 0,
      expectedSha256: shaMatch?.group(1)?.toLowerCase(),
      publishedAt: DateTime.tryParse((json['published_at'] ?? '').toString()),
    );
  }
}

/// Live APK download progress metrics shown both in-app and in the Android notification bar.
class UpdateProgress {
  final double fraction; // 0.0 to 1.0
  final int receivedBytes;
  final int totalBytes;
  final double bytesPerSecond;

  const UpdateProgress({
    required this.fraction,
    required this.receivedBytes,
    required this.totalBytes,
    required this.bytesPerSecond,
  });

  int get percent => (fraction * 100).round().clamp(0, 100);

  String get formattedSizeProgress {
    final recMb = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
    if (totalBytes <= 0) return '$recMb MB';
    final totMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
    return '$recMb / $totMb MB ($percent%)';
  }

  String get formattedSpeed {
    if (bytesPerSecond <= 0) return 'Starting…';
    if (bytesPerSecond >= 1024 * 1024) {
      return '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} MB/s';
    }
    return '${(bytesPerSecond / 1024).toStringAsFixed(0)} KB/s';
  }

  String get formattedEta {
    if (totalBytes <= 0 || bytesPerSecond <= 0) return '';
    final remainingBytes = totalBytes - receivedBytes;
    if (remainingBytes <= 0) return 'Finishing…';
    final seconds = (remainingBytes / bytesPerSecond).ceil();
    if (seconds < 60) return 'ETA ${seconds}s';
    final mins = seconds ~/ 60;
    final remSec = seconds % 60;
    return 'ETA ${mins}m ${remSec}s';
  }

  String get summaryLine {
    final parts = [formattedSizeProgress, formattedSpeed];
    final eta = formattedEta;
    if (eta.isNotEmpty) parts.add(eta);
    return parts.join(' • ');
  }
}

/// Compares semantic versions like `v1.0.12` vs `1.0.3`.
/// Returns > 0 if [remoteTag] is newer than [currentVersion].
int compareVersions(String remoteTag, String currentVersion) {
  List<int> parse(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
    return cleaned
        .split('.')
        .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }

  final a = parse(remoteTag);
  final b = parse(currentVersion);
  final maxLen = a.length > b.length ? a.length : b.length;

  for (var i = 0; i < maxLen; i++) {
    final av = i < a.length ? a[i] : 0;
    final bv = i < b.length ? b[i] : 0;
    if (av != bv) return av.compareTo(bv);
  }
  return 0;
}

class _UpdateNotificationHelper {
  static const int _notifId = 10042;
  static const String _channelId = 'iaso_med_updates';
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready || !Platform.isAndroid) return;
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings);
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {
      // Ignore safely if running in tests or platform does not support notifications
    }
  }

  Future<void> showProgress(String tagName, UpdateProgress p) async {
    if (!_ready) return;
    try {
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'App Updates',
          channelDescription: 'Live APK download progress and speed for IASO Med updates',
          importance: Importance.low,
          priority: Priority.low,
          onlyAlertOnce: true,
          ongoing: true,
          showProgress: true,
          maxProgress: 100,
          progress: p.percent,
        ),
      );
      await _plugin.show(
        _notifId,
        'Downloading IASO Med $tagName',
        p.summaryLine,
        details,
      );
    } catch (_) {}
  }

  Future<void> showComplete(String title, String body) async {
    if (!_ready) return;
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'App Updates',
          channelDescription: 'Live APK download progress and speed for IASO Med updates',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          onlyAlertOnce: false,
          ongoing: false,
        ),
      );
      await _plugin.show(_notifId, title, body, details);
    } catch (_) {}
  }
}

class AppUpdater {
  final String githubRepo;
  final http.Client _client;
  final _notifications = _UpdateNotificationHelper();

  AppUpdater({
    this.githubRepo = AppConfig.githubRepo,
    http.Client? client,
  }) : _client = client ?? http.Client();

  /// Fetches recent releases from the public GitHub repository (newest first).
  Future<List<AppReleaseInfo>> fetchReleases({int limit = 15}) async {
    final uri = Uri.parse(
      'https://api.github.com/repos/$githubRepo/releases?per_page=$limit',
    );
    final res = await _client.get(
      uri,
      headers: const {'Accept': 'application/vnd.github+json'},
    );
    if (res.statusCode == 404) return const [];
    if (res.statusCode != 200) {
      throw Exception('Failed to check updates (HTTP ${res.statusCode})');
    }

    final list = jsonDecode(res.body) as List<dynamic>;
    return list
        .whereType<Map<String, dynamic>>()
        .map(AppReleaseInfo.fromJson)
        .toList();
  }

  /// Downloads APK with live MB / % / speed / ETA updates (in-app AND notification bar),
  /// verifies SHA-256 checksum if present, and opens the Android in-place installer.
  Future<String> downloadAndInstall(
    AppReleaseInfo release, {
    required void Function(UpdateProgress progress) onProgress,
  }) async {
    final url = release.apkUrl;
    if (url == null || url.isEmpty) {
      throw Exception('No APK file attached to ${release.tagName}');
    }

    await _notifications.init();

    final req = http.Request('GET', Uri.parse(url));
    final streamed = await _client.send(req);
    if (streamed.statusCode != 200) {
      throw Exception('APK download failed (HTTP ${streamed.statusCode})');
    }

    final total = streamed.contentLength ?? release.apkSizeBytes;
    final dir = await getTemporaryDirectory();
    final safeTag = release.tagName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File('${dir.path}/iaso-med-$safeTag.apk');
    final sink = file.openWrite();

    final stopwatch = Stopwatch()..start();
    var lastEmitMs = 0;
    var received = 0;

    try {
      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;

        final elapsedMs = stopwatch.elapsedMilliseconds;
        final isComplete = total > 0 && received >= total;
        if (elapsedMs - lastEmitMs >= 250 || isComplete) {
          lastEmitMs = elapsedMs;
          final elapsedSec = elapsedMs > 0 ? elapsedMs / 1000.0 : 0.001;
          final speed = received / elapsedSec;
          final fraction = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          final progress = UpdateProgress(
            fraction: fraction,
            receivedBytes: received,
            totalBytes: total,
            bytesPerSecond: speed,
          );
          onProgress(progress);
          await _notifications.showProgress(release.tagName, progress);
        }
      }
      await sink.flush();
    } catch (e) {
      await _notifications.showComplete(
        'Update download failed',
        'Could not finish downloading ${release.tagName}. Tap Updates tab to retry.',
      );
      rethrow;
    } finally {
      await sink.close();
      stopwatch.stop();
    }

    // Verify file integrity if release notes include SHA-256
    if (release.expectedSha256 != null) {
      final bytes = await file.readAsBytes();
      final actual = sha256.convert(bytes).toString().toLowerCase();
      if (actual != release.expectedSha256) {
        await file.delete().catchError((_) => file);
        await _notifications.showComplete(
          'Update blocked (SHA-256 mismatch)',
          'Downloaded file failed safety verification.',
        );
        throw Exception('APK SHA-256 mismatch! Download cancelled for safety.');
      }
    }

    await _notifications.showComplete(
      'IASO Med ${release.tagName} ready',
      'Opening Android installer — your login & data stay safe.',
    );

    await OpenFilex.open(file.path);
    return file.path;
  }
}
