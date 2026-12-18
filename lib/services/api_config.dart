/// Shared non-secret API proxy configuration for HealthFlow.
///
/// Configure at build/run time via:
/// `flutter run --dart-define=HEALTHFLOW_API_BASE_URL=https://healthflow-api.<subdomain>.workers.dev`
///
/// Only HTTPS endpoints are accepted in release/production; HTTP is permitted
/// strictly for `localhost` / `127.0.0.1` / `10.0.2.2` during local container dev.
class ApiConfig {
  ApiConfig._();

  static const String rawBaseUrl = String.fromEnvironment(
    'HEALTHFLOW_API_BASE_URL',
  );

  static String? normalizeBaseUrl(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return null;

    final withoutTrailing = trimmed.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(withoutTrailing);
    if (uri == null || !uri.hasAuthority) return null;

    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();
    final isLocalDevHost =
        host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2';

    if (scheme == 'https' || (scheme == 'http' && isLocalDevHost)) {
      return withoutTrailing;
    }
    return null;
  }

  static String? get baseUrl => normalizeBaseUrl(rawBaseUrl);

  static bool get isProxyConfigured => baseUrl != null;
}
