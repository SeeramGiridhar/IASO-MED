import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config.dart';
import '../../core/pattern_lock.dart';

/// Shared Auth helper wrapping Supabase Auth + profile role lookup + pattern lock + account deletion.
class AuthService {
  static const List<String> _userStorageBuckets = [
    'avatars',
    'medical-reports',
    'doctor-credentials',
  ];

  final User? Function()? _currentUserProvider;
  final Future<void> Function(String userId)? _storageCleaner;
  final Future<dynamic> Function(String fn, {Map<String, dynamic>? params})? _rpcCaller;
  final Future<void> Function()? _cacheCleaner;
  final Future<void> Function({SignOutScope scope})? _signOutFn;

  AuthService({
    User? Function()? currentUserProvider,
    Future<void> Function(String userId)? storageCleaner,
    Future<dynamic> Function(String fn, {Map<String, dynamic>? params})? rpcCaller,
    Future<void> Function()? cacheCleaner,
    Future<void> Function({SignOutScope scope})? signOutFn,
  })  : _currentUserProvider = currentUserProvider,
        _storageCleaner = storageCleaner,
        _rpcCaller = rpcCaller,
        _cacheCleaner = cacheCleaner,
        _signOutFn = signOutFn;

  SupabaseClient get _client => Supabase.instance.client;

  User? get currentUser =>
      _currentUserProvider != null ? _currentUserProvider() : _client.auth.currentUser;

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<AuthResponse> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
    required String role, // 'patient' or 'doctor'
  }) {
    return _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'role': role,
      },
    );
  }

  /// Launches Google OAuth in the external browser and returns via
  /// `iasomed://auth-callback` (handled automatically by supabase_flutter).
  Future<bool> signInWithGoogle() {
    return _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: AppConfig.authRedirectUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  Future<void> sendPasswordReset(String email) {
    return _client.auth.resetPasswordForEmail(email.trim());
  }

  Future<void> signOut({SignOutScope scope = SignOutScope.global}) async {
    if (_signOutFn != null) {
      await _signOutFn(scope: scope);
      return;
    }
    await _client.auth.signOut(scope: scope);
  }

  /// Deletes the signed-in user's storage files, Supabase account (via `delete_own_account` RPC),
  /// local AI chat cache file, and local auth session.
  Future<void> deleteOwnAccount() async {
    final user = currentUser;
    if (user == null) {
      throw StateError('No signed-in user found. Please sign in and try again.');
    }

    // 1. Best-effort cleanup of user-owned Storage files.
    try {
      if (_storageCleaner != null) {
        await _storageCleaner(user.id);
      } else {
        await _defaultStorageCleanup(user.id);
      }
    } catch (_) {
      // Never block account deletion if a bucket is empty or unavailable.
    }

    // 2. Delete user via Supabase `public.delete_own_account()` RPC.
    try {
      if (_rpcCaller != null) {
        await _rpcCaller('delete_own_account');
      } else {
        await _client.rpc('delete_own_account');
      }
    } catch (e) {
      final lower = e.toString().toLowerCase();
      if (lower.contains('admin')) {
        throw Exception(
          'Admin accounts cannot be self-deleted here. Please contact ${AppConfig.supportEmail} '
          'or visit ${AppConfig.privacyPolicyUrl} for assistance.',
        );
      }
      throw Exception(
        'Could not delete your account right now. Please try again or email ${AppConfig.supportEmail} '
        '(${AppConfig.privacyPolicyUrl}) for manual deletion.',
      );
    }

    // 3. Best-effort removal of local AI chat cache file.
    try {
      if (_cacheCleaner != null) {
        await _cacheCleaner();
      } else {
        final dir = await getApplicationSupportDirectory();
        final cacheFile = File('${dir.path}${Platform.pathSeparator}ai_chat_cache.json');
        if (await cacheFile.exists()) {
          await cacheFile.delete();
        }
      }
    } catch (_) {
      // Ignore local file cleanup failures.
    }

    // 4. Sign out cleanly, falling back to local scope if JWT is already invalidated.
    try {
      await signOut(scope: SignOutScope.global);
    } catch (_) {
      try {
        await signOut(scope: SignOutScope.local);
      } catch (_) {}
    }
  }

  Future<void> _defaultStorageCleanup(String userId) async {
    for (final bucket in _userStorageBuckets) {
      try {
        final items = await _client.storage.from(bucket).list(path: userId);
        final paths = items
            .map((obj) => obj.name)
            .where((name) => name.isNotEmpty)
            .map((name) => '$userId/$name')
            .toList();
        if (paths.isNotEmpty) {
          await _client.storage.from(bucket).remove(paths);
        }
      } catch (_) {
        // Best-effort per bucket.
      }
    }
  }

  /// Loads authoritative role & name from `public.profiles` (falls back to metadata).
  Future<Map<String, String>> loadProfile(User user) async {
    final fallbackRole = (user.userMetadata?['role'] ?? 'patient').toString();
    final fallbackName = (user.userMetadata?['full_name'] ??
            user.email?.split('@').first ??
            'User')
        .toString();

    try {
      final row = await _client
          .from('profiles')
          .select('role, full_name')
          .eq('id', user.id)
          .maybeSingle();

      final role = (row?['role'] ?? fallbackRole).toString();
      final name = (row?['full_name'] ?? fallbackName).toString();
      return {'role': role, 'name': name};
    } catch (_) {
      return {'role': fallbackRole, 'name': fallbackName};
    }
  }

  Future<bool> isPatternLockEnabled() async {
    try {
      final res = _rpcCaller != null
          ? await _rpcCaller('get_pattern_lock_status')
          : await _client.rpc('get_pattern_lock_status');
      return res == true;
    } catch (_) {
      return false;
    }
  }

  /// Verifies the 3x3 pattern using the exact same SHA-256 hash format as Web.
  Future<bool> verifyPattern(String userId, List<int> nodes) async {
    if (nodes.length < minPatternNodes) return false;
    final hash = hashPattern(userId, nodes);
    try {
      final res = _rpcCaller != null
          ? await _rpcCaller('verify_security_pattern', params: {'p_hash': hash})
          : await _client.rpc('verify_security_pattern', params: {'p_hash': hash});
      return res == true;
    } catch (_) {
      return false;
    }
  }
}

/// Pure validation helper (easy to unit test without Supabase).
String? validateEmail(String? value) {
  final email = (value ?? '').trim();
  if (email.isEmpty) return 'Email is required.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Enter a valid email address.';
  }
  return null;
}

String? validatePassword(String? value) {
  final pwd = value ?? '';
  if (pwd.isEmpty) return 'Password is required.';
  if (pwd.length < 6) return 'Password must be at least 6 characters.';
  return null;
}
