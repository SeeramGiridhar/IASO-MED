import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'config.dart';

typedef AbiProvider = Future<List<String>> Function();

String _normalizeAbi(String rawAbi) {
  final lower = rawAbi.trim().toLowerCase();
  if (lower == 'armeabi') return 'armeabi-v7a';
  if (lower == 'arm64_v8a') return 'arm64-v8a';
  if (lower == 'armeabi_v7a') return 'armeabi-v7a';
  if (lower == 'x86-64') return 'x86_64';
  return lower;
}

/// Extracts the exact ABI token from an APK filename, or `null` for universal/generic APKs.
/// Checks `x86_64` before `x86` and `armeabi-v7a` before `armeabi` so tokens never collide.
String? _detectApkAbi(String lowerFileName) {
  if (RegExp(r'(?:^|[-_. ])arm64[-_]v8a(?:$|[-_. ])').hasMatch(lowerFileName)) {
    return 'arm64-v8a';
  }
  if (RegExp(r'(?:^|[-_. ])armeabi[-_]v7a(?:$|[-_. ])').hasMatch(lowerFileName)) {
    return 'armeabi-v7a';
  }
  if (RegExp(r'(?:^|[-_. ])armeabi(?:$|[-_. ])').hasMatch(lowerFileName)) {
    return 'armeabi-v7a';
  }
  if (RegExp(r'(?:^|[-_. ])x86[-_]64(?:$|[-_. ])').hasMatch(lowerFileName)) {
    return 'x86_64';
  }
  if (RegExp(r'(?:^|[-_. ])x86(?:$|[-_. ])').hasMatch(lowerFileName)) {
    return 'x86';
  }
  return null;
}

bool _isUniversalApk(String lowerFileName) {
  return RegExp(r'(?:^|[-_. ])universal(?:$|[-_. ])').hasMatch(lowerFileName);
}

bool _isGenericReleaseApk(String lowerFileName) {
  return lowerFileName == 'app-release.apk' ||
      lowerFileName.endsWith('/app-release.apk');
}

/// Selects the best APK asset from a GitHub Release.
/// When [supportedAbis] is non-empty, picks the first device-compatible ABI split APK
/// and falls back only to universal/generic APKs (never incompatible split APKs).
/// When [supportedAbis] is null or empty, prefers [preferredAbi] (default `arm64-v8a`),
/// then `armeabi-v7a`, `x86_64`, `universal`, and `app-release.apk`.
Map<String, dynamic>? selectBestApkAsset(
  List<Map<String, dynamic>> assets, {
  String preferredAbi = 'arm64-v8a',
  List<String>? supportedAbis,
}) {
  final apks = assets.where((a) {
    final name = (a['name'] ?? '').toString().toLowerCase();
    return name.endsWith('.apk');
  }).toList();
  if (apks.isEmpty) return null;

  if (supportedAbis != null && supportedAbis.isNotEmpty) {
    final normalizedAbis = supportedAbis
        .map(_normalizeAbi)
        .where((abi) => abi.isNotEmpty)
        .toList();

    for (final targetAbi in normalizedAbis) {
      for (final asset in apks) {
        final name = (asset['name'] ?? '').toString().toLowerCase();
        if (_detectApkAbi(name) == targetAbi) return asset;
      }
    }

    for (final asset in apks) {
      final name = (asset['name'] ?? '').toString().toLowerCase();
      if (_detectApkAbi(name) == null && _isUniversalApk(name)) return asset;
    }
    for (final asset in apks) {
      final name = (asset['name'] ?? '').toString().toLowerCase();
      if (_detectApkAbi(name) == null && _isGenericReleaseApk(name)) {
        return asset;
      }
    }
    for (final asset in apks) {
      final name = (asset['name'] ?? '').toString().toLowerCase();
      if (_detectApkAbi(name) == null) return asset;
    }
    return null;
  }

  final fallbackAbis = <String>[
    _normalizeAbi(preferredAbi),
    'armeabi-v7a',
    'x86_64',
  ];
  for (final targetAbi in fallbackAbis) {
    for (final asset in apks) {
      final name = (asset['name'] ?? '').toString().toLowerCase();
      if (_detectApkAbi(name) == targetAbi) return asset;
    }
  }
  for (final asset in apks) {
    final name = (asset['name'] ?? '').toString().toLowerCase();
    if (_detectApkAbi(name) == null && _isUniversalApk(name)) return asset;
  }
  for (final asset in apks) {
    final name = (asset['name'] ?? '').toString().toLowerCase();
    if (_detectApkAbi(name) == null && _isGenericReleaseApk(name)) {
      return asset;
    }
  }
  return apks.first;
}

