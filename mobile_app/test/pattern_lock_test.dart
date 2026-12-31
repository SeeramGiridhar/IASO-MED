import 'package:flutter_test/flutter_test.dart';
import 'package:iaso_med_mobile/core/pattern_lock.dart';

void main() {
  group('Pattern lock parity with Web patternLock.ts', () {
    test('detects skipped middle nodes across row, column, and diagonal', () {
      expect(getIntermediateNode(0, 2), 1);
      expect(getIntermediateNode(0, 6), 3);
      expect(getIntermediateNode(0, 8), 4);
      expect(getIntermediateNode(2, 6), 4);
      expect(getIntermediateNode(0, 1), isNull);
      expect(getIntermediateNode(0, 5), isNull);
    });

    test('hashPattern produces deterministic lowercase 64-char SHA-256 hex', () {
      final digest = hashPattern('user-123', [0, 1, 2, 5]);
      expect(digest.length, 64);
      expect(digest, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(digest, hashPattern('user-123', [0, 1, 2, 5]));
      expect(digest, isNot(hashPattern('user-456', [0, 1, 2, 5])));
    });

    test('patternsMatch checks exact order and length', () {
      expect(patternsMatch([0, 1, 2, 3], [0, 1, 2, 3]), isTrue);
      expect(patternsMatch([0, 1, 2, 3], [0, 1, 3, 2]), isFalse);
      expect(patternsMatch([0, 1, 2], [0, 1, 2, 3]), isFalse);
    });
  });
}
