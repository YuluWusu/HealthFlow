import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/utils/health_rule_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HealthRuleEngine engine;
  const adult = <String, Object?>{'age_years': 30, 'pregnant': false};
  setUpAll(() async { engine = await HealthRuleEngine.load(); });

  test('load JSON and source metadata', () {
    expect(engine.version, startsWith('1.1'));
    expect(engine.disclaimer, isNotEmpty);
    expect(engine.source('BYT-01')?['url'], isNotEmpty);
  });
  test('BMI boundaries and no rounding', () {
    const context = {...adult, 'adult_asian': true};
    for (final item in <double, String>{18.49:'BMI-1',18.5:'BMI-2',22.99:'BMI-2',23:'BMI-3',25:'BMI-4',30:'BMI-5'}.entries) {
      expect(engine.evaluate(metric:'bmi', value:item.key, context:context).ruleId, item.value);
    }
    expect(engine.evaluate(metric:'bmi', value:22).level, 'unknown');
    expect(engine.evaluate(metric:'bmi', value:22, context:{...context,'pregnant':true}).level, 'unknown');
  });
  test('blood pressure context, first match and invalid pair', () {
    HealthRuleResult bp(double a,double b,[Map<String,Object?> context=adult]) => engine.evaluate(metric:'blood_pressure',value:a,valueSecondary:b,context:context);
    expect(bp(180,100).ruleId,'BP-01');
    expect(bp(145,95).ruleId,'BP-11');
    expect(bp(145,95,{...adult,'measurement_setting':'clinic'}).ruleId,'BP-05');
    expect(bp(135,85,{...adult,'measurement_setting':'home_average'}).ruleId,'BP-09');
    expect(bp(115,75).level,'unknown');
    expect(bp(80,100).level,'unknown');
    expect(bp(120,80,{}).level,'unknown');
    expect(bp(180,100,{}).ruleId,'BP-01');
  });
  test('glucose needs confirmed fasting venous plasma context', () {
    expect(engine.evaluate(metric:'blood_glucose',value:53).ruleId,'GLU-01');
    expect(engine.evaluate(metric:'blood_glucose',value:70,context:adult).level,'unknown');
    const context = {...adult,'glucose_context':'fasting_venous_plasma'};
    expect(engine.evaluate(metric:'blood_glucose',value:70,context:context).ruleId,'GLU-03');
    expect(engine.evaluate(metric:'blood_glucose',value:100,context:context).ruleId,'GLU-04');
    expect(engine.evaluate(metric:'blood_glucose',value:126,context:context).ruleId,'GLU-05');
  });
  test('resting heart rate, age-based sleep', () {
    expect(engine.evaluate(metric:'heart_rate',value:75,context:adult).level,'unknown');
    expect(engine.evaluate(metric:'heart_rate',value:100,context:{...adult,'resting':true}).ruleId,'HR-2');
    expect(engine.evaluate(metric:'sleep',value:6,context:adult).ruleId,'SLP-A1');
    expect(engine.evaluate(metric:'sleep',value:9,context:{...adult,'age_years':65}).ruleId,'SLP-C3');
  });
  test('tracking only and invalid input', () {
    expect(engine.evaluate(metric:'steps',value:8000).level,'unknown');
    expect(engine.evaluate(metric:'weight',value:65).ruleId,isNull);
    expect(engine.evaluate(metric:'sleep',value:double.nan,context:adult).level,'unknown');
    expect(engine.evaluate(metric:'unknown',value:10).level,'unknown');
  });
}
