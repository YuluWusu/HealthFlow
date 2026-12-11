import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Nhận dạng giọng nói (ưu tiên tiếng Việt) dùng cho nhập chỉ số bằng giọng nói
/// và hỏi trợ lý. Bọc plugin `speech_to_text`; mọi lỗi (máy không hỗ trợ, bị từ
/// chối quyền micro, đang chạy test) đều được xử lý êm: [init] trả về `false`.
class VoiceInput {
  final SpeechToText _speech = SpeechToText();

  bool _ready = false;
  String? _localeId;
  bool _hasVietnamese = false;

  /// Máy có gói nhận dạng tiếng Việt không (sau khi [init] thành công).
  bool get hasVietnamese => _hasVietnamese;

  bool get isListening => _ready && _speech.isListening;

  /// Khởi tạo và xin quyền micro. Trả về `false` nếu không dùng được.
  Future<bool> init({void Function(String message)? onError}) async {
    if (_ready) return true;
    try {
      _ready = await _speech.initialize(
        onError: (e) => onError?.call(e.errorMsg),
      );
      if (_ready) {
        final locales = await _speech.locales();
        for (final l in locales) {
          if (l.localeId.toLowerCase().replaceAll('-', '_').startsWith('vi')) {
            _localeId = l.localeId;
            _hasVietnamese = true;
            break;
          }
        }
      }
    } catch (e) {
      debugPrint('VoiceInput.init lỗi: $e');
      _ready = false;
    }
    return _ready;
  }

  /// Bắt đầu nghe. [onResult] được gọi liên tục với bản ghi tạm và một lần cuối
  /// với `isFinal == true`.
  Future<void> listen({
    required void Function(String text, bool isFinal) onResult,
    Duration listenFor = const Duration(seconds: 10),
  }) async {
    if (!_ready) return;
    try {
      await _speech.listen(
        onResult: (result) => onResult(result.recognizedWords, result.finalResult),
        localeId: _localeId,
        listenFor: listenFor,
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(partialResults: true, cancelOnError: true),
      );
    } catch (e) {
      debugPrint('VoiceInput.listen lỗi: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await _speech.cancel();
    } catch (_) {}
  }
}
