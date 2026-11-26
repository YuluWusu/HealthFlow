import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/utils/health_achievements.dart';
import 'package:healthcare/utils/health_correlations.dart';
import 'package:healthcare/utils/health_demo_data.dart';
import 'package:healthcare/utils/personal_baseline.dart';

// Thứ Năm 26/11/2026 10:00 (tuần bắt đầu thứ Hai 23/11).
final DateTime _now = DateTime(2026, 11, 26, 10);

HealthMetric _m(
  HealthMetricType type,
  double value,
  int daysAgo, {
  double? secondary,
  int hour = 7,
  String note = '',
}) {
  final t = DateTime(_now.year, _now.month, _now.day - daysAgo, hour);
  return HealthMetric(
    id: '${type.storeName}-$daysAgo-$hour-$value',
    userId: 'u1',
    type: type,
    value: value,
    valueSecondary: secondary,
    recordedAt: t,
    note: note,
  );
}

List<HealthMetric> _steadyHeartRate({int from = 1, int to = 20}) => [
      for (var d = from; d <= to; d++)
        _m(HealthMetricType.heartRate, 66.0 + (d % 3), d),
    ];

void main() {
  group('PersonalBaseline', () {
    test('nhịp tim vọt cao hơn thường lệ thì báo lệch đột ngột', () {
      final alerts = PersonalBaseline.detect([
        ..._steadyHeartRate(),
        _m(HealthMetricType.heartRate, 88, 0, hour: 9),
      ], now: _now);

      expect(alerts, hasLength(1));
      final a = alerts.single;
      expect(a.type, HealthMetricType.heartRate);
      expect(a.kind, PersonalAlertKind.spike);
      expect(a.isIncrease, isTrue);
      expect(a.delta, greaterThan(15));
      expect(a.title, contains('cao hơn'));
    });

    test('giá trị bình thường so với thường lệ thì không báo', () {
      final alerts = PersonalBaseline.detect([
        ..._steadyHeartRate(),
        _m(HealthMetricType.heartRate, 68, 0, hour: 9),
      ], now: _now);
      expect(alerts, isEmpty);
    });

    test('chưa đủ dữ liệu lịch sử thì không kết luận', () {
      final alerts = PersonalBaseline.detect([
        ..._steadyHeartRate(to: 4),
        _m(HealthMetricType.heartRate, 95, 0, hour: 9),
      ], now: _now);
      expect(alerts, isEmpty);
    });

    test('lần ghi gần nhất đã cũ (quá 3 ngày) thì không báo', () {
      final alerts = PersonalBaseline.detect([
        ..._steadyHeartRate(from: 6, to: 25),
        _m(HealthMetricType.heartRate, 95, 5),
      ], now: _now);
      expect(alerts, isEmpty);
    });

    test('ngủ ít hơn hẳn thường lệ thì báo "ngắn hơn"', () {
      final alerts = PersonalBaseline.detect([
        for (var d = 1; d <= 15; d++)
          _m(HealthMetricType.sleep, 7.0 + (d % 3) * 0.2, d),
        _m(HealthMetricType.sleep, 4.5, 0),
      ], now: _now);
      expect(alerts.single.kind, PersonalAlertKind.drop);
      expect(alerts.single.title, contains('ngắn hơn'));
    });

    test('nhịp tim tăng dần cả tuần (không vọt) thì báo xu hướng tăng', () {
      final alerts = PersonalBaseline.detect([
        for (var d = 8; d <= 35; d++) _m(HealthMetricType.heartRate, 70.0 + (d % 2), d),
        for (var d = 0; d <= 6; d++) _m(HealthMetricType.heartRate, 76.0 + (d % 2), d),
      ], now: _now);
      expect(alerts, hasLength(1));
      expect(alerts.single.kind, PersonalAlertKind.driftUp);
    });

    test('ngoài khoảng bình thường chung thì mức độ cao hơn', () {
      final alerts = PersonalBaseline.detect([
        ..._steadyHeartRate(),
        _m(HealthMetricType.heartRate, 112, 0, hour: 9),
      ], now: _now);
      expect(alerts.single.severity, PersonalAlertSeverity.watch);
    });
  });

  group('HealthCorrelations', () {
    test('tìm ra mối liên hệ ngủ ít - nhịp tim cao', () {
      final metrics = <HealthMetric>[];
      for (var d = 0; d < 30; d++) {
        final sleep = 5.5 + (d % 5) * 0.7;
        metrics.add(_m(HealthMetricType.sleep, sleep, d));
        metrics.add(_m(HealthMetricType.heartRate, 90 - 4 * sleep + 0.4 * math.sin(d), d, hour: 8));
      }
      final found = HealthCorrelations.find(metrics, now: _now);
      final sleepHr = found.firstWhere((c) => c.id == 'sleep_hr');
      expect(sleepHr.r, lessThan(-0.8));
      expect(sleepHr.strength, CorrelationStrength.strong);
      expect(sleepHr.message, contains('nhịp tim'));
      expect(sleepHr.n, 30);
    });

    test('dữ liệu không liên quan thì không báo mối liên hệ', () {
      final metrics = <HealthMetric>[];
      for (var d = 0; d < 30; d++) {
        metrics.add(_m(HealthMetricType.sleep, 6 + 0.8 * math.cos(d * 1.1), d));
        metrics.add(_m(HealthMetricType.heartRate, 70 + 3 * math.sin(d * 2.3), d, hour: 8));
      }
      expect(HealthCorrelations.find(metrics, now: _now), isEmpty);
    });

    test('ít hơn 7 ngày ghép được thì không kết luận', () {
      final metrics = <HealthMetric>[];
      for (var d = 0; d < 5; d++) {
        final sleep = 5.5 + d * 0.7;
        metrics.add(_m(HealthMetricType.sleep, sleep, d));
        metrics.add(_m(HealthMetricType.heartRate, 90 - 4 * sleep, d, hour: 8));
      }
      expect(HealthCorrelations.find(metrics, now: _now), isEmpty);
    });
  });

  group('HealthAchievements', () {
    test('chưa có dữ liệu: huy hiệu khóa, 0 điểm, có 3 thử thách', () {
      final p = HealthAchievements.compute(
        const [],
        todaySteps: 0,
        stepGoal: 8000,
        now: _now,
      );
      expect(p.unlockedBadges, 0);
      expect(p.points, 0);
      expect(p.level, 1);
      expect(p.challenges, hasLength(3));
      expect(p.streakDays, 0);
    });

    test('ghi chỉ số 8 ngày liên tiếp thì mở khóa huy hiệu 7 ngày', () {
      final p = HealthAchievements.compute(
        [for (var d = 0; d < 8; d++) _m(HealthMetricType.weight, 60, d)],
        todaySteps: 0,
        stepGoal: 8000,
        now: _now,
      );
      expect(p.streakDays, 8);
      expect(p.badges.firstWhere((b) => b.id == 'first').unlocked, isTrue);
      expect(p.badges.firstWhere((b) => b.id == 'streak7').unlocked, isTrue);
      expect(p.badges.firstWhere((b) => b.id == 'streak30').unlocked, isFalse);
      expect(p.points, greaterThanOrEqualTo(200));
    });

    test('chuỗi không về 0 khi hôm nay chưa ghi nhưng hôm qua có', () {
      final p = HealthAchievements.compute(
        [for (var d = 1; d <= 3; d++) _m(HealthMetricType.weight, 60, d)],
        todaySteps: 0,
        stepGoal: 8000,
        now: _now,
      );
      expect(p.streakDays, 3);
    });

    test('thử thách tuần này (đo huyết áp, ngủ, nhịp tim) tính đúng tiến độ', () {
      // Tuần 23/11: xoay ra bp, sleep, hr.
      final p = HealthAchievements.compute([
        _m(HealthMetricType.bloodPressure, 118, 3, secondary: 76), // 23/11
        _m(HealthMetricType.bloodPressure, 120, 2, secondary: 78), // 24/11
        _m(HealthMetricType.bloodPressure, 119, 0, secondary: 77), // 26/11
        _m(HealthMetricType.sleep, 7.5, 1),
        _m(HealthMetricType.sleep, 6.0, 0), // không đạt 7 giờ
        _m(HealthMetricType.heartRate, 70, 0),
        _m(HealthMetricType.bloodPressure, 130, 9, secondary: 85), // tuần trước, không tính
      ], todaySteps: 0, stepGoal: 8000, now: _now);

      final byId = {for (final c in p.challenges) c.id: c};
      expect(byId.keys.toSet(), {'bp', 'sleep', 'hr'});
      expect(byId['bp']!.current, 3);
      expect(byId['bp']!.done, isTrue);
      expect(byId['sleep']!.current, 1);
      expect(byId['hr']!.current, 1);
      expect(p.daysLeftInWeek, 4); // T5, T6, T7, CN
    });

    test('huy hiệu nhịp tim bằng camera cần ghi chú PPG', () {
      final without = HealthAchievements.compute(
        [_m(HealthMetricType.heartRate, 70, 0)],
        todaySteps: 0,
        stepGoal: 8000,
        now: _now,
      );
      final withCamera = HealthAchievements.compute(
        [_m(HealthMetricType.heartRate, 70, 0, note: 'Đo bằng camera (PPG)')],
        todaySteps: 0,
        stepGoal: 8000,
        now: _now,
      );
      expect(without.badges.firstWhere((b) => b.id == 'camera').unlocked, isFalse);
      expect(withCamera.badges.firstWhere((b) => b.id == 'camera').unlocked, isTrue);
    });
  });

  group('HealthDemoData', () {
    final demo = HealthDemoData.generate('u1', now: _now);

    test('mọi bản ghi đều nhận ra được là dữ liệu mẫu và không ở tương lai', () {
      expect(demo, isNotEmpty);
      expect(demo.every(HealthDemoData.isDemo), isTrue);
      expect(demo.every((m) => m.note.startsWith('[Demo]')), isTrue);
      expect(demo.every((m) => !m.recordedAt.isAfter(_now)), isTrue);
      expect(demo.map((m) => m.id).toSet(), hasLength(demo.length));
    });

    test('dữ liệu mẫu làm hiện cảnh báo và mối liên hệ như thiết kế', () {
      final alerts = PersonalBaseline.detect(demo, now: _now);
      expect(
        alerts.any((a) =>
            a.type == HealthMetricType.heartRate && a.kind == PersonalAlertKind.spike),
        isTrue,
      );
      final found = HealthCorrelations.find(demo, now: _now);
      final sleepHr = found.where((c) => c.id == 'sleep_hr');
      expect(sleepHr, isNotEmpty);
      expect(sleepHr.first.r, lessThan(0));
    });

    test('cùng hạt giống cho cùng dữ liệu', () {
      final again = HealthDemoData.generate('u1', now: _now);
      expect(again.map((m) => m.value).toList(), demo.map((m) => m.value).toList());
    });
  });
}
