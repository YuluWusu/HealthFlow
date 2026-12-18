import '../models/health_metric.dart';
import '../utils/health_assessor.dart';
import '../utils/health_rule_engine.dart';
import 'health_rag_service.dart';
import 'remote_coach_service.dart';

/// Adapter for educational demos with synthetic measurements only.
typedef HealthExplanationRequest = Future<String?> Function({
  required String question,
  required String dataSummary,
});

class HealthExplanationService {
  const HealthExplanationService({this.request});

  final HealthExplanationRequest? request;

  // Local safety information is displayed without waiting for the LLM.
  static bool needsImmediateLocalHandling(HealthRuleResult result) =>
      const {'BP-01', 'GLU-01', 'GLU-02'}.contains(result.ruleId);

  static bool canExplain(HealthMetricType type, HealthRuleResult result) {
    if (needsImmediateLocalHandling(result)) return false;
    if (result.ruleId != null && result.level != 'unknown') return true;
    return (type == HealthMetricType.weight || type == HealthMetricType.steps) &&
        result.sourceIds.isNotEmpty && result.explanation.isNotEmpty;
  }

  Future<String?> explain({
    required HealthMetric metric,
    required HealthRuleEngine engine,
    required HealthRagService rag,
    required Map<String, Object?> context,
    required bool syntheticDataConfirmed,
  }) async {
    if (!syntheticDataConfirmed ||
        (request == null && !RemoteCoachService.isConfigured)) {
      return null;
    }
    final result = HealthAssessor.assessStandardized(metric,
        engine: engine, context: context);
    if (!canExplain(metric.type, result)) return null;
    final references = rag.buildReferenceContext(
      metric: metric.type.storeName, result: result, engine: engine,
    );
    if (references.trim().isEmpty) return null;

    final unit = metric.type == HealthMetricType.bmi ? 'kg/m²' : metric.type.unit;
    final secondary = metric.valueSecondary;
    final measurement = '${metric.value}${secondary == null ? '' : '/$secondary'} $unit';
    // Do not send names, record IDs, timestamps, notes or other measurements.
    final summary = StringBuffer()
      ..writeln('Tình huống giả lập phục vụ giáo dục, không phải hồ sơ bệnh nhân.')
      ..writeln('Chỉ số: ${metric.type.label}')
      ..writeln('Giá trị gốc: $measurement')
      ..writeln('Kết quả đối chiếu offline: ${result.label}')
      ..writeln('Giải thích offline: ${result.explanation}');
    if (metric.type == HealthMetricType.bmi) {
      summary.writeln('Chỉ đối chiếu theo bảng người trưởng thành châu Á nếu phù hợp.');
    }
    for (final key in ['measurement_setting', 'glucose_context', 'resting']) {
      if (context[key] != null) summary.writeln('$key: ${context[key]}');
    }
    // Sleep ranges vary by age group; no exact age needs to leave the device.
    final age = context['age_years'];
    if (metric.type == HealthMetricType.sleep && age is int && age >= 18) {
      summary.writeln('Nhóm tuổi giả lập: ${age <= 60 ? '18–60' : age <= 64 ? '61–64' : '65+'}');
    }
    summary..writeln('\nTài liệu tham chiếu đã truy xuất:')..writeln(references);

    const question = '''
Giải thích chỉ số sức khỏe giả lập bằng tiếng Việt
đơn giản, dễ hiểu cho người không có kiến thức y khoa.

Trình bày đầy đủ theo 3 mục:

1. Ý nghĩa chỉ số:
Giải thích giá trị và kết quả đánh giá offline.

2. Tại sao cần quan tâm:
Giải thích ý nghĩa sức khỏe và giới hạn của chỉ số.

3. Khuyến nghị chung:
Đưa ra thông tin sức khỏe phổ thông phù hợp
với tài liệu tham chiếu.

Yêu cầu:
- Khoảng 100 đến 150 từ.
- Không cần câu chào hỏi.
- Không sử dụng thuật ngữ khó hiểu.
- Chỉ dựa trên tài liệu được cung cấp.
- Không thay đổi kết quả đánh giá offline.
- Không tự thêm ngưỡng y khoa.
- Không chẩn đoán, kê đơn hoặc tư vấn điều trị cá nhân.
- Nếu thiếu căn cứ thì nói rõ.
- Không tạo mục nguồn tham chiếu.
- Phải hoàn thành đầy đủ câu trả lời.
- Trả về văn bản thuần, không dùng markdown.
- Không dùng ký tự **, *, # hoặc dấu gạch đầu dòng markdown.
- Trình bày thành 3 mục rõ ràng:
  Ý nghĩa chỉ số:
  Tại sao cần quan tâm:
  Khuyến nghị chung:
- Mỗi mục từ 1 đến 2 câu ngắn.
''';

    try {
      final HealthExplanationRequest request =
          this.request ??
                  ({required String question, required String dataSummary}) =>
                  RemoteCoachService.ask(
                    question: question,
                    dataSummary: dataSummary,
                    completeResponse: true,
                  );
      final answer = await request(question: question,
          dataSummary: summary.toString()).timeout(const Duration(seconds: 40));
      final text = answer?.trim();
      return text == null || text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }
}
