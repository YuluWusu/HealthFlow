import '../models/health_metric.dart';
import 'health_coach.dart';

/// Kết quả phân tích một câu nói thành chỉ số sức khỏe.
class VoiceMetricResult {
  const VoiceMetricResult.ok({
    required HealthMetricType this.type,
    required double this.value,
    this.secondary,
    this.convertedFromMmol = false,
  }) : error = null;

  const VoiceMetricResult.error(String this.error)
      : type = null,
        value = null,
        secondary = null,
        convertedFromMmol = false;

  final HealthMetricType? type;
  final double? value;

  /// Huyết áp tâm trương (chỉ có với huyết áp).
  final double? secondary;

  /// Đường huyết nói theo mmol/L đã được đổi sang mg/dL.
  final bool convertedFromMmol;

  /// Thông báo cho người dùng khi không hiểu được câu nói.
  final String? error;

  bool get isOk => error == null;
}

/// Hiểu câu nói tiếng Việt như "huyết áp một trăm hai mươi trên tám mươi",
/// "cân nặng 56 rưỡi", "ngủ bảy tiếng rưỡi", "đường huyết 5,6" và đổi thành chỉ
/// số. Hiểu cả số viết bằng chữ lẫn bằng chữ số (nhận dạng giọng nói thường trả
/// về chữ số). Hàm thuần, không phụ thuộc plugin.
///
/// Chỉ nhận dạng: việc kiểm tra khoảng giá trị hợp lệ do `HealthValidator` làm
/// ở nơi dùng kết quả.
class VoiceMetricParser {
  const VoiceMetricParser._();

  static const Map<String, int> _units = {
    'khong': 0,
    'mot': 1,
    'hai': 2,
    'ba': 3,
    'bon': 4,
    'tu': 4,
    'nam': 5,
    'lam': 5,
    'sau': 6,
    'bay': 7,
    'tam': 8,
    'chin': 9,
  };

  /// "tư", "lăm" chỉ là số khi đứng sau "mươi/mười" (hai mươi tư, mười lăm).
  static const Set<String> _onlyAfterTens = {'tu', 'lam'};

  static final RegExp _digits = RegExp(r'^\d+(\.\d+)?$');

  static List<String> _tokenize(String text) {
    var s = HealthCoach.normalize(text);
    s = s.replaceAllMapped(RegExp(r'(?<=\d)[.,](?=\d)'), (_) => '#');
    s = s.replaceAll(RegExp(r'[^a-z0-9#]+'), ' ');
    return [
      for (final t in s.split(' '))
        if (t.isNotEmpty) t.replaceAll('#', '.'),
    ];
  }

  /// Đọc một số viết bằng chữ bắt đầu tại [start]; `null` nếu không có.
  static ({double value, int end})? _parseWords(List<String> toks, int start) {
    var total = 0;
    var current = 0;
    int? pending;
    var prev = 'start';
    var beforeUnit = 'start';
    var seen = false;
    var j = start;

    while (j < toks.length) {
      final t = toks[j];
      String kind;
      if (_units.containsKey(t)) {
        if (pending != null) break;
        if (_onlyAfterTens.contains(t) && prev != 'tens') break;
        pending = _units[t];
        kind = 'unit';
      } else if (t == 'tram') {
        current += (pending ?? 1) * 100;
        pending = null;
        kind = 'hundred';
      } else if (t == 'muoi') {
        current += (pending ?? 1) * 10;
        pending = null;
        kind = 'tens';
      } else if ((t == 'linh' || t == 'le') && prev == 'hundred') {
        kind = 'zero';
      } else if (t == 'nghin' || t == 'ngan') {
        if (!seen) break;
        total += (current + (pending ?? 0)) * 1000;
        current = 0;
        pending = null;
        kind = 'thousand';
      } else {
        break;
      }
      if (kind == 'unit') beforeUnit = prev;
      prev = kind;
      seen = true;
      j++;
    }

    if (!seen) return null;
    var tail = pending;
    if (tail != null) {
      // Cách nói tắt: "một trăm hai" = 120, "tám nghìn năm" = 8500.
      if (beforeUnit == 'hundred') tail *= 10;
      if (beforeUnit == 'thousand') tail *= 100;
      current += tail;
    }
    return (value: (total + current).toDouble(), end: j);
  }

