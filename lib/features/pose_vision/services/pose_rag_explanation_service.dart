import 'package:flutter/foundation.dart';

import '../models/pose_telemetry_response.dart';
import '../../../services/remote_coach_service.dart';

typedef PoseExplanationRequest = Future<String?> Function({
  required String question,
  required String dataSummary,
});

@immutable
class PoseKnowledgeChunk {
  const PoseKnowledgeChunk({
    required this.id,
    required this.exerciseId,
    required this.keywords,
    required this.source,
    required this.text,
  });

  final String id;
  final String exerciseId;
  final List<String> keywords;
  final String source;
  final String text;
}

/// Truy xuất kiến thức sinh cơ học nội bộ và kết hợp Gemini ([RemoteCoachService])
/// để diễn giải báo cáo kỹ thuật sau hiệp, không chạy trong vòng lặp 30 FPS.
class PoseRagExplanationService {
  const PoseRagExplanationService({this.request});

  final PoseExplanationRequest? request;

  static const List<PoseKnowledgeChunk> _knowledgeBase = <PoseKnowledgeChunk>[
    PoseKnowledgeChunk(
      id: 'POSE-PU-CORE',
      exerciseId: 'ai_pose_pushup',
      keywords: <String>['hông', 'võng', '150', '155', 'bụng'],
      source: 'HealthFlow Calisthenics Biomechanics Guide',
      text:
          'Khi chống đẩy, góc Vai-Hông-Cổ chân dưới 150° cho thấy lõi (core) và cơ mông chưa gồng đủ, làm tăng tải lên cột sống thắt lưng. Cần giữ khung chậu trung tính suốt chu kỳ hạ và đẩy.',
    ),
    PoseKnowledgeChunk(
      id: 'POSE-PU-ROM',
      exerciseId: 'ai_pose_pushup',
      keywords: <String>['khuỷu', '85', '90', 'lockout', 'sâu', '155', '160'],
      source: 'NSCA Bodyweight Resistance Standards',
      text:
          'Biên độ chuẩn ở Push-up yêu cầu hạ ngực tới góc khuỷu tay ≤ 85–90° và đẩy lên duỗi gần hoàn toàn (> 155°) để kích hoạt tối đa cơ ngực lớn, delta trước và tay sau.',
    ),
    PoseKnowledgeChunk(
      id: 'POSE-PU-TEMPO',
      exerciseId: 'ai_pose_pushup',
      keywords: <String>['tốc độ', 'hạ', 'kiểm soát', 'rep'],
      source: 'HealthFlow Rep Velocity & Tempo Notes',
      text:
          'Pha hạ có kiểm soát (khoảng 1,5–2 giây) giúp ổn định khớp vai và tránh rơi tự do, trong khi sự suy giảm tốc độ đẩy lớn ở cuối hiệp phản ánh mệt mỏi cơ bắp tích lũy.',
    ),
    PoseKnowledgeChunk(
      id: 'POSE-FL-LINE',
      exerciseId: 'ai_pose_front_lever',
      keywords: <String>['lưng', 'hông', 'nghiêng', '15', 'không gồng bụng', 'chân'],
      source: 'HealthFlow Calisthenics Static Hold Contract',
      text:
          'Front Lever chuẩn đòi hỏi góc Vai-Hông-Cổ chân > 155° và trục Vai-Hông song song sàn (độ lệch phương ngang ≤ 15°). Chân cao hoặc võng hông thường xuất phát từ thiếu lực kéo xô hoặc siết core chưa đủ.',
    ),
    PoseKnowledgeChunk(
      id: 'POSE-FL-ARMS',
      exerciseId: 'ai_pose_front_lever',
      keywords: <String>['cong tay', 'khuỷu', '155'],
      source: 'Straight-Arm Scapular Strength Reference',
      text:
          'Gập khuỷu tay (< 155°) khi giữ Front Lever chuyển tải từ lưng xô sang tay trước và làm sai biến thể thẳng tay. Nên lùi về biến thể tuck/advanced tuck để giữ khuỷu khóa thẳng.',
    ),
  ];

  /// Truy xuất các đoạn kiến thức phù hợp với bài tập và nội dung báo cáo hiện tại.
  static List<PoseKnowledgeChunk> retrieveChunks(PoseSetReportResponse report) {
    final hay =
        '${report.assessment} ${report.actionItems.map((a) => '${a.title} ${a.detail}').join(' ')}'
            .toLowerCase();

    final candidates = _knowledgeBase
        .where((c) => c.exerciseId == report.exerciseId)
        .toList(growable: false);

    final scored = <({PoseKnowledgeChunk chunk, int score})>[];
    for (final chunk in candidates) {
      var hits = 0;
      for (final kw in chunk.keywords) {
        if (hay.contains(kw)) hits += 1;
      }
      scored.add((chunk: chunk, score: hits));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((e) => e.chunk).toList(growable: false);
  }

  /// Làm giàu [report] bằng diễn giải RAG + Gemini; trả nguyên [report] nếu offline.
  Future<PoseSetReportResponse> enrichReport(PoseSetReportResponse report) async {
    if (request == null && !RemoteCoachService.isConfigured) {
      return report;
    }
    final chunks = retrieveChunks(report);
    if (chunks.isEmpty) {
      return report;
    }

    final refBuffer = StringBuffer();
    for (final c in chunks) {
      refBuffer.writeln('[${c.id}] (${c.source}): ${c.text}');
    }

    final summary = StringBuffer()
      ..writeln('Bài tập: ${report.title} (${report.exerciseId})')
      ..writeln('Số rep/lần đo: ${report.repsAnalyzed}, điểm TB: ${report.averageScore}/100')
      ..writeln(
        'Khung hình hợp lệ: ${report.framesValid}/${report.framesTotal}, '
        'lỗi: ${report.errorCount}, lưu ý: ${report.cautionCount}',
      )
      ..writeln('Đánh giá hiện tại: ${report.assessment}')
      ..writeln('Tài liệu tham chiếu:\n$refBuffer');

    const question = '''
Dựa trên số liệu đo và tài liệu tham chiếu, hãy viết nhận xét kỹ thuật ngắn bằng tiếng Việt (80-120 từ) để hiển thị trong báo cáo sau hiệp tập:
1. Giải thích ngắn gọn ý nghĩa điểm số và lỗi/lưu ý chính.
2. Đưa ra 1 lưu ý an toàn khớp và 1 bước điều chỉnh cụ thể cho hiệp tiếp theo.
Yêu cầu: văn bản thuần, không markdown **, *, #; không tự bịa thêm số đo ngoài dữ liệu cung cấp.
''';

    try {
      final caller = request ??
          ({required String question, required String dataSummary}) =>
              RemoteCoachService.ask(
                question: question,
                dataSummary: dataSummary,
                completeResponse: true,
              );
      final answer = await caller(
        question: question,
        dataSummary: summary.toString(),
      ).timeout(const Duration(seconds: 25));

      final trimmed = answer?.trim();
      if (trimmed == null || trimmed.isEmpty) {
        return report;
      }
      return report.copyWith(
        ragNarrative: trimmed,
        ragSources: chunks.map((c) => '${c.id}: ${c.source}').toList(),
      );
    } catch (_) {
      return report;
    }
  }
}
