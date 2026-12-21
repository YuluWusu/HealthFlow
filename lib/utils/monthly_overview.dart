import '../models/health_metric.dart';
import '../models/workout.dart';
import 'health_assessor.dart';
import 'health_correlations.dart';
import 'health_report.dart';
import 'weight_forecast.dart';

List<String> monthlyOverview(
  MonthlyHealthReport report,
  List<WorkoutLog> logs,
  List<int> calories,
) {
  final readings = report.readings
      .where((m) => !m.recordedAt.isAfter(report.generatedAt))
      .toList();
  final sleep = HealthCorrelations.daily(readings, HealthMetricType.sleep);
  final pulse = HealthCorrelations.daily(readings, HealthMetricType.heartRate);
  final paired = sleep.keys.toSet().intersection(pulse.keys.toSet());
  final ready = paired
      .where(
        (d) =>
            HealthAssessor.sleep(sleep[d]!).level == HealthLevel.normal &&
            HealthAssessor.heartRate(pulse[d]!).level == HealthLevel.normal,
      )
      .length;
  final hrv = <int>[];
  final pattern = RegExp(r'^Đo bằng camera \(PPG\) · HRV (\d+) ms$');
  for (final m in readings.where((m) => m.type == HealthMetricType.heartRate)) {
    final match = pattern.firstMatch(m.note);
    if (match != null) hrv.add(int.parse(match[1]!));
  }
  // Khóa cửa sổ hồi quy ở lần ghi cuối của tháng, kể cả khi xuất lại sau này.
  final forecast = readings.isEmpty
      ? null
      : WeightForecast.compute(readings, asOf: readings.last.recordedAt);
  final workouts = logs
      .where(
        (w) =>
            w.completedAt.year == report.year &&
            w.completedAt.month == report.month &&
            !w.completedAt.isAfter(report.generatedAt),
      )
      .toList();
  final totalSeconds = workouts.fold<int>(0, (s, w) => s + w.effectiveSeconds);
  final duration = totalSeconds % 60 == 0
      ? '${totalSeconds ~/ 60} phút'
      : '${totalSeconds ~/ 60} phút ${totalSeconds % 60} giây';
  return [
    workouts.isEmpty
        ? 'Chưa ghi buổi tập.'
        : 'Tập luyện: ${workouts.length} buổi, $duration.',
    calories.isEmpty
        ? 'Chưa ghi bữa ăn.'
        : 'Dinh dưỡng: trung bình ${(calories.reduce((a, b) => a + b) / calories.length).round()} kcal/ngày trên ${calories.length} ngày có ghi.',
    paired.length < 7
        ? 'Sẵn sàng tập: cần ít nhất 7 ngày có cả giấc ngủ và nhịp tim.'
        : 'Sẵn sàng tập trong tháng: ${(100 * ready / paired.length).round()}/100 (tỷ lệ $ready/${paired.length} ngày có cả thời lượng ngủ và nhịp tim trung bình lần lượt trong khoảng 7–9 giờ và 60–100 bpm).',
    if (paired.length >= 7) 'Điểm tham khảo chưa được kiểm chứng, không đánh giá khả năng tập hôm nay.',
    forecast == null || forecast.sampleCount < 3
        ? 'Dự báo cân nặng: cần ít nhất 3 lần cân trong tháng, lần đầu và cuối cách nhau từ 5 ngày.'
        : 'Nếu xu hướng tiếp diễn, sau ${forecast.horizonWeeks} tuần từ lần cân cuối: ${forecast.projectedKg.toStringAsFixed(1)} kg.${forecast.isLowConfidence ? ' Khoảng theo dõi dưới 14 ngày, độ tin cậy thấp.' : ''}',
    hrv.isEmpty
        ? 'Chưa có HRV từ camera.'
        : 'HRV (RMSSD ước tính): trung bình ${(hrv.reduce((a, b) => a + b) / hrv.length).round()} ms từ ${hrv.length} lần đo PPG.',
    'Khuyến nghị: ${report.alerts.isNotEmpty
        ? "Xem cảnh báo bên dưới và trao đổi với nhân viên y tế nếu chỉ số bất thường lặp lại."
        : paired.length < 7
        ? "Ghi giấc ngủ và đo nhịp tim lúc nghỉ cùng giờ mỗi ngày."
        : ready < paired.length
        ? "Theo dõi nhịp tim lúc nghỉ và ưu tiên ngủ đều giờ."
        : "Duy trì lịch ngủ đều và nghỉ khi thấy mệt."}',
  ];
}
