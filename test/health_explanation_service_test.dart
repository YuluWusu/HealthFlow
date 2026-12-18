import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/services/health_explanation_service.dart';
import 'package:healthcare/services/health_rag_service.dart';
import 'package:healthcare/utils/health_rule_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HealthRuleEngine engine;
  late HealthRagService rag;
  late int calls;
  late String sent;
  late HealthExplanationService service;
  const adult = {'age_years': 25, 'pregnant': false, 'adult_asian': true};

  HealthMetric measurement(HealthMetricType type, double value) => HealthMetric(
    id: 'PRIVATE-RECORD', userId: 'PRIVATE-USER', type: type,
    value: value, recordedAt: DateTime(2026, 12, 8), note: 'PRIVATE-NOTE',
  );

  setUpAll(() async {
    engine = await HealthRuleEngine.load();
    rag = await HealthRagService.load();
  });
  setUp(() {
    calls = 0;
    sent = '';
    service = HealthExplanationService(request: ({required question, required dataSummary}) async {
      calls++;
      sent = '$question\n$dataSummary';
      return 'Nội dung minh họa.';
    });
  });

  Future<String?> explain(HealthMetricType type, double value,
      {Map<String, Object?> context = adult, bool confirmed = true}) =>
      service.explain(metric: measurement(type, value), engine: engine, rag: rag,
          context: context, syntheticDataConfirmed: confirmed);

  test('Gửi đúng chỉ số, kết quả và kiến thức truy xuất, không gửi hồ sơ', () async {
    expect(await explain(HealthMetricType.bmi, 24.56789), 'Nội dung minh họa.');
    expect(calls, 1);
    expect(sent, contains('24.56789'));
    expect(sent, contains('Thừa cân'));
    expect(sent, contains('BYT-01'));
    expect(sent, isNot(contains('PRIVATE-')));
    expect(sent, isNot(contains('ADA-02')));
  });
  test('Không gửi khi chưa xác nhận số liệu giả lập', () async {
    expect(await explain(HealthMetricType.bmi, 24.5, confirmed: false), isNull);
    expect(calls, 0);
  });
  test('Thiếu ngữ cảnh hoặc số liệu không hợp lệ thì không gửi', () async {
    expect(await explain(HealthMetricType.bloodGlucose, 110, context: const {}), isNull);
    expect(await explain(HealthMetricType.weight, -1), isNull);
    expect(calls, 0);
  });
  test('Cảnh báo đường huyết thấp không chờ AI', () async {
    expect(await explain(HealthMetricType.bloodGlucose, 50, context: const {}), isNull);
    expect(calls, 0);
  });
  test('Lỗi API trả null, không thay đổi kết quả offline', () async {
    service = HealthExplanationService(request: ({required question, required dataSummary}) async {
      throw StateError('network error');
    });
    expect(await explain(HealthMetricType.bmi, 24.5), isNull);
    expect(engine.evaluate(metric: 'bmi', value: 24.5, context: adult).ruleId, 'BMI-3');
  });
  test('Phản hồi rỗng trả null', () async {
    service = HealthExplanationService(request: ({required question, required dataSummary}) async => '  ');
    expect(await explain(HealthMetricType.bmi, 24.5), isNull);
  });
}
