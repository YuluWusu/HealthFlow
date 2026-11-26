import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/utils/ppg_analyzer.dart';

/// Sinh tín hiệu PPG giả lập: sóng mạch có nhịp phụ, trôi nền, nhiễu và
/// thời điểm lấy mẫu hơi lệch như camera thật.
List<PpgSample> _synth(
  int bpm, {
  int seconds = 30,
  double noise = 0.2,
  double hrvMs = 0,
  int seed = 1,
}) {
  final rnd = math.Random(seed);
  double gauss() {
    final u1 = 1 - rnd.nextDouble();
    final u2 = rnd.nextDouble();
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }

  final beats = <double>[];
  var t = 0.0;
  while (t < seconds + 2) {
    beats.add(t);
    t += 60.0 / bpm + gauss() * hrvMs / 1000.0;
  }

  double wave(double ts) {
    for (var i = 0; i < beats.length - 1; i++) {
      if (beats[i] <= ts && ts < beats[i + 1]) {
        final ph = (ts - beats[i]) / (beats[i + 1] - beats[i]);
        return math.exp(-math.pow((ph - 0.15) / 0.09, 2)) +
            0.35 * math.exp(-math.pow((ph - 0.45) / 0.1, 2));
      }
    }
    return 0;
  }

  final out = <PpgSample>[];
  var ts = 0.0;
  while (ts < seconds) {
    final v = 150 +
        3.0 * wave(ts) +
        gauss() * noise +
        4 * math.sin(2 * math.pi * 0.05 * ts) +
        0.3 * ts;
    out.add(PpgSample((ts * 1000).round(), v));
    ts += 1 / 30 + (rnd.nextDouble() - 0.5) * 0.012;
  }
  return out;
}

void main() {
  group('PpgAnalyzer', () {
    for (final bpm in [48, 60, 72, 85, 100, 120, 150]) {
      test('đo đúng $bpm bpm (sai số tối đa 2)', () {
        final result = PpgAnalyzer.analyze(_synth(bpm));
        expect(result, isNotNull);
        expect((result!.bpm - bpm).abs(), lessThanOrEqualTo(2));
        expect(result.isReliable, isTrue);
      });
    }

    test('vẫn đo đúng khi nhiễu khá lớn', () {
      final result = PpgAnalyzer.analyze(_synth(75, noise: 1.2, seed: 3));
      expect(result, isNotNull);
      expect((result!.bpm - 75).abs(), lessThanOrEqualTo(3));
    });

    test('tín hiệu đều thì HRV thấp, tín hiệu dao động thì HRV cao', () {
      final steady = PpgAnalyzer.analyze(_synth(70, hrvMs: 0, seed: 5))!;
      final variable = PpgAnalyzer.analyze(_synth(70, hrvMs: 60, seed: 5))!;
      expect(steady.rmssd, isNotNull);
      expect(variable.rmssd, isNotNull);
      expect(variable.rmssd!, greaterThan(steady.rmssd! * 2));
    });

    test('nhiễu thuần (chưa đặt ngón tay) không ra kết quả', () {
      final rnd = math.Random(9);
      final noise = [
        for (var i = 0; i < 900; i++)
          PpgSample((i * 33.3).round(), 100 + (rnd.nextDouble() - 0.5) * 2),
      ];
      expect(PpgAnalyzer.analyze(noise), isNull);
    });

    test('tín hiệu phẳng không ra kết quả', () {
      final flat = [
        for (var i = 0; i < 900; i++) PpgSample((i * 33.3).round(), 100),
      ];
      expect(PpgAnalyzer.analyze(flat), isNull);
    });

    test('quá ngắn thì không ra kết quả', () {
      final short = _synth(72, seconds: 5);
      expect(PpgAnalyzer.analyze(short), isNull);
    });
  });
}
