import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iaso_med_mobile/core/updater.dart';

void main() {
  group('compareVersions', () {
    test('compares semver tags accurately', () {
      expect(compareVersions('v1.0.10', '1.0.2'), greaterThan(0));
      expect(compareVersions('v1.0.1', '1.0.1'), equals(0));
      expect(compareVersions('v1.0.0', '1.0.3'), lessThan(0));
      expect(compareVersions('v2.0.0', '1.9.9'), greaterThan(0));
    });
  });

  group('UpdateProgress formatting', () {
    test('formats MB, percent, MB/s speed, and ETA accurately', () {
      const progress = UpdateProgress(
        fraction: 0.5,
        receivedBytes: 10 * 1024 * 1024,
        totalBytes: 20 * 1024 * 1024,
        bytesPerSecond: 2 * 1024 * 1024,
      );
      expect(progress.percent, 50);
      expect(progress.formattedSizeProgress, '10.0 / 20.0 MB (50%)');
      expect(progress.formattedSpeed, '2.0 MB/s');
      expect(progress.formattedEta, 'ETA 5s');
      expect(progress.summaryLine, '10.0 / 20.0 MB (50%) • 2.0 MB/s • ETA 5s');
    });

    test('formats KB/s speed for slower networks', () {
      const progress = UpdateProgress(
        fraction: 0.25,
        receivedBytes: 512 * 1024,
        totalBytes: 2048 * 1024,
        bytesPerSecond: 256 * 1024,
      );
      expect(progress.formattedSpeed, '256 KB/s');
    });
  });

  group('AppReleaseInfo.fromJson', () {
    test('parses APK asset URL, size, change bullets, and SHA-256 checksum', () {
      final sample = <String, dynamic>{
        'tag_name': 'v1.0.5',
        'name': 'IASO Med v1.0.5',
        'published_at': '2026-12-31T10:00:00Z',
        'body': '### Release Notes\n- Added Updates tab\n- Live download speed\nSHA-256: '
            'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789',
        'assets': [
          {
            'name': 'app-release.apk',
            'size': 20971520,
            'browser_download_url':
                'https://github.com/SeeramGiridhar/IASO-MED/releases/download/v1.0.5/app-release.apk',
          }
        ],
      };

      final info = AppReleaseInfo.fromJson(sample);
      expect(info.tagName, 'v1.0.5');
      expect(info.formattedSize, '20.0 MB');
      expect(info.changeLines, ['Added Updates tab', 'Live download speed']);
      expect(
        info.expectedSha256,
        'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789',
      );
      expect(info.apkUrl, endsWith('app-release.apk'));
    });

    test('prefers arm64-v8a split APK and parses per-asset SHA-256', () {
      const arm64Hash = '1111111111111111111111111111111111111111111111111111111111111111';
      const arm32Hash = '2222222222222222222222222222222222222222222222222222222222222222';
      final sample = <String, dynamic>{
        'tag_name': 'v1.1.1',
        'name': 'IASO Med v1.1.1',
        'body': '**APK Checksums (SHA-256):**\n'
            'app-armeabi-v7a-release.apk: $arm32Hash\n'
            'app-arm64-v8a-release.apk: $arm64Hash\n',
        'assets': [
          {
            'name': 'app-armeabi-v7a-release.apk',
            'size': 18000000,
            'browser_download_url': 'https://example.com/app-armeabi-v7a-release.apk',
          },
          {
            'name': 'app-arm64-v8a-release.apk',
            'size': 21000000,
            'browser_download_url': 'https://example.com/app-arm64-v8a-release.apk',
          },
        ],
      };

      final info = AppReleaseInfo.fromJson(sample);
      expect(info.apkName, 'app-arm64-v8a-release.apk');
      expect(info.expectedSha256, arm64Hash);
    });
  });

  group('RollingSpeedEstimator', () {
    test('tracks recent throughput over sliding window', () {
      final est = RollingSpeedEstimator(windowMs: 2000);
      est.addSample(0, 0);
      est.addSample(1000, 100 * 1024); // slow start
      est.addSample(3000, 2100 * 1024); // jumped to ~1 MB/s
      final speed = est.addSample(4000, 3100 * 1024);
      expect(speed, greaterThan(900 * 1024));
    });
  });

  group('selectBestApkAsset & ABI detection', () {
    const arm64Hash = '1111111111111111111111111111111111111111111111111111111111111111';
    const arm32Hash = '2222222222222222222222222222222222222222222222222222222222222222';
    const x8664Hash = '3333333333333333333333333333333333333333333333333333333333333333';

    final splitReleaseJson = <String, dynamic>{
      'tag_name': 'v1.2.0',
      'name': 'IASO Med v1.2.0',
      'body': 'app-arm64-v8a-release.apk: $arm64Hash\n'
          'app-armeabi-v7a-release.apk: $arm32Hash\n'
          'app-x86_64-release.apk: $x8664Hash\n',
      'assets': [
        {
          'name': 'app-arm64-v8a-release.apk',
          'size': 20000000,
          'browser_download_url': 'https://example.com/app-arm64-v8a-release.apk',
        },
        {
          'name': 'app-armeabi-v7a-release.apk',
          'size': 18000000,
          'browser_download_url': 'https://example.com/app-armeabi-v7a-release.apk',
        },
        {
          'name': 'app-x86_64-release.apk',
          'size': 21000000,
          'browser_download_url': 'https://example.com/app-x86_64-release.apk',
        },
        {
          'name': 'app-release.apk',
          'size': 50000000,
          'browser_download_url': 'https://example.com/app-release.apk',
        },
      ],
    };

    test('selects arm64-v8a and matching SHA-256 for 64-bit ARM device', () {
      final info = AppReleaseInfo.fromJson(
        splitReleaseJson,
        supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
      );
      expect(info.apkName, 'app-arm64-v8a-release.apk');
      expect(info.expectedSha256, arm64Hash);
    });

    test('selects armeabi-v7a for 32-bit device even when arm64-v8a is listed first', () {
      final info = AppReleaseInfo.fromJson(
        splitReleaseJson,
        supportedAbis: const ['armeabi-v7a', 'armeabi'],
      );
      expect(info.apkName, 'app-armeabi-v7a-release.apk');
      expect(info.expectedSha256, arm32Hash);

      final incompatibleOnlyAssets = <Map<String, dynamic>>[
        {
          'name': 'app-arm64-v8a-release.apk',
          'browser_download_url': 'https://example.com/app-arm64-v8a-release.apk',
        },
        {
          'name': 'app-x86_64-release.apk',
          'browser_download_url': 'https://example.com/app-x86_64-release.apk',
        },
        {
          'name': 'app-release.apk',
          'browser_download_url': 'https://example.com/app-release.apk',
        },
      ];
      final fallback = selectBestApkAsset(
        incompatibleOnlyAssets,
        supportedAbis: const ['armeabi-v7a', 'armeabi'],
      );
      expect(fallback?['name'], 'app-release.apk');

      final noGeneric = selectBestApkAsset(
        incompatibleOnlyAssets.sublist(0, 2),
        supportedAbis: const ['armeabi-v7a', 'armeabi'],
      );
      expect(noGeneric, isNull);
    });

    test('selects x86_64 for x86_64 device and prevents x86 from matching x86_64', () {
      final info = AppReleaseInfo.fromJson(
        splitReleaseJson,
        supportedAbis: const ['x86_64', 'x86'],
      );
      expect(info.apkName, 'app-x86_64-release.apk');
      expect(info.expectedSha256, x8664Hash);

      final x86OnlySelected = selectBestApkAsset(
        [
          {'name': 'app-x86_64-release.apk'},
          {'name': 'app-arm64-v8a-release.apk'},
        ],
        supportedAbis: const ['x86'],
      );
      expect(x86OnlySelected, isNull);
    });

    test('falls back to universal or app-release.apk when ABI-specific asset is absent', () {
      final universalPreferred = selectBestApkAsset(
        [
          {'name': 'app-arm64-v8a-release.apk'},
          {'name': 'app-release.apk'},
          {'name': 'app-universal-release.apk'},
        ],
        supportedAbis: const ['riscv64'],
      );
      expect(universalPreferred?['name'], 'app-universal-release.apk');

      final genericFallback = selectBestApkAsset(
        [
          {'name': 'app-arm64-v8a-release.apk'},
          {'name': 'app-release.apk'},
        ],
        supportedAbis: const ['riscv64'],
      );
      expect(genericFallback?['name'], 'app-release.apk');
    });
  });

  group('AppUpdater Play Store gating & download retries', () {
    test('playStoreBuild: true skips HTTP fetch and blocks downloadAndInstall', () async {
      var httpCalls = 0;
      var installerCalls = 0;
      final mock = MockClient((_) async {
        httpCalls++;
        return http.Response('[]', 200);
      });

      final updater = AppUpdater(
        playStoreBuild: true,
        client: mock,
        openInstaller: (_) async => installerCalls++,
      );

      final releases = await updater.fetchReleases();
      expect(releases, isEmpty);
      expect(httpCalls, 0);

      const release = AppReleaseInfo(
        tagName: 'v1.2.0',
        title: 'v1.2.0',
        body: '',
        apkUrl: 'https://example.com/app-release.apk',
        apkSizeBytes: 100,
      );

      await expectLater(
        updater.downloadAndInstall(release, onProgress: (_) {}),
        throwsStateError,
      );
      expect(httpCalls, 0);
      expect(installerCalls, 0);
    });

    test('downloadAndInstall retries on SHA-256 mismatch, cleans temp files, and succeeds on valid retry', () async {
      final tempDir = await Directory.systemTemp.createTemp('iaso_updater_sha_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final validBytes = utf8.encode('valid-apk-binary-payload');
      final validSha = sha256.convert(validBytes).toString().toLowerCase();
      final badBytes = utf8.encode('corrupted-apk-binary-payload');

      var attempts = 0;
      final openedPaths = <String>[];

      final mock = MockClient.streaming((request, bodyStream) async {
        attempts++;
        final payload = attempts == 1 ? badBytes : validBytes;
        return http.StreamedResponse(
          Stream.value(payload),
          200,
          contentLength: payload.length,
        );
      });

      final updater = AppUpdater(
        playStoreBuild: false,
        client: mock,
        tempDirProvider: () async => tempDir,
        openInstaller: (path) async => openedPaths.add(path),
      );

      final release = AppReleaseInfo(
        tagName: 'v1.2.1',
        title: 'v1.2.1',
        body: '',
        apkUrl: 'https://example.com/app-arm64-v8a-release.apk',
        apkName: 'app-arm64-v8a-release.apk',
        apkSizeBytes: validBytes.length,
        expectedSha256: validSha,
      );

      final installedPath = await updater.downloadAndInstall(
        release,
        maxRetries: 1,
        onProgress: (_) {},
      );

      expect(attempts, 2);
      expect(openedPaths, [installedPath]);
      expect(await File(installedPath).readAsBytes(), validBytes);
    });

    test('downloadAndInstall retries on HTTP failure, cleans temp files when exhausted', () async {
      final tempDir = await Directory.systemTemp.createTemp('iaso_updater_http_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      var attempts = 0;
      var installerCalls = 0;
      final mock = MockClient.streaming((request, bodyStream) async {
        attempts++;
        return http.StreamedResponse(const Stream.empty(), 503);
      });

      final updater = AppUpdater(
        playStoreBuild: false,
        client: mock,
        tempDirProvider: () async => tempDir,
        openInstaller: (_) async => installerCalls++,
      );

      const release = AppReleaseInfo(
        tagName: 'v1.2.2',
        title: 'v1.2.2',
        body: '',
        apkUrl: 'https://example.com/app-release.apk',
        apkSizeBytes: 1024,
      );

      await expectLater(
        updater.downloadAndInstall(
          release,
          maxRetries: 1,
          onProgress: (_) {},
        ),
        throwsException,
      );

      expect(attempts, 2);
      expect(installerCalls, 0);
      expect(await tempDir.list().toList(), isEmpty);
    });

    test('parseExpectedSha256 matches assetName case-insensitively', () {
      const hex = 'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789';
      final parsed = parseExpectedSha256(
        'app-arm64-v8a-release.apk: $hex',
        assetName: 'APP-ARM64-V8A-RELEASE.APK',
      );
      expect(parsed, hex);
    });
  });
}
