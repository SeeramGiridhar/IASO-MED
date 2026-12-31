import 'package:flutter_test/flutter_test.dart';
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
  });
}
