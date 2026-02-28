class Env {
  static const flavor = String.fromEnvironment('FLAVOR');
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static bool get isDev => flavor == 'dev';
  static bool get isProd => flavor == 'prod';

  static void validate() {
    if (apiBaseUrl.isEmpty) {
      throw Exception('API_BASE_URL is not defined');
    }
  }
}
