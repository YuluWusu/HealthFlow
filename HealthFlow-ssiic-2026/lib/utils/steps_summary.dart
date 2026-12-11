import '../models/health_metric.dart';

/// Tổng hợp số bước theo ngày từ các chỉ số `steps`. Hàm thuần, kiểm thử được.
class StepsSummary {
  static String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

  /// Số bước của [days] ngày gần nhất, cũ trước, hôm nay sau cùng. Ngày không có
  /// dữ liệu là 0. Mỗi ngày lấy giá trị lớn nhất (tránh cộng đôi khi vừa có số
  /// đo cảm biến vừa có số nhập tay), và hôm nay lấy max với [todaySteps].
  static List<int> lastDays(
    List<HealthMetric> metrics, {
    required int todaySteps,
    DateTime? now,
    int days = 7,
  }) {
    final today = now ?? DateTime.now();
    final byDay = <String, int>{};
    for (final m in metrics) {
      if (m.type != HealthMetricType.steps) continue;
      final k = _key(m.recordedAt);
      final v = m.value.round();
      if (v > (byDay[k] ?? 0)) byDay[k] = v;
    }
    final result = <int>[];
    for (var i = days - 1; i >= 0; i--) {
      final d = DateTime(today.year, today.month, today.day - i);
      var v = byDay[_key(d)] ?? 0;
      if (i == 0 && todaySteps > v) v = todaySteps;
      result.add(v);
    }
    return result;
  }

  /// Số ngày liên tiếp đạt [goal], tính lùi từ hôm nay. Nếu hôm nay chưa đạt thì
  /// tính từ hôm qua để chuỗi không về 0 giữa ngày.
  static int streak(List<int> perDay, int goal) {
    if (perDay.isEmpty) return 0;
    var i = perDay.length - 1;
    if (perDay[i] < goal) i--;
    var count = 0;
    while (i >= 0 && perDay[i] >= goal) {
      count++;
      i--;
    }
    return count;
  }
}
