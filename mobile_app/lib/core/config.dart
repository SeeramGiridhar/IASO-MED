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

  static const bool playStoreBuild = bool.fromEnvironment(
    'PLAY_STORE_BUILD',
    defaultValue: false,
  );

  static const String authRedirectUrl = 'iasomed://auth-callback';
  static const String privacyPolicyUrl = 'https://iaso-med.vercel.app/privacy';
  static const String termsOfServiceUrl = 'https://iaso-med.vercel.app/terms';
  static const String supportEmail = 'privacy@iasomed.com';

  static const String playStoreShareUrl =
      'https://play.google.com/store/apps/details?id=com.iasomed.mobile';
  static const String githubReleaseShareUrl =
      'https://github.com/SeeramGiridhar/IASO-MED/releases/latest';

  static String shareUrlFor({bool? playStoreBuild}) =>
      (playStoreBuild ?? AppConfig.playStoreBuild)
          ? playStoreShareUrl
          : githubReleaseShareUrl;

  static String shareMessageFor({bool? playStoreBuild}) =>
      'Check out IASO Med — AI health report insights & doctor visits on Android: '
      '${shareUrlFor(playStoreBuild: playStoreBuild)}';
}
