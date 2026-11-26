import 'dart:math' as math;

/// Một mẫu tín hiệu từ camera: thời điểm (ms) và độ sáng trung bình.
///
/// Khi đặt ngón tay lên camera có đèn flash, mỗi nhịp tim làm lượng máu ở đầu
/// ngón thay đổi nên độ sáng ảnh dao động rất nhẹ theo nhịp. Giá trị truyền
/// vào nên là độ sáng ĐÃ ĐẢO DẤU (máu nhiều hơn thì ánh sáng đi qua ít hơn) để
/// đỉnh sóng tương ứng với đỉnh tâm thu.
class PpgSample {
  const PpgSample(this.timeMs, this.value);

  final int timeMs;
  final double value;
}

/// Kết quả đo nhịp tim bằng camera (quang thể tích đồ - PPG).
class PpgResult {
  const PpgResult({
    required this.bpm,
    required this.rmssd,
    required this.quality,
    required this.beatCount,
    required this.periodicity,
  });

  /// Nhịp tim trung bình (lần/phút).
  final int bpm;

  /// Biến thiên nhịp tim RMSSD (ms), `null` nếu không đủ dữ liệu.
  final double? rmssd;

  /// Độ tin cậy 0..1 (tỉ lệ nhịp hợp lệ, số nhịp phát hiện, độ đều của tín hiệu).
  final double quality;

  final int beatCount;

  /// Độ tuần hoàn của tín hiệu (tự tương quan tại chu kỳ nhịp), 0..1.
  final double periodicity;

  bool get isReliable => quality >= 0.5;

  /// RMSSD chỉ đáng tin khi tín hiệu rất sạch: camera 30 khung/giây chỉ phân
  /// giải được khoảng 33 ms nên nhiễu nhỏ cũng làm HRV sai nhiều.
  bool get hrvReliable => rmssd != null && periodicity >= 0.75 && quality >= 0.6;
}

/// Phân tích tín hiệu PPG thành nhịp tim và HRV.
///
/// Các bước: nội suy về 30 Hz đều -> lọc thông dải (trừ đường nền chậm rồi làm
/// mượt) -> ước lượng chu kỳ bằng tự tương quan (loại tín hiệu không tuần hoàn
/// và tránh đếm nhầm nhịp phụ / chia đôi nhịp) -> dò đỉnh có nội suy parabol
/// -> loại khoảng cách bất thường -> BPM và RMSSD.
///
/// Hàm thuần, không phụ thuộc Flutter nên kiểm thử trực tiếp được.
/// Đây là công cụ tham khảo, KHÔNG phải thiết bị y tế và không đo điện tim.
class PpgAnalyzer {
  static const double sampleRate = 30;

  static const int _minLag = 10; // 180 bpm
  static const int _maxLag = 45; // 40 bpm

  /// Nội suy tuyến tính các mẫu không đều về lưới đều 30 Hz.
  static List<double> resample(List<PpgSample> samples) {
    if (samples.length < 2) return const [];
    final t0 = samples.first.timeMs;
    final durationSec = (samples.last.timeMs - t0) / 1000.0;
    final n = (durationSec * sampleRate).floor();
    final out = <double>[];
    var j = 0;
    for (var k = 0; k < n; k++) {
      final t = t0 + k * 1000.0 / sampleRate;
      while (j + 1 < samples.length - 1 && samples[j + 1].timeMs < t) {
        j++;
      }
      final a = samples[j];
      final b = samples[j + 1];
      final span = b.timeMs - a.timeMs;
      var r = span <= 0 ? 0.0 : (t - a.timeMs) / span;
      r = r.clamp(0.0, 1.0).toDouble();
      out.add(a.value + (b.value - a.value) * r);
    }
    return out;
  }

