import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'firebase_bootstrap.dart';

typedef IdTokenProvider = Future<String?> Function();

/// Nối trợ lý sức khỏe với AI Gemini:
/// 1. Ưu tiên gọi qua Cloudflare Worker (`HEALTHFLOW_API_BASE_URL`) khi có URL
///    và phiên Firebase ID token hợp lệ.
/// 2. Khi chạy cục bộ có `GEMINI_API_KEY` (qua `--dart-define-from-file=.env.local.json`),
///    tự động gọi trực tiếp Gemini REST API để dùng được ngay cả khi chưa deploy Worker
///    hoặc đăng nhập offline.
/// 3. Mọi lỗi mạng/xác thực/API đều trả về `null` để màn hình tự quay về trợ lý trên máy.
class RemoteCoachService {
  static const String _geminiApiBase =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static const List<String> _fallbackModels = [
    'gemini-3-flash-preview',
    'gemini-3.1-flash-lite-preview',
    'gemini-2.5-flash',
  ];

  static const String _systemInstruction =
      'Bạn là trợ lý sức khỏe của ứng dụng HealthFlow. '
      'Trả lời bằng tiếng Việt, thân thiện, súc tích và dễ hiểu. '
      'Ưu tiên ngắn gọn nhưng không bỏ sót ý chính. '
      'Chỉ nhận xét chỉ số cá nhân dựa trên dữ liệu được cung cấp, '
      'không tự tạo số liệu sức khỏe. '
      'Không chẩn đoán bệnh, kê đơn hay hướng dẫn dùng thuốc. '
      'Nếu có dấu hiệu nguy hiểm như đau ngực, khó thở, ngất, yếu liệt, '
      'khuyên gọi cấp cứu 115 ngay. '
      'Luôn nhắc ngắn gọn rằng thông tin chỉ mang tính tham khảo.';

  static String? get _baseUrl => ApiConfig.baseUrl;

  static bool get isConfigured => _baseUrl != null || ApiConfig.hasLocalGeminiKey;

  static Future<String?> _defaultIdTokenProvider() async {
    final user = FirebaseBootstrap.auth?.currentUser;
    if (user == null) return null;
    try {
      return await user.getIdToken();
    } catch (_) {
      return null;
    }
  }

  static String _normalizeText(String raw) {
    return raw
        .replaceAll(RegExp(r'^\s*#{1,6}[ \t]+', multiLine: true), '')
        .replaceAll(RegExp(r'^[ \t]*[-*][ \t]+', multiLine: true), '• ')
        .replaceAllMapped(RegExp(r'\*\*([^\n]+?)\*\*'), (m) => m.group(1)!)
        .replaceAllMapped(RegExp(r'\*([^*\n]+)\*'), (m) => m.group(1)!)
        .trim();
  }

  static String _buildUserPrompt({
    required String question,
    required String dataSummary,
    required List<({bool fromUser, String text})> history,
  }) {
    final lines = <String>[];
    if (dataSummary.trim().isNotEmpty) {
      lines.add('Số liệu sức khỏe của người dùng:\n$dataSummary\n');
    }
    if (history.isNotEmpty) {
      lines.add('Hội thoại gần đây:');
      for (final turn in history) {
        lines.add('${turn.fromUser ? 'Người dùng' : 'Trợ lý'}: ${turn.text}');
      }
      lines.add('');
    }
    lines.add('Câu hỏi mới của người dùng: ${question.trim()}');
    return lines.join('\n');
  }

  /// Hỏi trợ lý AI thông qua Cloudflare Worker hoặc Gemini REST API trực tiếp.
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
    final recent = history.length > 6
        ? history.sublist(history.length - 6)
        : history;

