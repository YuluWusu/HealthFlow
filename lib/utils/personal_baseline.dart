import 'dart:math' as math;

import '../models/health_metric.dart';
import 'health_assessor.dart';

enum PersonalAlertKind { spike, drop, driftUp, driftDown }

enum PersonalAlertSeverity {
  /// Lệch khỏi thường lệ nhưng vẫn trong khoảng bình thường chung.
  info,

  /// Lệch khỏi thường lệ VÀ ra ngoài khoảng bình thường chung.
  watch,
}

/// Một cảnh báo "lệch khỏi mức quen thuộc của chính bạn".
class PersonalAlert {
  const PersonalAlert({
    required this.type,
    required this.kind,
    required this.severity,
    required this.title,
    required this.message,
    required this.value,
    required this.baseline,
    required this.delta,
  });

  final HealthMetricType type;
  final PersonalAlertKind kind;
  final PersonalAlertSeverity severity;
  final String title;
  final String message;

  /// Giá trị gần nhất (hoặc trung bình 7 ngày với cảnh báo xu hướng).
  final double value;

  /// Mức quen thuộc của người dùng (trung vị lịch sử, hoặc trung bình 4 tuần).
  final double baseline;

  /// `value - baseline`.
  final double delta;

  bool get isIncrease =>
      kind == PersonalAlertKind.spike || kind == PersonalAlertKind.driftUp;
}

class _Config {
  const _Config({
    required this.name,
    required this.unit,
    required this.minSpread,
    required this.minDelta,
    required this.driftThreshold,
    required this.higherWord,
    required this.lowerWord,
    required this.highAdvice,
    required this.lowAdvice,
    this.decimals = 0,
  });

  final String name;
  final String unit;

  /// Độ lệch tối thiểu coi là "bình thường" giữa các lần đo, để người đo rất đều
  /// (độ phân tán gần 0) không bị báo động vì chênh lệch nhỏ.
  final double minSpread;

  /// Chênh lệch tuyệt đối tối thiểu so với thường lệ để đáng chú ý.
  final double minDelta;

  /// Mức dịch chuyển trung bình tối thiểu để báo "xu hướng".
  final double driftThreshold;

  final String higherWord;
  final String lowerWord;
  final String highAdvice;
  final String lowAdvice;
  final int decimals;
}

/// Phát hiện chỉ số lệch khỏi mức quen thuộc CỦA CHÍNH NGƯỜI DÙNG, thay vì chỉ
/// so với ngưỡng chung.
///
/// * Lệch đột ngột: so lần ghi gần nhất với trung vị của lịch sử 45 ngày; dùng
///   MAD (độ lệch tuyệt đối trung vị) nên bền với vài lần đo bất thường cũ.
/// * Xu hướng: trung bình 7 ngày qua so với 4 tuần trước đó.
///
/// Cần đủ dữ liệu (≥ 6 lần đo trên ≥ 5 ngày khác nhau) mới kết luận, để không
/// báo động sai khi chưa hiểu thói quen của người dùng. Chỉ là gợi ý tham khảo.
class PersonalBaseline {
  const PersonalBaseline._();

  static const Map<HealthMetricType, _Config> _configs = {
    HealthMetricType.heartRate: _Config(
      name: 'Nhịp tim',
      unit: 'bpm',
      minSpread: 3,
      minDelta: 8,
      driftThreshold: 5,
      higherWord: 'cao hơn',
      lowerWord: 'thấp hơn',
      highAdvice:
          'Hãy nghỉ 5 phút rồi đo lại. Vừa vận động, uống cà phê, căng thẳng hoặc thiếu ngủ đều có thể làm nhịp tim tăng.',
      lowAdvice:
          'Nếu bạn thấy chóng mặt, mệt hoặc choáng thì nên đi khám; nếu vẫn khỏe thì có thể chỉ là biến động bình thường.',
    ),
    HealthMetricType.bloodPressure: _Config(
      name: 'Huyết áp tâm thu',
      unit: 'mmHg',
      minSpread: 4,
      minDelta: 10,
      driftThreshold: 6,
      higherWord: 'cao hơn',
      lowerWord: 'thấp hơn',
      highAdvice:
          'Hãy ngồi nghỉ 5 phút, tay ngang tim rồi đo lại. Nếu vẫn cao nhiều lần, hãy trao đổi với bác sĩ.',
      lowAdvice:
          'Nếu bạn thấy choáng khi đứng dậy hoặc mệt bất thường, hãy uống đủ nước, đứng dậy từ từ và hỏi ý kiến bác sĩ.',
    ),
    HealthMetricType.bloodGlucose: _Config(
      name: 'Đường huyết',
      unit: 'mg/dL',
      minSpread: 5,
      minDelta: 15,
      driftThreshold: 10,
      higherWord: 'cao hơn',
      lowerWord: 'thấp hơn',
      highAdvice:
          'Hãy xem lại bữa ăn gần nhất, chú ý đồ ngọt và tinh bột, rồi đo lại lúc đói để so sánh.',
      lowAdvice:
          'Nếu bạn run tay, vã mồ hôi hoặc đói cồn cào, hãy ăn nhẹ có đường và đo lại sau 15 phút.',
    ),
    HealthMetricType.sleep: _Config(
      name: 'Giấc ngủ',
      unit: 'giờ',
      minSpread: 0.5,
      minDelta: 1.5,
      driftThreshold: 0.8,
      higherWord: 'dài hơn',
      lowerWord: 'ngắn hơn',
      highAdvice:
          'Ngủ nhiều hơn thường lệ có thể do bạn đang mệt hoặc bù giấc. Nếu kéo dài nhiều ngày mà vẫn uể oải, hãy theo dõi thêm.',
      lowAdvice:
          'Thiếu ngủ làm nhịp tim và huyết áp tăng. Tối nay thử đi ngủ sớm hơn 30 phút và tắt màn hình trước khi ngủ.',
      decimals: 1,
    ),
  };

