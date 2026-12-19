import 'dart:math' as math;

import '../models/health_metric.dart';

enum CorrelationStrength { moderate, strong }

/// Một mối liên hệ thống kê tìm được giữa hai loại dữ liệu của người dùng.
class CorrelationInsight {
  const CorrelationInsight({
    required this.id,
    required this.emoji,
    required this.title,
    required this.message,
    required this.r,
    required this.n,
    required this.strength,
  });

  final String id;
  final String emoji;
  final String title;
  final String message;

  /// Hệ số tương quan Pearson, -1..1.
  final double r;

  /// Số ngày có đủ cả hai loại dữ liệu.
  final int n;

  final CorrelationStrength strength;

  bool get positive => r > 0;
}

class _Pair {
  const _Pair({
    required this.id,
    required this.emoji,
    required this.title,
    required this.x,
    required this.xOffsetDays,
    required this.y,
    required this.yName,
    required this.yUnit,
    required this.lowPhrase,
    required this.highPhrase,
    required this.xKind,
  });

  final String id;
  final String emoji;
  final String title;
  final HealthMetricType x;

  /// Độ lệch ngày của x so với y (-1: x là ngày hôm trước).
  final int xOffsetDays;
  final HealthMetricType y;
  final String yName;
  final String yUnit;

  /// Cụm mô tả nhóm x thấp / cao; `{m}` là ngưỡng chia (trung vị của x).
  final String lowPhrase;
  final String highPhrase;
  final _XKind xKind;
}

enum _XKind { hours, steps }

/// Tìm mối liên hệ giữa giấc ngủ, vận động và các chỉ số tim mạch/đường huyết
/// trong dữ liệu của chính người dùng.
///
/// Gộp theo ngày, ghép các ngày có đủ cả hai loại, tính tương quan Pearson và
/// chỉ giữ kết quả có ý nghĩa thống kê (mức 5%) VÀ đủ mạnh (|r| ≥ 0,4). Mô tả
/// bằng cách chia theo trung vị ("ngày ngủ ít" so với "ngày ngủ nhiều") cho dễ
/// hiểu. Tương quan KHÔNG chứng minh nguyên nhân.
class HealthCorrelations {
  const HealthCorrelations._();

  static const int minPairs = 7;
  static const double minAbsR = 0.4;

  static const List<_Pair> _pairs = [
    _Pair(
      id: 'sleep_hr',
      emoji: '😴',
      title: 'Giấc ngủ và nhịp tim',
      x: HealthMetricType.sleep,
      xOffsetDays: 0,
      y: HealthMetricType.heartRate,
      yName: 'nhịp tim',
      yUnit: 'bpm',
      lowPhrase: 'Những ngày bạn ngủ dưới {m} giờ',
      highPhrase: 'khi ngủ từ {m} giờ trở lên',
      xKind: _XKind.hours,
    ),
    _Pair(
      id: 'sleep_bp',
      emoji: '🌙',
      title: 'Giấc ngủ và huyết áp',
      x: HealthMetricType.sleep,
      xOffsetDays: 0,
      y: HealthMetricType.bloodPressure,
      yName: 'huyết áp tâm thu',
      yUnit: 'mmHg',
      lowPhrase: 'Những ngày bạn ngủ dưới {m} giờ',
      highPhrase: 'khi ngủ từ {m} giờ trở lên',
      xKind: _XKind.hours,
    ),
    _Pair(
      id: 'steps_sleep',
      emoji: '👟',
      title: 'Vận động và giấc ngủ',
      x: HealthMetricType.steps,
      xOffsetDays: -1,
      y: HealthMetricType.sleep,
      yName: 'giấc ngủ đêm sau',
      yUnit: 'giờ',
      lowPhrase: 'Sau những ngày bạn đi dưới {m} bước',
      highPhrase: 'sau những ngày đi từ {m} bước trở lên',
      xKind: _XKind.steps,
    ),
    _Pair(
      id: 'steps_bp',
      emoji: '🚶',
      title: 'Vận động và huyết áp',
      x: HealthMetricType.steps,
      xOffsetDays: -1,
      y: HealthMetricType.bloodPressure,
      yName: 'huyết áp tâm thu hôm sau',
      yUnit: 'mmHg',
      lowPhrase: 'Sau những ngày bạn đi dưới {m} bước',
      highPhrase: 'sau những ngày đi từ {m} bước trở lên',
      xKind: _XKind.steps,
    ),
    _Pair(
      id: 'steps_glucose',
      emoji: '🍃',
      title: 'Vận động và đường huyết',
      x: HealthMetricType.steps,
      xOffsetDays: -1,
      y: HealthMetricType.bloodGlucose,
      yName: 'đường huyết hôm sau',
      yUnit: 'mg/dL',
      lowPhrase: 'Sau những ngày bạn đi dưới {m} bước',
      highPhrase: 'sau những ngày đi từ {m} bước trở lên',
      xKind: _XKind.steps,
    ),
  ];

