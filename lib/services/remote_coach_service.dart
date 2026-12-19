import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'firebase_bootstrap.dart';

typedef IdTokenProvider = Future<String?> Function();

/// Nối trợ lý sức khỏe với máy chủ trung gian Cloudflare Worker (`/api/v1/gemini/generate`).
///
/// Không còn nhúng `GEMINI_API_KEY` trong mã nguồn hay binary Flutter.
/// Bật tính năng bằng URL công khai của Worker:
/// `flutter run --dart-define=HEALTHFLOW_API_BASE_URL=https://healthflow-api.<subdomain>.workers.dev`
///
/// Yêu cầu phiên Firebase Auth hợp lệ để gửi Bearer ID token cho Worker xác thực.
/// Mọi lỗi mạng/xác thực/API đều trả về `null` để màn hình tự quay về trợ lý trên máy.
class RemoteCoachService {
  static String? get _baseUrl => ApiConfig.baseUrl;

  static bool get isConfigured => _baseUrl != null;

  static Future<String?> _defaultIdTokenProvider() async {
    final user = FirebaseBootstrap.auth?.currentUser;
    if (user == null) return null;
    try {
      return await user.getIdToken();
    } catch (_) {
      return null;
    }
  }

  /// Hỏi trợ lý AI thông qua Cloudflare Worker.
  /// [history] là các lượt gần nhất dạng `(fromUser, text)`.
  static Future<String?> ask({
    required String question,
    required String dataSummary,
    List<({bool fromUser, String text})> history = const [],
    bool completeResponse = false,
    http.Client? client,
    String? baseUrlOverride,
    IdTokenProvider? idTokenProvider,
  }) async {
    final baseUrl = baseUrlOverride != null
        ? ApiConfig.normalizeBaseUrl(baseUrlOverride)
        : _baseUrl;
    if (baseUrl == null) return null;

    final token = await (idTokenProvider ?? _defaultIdTokenProvider)();
    if (token == null || token.trim().isEmpty) {
      debugPrint('RemoteCoachService: chưa có Firebase ID token hợp lệ.');
      return null;
    }

    final recent = history.length > 6
        ? history.sublist(history.length - 6)
        : history;
    final endpoint = Uri.parse('$baseUrl/api/v1/gemini/generate');
    final requestBody = jsonEncode({
      'question': question.trim(),
      'dataSummary': dataSummary,
      'history': [
        for (final turn in recent)
          {'fromUser': turn.fromUser, 'text': turn.text},
      ],
      'completeResponse': completeResponse,
    });

    final httpClient = client ?? http.Client();
    final shouldCloseClient = client == null;
    try {
      final response = await httpClient
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
              'Authorization': 'Bearer ${token.trim()}',
            },
            body: requestBody,
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        debugPrint('RemoteCoachService: Worker HTTP ${response.statusCode}');
        return null;
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return null;
      final text = decoded['text'];
      if (text is! String) return null;
      final cleaned = text.trim();
      return cleaned.isEmpty ? null : cleaned;
    } catch (e) {
      debugPrint('RemoteCoachService lỗi kết nối proxy: ${e.runtimeType}');
      return null;
    } finally {
      if (shouldCloseClient) {
        httpClient.close();
      }
    }
  }
}
