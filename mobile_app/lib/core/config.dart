/// Compile-time configuration for IASO Med mobile app.
/// Override via `--dart-define=...` in CI/CD builds (never put GEMINI_API_KEY here).
class AppConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://dfwmhnwhepwtrbfrfdje.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://iaso-med.vercel.app',
  );

  static const String githubRepo = String.fromEnvironment(
    'GITHUB_REPO',
    defaultValue: 'SeeramGiridhar/IASO-MED',
  );

  static const String authRedirectUrl = 'iasomed://auth-callback';
}
