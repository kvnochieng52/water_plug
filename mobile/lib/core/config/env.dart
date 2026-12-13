class Env {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://69.30.235.169:4347/api',
  );
  static const String appName = 'WaterPlug';
}
