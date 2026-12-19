
import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/utils/health_assessor.dart';
import 'package:healthcare/utils/health_rule_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HealthRuleEngine engine;

  setUpAll(() async {
    engine = await HealthRuleEngine.load();
  });

  test('HealthAssessor đánh giá BMI bằng bộ luật JSON', () {
    final metric = HealthMetric(
      id: 'test-bmi',
      userId: 'test-user',
      type: HealthMetricType.bmi,
      value: 24.5,
      recordedAt: DateTime(2026, 12, 8),
    );

    final result = HealthAssessor.assessStandardized(
      metric,
      engine: engine,
      context: const {
        'age_years': 25,
        'adult_asian': true,
        'pregnant': false,
      },
    );

    expect(result.ruleId, 'BMI-3');
    expect(result.label, 'Thừa cân');
    expect(result.level, 'caution');
    expect(result.sourceIds, isNotEmpty);
    expect(result.disclaimer, isNotEmpty);
  });

  test('Không tự phân loại khi thiếu ngữ cảnh', () {
    final metric = HealthMetric(
      id: 'test-glucose',
      userId: 'test-user',
      type: HealthMetricType.bloodGlucose,
      value: 110,
      recordedAt: DateTime(2026, 12, 8),
    );

    final result = HealthAssessor.assessStandardized(
      metric,
      engine: engine,
    );

    expect(result.level, 'unknown');
  });
}