/// Parses expected SHA-256 checksum for [assetName] from release notes,
/// falling back to legacy single-APK `SHA-256: <hex>` lines.
String? parseExpectedSha256(String body, {String? assetName}) {
  if (assetName != null && assetName.isNotEmpty) {
    final escaped = RegExp.escape(assetName);
    final perAsset = RegExp(
      '$escaped\\s*[:\\s]+([0-9a-fA-F]{64})',
      caseSensitive: false,
    ).firstMatch(body);
    if (perAsset != null) return perAsset.group(1)?.toLowerCase();
  }
  final legacy = RegExp(
    r'SHA-?256:\s*([0-9a-fA-F]{64})',
    caseSensitive: false,
  ).firstMatch(body);
  return legacy?.group(1)?.toLowerCase();
}

/// Computes live download throughput over a short rolling window so initial TLS/redirect
/// delays don't keep the displayed speed artificially low.
class RollingSpeedEstimator {
  final int windowMs;
  final Queue<({int timeMs, int totalBytes})> _samples = Queue();

  RollingSpeedEstimator({this.windowMs = 2000});

  double addSample(int timeMs, int totalBytes) {
    _samples.addLast((timeMs: timeMs, totalBytes: totalBytes));
    while (_samples.length > 2 && timeMs - _samples.first.timeMs > windowMs) {
      _samples.removeFirst();
    }
    if (_samples.length < 2) {
      return timeMs > 0 ? totalBytes / (timeMs / 1000.0) : 0;
    }
    final first = _samples.first;
    final dtMs = timeMs - first.timeMs;
    final db = totalBytes - first.totalBytes;
    if (dtMs <= 0 || db < 0) return 0;
    return db / (dtMs / 1000.0);
  }
}

class AppReleaseInfo {
  final String tagName;
  final String title;
  final String body;
  final String? apkUrl;
  final String? apkName;
  final int apkSizeBytes;
  final String? expectedSha256;
  final DateTime? publishedAt;

