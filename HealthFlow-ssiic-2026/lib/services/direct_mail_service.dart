import 'dart:convert';

import 'package:http/http.dart' as http;

/// Kết quả gửi email góp ý trực tiếp ngay trong ứng dụng.
class DirectMailResult {
  const DirectMailResult({
    required this.sent,
    required this.needsFirstTimeActivation,
    required this.message,
  });

  /// Email đã được máy chủ chuyển tiếp tiếp nhận thành công.
  final bool sent;

  /// Trường hợp hộp thư nhận chưa bấm nút kích hoạt lần đầu từ FormSubmit.
  final bool needsFirstTimeActivation;

  /// Thông báo hiển thị cho người dùng.
  final String message;
}

/// Dịch vụ gửi email trực tiếp qua HTTPS ngay khi người dùng bấm nút Gửi
/// (không cần mở ứng dụng Gmail bên ngoài rồi bấm gửi thêm lần nữa).
class DirectMailService {
  DirectMailService({http.Client? client}) : _client = client ?? http.Client();

  static DirectMailService instance = DirectMailService();

  /// Cho phép cấu hình webhook riêng (Google Apps Script / Cloud Function) nếu muốn.
  static const String _customWebhookUrl = String.fromEnvironment(
    'SUPPORT_WEBHOOK_URL',
  );

  final http.Client _client;

  Future<DirectMailResult> sendSupportEmail({
    required String targetEmail,
    required String senderName,
    required String senderEmail,
    required String category,
    required int rating,
    required String subject,
    required String body,
    required String appVersion,
  }) async {
    final endpoint = _customWebhookUrl.trim().isNotEmpty
        ? Uri.parse(_customWebhookUrl.trim())
        : Uri.parse('https://formsubmit.co/ajax/${targetEmail.trim()}');

    final replyTo =
        senderEmail.contains('@') ? senderEmail.trim() : targetEmail.trim();

    final payload = <String, String>{
      'name': senderName,
      'email': replyTo,
      '_replyto': replyTo,
      '_subject': subject,
      'Loại yêu cầu': category,
      'Đánh giá': '$rating / 5 sao',
      'Người gửi': '$senderName ($senderEmail)',
      'Phiên bản': 'HealthFlow v$appVersion',
      'Nội dung chi tiết': body,
      '_template': 'table',
      '_captcha': 'false',
      '_url': 'https://healthflow.app/support',
    };

    try {
      final response = await _client
          .post(
            endpoint,
            headers: const {
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
              'Origin': 'https://healthflow.app',
              'Referer': 'https://healthflow.app/support',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));

      Map<String, Object?> decoded = const {};
      try {
        final raw = jsonDecode(response.body);
        if (raw is Map) {
          decoded = Map<String, Object?>.from(raw);
        }
      } catch (_) {}

      final successVal = '${decoded['success'] ?? ''}'.toLowerCase();
      final serverMessage = '${decoded['message'] ?? ''}'.trim();

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          (successVal == 'true' || _customWebhookUrl.isNotEmpty)) {
        return DirectMailResult(
          sent: true,
          needsFirstTimeActivation: false,
          message:
              'Đã gửi yêu cầu trực tiếp tới hộp thư $targetEmail! Chúng tôi sẽ phản hồi sớm nhất.',
        );
      }

      if (serverMessage.toLowerCase().contains('activation') ||
          serverMessage.toLowerCase().contains('activate')) {
        return DirectMailResult(
          sent: true,
          needsFirstTimeActivation: true,
          message:
              'Đã gửi yêu cầu! (Chủ hộp thư $targetEmail chỉ cần bấm "Activate Form" trong Gmail lần đầu để nhận tự động mọi thư tiếp theo).',
        );
      }

      return DirectMailResult(
        sent: false,
        needsFirstTimeActivation: false,
        message: serverMessage.isNotEmpty
            ? 'Máy chủ thư phản hồi: $serverMessage'
            : 'Không thể gửi email trực tiếp lúc này (mã ${response.statusCode}).',
      );
    } catch (_) {
      return const DirectMailResult(
        sent: false,
        needsFirstTimeActivation: false,
        message:
            'Không thể kết nối máy chủ gửi thư. Vui lòng kiểm tra kết nối mạng.',
      );
    }
  }
}
