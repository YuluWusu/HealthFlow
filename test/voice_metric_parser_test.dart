import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/utils/voice_metric_parser.dart';

void _expectOk(
  String text,
  HealthMetricType type,
  double value, {
  double? secondary,
}) {
  final r = VoiceMetricParser.parse(text);
  expect(r.isOk, isTrue, reason: '"$text" -> ${r.error}');
  expect(r.type, type, reason: text);
  expect(r.value, closeTo(value, 0.01), reason: text);
  if (secondary == null) {
    expect(r.secondary, isNull, reason: text);
  } else {
    expect(r.secondary, closeTo(secondary, 0.01), reason: text);
  }
}

void main() {
  group('Huyết áp', () {
    test('bằng chữ số', () {
      _expectOk('huyết áp 120 trên 80', HealthMetricType.bloodPressure, 120, secondary: 80);
      _expectOk('huyết áp 120/80', HealthMetricType.bloodPressure, 120, secondary: 80);
    });

    test('bằng chữ', () {
      _expectOk('huyết áp một trăm hai mươi trên tám mươi',
          HealthMetricType.bloodPressure, 120, secondary: 80);
      _expectOk('huyết áp một trăm hai trên tám mươi lăm',
          HealthMetricType.bloodPressure, 120, secondary: 85);
      _expectOk('huyết áp một trăm ba mươi lăm trên chín mươi',
          HealthMetricType.bloodPressure, 135, secondary: 90);
      _expectOk('huyết áp một trăm linh năm trên sáu mươi',
          HealthMetricType.bloodPressure, 105, secondary: 60);
    });

    test('thiếu một số thì báo lỗi dễ hiểu', () {
      final r = VoiceMetricParser.parse('huyết áp 120');
      expect(r.isOk, isFalse);
      expect(r.error, contains('hai số'));
    });
  });

  group('Nhịp tim', () {
    test('chữ số và chữ', () {
      _expectOk('nhịp tim 72', HealthMetricType.heartRate, 72);
      _expectOk('nhịp tim bảy mươi hai', HealthMetricType.heartRate, 72);
      _expectOk('nhịp tim chín mươi mốt', HealthMetricType.heartRate, 91);
      _expectOk('nhịp tim mười lăm', HealthMetricType.heartRate, 15);
    });
  });

  group('Cân nặng', () {
    test('các cách nói thập phân', () {
      _expectOk('cân nặng năm mươi sáu rưỡi', HealthMetricType.weight, 56.5);
      _expectOk('cân nặng 56 phẩy 5', HealthMetricType.weight, 56.5);
      _expectOk('cân nặng 56,5 ký', HealthMetricType.weight, 56.5);
      _expectOk('cân nặng sáu mươi hai ký', HealthMetricType.weight, 62);
      _expectOk('cân nặng 62 ký rưỡi', HealthMetricType.weight, 62.5);
      _expectOk('tôi nặng 58 ký 3', HealthMetricType.weight, 58.3);
    });
  });

  group('Giấc ngủ', () {
    test('giờ, phút, rưỡi', () {
      _expectOk('ngủ bảy tiếng rưỡi', HealthMetricType.sleep, 7.5);
      _expectOk('ngủ 6 tiếng 30 phút', HealthMetricType.sleep, 6.5);
      _expectOk('đêm qua tôi ngủ 8 tiếng', HealthMetricType.sleep, 8);
      _expectOk('giấc ngủ 5 giờ', HealthMetricType.sleep, 5);
      _expectOk('ngủ 7', HealthMetricType.sleep, 7);
    });
  });

  group('Đường huyết', () {
    test('mg/dL và tự đổi từ mmol/L', () {
      _expectOk('đường huyết 95', HealthMetricType.bloodGlucose, 95);
      _expectOk('đường huyết một trăm lẻ năm', HealthMetricType.bloodGlucose, 105);
      final r = VoiceMetricParser.parse('đường huyết 5.6');
      expect(r.value, closeTo(101, 0.01));
      expect(r.convertedFromMmol, isTrue);
      final comma = VoiceMetricParser.parse('đường huyết 5,6');
      expect(comma.value, closeTo(101, 0.01));
    });
  });

  group('Bước chân', () {
    test('chữ số, chữ và "nghìn"', () {
      _expectOk('hôm nay đi 8000 bước', HealthMetricType.steps, 8000);
      _expectOk('đi được tám nghìn bước', HealthMetricType.steps, 8000);
      _expectOk('8 nghìn bước', HealthMetricType.steps, 8000);
      _expectOk('tám nghìn năm trăm bước', HealthMetricType.steps, 8500);
    });
  });

  test('câu không liên quan thì báo không nhận ra', () {
    final r = VoiceMetricParser.parse('xin chào');
    expect(r.isOk, isFalse);
    expect(r.error, contains('chưa nhận ra'));
  });
}
