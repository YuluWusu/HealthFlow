import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/utils/health_coach.dart';

HealthMetric _m(
  HealthMetricType type,
  double value, {
  double? secondary,
  int daysAgo = 0,
  DateTime? now,
}) {
  final base = now ?? DateTime(2026, 11, 26, 9);
  return HealthMetric(
    id: '${type.storeName}_$daysAgo',
    userId: 'u1',
    type: type,
    value: value,
    valueSecondary: secondary,
    recordedAt: base.subtract(Duration(days: daysAgo)),
  );
}

HealthCoach _coach(List<HealthMetric> metrics, {int steps = 0}) => HealthCoach(
      metrics: metrics,
      heightCm: 170,
      weightKg: 65,
      stepsToday: steps,
      now: DateTime(2026, 11, 26, 10),
    );

void main() {
  group('HealthCoach', () {
    test('bỏ dấu tiếng Việt', () {
      expect(HealthCoach.normalize('Đường huyết Ngủ Thở'), 'duong huyet ngu tho');
    });

    test('nhận ra dấu hiệu cấp cứu và khuyên gọi 115', () {
      final reply = _coach([]).answer('Tôi đang đau ngực và khó thở');
      expect(reply.urgent, isTrue);
      expect(reply.text, contains('115'));
      expect(HealthCoach.isEmergency('hôm nay tôi vui'), isFalse);
    });

    test('so khớp nguyên từ, không khớp nhầm trong từ khác', () {
      // "người" chứa "ngu" nhưng không phải câu hỏi về giấc ngủ.
      final reply = _coach([]).answer('Người ta nói gì về thời tiết');
      expect(reply.text, contains('chưa hiểu'));
    });

    test('huyết áp cao thì cảnh báo và nêu số đo', () {
      final reply = _coach([
        _m(HealthMetricType.bloodPressure, 145, secondary: 95),
      ]).answer('Huyết áp của tôi có cao không?');
      expect(reply.text, contains('145/95'));
      expect(reply.text, contains('🔴'));
      expect(reply.text, contains('khám'));
    });

    test('chưa có dữ liệu thì hướng dẫn nhập thay vì bịa số', () {
      final reply = _coach([]).answer('Đường huyết của tôi?');
      expect(reply.text, contains('chưa ghi'));
    });

    test('nhịp tim nhanh gợi ý thở thư giãn', () {
      final reply = _coach([
        _m(HealthMetricType.heartRate, 112),
      ]).answer('Nhịp tim của tôi thế nào');
      expect(reply.action, CoachAction.breathing);
    });

    test('câu gợi ý "giảm căng thẳng" ra bài thở, không nhầm sang cân nặng', () {
      final reply = _coach([]).answer('Giúp tôi giảm căng thẳng');
      expect(reply.action, CoachAction.breathing);
    });

    test('báo cáo tuần so sánh với tuần trước', () {
      final metrics = [
        for (var d = 0; d < 7; d++) _m(HealthMetricType.sleep, 6.0, daysAgo: d),
        for (var d = 8; d < 14; d++) _m(HealthMetricType.sleep, 7.5, daysAgo: d),
      ];
      final reply = _coach(metrics).answer('Tóm tắt tuần này');
      expect(reply.text, contains('Báo cáo 7 ngày'));
      expect(reply.text, contains('giờ/đêm'));
      expect(reply.text, contains('⚠️')); // ngủ ít hơn tuần trước
    });

    test('số bước hôm nay lấy từ bộ đếm', () {
      final reply = _coach([], steps: 3200).answer('Số bước chân của tôi');
      expect(reply.text, contains('3200'));
    });

    test('tóm tắt cho mô hình không chứa định danh', () {
      final summary = _coach([
        _m(HealthMetricType.heartRate, 80),
      ]).summaryForPrompt();
      expect(summary, contains('Nhịp tim: 80 bpm'));
      expect(summary.contains('@'), isFalse);
    });

    test('hỏi "bất thường" thì chỉ ra chỉ số lệch khỏi thường lệ', () {
      final metrics = [
        for (var d = 1; d <= 20; d++)
          _m(HealthMetricType.heartRate, 66.0 + (d % 3), daysAgo: d),
        _m(HealthMetricType.heartRate, 90, daysAgo: 0),
      ];
      final reply = _coach(metrics).answer('Có gì bất thường trong chỉ số của tôi?');
      expect(reply.text, contains('Nhịp tim cao hơn mức quen thuộc'));
      expect(reply.action, CoachAction.breathing);
    });

    test('chưa đủ dữ liệu thì nói rõ cần thêm, không bịa mối liên hệ', () {
      final reply = _coach([]).answer('Mối liên hệ giữa các chỉ số của tôi');
      expect(reply.text, contains('chưa thấy mối liên hệ'));
    });

    test('hỏi huy hiệu thì trả về cấp độ và thử thách tuần', () {
      final reply = _coach([]).answer('Huy hiệu và thử thách của tôi');
      expect(reply.text, contains('Cấp 1'));
      expect(reply.text, contains('Thử thách tuần này'));
    });
  });
}
