import 'package:flutter_test/flutter_test.dart';
import 'package:iaso_med_mobile/core/upload_queue.dart';

void main() {
  test('computeBytesSha256 returns deterministic 64-char hex digest', () {
    final hash = computeBytesSha256([104, 101, 108, 108, 111]); // "hello"
    expect(
      hash,
      '2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824',
    );
  });

  test('UploadTaskItem formats MB, percent, and speed cleanly', () {
    final item = UploadTaskItem(
      id: 't1',
      filePath: '/tmp/report.pdf',
      fileName: 'report.pdf',
      mimeType: 'application/pdf',
      title: 'Blood Test',
      category: 'Blood Test',
      totalBytes: 4 * 1024 * 1024,
      uploadedBytes: 2 * 1024 * 1024,
      bytesPerSecond: 1024 * 1024,
      status: UploadStatus.uploading,
    );

    expect(item.percent, 50);
    expect(item.formattedProgress, '2.00 / 4.00 MB (50%)');
    expect(item.formattedSpeed, '1.0 MB/s');
    expect(item.statusLabel, '2.00 / 4.00 MB (50%) • 1.0 MB/s');
  });

  test('UploadTaskItem pause and resume labels reflect restart behavior', () {
    final item = UploadTaskItem(
      id: 't2',
      filePath: '/tmp/scan.jpg',
      fileName: 'scan.jpg',
      mimeType: 'image/jpeg',
      title: 'X-Ray',
      category: 'Scan / X-Ray',
      totalBytes: 2000,
      uploadedBytes: 1000,
      status: UploadStatus.paused,
    );
    expect(item.statusLabel, 'Paused at 50% (Resume restarts from 0%)');
  });

  test('kMaxAnalyzeFileBytes stays safely under Vercel 4.5 MB base64 JSON limit', () {
    const vercelBodyLimitBytes = 4.5 * 1024 * 1024;
    expect(kMaxAnalyzeFileBytes * 4 / 3, lessThan(vercelBodyLimitBytes));
  });
}
