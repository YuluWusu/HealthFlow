import '../models/health_metric.dart';
import '../models/nutrition.dart';
import '../models/workout.dart';

/// Phạm vi chung cho ba nhật ký. Bản ghi khởi tạo có thể vẫn còn trong
/// cơ sở dữ liệu của các phiên bản trước, kể cả sau khi bỏ nút tạo mẫu.
class RecordedData {
  const RecordedData(this.userId, this.until, {this.from});

  final String userId;
  final DateTime until;
  final DateTime? from;

  bool _includes(String id, String owner, DateTime time) =>
      owner == userId &&
      !id.startsWith('seed-') &&
      !id.startsWith('demo-') &&
      !time.isAfter(until) &&
      (from == null || !time.isBefore(from!));

  List<HealthMetric> metrics(Iterable<HealthMetric> entries) => [
    for (final m in entries)
      if (!m.type.isDerived &&
          !m.note.startsWith('[Demo]') &&
          _includes(m.id, m.userId, m.recordedAt))
        m,
  ];

  List<WorkoutLog> workouts(Iterable<WorkoutLog> logs) => [
    for (final w in logs)
      if (_includes(w.id, w.userId, w.completedAt)) w,
  ];

  /// Chỉ có khóa cho ngày đã ghi bữa ăn. Thiếu nhật ký không có nghĩa ăn 0 kcal.
  Map<DateTime, int> calories(Iterable<MealEntry> meals) {
    final totals = <DateTime, int>{};
    for (final meal in meals) {
      final t = meal.eatenAt;
      if (!_includes(meal.id, meal.userId, t)) continue;
      final day = DateTime(t.year, t.month, t.day);
      totals[day] = (totals[day] ?? 0) + meal.calories;
    }
    return totals;
  }
}
