import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Exact Dart port of `src/lib/patternLock.ts` so patterns set on Web
/// verify identically on Android (and vice versa).
const int minPatternNodes = 4;

/// Returns the skipped middle node when jumping straight across a row,
/// column, or diagonal on a 3x3 grid (nodes 0..8).
int? getIntermediateNode(int from, int to) {
  final r1 = from ~/ 3;
  final c1 = from % 3;
  final r2 = to ~/ 3;
  final c2 = to % 3;

  if ((r1 + r2) % 2 == 0 && (c1 + c2) % 2 == 0) {
    final midR = (r1 + r2) ~/ 2;
    final midC = (c1 + c2) ~/ 2;
    final mid = midR * 3 + midC;
    if (mid != from && mid != to) {
      return mid;
    }
  }
  return null;
}

bool patternsMatch(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Computes lowercase hex SHA-256("${userId}:${nodes.join('-')}").
String hashPattern(String userId, List<int> nodes) {
  final payload = '$userId:${nodes.join('-')}';
  final bytes = utf8.encode(payload);
  return sha256.convert(bytes).toString();
}
