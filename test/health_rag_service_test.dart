import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/services/health_rag_service.dart';
import 'package:healthcare/utils/health_rule_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HealthRuleEngine engine;
  late HealthRagService rag;
  const adult = {'age_years': 25, 'pregnant': false, 'adult_asian': true};

  setUpAll(() async {
    engine = await HealthRuleEngine.load();
    rag = await HealthRagService.load();
  });

  List<HealthKnowledgeChunk> getChunks(String metric, double value,
      {double? secondary, Map<String, Object?> context = const {}}) {
    final result = engine.evaluate(metric: metric, value: value,
        valueSecondary: secondary, context: context);
    return rag.retrieve(metric: metric, result: result, engine: engine);
  }

  test('BMI truy xuất đúng chủ đề và nguồn', () {
    final chunks = getChunks('bmi', 24.5, context: adult);
    expect(chunks.map((c) => c.id), containsAll(['BMI-REF', 'BMI-LIMIT']));
    expect(chunks.every((c) => c.metric == 'bmi'), isTrue);
  });

  test('Đường huyết lúc đói không lấy đoạn hạ đường huyết', () {
    final chunks = getChunks('blood_glucose', 110, context: {
      ...adult, 'glucose_context': 'fasting_venous_plasma',
    });
    final ids = chunks.map((c) => c.id).toList();
    expect(ids.first, 'GLU-FASTING');
    expect(ids, isNot(contains('GLU-LOW')));
    expect(ids, isNot(contains('GLU-LEVEL3-SEVERE')));
  });

  test('Cờ đường huyết thấp lấy tài liệu an toàn đúng luật', () {
    final chunks = getChunks('blood_glucose', 50);
    final ids = chunks.map((c) => c.id).toList();
    expect(ids.take(2), containsAll(['GLU-LOW', 'GLU-LEVEL3-SEVERE']));
    expect(ids, isNot(contains('GLU-FASTING')));
  });

  test('Thiếu ngữ cảnh hoặc chỉ số lạ không tạo căn cứ giả', () {
    expect(getChunks('blood_glucose', 110), isEmpty);
    expect(getChunks('unknown_metric', 100), isEmpty);
    expect(getChunks('weight', -1), isEmpty);
  });

  test('Các chỉ số còn lại có đoạn kiến thức phù hợp', () {
    expect(getChunks('weight', 70), isNotEmpty);
    expect(getChunks('steps', 4000), isNotEmpty);
    expect(getChunks('heart_rate', 75,
      context: {...adult, 'resting': true}), isNotEmpty);
    expect(getChunks('sleep', 7.5, context: adult), isNotEmpty);
    expect(getChunks('blood_pressure', 120, secondary: 80,
      context: {...adult, 'measurement_setting': 'clinic'}), isNotEmpty);
  });

  test('Ngữ cảnh chứa mã nguồn và đường dẫn đúng', () {
    final result = engine.evaluate(metric: 'bmi', value: 24.5, context: adult);
    final text = rag.buildReferenceContext(metric: 'bmi', result: result,
        engine: engine);
    expect(text, contains('BYT-01'));
    expect(text, contains(engine.source('BYT-01')!['url'] as String));
    expect(text, isNot(contains('ADA-02')));
  });
}
