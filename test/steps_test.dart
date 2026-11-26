import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/step_accumulator.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/utils/steps_summary.dart';

HealthMetric _steps(String id, int value, DateTime at) => HealthMetric(
      id: id,
      userId: 'u1',
      type: HealthMetricType.steps,
      value: value.toDouble(),
      recordedAt: at,
    );

void main() {
  group('StepAccumulator', () {
    test('lần đọc đầu chỉ lấy mốc, các lần sau cộng chênh lệch', () {
      final acc = StepAccumulator();
      final t = DateTime(2026, 11, 26, 8);
      acc.onRaw(1000, t);
      expect(acc.today, 0);
      acc.onRaw(1040, t.add(const Duration(minutes: 5)));
      acc.onRaw(1100, t.add(const Duration(minutes: 10)));
      expect(acc.today, 100);
    });

    test('máy khởi động lại (bộ đếm về nhỏ hơn) vẫn tính đúng', () {
      final acc = StepAccumulator(
        dayKey: '20261126',
        today: 500,
        lastRaw: 9000,
      );
      acc.onRaw(30, DateTime(2026, 11, 26, 9));
      expect(acc.today, 530);
    });

    test('sang ngày mới thì chốt ngày cũ và bắt đầu lại từ 0', () {
      final acc = StepAccumulator(
        dayKey: '20261126',
        today: 7000,
        lastRaw: 5000,
      );
      final closed = acc.onRaw(5050, DateTime(2026, 11, 27, 0, 5));
      expect(closed, isNotNull);
      expect(closed!.dayKey, '20261126');
      expect(closed.steps, 7000);
      expect(acc.dayKey, '20261127');
      expect(acc.today, 50);
    });

    test('mã ngày chuyển qua lại', () {
      final d = DateTime(2026, 3, 5);
      expect(StepAccumulator.dayKeyOf(d), '20260305');
      expect(StepAccumulator.parseDayKey('20260305'), d);
    });
  });

  group('StepStats', () {
    test('quãng đường, kcal, phút vận động hợp lý', () {
      const stats = StepStats(heightCm: 170, weightKg: 65);
      expect(stats.km(10000), closeTo(7.05, 0.05));
      expect(stats.kcal(10000), closeTo(261, 5));
      expect(stats.activeMinutes(8000), 80);
    });
  });

  group('StepsSummary', () {
    final now = DateTime(2026, 11, 26, 15);

    test('lấy giá trị lớn nhất của mỗi ngày, hôm nay lấy max với bộ đếm', () {
      final metrics = [
        _steps('a', 4000, DateTime(2026, 11, 25, 23, 59)),
        _steps('b', 3500, DateTime(2026, 11, 25, 12)), // nhập tay thấp hơn
        _steps('c', 1200, DateTime(2026, 11, 26, 9)),
      ];
      final days = StepsSummary.lastDays(metrics, todaySteps: 2500, now: now, days: 3);
      expect(days, [0, 4000, 2500]);
    });

    test('chuỗi ngày đạt mục tiêu', () {
      expect(StepsSummary.streak([9000, 8500, 9100, 3000], 8000), 3);
      expect(StepsSummary.streak([9000, 8500, 9100, 9000], 8000), 4);
      expect(StepsSummary.streak([100, 200], 8000), 0);
      expect(StepsSummary.streak(const [], 8000), 0);
    });
  });
}