  /// Mọi số trong câu: (giá trị, chỉ số token bắt đầu, chỉ số token kết thúc).
  static List<({double value, int start, int end})> _readNumbers(List<String> toks) {
    final out = <({double value, int start, int end})>[];
    var i = 0;
    while (i < toks.length) {
      final t = toks[i];
      double? value;
      var j = i;
      if (_digits.hasMatch(t)) {
        value = double.parse(t);
        j = i + 1;
        if (j < toks.length && (toks[j] == 'nghin' || toks[j] == 'ngan')) {
          value *= 1000;
          j++;
        }
      } else {
        final r = _parseWords(toks, i);
        if (r != null) {
          value = r.value;
          j = r.end;
        }
      }
      if (value == null) {
        i++;
        continue;
      }
      // Số thập phân: "56 phẩy 5".
      if (j + 1 < toks.length && (toks[j] == 'phay' || toks[j] == 'cham')) {
        final next = toks[j + 1];
        if (RegExp(r'^\d+$').hasMatch(next)) {
          value = double.parse('${value.toInt()}.$next');
          j += 2;
        } else {
          final r = _parseWords(toks, j + 1);
          if (r != null && r.value < 10) {
            value = double.parse('${value.toInt()}.${r.value.toInt()}');
            j = r.end;
          }
        }
      }
      out.add((value: value, start: i, end: j));
      i = j;
    }
    return out;
  }

  static const List<(HealthMetricType, List<String>)> _keywords = [
    (HealthMetricType.bloodPressure, ['huyet ap', 'tension']),
    (HealthMetricType.heartRate, ['nhip tim', 'tim dap', 'mach']),
    (HealthMetricType.bloodGlucose, ['duong huyet', 'duong mau', 'glucose']),
    (HealthMetricType.sleep, ['giac ngu', 'ngu']),
    (HealthMetricType.weight, ['can nang', 'nang', 'kg', 'ky', 'kilo']),
    (HealthMetricType.steps, ['buoc chan', 'buoc']),
  ];

  static HealthMetricType? _detectType(List<String> toks) {
    final text = ' ${toks.join(' ')} ';
    HealthMetricType? best;
    var bestPos = -1;
    for (final (type, words) in _keywords) {
      for (final w in words) {
        final p = text.indexOf(' $w ');
        if (p >= 0 && (best == null || p < bestPos)) {
          best = type;
          bestPos = p;
        }
      }
    }
    return best;
  }

  static VoiceMetricResult parse(String text) {
    final toks = _tokenize(text);
    final type = _detectType(toks);
    if (type == null) {
      return const VoiceMetricResult.error(
        'Mình chưa nhận ra loại chỉ số. Hãy nói ví dụ: "huyết áp 120 trên 80".',
      );
    }
    final nums = _readNumbers(toks);

    switch (type) {
      case HealthMetricType.bloodPressure:
        if (nums.length < 2) {
          return const VoiceMetricResult.error(
            'Huyết áp cần hai số: tâm thu và tâm trương, ví dụ "120 trên 80".',
          );
        }
        return VoiceMetricResult.ok(
          type: type,
          value: nums[0].value,
          secondary: nums[1].value,
        );

      case HealthMetricType.sleep:
        var hours = 0.0;
        var found = false;
        for (var k = 0; k < nums.length; k++) {
          final n = nums[k];
          final unit = n.end < toks.length ? toks[n.end] : '';
          final after = n.end + 1 < toks.length ? toks[n.end + 1] : '';
          if (unit == 'tieng' || unit == 'gio') {
            hours += n.value;
            found = true;
            if (after == 'ruoi') {
              hours += 0.5;
            } else if (k + 1 < nums.length && nums[k + 1].start == n.end + 1) {
              final minutes = nums[k + 1].value;
              if (minutes > 0 && minutes < 60) hours += minutes / 60;
            }
          } else if (unit == 'phut' && !found) {
            hours += n.value / 60;
            found = true;
          }
        }
        if (!found && nums.isNotEmpty) {
          hours = nums.first.value;
          found = true;
        }
        if (!found) {
          return const VoiceMetricResult.error('Mình chưa nghe thấy số giờ ngủ.');
        }
        return VoiceMetricResult.ok(
          type: type,
          value: double.parse(hours.toStringAsFixed(2)),
        );

      default:
        if (nums.isEmpty) {
          return const VoiceMetricResult.error('Mình chưa nghe thấy giá trị số.');
        }
        final first = nums.first;
        var value = first.value;
        var converted = false;

        if (type == HealthMetricType.weight) {
          final after = toks.sublist(first.end, (first.end + 3).clamp(0, toks.length).toInt());
          if (after.isNotEmpty && const ['ky', 'ki', 'kg', 'kilo', 'lo'].contains(after[0])) {
            if (after.length > 1 && after[1] == 'ruoi') {
              value += 0.5;
            } else {
              for (final n in nums) {
                if (n.start == first.end + 1 && n.value < 10) {
                  value += n.value / 10; // "58 ký 3" = 58,3
                }
              }
            }
          } else if (after.isNotEmpty && after[0] == 'ruoi') {
            value += 0.5;
          }
        }

        if (type == HealthMetricType.bloodGlucose && value <= 33) {
          // Nói theo mmol/L (ví dụ 5,6) thì đổi sang mg/dL.
          value = (value * 18.016).roundToDouble();
          converted = true;
        }
        return VoiceMetricResult.ok(
          type: type,
          value: value,
          convertedFromMmol: converted,
        );
    }
  }
}