    final httpClient = client ?? http.Client();
    final shouldCloseClient = client == null;
    try {
      // Giữ nguyên hợp đồng proxy khi caller chỉ định baseUrlOverride (phục vụ test/Worker).
      if (baseUrlOverride != null) {
        final baseUrl = ApiConfig.normalizeBaseUrl(baseUrlOverride);
        if (baseUrl == null) return null;
        return await _askViaWorker(
          httpClient: httpClient,
          baseUrl: baseUrl,
          question: question,
          dataSummary: dataSummary,
          recent: recent,
          completeResponse: completeResponse,
          idTokenProvider: idTokenProvider,
        );
      }

      // 1. Thử Cloudflare Worker nếu được cấu hình và có Firebase ID token.
      final proxyUrl = _baseUrl;
      if (proxyUrl != null) {
        final viaWorker = await _askViaWorker(
          httpClient: httpClient,
          baseUrl: proxyUrl,
          question: question,
          dataSummary: dataSummary,
          recent: recent,
          completeResponse: completeResponse,
          idTokenProvider: idTokenProvider,
        );
        if (viaWorker != null) return viaWorker;
      }

      // 2. Chỉ cho phép gọi trực tiếp Gemini REST API trong bản debug (dev cục bộ).
      final directKey = kDebugMode ? ApiConfig.geminiApiKey : null;
      if (directKey != null) {
        return await _askDirectGemini(
          httpClient: httpClient,
          apiKey: directKey,
          question: question,
          dataSummary: dataSummary,
          recent: recent,
          completeResponse: completeResponse,
        );
      }

      return null;
    } finally {
      if (shouldCloseClient) {
        httpClient.close();
      }
    }
  }

  static Future<String?> _askViaWorker({
    required http.Client httpClient,
    required String baseUrl,
    required String question,
    required String dataSummary,
    required List<({bool fromUser, String text})> recent,
    required bool completeResponse,
    IdTokenProvider? idTokenProvider,
  }) async {
    final token = await (idTokenProvider ?? _defaultIdTokenProvider)();
    if (token == null || token.trim().isEmpty) {
      if (kDebugMode) {
        debugPrint('RemoteCoachService: chưa có Firebase ID token hợp lệ.');
      }
      return null;
    }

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
        if (kDebugMode) {
          debugPrint('RemoteCoachService: Worker HTTP ${response.statusCode}');
        }
        return null;
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return null;
      final text = decoded['text'];
      if (text is! String) return null;
      final cleaned = text.trim();
      return cleaned.isEmpty ? null : cleaned;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('RemoteCoachService lỗi kết nối proxy: ${e.runtimeType}');
      }
      return null;
    }
  }

  static Future<String?> _askDirectGemini({
    required http.Client httpClient,
    required String apiKey,
    required String question,
    required String dataSummary,
    required List<({bool fromUser, String text})> recent,
    required bool completeResponse,
  }) async {
    final models = <String>[
      ApiConfig.geminiModel,
      for (final m in _fallbackModels)
        if (m != ApiConfig.geminiModel) m,
    ];

    final payload = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': _systemInstruction},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'text': _buildUserPrompt(
                question: question,
                dataSummary: dataSummary,
                history: recent,
              ),
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.4,
        'maxOutputTokens': completeResponse ? 4096 : 900,
      },
    });

    for (final model in models) {
      final endpoint = Uri.parse(
        '$_geminiApiBase/${Uri.encodeComponent(model)}:generateContent',
      );
      try {
        final response = await httpClient
            .post(
              endpoint,
              headers: {
                'Content-Type': 'application/json; charset=utf-8',
                'x-goog-api-key': apiKey,
              },
              body: payload,
            )
            .timeout(const Duration(seconds: 25));

        if (response.statusCode == 429 || response.statusCode == 404) {
          if (kDebugMode) {
            debugPrint(
              'RemoteCoachService: Gemini $model HTTP ${response.statusCode}, thử model dự phòng.',
            );
          }
          continue;
        }
        if (response.statusCode != 200) {
          if (kDebugMode) {
            debugPrint(
              'RemoteCoachService: Gemini $model HTTP ${response.statusCode}',
            );
          }
          return null;
        }

        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! Map<String, dynamic>) continue;
        final candidates = decoded['candidates'];
        if (candidates is! List || candidates.isEmpty) continue;
        final first = candidates.first;
        if (first is! Map<String, dynamic>) continue;
        final content = first['content'];
        if (content is! Map<String, dynamic>) continue;
        final parts = content['parts'];
        if (parts is! List) continue;

        final buffer = StringBuffer();
        for (final part in parts) {
          if (part is Map<String, dynamic> && part['text'] is String) {
            buffer.write(part['text'] as String);
          }
        }
        final cleaned = _normalizeText(buffer.toString());
        if (cleaned.isNotEmpty) return cleaned;
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'RemoteCoachService lỗi gọi Gemini trực tiếp ($model): ${e.runtimeType}',
          );
        }
      }
    }
    return null;
  }
}