  static List<double> _movingAverage(List<double> x, int window) {
    final n = x.length;
    final prefix = List<double>.filled(n + 1, 0);
    for (var i = 0; i < n; i++) {
      prefix[i + 1] = prefix[i] + x[i];
    }
    final half = window ~/ 2;
    final out = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final lo = math.max(0, i - half);
      final hi = math.min(n, i + half + 1);
      out[i] = (prefix[hi] - prefix[lo]) / (hi - lo);
    }
    return out;
  }

  /// Lọc thông dải: bỏ đường nền chậm (cử động, thay đổi áp lực ngón tay) rồi
  /// làm mượt nhiễu nhanh.
  static List<double> bandpass(List<double> x) {
    if (x.isEmpty) return const [];
    final base = _movingAverage(x, 23);
    final highPassed = [for (var i = 0; i < x.length; i++) x[i] - base[i]];
    return _movingAverage(highPassed, 5);
  }

  /// Sóng mạch đã lọc để vẽ trực tiếp lên màn hình.
  static List<double> liveWave(List<PpgSample> samples) {
    return bandpass(resample(samples));
  }

  /// Chu kỳ (số mẫu) và độ mạnh tự tương quan, `null` nếu không tìm được.
  static ({int lag, double strength})? _period(List<double> y) {
    final n = y.length;
    var energy = 0.0;
    for (final v in y) {
      energy += v * v;
    }
    if (energy <= 1e-12) return null;

    final rs = <int, double>{};
    for (var lag = _minLag - 1; lag <= _maxLag + 1; lag++) {
      var acc = 0.0;
      for (var i = 0; i < n - lag; i++) {
        acc += y[i] * y[i + lag];
      }
      rs[lag] = acc / energy;
    }
    var best = -double.infinity;
    for (var lag = _minLag; lag <= _maxLag; lag++) {
      best = math.max(best, rs[lag]!);
    }
    // Cực đại cục bộ NHỎ NHẤT còn đạt >= 85% cực đại toàn cục: tránh chọn nhầm
    // bội của chu kỳ (nhịp bị chia đôi) mà vẫn bỏ qua nhịp phụ (dicrotic).
    for (var lag = _minLag; lag <= _maxLag; lag++) {
      final r = rs[lag]!;
      if (r >= rs[lag - 1]! && r >= rs[lag + 1]! && r >= 0.85 * best) {
        return (lag: lag, strength: r);
      }
    }
    return null;
  }

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[mid]
        : (sorted[mid - 1] + sorted[mid]) / 2;
  }

  /// Phân tích một phiên đo. Trả về `null` nếu tín hiệu không đủ dài hoặc
  /// không giống mạch đập (ví dụ chưa đặt ngón tay, quá nhiễu).
  static PpgResult? analyze(List<PpgSample> samples) {
    final x = resample(samples);
    if (x.length < sampleRate * 8) return null;

    var y = bandpass(x);
    // Bỏ 1 giây đầu vì bộ lọc chưa ổn định.
    y = y.sublist(sampleRate.toInt());
    final mean = y.reduce((a, b) => a + b) / y.length;
    y = [for (final v in y) v - mean];
    var variance = 0.0;
    for (final v in y) {
      variance += v * v;
    }
    final std = math.sqrt(variance / y.length);
    if (std < 1e-9) return null;

    final period = _period(y);
    if (period == null || period.strength < 0.3) return null;

    final threshold = 0.2 * std;
    final minDist = math.max(8, (0.6 * period.lag).floor());
    final peaks = <int>[];
    for (var i = 1; i < y.length - 1; i++) {
      if (y[i] > y[i - 1] && y[i] >= y[i + 1] && y[i] > threshold) {
        if (peaks.isNotEmpty && i - peaks.last < minDist) {
          if (y[i] > y[peaks.last]) peaks[peaks.length - 1] = i;
        } else {
          peaks.add(i);
        }
      }
    }
    if (peaks.length < 5) return null;

    // Nội suy parabol quanh đỉnh để có độ phân giải dưới 1 mẫu (33 ms).
    final positions = <double>[];
    for (final i in peaks) {
      final d = y[i - 1] - 2 * y[i] + y[i + 1];
      final offset = d.abs() < 1e-12 ? 0.0 : 0.5 * (y[i - 1] - y[i + 1]) / d;
      positions.add(i + offset.clamp(-1.0, 1.0).toDouble());
    }

    final intervals = <double>[
      for (var i = 0; i < positions.length - 1; i++)
        (positions[i + 1] - positions[i]) * 1000.0 / sampleRate,
    ];
    final inRange = <int>[
      for (var i = 0; i < intervals.length; i++)
        if (intervals[i] >= 330 && intervals[i] <= 1500) i,
    ];
    if (inRange.length < 4) return null;

    final med = _median([for (final i in inRange) intervals[i]]);
    final kept = <int>[
      for (final i in inRange)
        if (intervals[i] >= 0.7 * med && intervals[i] <= 1.3 * med) i,
    ];
    if (kept.length < 4) return null;

    var sum = 0.0;
    for (final i in kept) {
      sum += intervals[i];
    }
    final meanInterval = sum / kept.length;
    final bpm = (60000.0 / meanInterval).round();

    // RMSSD chỉ tính trên các nhịp liền kề nhau.
    var sq = 0.0;
    var pairs = 0;
    for (var k = 0; k < kept.length - 1; k++) {
      if (kept[k + 1] == kept[k] + 1) {
        final diff = intervals[kept[k + 1]] - intervals[kept[k]];
        sq += diff * diff;
        pairs++;
      }
    }
    final rmssd = pairs == 0 ? null : math.sqrt(sq / pairs);

    final seconds = y.length / sampleRate;
    final expected = seconds * bpm / 60.0;
    final keptFraction = kept.length / intervals.length;
    final countFactor = math.min(1.0, peaks.length / math.max(1.0, expected * 0.7));
    final periodicityFactor =
        ((period.strength - 0.15) / 0.45).clamp(0.0, 1.0).toDouble();

    return PpgResult(
      bpm: bpm,
      rmssd: rmssd,
      quality: keptFraction * countFactor * periodicityFactor,
      beatCount: peaks.length,
      periodicity: period.strength,
    );
  }
}
