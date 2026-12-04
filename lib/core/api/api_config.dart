/// SaaS backend config for FinTrack mobile.
class ApiConfig {
  ApiConfig._();

  /// LAN IP of the machine running `npm run dev` in saas/.
  /// Emulator: use http://10.0.2.2:3000
  static const String baseUrl = String.fromEnvironment(
    'FINTRACK_API_BASE',
    defaultValue: 'http://192.168.1.236:3000',
  );
}