  static DateTime _day(DateTime d, [int offset = 0]) =>
      DateTime(d.year, d.month, d.day + offset);

  /// Trung bình theo ngày (số bước lấy giá trị lớn nhất của ngày).
  static Map<DateTime, double> daily(
    List<HealthMetric> metrics,
    HealthMetricType type,
  ) {
    final groups = <DateTime, List<double>>{};
    for (final m in metrics) {
      if (m.type != type) continue;
      groups.putIfAbsent(_day(m.recordedAt), () => []).add(m.value);
    }
    return {
      for (final e in groups.entries)
        e.key: type == HealthMetricType.steps
            ? e.value.reduce(math.max)
            : e.value.reduce((a, b) => a + b) / e.value.length,
    };
  }

  static double? pearson(List<double> xs, List<double> ys) {
    if (xs.length != ys.length || xs.length < 2) return null;
    final n = xs.length;
    final mx = xs.reduce((a, b) => a + b) / n;
    final my = ys.reduce((a, b) => a + b) / n;
    var sxx = 0.0;
    var syy = 0.0;
    var sxy = 0.0;
    for (var i = 0; i < n; i++) {
      sxx += (xs[i] - mx) * (xs[i] - mx);
      syy += (ys[i] - my) * (ys[i] - my);
      sxy += (xs[i] - mx) * (ys[i] - my);
    }
    if (sxx < 1e-9 || syy < 1e-9) return null;
    return sxy / math.sqrt(sxx * syy);
  }

  /// |r| tối thiểu để có ý nghĩa thống kê hai phía ở mức 5% với [n] cặp
  /// (xấp xỉ giá trị tới hạn của phân phối t).
  static double _criticalR(int n) {
    final df = (n - 2).toDouble();
    final t = 1.96 + 2.4 / df + 3.1 / (df * df);
    return t / math.sqrt(df + t * t);
  }

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
  }

  static double _mean(List<double> v) => v.reduce((a, b) => a + b) / v.length;

  static String _fmtThreshold(double m, _XKind kind) {
    if (kind == _XKind.hours) return m.toStringAsFixed(1);
    final rounded = (m / 100).round() * 100;
    final s = rounded.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write('.');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  /// Các mối liên hệ có ý nghĩa, mạnh nhất trước, tối đa [limit] kết quả. Chỉ
  /// xét dữ liệu 60 ngày gần nhất.
  static List<CorrelationInsight> find(
    List<HealthMetric> metrics, {
    DateTime? now,
    int limit = 3,
  }) {
    final at = now ?? DateTime.now();
    final recent = [
      for (final m in metrics)
        if (m.recordedAt.isAfter(at.subtract(const Duration(days: 60))) &&
            !m.recordedAt.isAfter(at))
          m,
    ];

    final results = <CorrelationInsight>[];
    for (final pair in _pairs) {
      final xDaily = daily(recent, pair.x);
      final yDaily = daily(recent, pair.y);
      final xs = <double>[];
      final ys = <double>[];
      for (final e in yDaily.entries) {
        final x = xDaily[_day(e.key, pair.xOffsetDays)];
        if (x != null) {
          xs.add(x);
          ys.add(e.value);
        }
      }
      final n = xs.length;
      if (n < minPairs) continue;

      final r = pearson(xs, ys);
      if (r == null || r.abs() < math.max(minAbsR, _criticalR(n))) continue;

      final m = _median(xs);
      final low = <double>[];
      final high = <double>[];
      for (var i = 0; i < n; i++) {
        (xs[i] < m ? low : high).add(ys[i]);
      }
      if (low.length < 3 || high.length < 3) continue;

      final yLow = _mean(low);
      final yHigh = _mean(high);
      final decimals = pair.y == HealthMetricType.sleep ? 1 : 0;
      String f(double v) => v.toStringAsFixed(decimals);
      final threshold = _fmtThreshold(m, pair.xKind);
      final lowText = pair.lowPhrase.replaceAll('{m}', threshold);
      final highText = pair.highPhrase.replaceAll('{m}', threshold);

      results.add(CorrelationInsight(
        id: pair.id,
        emoji: pair.emoji,
        title: pair.title,
        message: '$lowText, ${pair.yName} trung bình ${f(yLow)} ${pair.yUnit}, '
            'so với ${f(yHigh)} ${pair.yUnit} $highText '
            '(chênh ${f((yLow - yHigh).abs())} ${pair.yUnit}).',
        r: r,
        n: n,
        strength:
            r.abs() >= 0.6 ? CorrelationStrength.strong : CorrelationStrength.moderate,
      ));
    }

    results.sort((a, b) => b.r.abs().compareTo(a.r.abs()));
    return results.length > limit ? results.sublist(0, limit) : results;
  }
}