  const AppReleaseInfo({
    required this.tagName,
    required this.title,
    required this.body,
    required this.apkUrl,
    this.apkName,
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
  factory AppReleaseInfo.fromJson(
    Map<String, dynamic> json, {
    String preferredAbi = 'arm64-v8a',
    List<String>? supportedAbis,
  }) {
    final assets = (json['assets'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final apkAsset = selectBestApkAsset(
      assets,
      preferredAbi: preferredAbi,
      supportedAbis: supportedAbis,
    );
    final apkName = apkAsset?['name']?.toString();
    final body = (json['body'] ?? '').toString();

    return AppReleaseInfo(
      tagName: (json['tag_name'] ?? '').toString(),
      title: (json['name'] ?? json['tag_name'] ?? 'Release').toString(),
      body: body,
      apkUrl: apkAsset?['browser_download_url']?.toString(),
      apkName: apkName,
      apkSizeBytes: (apkAsset?['size'] is num)
          ? (apkAsset!['size'] as num).toInt()
          : 0,
      expectedSha256: parseExpectedSha256(body, assetName: apkName),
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

  Future<bool> ensurePermission() async {
    if (!Platform.isAndroid) return true;
    try {
      await init();
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return true;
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
  static const MethodChannel _platformChannel = MethodChannel(
    'com.iasomed.mobile/platform',
  );

  final String githubRepo;
  final http.Client _client;
  final AbiProvider _abiProvider;
  final bool playStoreBuild;
  final Future<Directory> Function() _tempDirProvider;
  final Future<void> Function(String path) _openInstaller;
  final _notifications = _UpdateNotificationHelper();

  AppUpdater({
    this.githubRepo = AppConfig.githubRepo,
    http.Client? client,
    AbiProvider? abiProvider,
    this.playStoreBuild = AppConfig.playStoreBuild,
    Future<Directory> Function()? tempDirProvider,
    Future<void> Function(String path)? openInstaller,
  })  : _client = client ?? http.Client(),
        _abiProvider = abiProvider ?? _defaultSupportedAbis,
        _tempDirProvider = tempDirProvider ?? getTemporaryDirectory,
        _openInstaller = openInstaller ?? _defaultOpenInstaller;

  static Future<List<String>> _defaultSupportedAbis() async {
    if (!Platform.isAndroid) return const [];
    try {
      final abis = await _platformChannel.invokeListMethod<String>(
        'getSupportedAbis',
      );
      return abis ?? const [];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> _defaultOpenInstaller(String path) async {
    await OpenFilex.open(path);
  }

  /// Requests Android 13+ notification permission if applicable.
  /// Never throws; returns `false` if denied on Android 13+, `true` otherwise.
  Future<bool> ensureNotificationPermission() async {
    return _notifications.ensurePermission();
  }

  /// Fetches recent releases from the public GitHub repository (newest first).
  Future<List<AppReleaseInfo>> fetchReleases({int limit = 15}) async {
    if (playStoreBuild) return const [];

    final supportedAbis = await _abiProvider();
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
        .map(
          (item) => AppReleaseInfo.fromJson(
            item,
            supportedAbis: supportedAbis,
          ),
        )
        .toList();
  }

  /// Downloads APK with live rolling speed, non-blocking notification updates,
  /// automatic retry on network/SHA-256 failure, and opens the Android in-place installer.
  Future<String> downloadAndInstall(
    AppReleaseInfo release, {
    required void Function(UpdateProgress progress) onProgress,
    int maxRetries = 2,
  }) async {
    if (playStoreBuild) {
      throw StateError('In-app APK updates are disabled for Google Play builds.');
    }

    final url = release.apkUrl;
    if (url == null || url.isEmpty) {
      throw Exception('No APK file attached to ${release.tagName}');
    }

    await _notifications.init();

    final dir = await _tempDirProvider();
    final safeTag = release.tagName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File('${dir.path}/iaso-med-$safeTag.apk');

    Object? lastError;
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      final sink = file.openWrite();
      final stopwatch = Stopwatch()..start();
      final speedEstimator = RollingSpeedEstimator(windowMs: 2000);
      var lastEmitMs = 0;
      var received = 0;

      try {
        final req = http.Request('GET', Uri.parse(url));
        final streamed = await _client.send(req);
        if (streamed.statusCode != 200) {
          throw Exception('APK download failed (HTTP ${streamed.statusCode})');
        }

        final total = streamed.contentLength ?? release.apkSizeBytes;

        await for (final chunk in streamed.stream) {
          sink.add(chunk);
          received += chunk.length;

          final elapsedMs = stopwatch.elapsedMilliseconds;
          final isComplete = total > 0 && received >= total;
          // Throttle to 700ms and never await notification calls inside the stream loop.
          if (elapsedMs - lastEmitMs >= 700 || isComplete) {
            lastEmitMs = elapsedMs;
            final speed = speedEstimator.addSample(elapsedMs, received);
            final fraction = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
            final progress = UpdateProgress(
              fraction: fraction,
              receivedBytes: received,
              totalBytes: total,
              bytesPerSecond: speed,
            );
            onProgress(progress);
            unawaited(_notifications.showProgress(release.tagName, progress));
          }
        }
        await sink.flush();
        await sink.close();
        stopwatch.stop();

        // Verify file integrity if release notes include SHA-256
        if (release.expectedSha256 != null) {
          final bytes = await file.readAsBytes();
          final actual = sha256.convert(bytes).toString().toLowerCase();
          if (actual != release.expectedSha256) {
            await file.delete().catchError((_) => file);
            throw Exception('APK SHA-256 mismatch! Download cancelled for safety.');
          }
        }

        unawaited(_notifications.showComplete(
          'IASO Med ${release.tagName} ready',
          'Opening Android installer — your login & data stay safe.',
        ));

        await _openInstaller(file.path);
        return file.path;
      } catch (e) {
        lastError = e;
        try {
          await sink.close();
        } catch (_) {}
        stopwatch.stop();
        if (await file.exists()) {
          await file.delete().catchError((_) => file);
        }
        if (attempt < maxRetries) {
          await Future<void>.delayed(Duration(seconds: attempt + 1));
          continue;
        }
      }
    }

    final isMismatch = lastError.toString().contains('SHA-256');
    unawaited(_notifications.showComplete(
      isMismatch ? 'Update blocked (SHA-256 mismatch)' : 'Update download failed',
      'Could not verify ${release.tagName}. Tap Updates tab to retry on Wi-Fi.',
    ));
    throw lastError ?? Exception('Update download failed.');
  }
}
