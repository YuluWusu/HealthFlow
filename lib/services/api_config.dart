import 'package:flutter/foundation.dart';

/// Shared API configuration for HealthFlow.
///
/// Supports both:
/// 1. Cloudflare Worker proxy via `HEALTHFLOW_API_BASE_URL` (recommended for
///    production / multi-user deployment).
/// 2. Direct local keys from `.env.local.json` (`GEMINI_API_KEY`, `GEMINI_MODEL`,
///    `USDA_API_KEY`) passed via `--dart-define-from-file=.env.local.json` when
///    running locally without deploying a Worker.
class ApiConfig {
  ApiConfig._();

  static const String rawBaseUrl = String.fromEnvironment(
    'HEALTHFLOW_API_BASE_URL',
  );

  static const String rawGeminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
  );

  static const String rawGeminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3-flash-preview',
  );

  static const String rawUsdaApiKey = String.fromEnvironment(
    'USDA_API_KEY',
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

  /// Only available in debug builds (`kDebugMode`). Release binaries MUST go
  /// through the Cloudflare Worker proxy (`HEALTHFLOW_API_BASE_URL`).
  static String? get geminiApiKey {
    if (!kDebugMode) return null;
    final trimmed = rawGeminiApiKey.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String get geminiModel {
    final trimmed = rawGeminiModel.trim();
    return trimmed.isEmpty ? 'gemini-3-flash-preview' : trimmed;
  }

  /// Only available in debug builds (`kDebugMode`). Release binaries MUST go
  /// through the Cloudflare Worker proxy (`HEALTHFLOW_API_BASE_URL`).
  static String? get usdaApiKey {
    if (!kDebugMode) return null;
    final trimmed = rawUsdaApiKey.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static bool get hasLocalGeminiKey => geminiApiKey != null;

  static bool get hasLocalUsdaKey => usdaApiKey != null;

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