  static String _fmt(double v, int decimals) =>
      decimals == 0 ? v.round().toString() : v.toStringAsFixed(decimals);

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
  }

  static double _mean(List<double> values) =>
      values.reduce((a, b) => a + b) / values.length;

  static double _std(List<double> values) {
    final m = _mean(values);
    var sum = 0.0;
    for (final v in values) {
      sum += (v - m) * (v - m);
    }
    return math.sqrt(sum / values.length);
  }

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  static List<PersonalAlert> detect(List<HealthMetric> metrics, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final alerts = <PersonalAlert>[];

    for (final entry in _configs.entries) {
      final type = entry.key;
      final cfg = entry.value;

      final readings = [
        for (final m in metrics)
          if (m.type == type && !m.recordedAt.isAfter(at)) m,
      ]..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
      if (readings.isEmpty) continue;

      final latest = readings.last;
      // Chỉ cảnh báo khi lần ghi gần nhất còn mới.
      if (at.difference(latest.recordedAt) > const Duration(days: 3)) continue;

      final level = HealthAssessor.assess(latest).level;
      final severity = (level == HealthLevel.caution || level == HealthLevel.alert)
          ? PersonalAlertSeverity.watch
          : PersonalAlertSeverity.info;

      // --- Lệch đột ngột so với thường lệ -------------------------------
      final history = [
        for (final m in readings.sublist(0, readings.length - 1))
          if (m.recordedAt.isAfter(at.subtract(const Duration(days: 45)))) m.value,
      ];
      final historyDays = {
        for (final m in readings.sublist(0, readings.length - 1))
          if (m.recordedAt.isAfter(at.subtract(const Duration(days: 45))))
            _dayKey(m.recordedAt),
      };
      if (history.length >= 6 && historyDays.length >= 5) {
        final med = _median(history);
        final mad = _median([for (final v in history) (v - med).abs()]);
        final spread = math.max(1.4826 * mad, cfg.minSpread);
        final delta = latest.value - med;
        final z = delta / spread;
        if (z.abs() >= 2.5 && delta.abs() >= cfg.minDelta) {
          final up = delta > 0;
          alerts.add(PersonalAlert(
            type: type,
            kind: up ? PersonalAlertKind.spike : PersonalAlertKind.drop,
            severity: severity,
            title: '${cfg.name} ${up ? cfg.higherWord : cfg.lowerWord} mức quen thuộc',
            message: 'Lần ghi gần nhất ${_fmt(latest.value, cfg.decimals)} ${cfg.unit}, '
                '${up ? cfg.higherWord : cfg.lowerWord} mức thường thấy của bạn '
                '(≈ ${_fmt(med, cfg.decimals)}) khoảng '
                '${_fmt(delta.abs(), cfg.decimals)} ${cfg.unit}. '
                '${up ? cfg.highAdvice : cfg.lowAdvice}',
            value: latest.value,
            baseline: med,
            delta: delta,
          ));
          continue;
        }
      }

      // --- Xu hướng 7 ngày so với 4 tuần trước --------------------------
      final recent = [
        for (final m in readings)
          if (m.recordedAt.isAfter(at.subtract(const Duration(days: 7)))) m.value,
      ];
      final base = [
        for (final m in readings)
          if (m.recordedAt.isAfter(at.subtract(const Duration(days: 35))) &&
              !m.recordedAt.isAfter(at.subtract(const Duration(days: 7))))
            m.value,
      ];
      if (recent.length >= 3 && base.length >= 5) {
        final recentMean = _mean(recent);
        final baseMean = _mean(base);
        final diff = recentMean - baseMean;
        if (diff.abs() >= cfg.driftThreshold && diff.abs() >= _std(base)) {
          final up = diff > 0;
          alerts.add(PersonalAlert(
            type: type,
            kind: up ? PersonalAlertKind.driftUp : PersonalAlertKind.driftDown,
            severity: severity,
            title: '${cfg.name} đang có xu hướng ${up ? 'tăng' : 'giảm'}',
            message: 'Trung bình 7 ngày qua ${_fmt(recentMean, cfg.decimals)} ${cfg.unit}, '
                '${up ? 'tăng' : 'giảm'} ${_fmt(diff.abs(), cfg.decimals)} ${cfg.unit} '
                'so với 4 tuần trước (${_fmt(baseMean, cfg.decimals)}). '
                '${up ? cfg.highAdvice : cfg.lowAdvice}',
            value: recentMean,
            baseline: baseMean,
            delta: diff,
          ));
        }
      }
    }

    alerts.sort((a, b) => b.severity.index.compareTo(a.severity.index));
    return alerts;
  }
}
