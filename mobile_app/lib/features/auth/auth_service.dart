import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config.dart';
import '../../core/pattern_lock.dart';

/// Shared Auth helper wrapping Supabase Auth + profile role lookup + pattern lock.
class AuthService {
  SupabaseClient get _client => Supabase.instance.client;

  User? get currentUser => _client.auth.currentUser;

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

  Future<void> signOut() => _client.auth.signOut();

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
      final res = await _client.rpc('get_pattern_lock_status');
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
      final res = await _client.rpc(
        'verify_security_pattern',
        params: {'p_hash': hash},
      );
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
