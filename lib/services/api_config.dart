import 'package:flutter/foundation.dart';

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
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.path.isNotEmpty) {
      return null;
    }

    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();
    final isLocalDevHost =
        host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2';

    if (scheme == 'https' ||
        (kDebugMode && scheme == 'http' && isLocalDevHost)) {
      return withoutTrailing;
    }
    return null;
  }

  static String? get baseUrl => normalizeBaseUrl(rawBaseUrl);

  // Only public food searches may use an implicit development server.
  // Never send Firebase credentials or health summaries without an explicit URL.
  static String? get usdaBaseUrl {
    if (!kDebugMode || rawBaseUrl.trim().isNotEmpty) return baseUrl;
    final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    return 'http://$host:8788';
  }

  static bool get isProxyConfigured => baseUrl != null;
}
