import 'dart:math' as math;

import '../models/health_metric.dart';

/// Sinh khoảng 5 tuần dữ liệu sức khỏe MẪU để xem thử các tính năng phân tích
/// (cảnh báo lệch thường lệ, mối liên hệ, huy hiệu) khi người dùng mới chưa có
/// đủ dữ liệu.
///
/// Mọi bản ghi có id bắt đầu bằng [idPrefix] và ghi chú [note], nên nhận ra và
/// xóa sạch được. Dữ liệu cố ý chứa vài mối liên hệ (ngủ ít thì nhịp tim cao
/// hơn, hôm trước đi nhiều thì huyết áp thấp hơn) và đêm gần nhất ngủ rất ít,
/// nhịp tim vọt lên để thấy ngay cảnh báo. Đây KHÔNG phải dữ liệu thật.
class HealthDemoData {
  const HealthDemoData._();

  static const String idPrefix = 'demo-';
  static const String note = '[Demo] Dữ liệu mẫu';

  static bool isDemo(HealthMetric m) => m.id.startsWith(idPrefix);

  static String _dayKey(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  static List<HealthMetric> generate(
    String userId, {
    DateTime? now,
    int days = 35,
    int seed = 7,
  }) {
    final at = now ?? DateTime.now();
    final rnd = math.Random(seed);

    double gauss() {
      final u1 = 1 - rnd.nextDouble();
      final u2 = rnd.nextDouble();
      return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
    }

    // Số bước mỗi ngày (cuối tuần đi nhiều hơn).
    final steps = <int, int>{};
    for (var back = days; back >= 0; back--) {
      final day = DateTime(at.year, at.month, at.day - back);
      final weekend = day.weekday >= 6;
      steps[back] = (gauss() * 2200 + (weekend ? 8200 : 6800))
          .clamp(2500, 14000)
          .toInt();
    }

    final out = <HealthMetric>[];
    void add(String key, DateTime day, HealthMetricType type, double value,
        {double? secondary, DateTime? time}) {
      var when = time ?? DateTime(day.year, day.month, day.day, 7, 30);
      if (when.isAfter(at)) when = at.subtract(const Duration(minutes: 5));
      out.add(HealthMetric(
        id: '$idPrefix$key-${_dayKey(day)}',
        userId: userId,
        type: type,
        value: value,
        valueSecondary: secondary,
        recordedAt: when,
        note: note,
      ));
    }

    for (var back = days; back >= 0; back--) {
      final day = DateTime(at.year, at.month, at.day - back);
      final prevSteps = steps[back + 1] ?? 7000;

      var sleep = (gauss() * 0.7 + 6.9 + 0.00018 * (prevSteps - 7000))
          .clamp(4.2, 9.0)
          .toDouble();
      if (back == 0) sleep = 4.8; // đêm gần nhất ngủ rất ít
      sleep = (sleep * 10).round() / 10;
      add('sleep', day, HealthMetricType.sleep, sleep);

      var hr = 67 + 2.6 * (7 - sleep) + gauss() * 1.8;
      if (back == 0) hr += 7;
      add('hr', day, HealthMetricType.heartRate, hr.roundToDouble(),
          time: DateTime(day.year, day.month, day.day, 7, 50));

      final sys = 128 - 0.0010 * prevSteps + gauss() * 2.0;
      final dia = 0.65 * sys + gauss() * 1.8;
      add('bp', day, HealthMetricType.bloodPressure, sys.roundToDouble(),
          secondary: dia.roundToDouble(),
          time: DateTime(day.year, day.month, day.day, 7, 55));

      if (back % 3 == 0) {
        final glucose = 90 - 0.0004 * prevSteps + gauss() * 4;
        add('glucose', day, HealthMetricType.bloodGlucose, glucose.roundToDouble(),
            time: DateTime(day.year, day.month, day.day, 7, 40));
      }
      if (back % 7 == 0) {
        final weight = 61.2 + back * 0.03 + gauss() * 0.2;
        add('weight', day, HealthMetricType.weight,
            (weight * 10).round() / 10,
            time: DateTime(day.year, day.month, day.day, 7, 20));
      }
      if (back > 0) {
        add('steps', day, HealthMetricType.steps, steps[back]!.toDouble(),
            time: DateTime(day.year, day.month, day.day, 23, 59));
      }
    }
    return out;
  }
}
