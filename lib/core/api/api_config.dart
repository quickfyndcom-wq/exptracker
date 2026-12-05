/// SaaS backend config for FinTrack mobile.
class ApiConfig {
  ApiConfig._();

  /// Production FinTrack website (override at build time if needed).
  /// Example local: `--dart-define=FINTRACK_API_BASE=http://10.0.2.2:3000`
  static const String baseUrl = String.fromEnvironment(
    'FINTRACK_API_BASE',
    defaultValue: 'https://www.fintrack.site',
  );
}
