import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/data/workout_store.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:healthcare/utils/recorded_data.dart';

void main() {
  final start = DateTime(2026, 10);
  final now = DateTime(2026, 10, 5, 12);
  final records = RecordedData('u1', now, from: start);

  test('Chỉ giữ lần ghi của tài khoản đang xem, kể cả hai đầu khoảng', () {
    HealthMetric metric(
      String id, {
      String owner = 'u1',
      DateTime? time,
      String note = '',
    }) => HealthMetric(
      id: id,
      userId: owner,
      type: HealthMetricType.heartRate,
      value: 72,
      recordedAt: time ?? now,
      note: note,
    );
    final saved = records.metrics([
      metric('seed-u1-heartRate-0'),
      metric('demo-heartRate-20261005'),
      metric('import', note: '[Demo] Dữ liệu mẫu'),
      metric('other', owner: 'u2'),
      metric('future', time: now.add(const Duration(seconds: 1))),
      metric('old', time: start.subtract(const Duration(seconds: 1))),
      metric('first', time: start),
      metric('ppg', note: 'Đo bằng camera (PPG) · HRV 42 ms'),
    ]);
    expect(saved.map((m) => m.id), ['first', 'ppg']);
  });

  test('Nhật ký tập bỏ tất cả buổi khởi tạo và buổi của người khác', () {
    final logs = InMemoryWorkoutStore.seedLogsFor('u1', now: now);
    final saved = logs.first.copyWith(id: 'workout-log', completedAt: now);
    expect(records.workouts([...logs, saved.copyWith(userId: 'u2'), saved]), [
      saved,
    ]);
  });

  test('Cộng calo theo ngày ăn, không chèn ngày trống hoặc bữa tương lai', () {
    MealEntry meal(String id, DateTime at, {String owner = 'u1'}) => MealEntry(
      id: id,
      userId: owner,
      foodId: 'f1',
      foodName: 'Cơm',
      slot: MealSlot.lunch,
      portion: 1,
      calories: 300,
      protein: 0,
      carbs: 0,
      fat: 0,
      eatenAt: at,
    );
    expect(
      records.calories([
        meal('a', start),
        meal('b', start.add(const Duration(hours: 12))),
        meal('c', now),
        meal('d', now, owner: 'u2'),
        meal('seed-1', now),
        meal('e', now.add(const Duration(hours: 1))),
      ]),
      {start: 600, DateTime(2026, 10, 5): 300},
    );
  });
}
