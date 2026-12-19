import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Nối trợ lý sức khỏe với mô hình ngôn ngữ Gemini (tùy chọn).
///
/// Chỉ bật khi build với khóa API:
/// `flutter run --dart-define=GEMINI_API_KEY=xxxx`
/// (có thể đổi mô hình bằng `--dart-define=GEMINI_MODEL=...`).
///
/// Không có khóa thì [isConfigured] là `false` và ứng dụng chỉ dùng trợ lý
/// chạy trên máy. Mọi lỗi mạng/API đều trả về `null` để màn hình tự quay về
/// trợ lý trên máy.
///
/// Lưu ý bảo mật: khóa nhúng trong ứng dụng có thể bị trích xuất khỏi file
/// cài đặt. Với bản phát hành thật, nên gọi qua máy chủ trung gian của bạn.
class RemoteCoachService {
  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String _model = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3-flash-preview',
  );

  static String get _cleanApiKey => _apiKey.trim();

  static bool get isConfigured => _cleanApiKey.isNotEmpty;

  static List<String> get _candidateModels {
    final primary = _model.trim().isEmpty
        ? 'gemini-3-flash-preview'
        : _model.trim();
    return <String>{
      primary,
      'gemini-3-flash-preview',
      'gemini-3.1-flash-lite-preview',
      'gemini-2.5-flash',
    }.toList(growable: false);
  }


  static const String _system =
      'Bạn là trợ lý sức khỏe của ứng dụng HealthFlow. '
      'Trả lời bằng tiếng Việt, thân thiện và dễ hiểu. '
      'Phải trả lời đầy đủ tất cả các ý trong câu hỏi. '
      'Ưu tiên ngắn gọn, nhưng không bỏ sót nội dung. '
      'Với câu hỏi nhiều ý, có thể trả lời khoảng 250-350 từ. '
      'Chia nội dung thành các mục rõ ràng khi cần. '
      'Có thể dùng chữ in đậm và danh sách để dễ đọc. '
      'Nếu câu hỏi yêu cầu định dạng riêng thì tuân theo định dạng đó. '
      'Với câu hỏi kiến thức chung, giải thích bằng kiến thức phổ thông. '
      'Khi nhận xét chỉ số cá nhân, chỉ dựa trên dữ liệu được cung cấp. '
      'Nếu thiếu dữ liệu thì nói rõ là thiếu. '
      'Không tự tạo số liệu sức khỏe. '
      'Không chẩn đoán bệnh, kê đơn hay hướng dẫn dùng thuốc. '
      'Khi số liệu bất thường hoặc người dùng lo lắng, khuyên gặp bác sĩ. '
      'Nếu có dấu hiệu nguy hiểm như đau ngực, khó thở, ngất, '
      'yếu liệt, khuyên gọi cấp cứu 115 ngay. '
      'Luôn nhắc thông tin y khoa chỉ mang tính tham khảo. '
      'Hoàn thành đầy đủ câu trả lời trước khi kết thúc.';


  /// Hỏi mô hình. [history] là các lượt gần nhất dạng (người dùng?, nội dung).
  static Future<String?> ask({
    required String question,
    required String dataSummary,
    List<({bool fromUser, String text})> history = const [],
    bool completeResponse = false,
  }) async {
    if (!isConfigured) return null;

    final recent = history.length > 6 ? history.sublist(history.length - 6) : history;
    final buffer = StringBuffer('Số liệu sức khỏe của người dùng:\n$dataSummary\n\n');
    if (recent.isNotEmpty) {
      buffer.writeln('Hội thoại gần đây:');
      for (final turn in recent) {
        buffer.writeln('${turn.fromUser ? 'Người dùng' : 'Trợ lý'}: ${turn.text}');
      }
      buffer.writeln();
    }
    buffer.write('Câu hỏi mới của người dùng: $question');

    final requestBody = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': _system},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': buffer.toString()},
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.4,
        'maxOutputTokens': completeResponse ? 4096 : 700,
      },
    });

    for (final candidate in _candidateModels) {
      try {
        final response = await http
            .post(
              Uri.parse(
                'https://generativelanguage.googleapis.com/v1beta/models/$candidate:generateContent',
              ),
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': _cleanApiKey,
              },
              body: requestBody,
            )
            .timeout(const Duration(seconds: 20));

        if (response.statusCode != 200) {
          debugPrint(
            'RemoteCoachService ($candidate): HTTP ${response.statusCode}',
          );
          if (response.statusCode == 400 ||
              response.statusCode == 401 ||
              response.statusCode == 403) {
            return null;
          }
          continue;
        }
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final candidates = data is Map ? data['candidates'] : null;
        if (candidates is! List || candidates.isEmpty) continue;
        final candidateData = candidates.first as Map;
        final finishReason = candidateData['finishReason'];

        debugPrint(
          'Gemini model: $candidate | finishReason: $finishReason',
        );

        debugPrint('Gemini usage: ${data['usageMetadata']}');

        if (completeResponse && finishReason != 'STOP') {
          continue;
        }

        final parts = candidateData['content']?['parts'];
        if (parts is! List) continue;

        final text = parts
            .map((p) => p is Map ? (p['text'] ?? '').toString() : '')
            .join()
            .replaceAll(RegExp(r'^\s*#{1,6}[ \t]+', multiLine: true), '')
            .replaceAll(RegExp(r'^[ \t]*[-*][ \t]+', multiLine: true), '• ')
            .replaceAllMapped(
          RegExp(r'\*\*([^\n]+?)\*\*'),
              (match) => match.group(1)!,
        )
            .replaceAllMapped(
          RegExp(r'\*([^*\n]+)\*'),
              (match) => match.group(1)!,
        )
            .trim();

        if (text.isNotEmpty) return text;

      } catch (e) {
        debugPrint('RemoteCoachService ($candidate) lỗi: $e');
      }
    }
    return null;
  }
}
