import '../models/health_metric.dart';
import 'health_achievements.dart';
import 'health_assessor.dart';
import 'health_correlations.dart';
import 'personal_baseline.dart';

/// Hành động gợi ý đi kèm câu trả lời của trợ lý.
enum CoachAction {
  measureHeartRate,
  breathing,
  openMealPlanner,
  openWorkout,
  openWater,
}

/// Một câu trả lời của trợ lý sức khỏe.
class CoachReply {
  const CoachReply(
    this.text, {
    this.suggestions = const [],
    this.action,
    this.urgent = false,
    this.sources = const [],
    this.engineLabel = 'Offline AI Engine',
  });

  final String text;

  /// Các câu hỏi gợi ý tiếp theo.
  final List<String> suggestions;

  final CoachAction? action;

  /// `true` khi phát hiện dấu hiệu cần cấp cứu.
  final bool urgent;

  /// Mã nguồn chuẩn đã trích dẫn từ kho tri thức (ví dụ BYT-01, WHO-01).
  final List<String> sources;

  /// Tên tầng xử lý tạo ra câu trả lời.
  final String engineLabel;
}

/// Trợ lý sức khỏe chạy ngay trên máy (không cần mạng, không gửi dữ liệu đi đâu).
///
/// Đọc số liệu thật của người dùng (chỉ số, xu hướng 7 ngày, số bước), đối
/// chiếu với ngưỡng của [HealthAssessor], rồi trả lời bằng tiếng Việt. Hiểu câu
/// hỏi theo từ khóa chứ không phải mô hình ngôn ngữ; khi có khóa API thì màn
/// hình trợ lý dùng thêm mô hình ngôn ngữ nhưng vẫn lấy dữ liệu và an toàn từ
/// lớp này.
///
/// Chỉ là thông tin tham khảo, không thay thế chẩn đoán của bác sĩ.
class HealthCoach {
  HealthCoach({
    required List<HealthMetric> metrics,
    this.heightCm,
    this.weightKg,
    this.stepsToday = 0,
    this.stepGoal = 8000,
    DateTime? now,
  })  : now = now ?? DateTime.now(),
        metrics = ([...metrics]
          ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt)));

  final List<HealthMetric> metrics;
  final double? heightCm;
  final double? weightKg;
  final int stepsToday;
  final int stepGoal;
  final DateTime now;

  static const String disclaimer =
      'Đây là thông tin tham khảo, không thay thế chẩn đoán của bác sĩ.';

  // ---------------------------------------------------------------------
  // Chuẩn hóa câu hỏi
  // ---------------------------------------------------------------------

  static const String _from =
      'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  static const String _to =
      'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

  /// Chữ thường, bỏ dấu tiếng Việt để so khớp từ khóa.
  static String normalize(String input) {
    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      final i = _from.indexOf(ch);
      buffer.write(i >= 0 ? _to[i] : ch);
    }
    return buffer.toString();
  }

  static const List<String> _emergencyKeywords = [
    'dau nguc',
    'tuc nguc',
    'kho tho',
    'ngat xiu',
    'bat tinh',
    'liet',
    'meo mieng',
    'noi ngong',
    'co giat',
    'ho ra mau',
    'non ra mau',
    'tu tu',
    'tu sat',
    'khong muon song',
    'ngung tho',
  ];

  /// Có dấu hiệu cần cấp cứu hoặc nguy cơ tự hại trong câu hỏi không.
  static bool isEmergency(String question) {
    final q = _words(question);
    return _emergencyKeywords.any((k) => q.contains(' $k '));
  }

  /// Câu hỏi đã bỏ dấu, thay dấu câu bằng khoảng trắng và bao hai đầu bằng một
  /// khoảng trắng, để so khớp nguyên từ (tránh "ngu" khớp nhầm trong "nguoi").
  static String _words(String input) {
    final cleaned = normalize(input).replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
    return ' $cleaned ';
  }

  // ---------------------------------------------------------------------
  // Truy vấn số liệu
  // ---------------------------------------------------------------------

  HealthMetric? _latest(HealthMetricType type) {
    for (final m in metrics) {
      if (m.type == type) return m;
    }
    return null;
  }

  /// Các bản ghi trong khoảng (now - fromDays, now - toDays].
  List<HealthMetric> _window(HealthMetricType type, int fromDays, int toDays) {
    final start = now.subtract(Duration(days: fromDays));
    final end = now.subtract(Duration(days: toDays));
    return [
      for (final m in metrics)
        if (m.type == type &&
            m.recordedAt.isAfter(start) &&
            !m.recordedAt.isAfter(end))
          m,
    ];
  }

  static double? _avg(Iterable<double> values) {
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double? _avgOf(HealthMetricType type, int fromDays, int toDays) =>
      _avg(_window(type, fromDays, toDays).map((m) => m.value));

  /// Số bước mỗi ngày (lấy giá trị lớn nhất của ngày), có tính số bước hôm nay.
  Map<String, int> _stepsByDay() {
    final byDay = <String, int>{};
    String key(DateTime d) => '${d.year}-${d.month}-${d.day}';
    for (final m in metrics) {
      if (m.type != HealthMetricType.steps) continue;
      final k = key(m.recordedAt);
      final v = m.value.round();
      if (v > (byDay[k] ?? 0)) byDay[k] = v;
    }
    final today = key(now);
    if (stepsToday > (byDay[today] ?? 0)) byDay[today] = stepsToday;
    return byDay;
  }

  double? _avgSteps(int fromDays, int toDays) {
    final byDay = _stepsByDay();
    final values = <double>[];
    for (var d = toDays; d < fromDays; d++) {
      final day = now.subtract(Duration(days: d));
      final v = byDay['${day.year}-${day.month}-${day.day}'];
      if (v != null && v > 0) values.add(v.toDouble());
    }
    return _avg(values);
  }

  double? get _bmi {
    final w = _latest(HealthMetricType.weight)?.value ?? weightKg;
    final h = heightCm;
    if (w == null || h == null) return null;
    return HealthAssessor.calculateBmi(w, h);
  }

  static String _num(double v, {int digits = 0}) =>
      digits == 0 ? v.round().toString() : v.toStringAsFixed(digits);

  static String _mark(HealthLevel level) {
    switch (level) {
      case HealthLevel.normal:
        return '🟢';
      case HealthLevel.caution:
        return '🟡';
      case HealthLevel.alert:
        return '🔴';
      case HealthLevel.unknown:
        return '⚪';
    }
  }

  // ---------------------------------------------------------------------
  // Trả lời
  // ---------------------------------------------------------------------

  static const List<String> _starter = [
    'Tình trạng sức khỏe của tôi thế nào?',
    'Tóm tắt tuần này',
    'Tôi nên làm gì để ngủ ngon hơn?',
    'Giúp tôi giảm căng thẳng',
  ];

  CoachReply answer(String question) {
    if (isEmergency(question)) return _emergency();

    final q = _words(question);
    final scores = <_Intent, int>{};
    for (final intent in _Intent.values) {
      var score = 0;
      for (final keyword in intent.keywords) {
        // Từ khóa dài (cụ thể hơn) có trọng số lớn hơn từ khóa ngắn.
        if (q.contains(' $keyword ')) score += keyword.length;
      }
      if (score > 0) scores[intent] = score;
    }
    if (scores.isEmpty) return _fallback();

    var best = scores.keys.first;
    for (final entry in scores.entries) {
      if (entry.value > scores[best]!) best = entry.key;
    }

    switch (best) {
      case _Intent.summary:
        return _summary();
      case _Intent.weekly:
        return _weekly();
      case _Intent.bloodPressure:
        return _bloodPressure();
      case _Intent.heartRate:
        return _heartRate();
      case _Intent.glucose:
        return _glucose();
      case _Intent.sleep:
        return _sleep();
      case _Intent.weight:
        return _weight();
      case _Intent.steps:
        return _steps();
      case _Intent.stress:
        return _stress();
      case _Intent.diet:
        return _diet();
      case _Intent.anomaly:
        return _anomaly();
      case _Intent.patterns:
        return _patterns();
      case _Intent.achievements:
        return _achievements();
      case _Intent.greeting:
        return CoachReply(
          'Chào bạn! Mình là trợ lý sức khỏe của HealthFlow. Mình đọc số liệu '
          'bạn đã ghi để giải thích và gợi ý thói quen phù hợp. Bạn muốn hỏi gì?',
          suggestions: _starter,
        );
    }
  }

  CoachReply _emergency() {
    return const CoachReply(
      '🚨 Những dấu hiệu bạn nhắc tới có thể nghiêm trọng.\n\n'
      '• Nếu đang đau tức ngực, khó thở, ngất, yếu liệt hoặc méo miệng: '
      'hãy gọi cấp cứu 115 ngay, đừng tự chờ theo dõi.\n'
      '• Ngồi hoặc nằm nghỉ, nới lỏng quần áo, nhờ người ở gần ở lại cùng bạn.\n'
      '• Nếu bạn đang có ý nghĩ làm hại bản thân, hãy nói ngay với người thân '
      'hoặc gọi đường dây hỗ trợ tâm lý/cấp cứu tại địa phương.\n\n'
      'Trợ lý không thể xử trí tình huống khẩn cấp.',
      urgent: true,
    );
  }

  CoachReply _fallback() {
    return CoachReply(
      'Mình chưa hiểu rõ câu hỏi này. Mình có thể giải thích huyết áp, nhịp tim, '
      'đường huyết, giấc ngủ, cân nặng/BMI, số bước chân, căng thẳng và tóm tắt '
      'tuần của bạn. Bạn thử hỏi theo các gợi ý bên dưới nhé.',
      suggestions: _starter,
    );
  }

  CoachReply _summary() {
    if (metrics.isEmpty) {
      return const CoachReply(
        'Bạn chưa có số liệu nào. Hãy thêm chỉ số đầu tiên (huyết áp, nhịp tim, '
        'cân nặng...) hoặc dùng "Đo nhịp tim" để mình bắt đầu phân tích.',
        action: CoachAction.measureHeartRate,
      );
    }
    final lines = <String>[];
    var worst = HealthLevel.normal;
    String? worstLabel;

    void consider(String label, HealthStatus status, String value) {
      lines.add('${_mark(status.level)} $label: $value — ${status.label}');
      if (status.level == HealthLevel.alert && worst != HealthLevel.alert) {
        worst = HealthLevel.alert;
        worstLabel = label;
      } else if (status.level == HealthLevel.caution &&
          worst == HealthLevel.normal) {
        worst = HealthLevel.caution;
        worstLabel = label;
      }
    }

    final bp = _latest(HealthMetricType.bloodPressure);
    if (bp != null) {
      consider(
        'Huyết áp',
        HealthAssessor.bloodPressure(bp.value, bp.valueSecondary ?? 0),
        '${_num(bp.value)}/${_num(bp.valueSecondary ?? 0)} mmHg',
      );
    }
    final hr = _latest(HealthMetricType.heartRate);
    if (hr != null) {
      consider('Nhịp tim', HealthAssessor.heartRate(hr.value),
          '${_num(hr.value)} bpm');
    }
    final glucose = _latest(HealthMetricType.bloodGlucose);
    if (glucose != null) {
      consider('Đường huyết', HealthAssessor.bloodGlucose(glucose.value),
          '${_num(glucose.value)} mg/dL');
    }
    final sleepAvg = _avgOf(HealthMetricType.sleep, 7, 0);
    if (sleepAvg != null) {
      consider('Giấc ngủ (TB 7 ngày)', HealthAssessor.sleep(sleepAvg),
          '${_num(sleepAvg, digits: 1)} giờ');
    }
    final bmi = _bmi;
    if (bmi != null) {
      consider('BMI', HealthAssessor.bmi(bmi), _num(bmi, digits: 1));
    }

    final avgSteps = _avgSteps(7, 0);
    if (avgSteps != null) {
      lines.add('👟 Bước chân TB 7 ngày: ${_num(avgSteps)} bước/ngày');
    }

    final alerts = PersonalBaseline.detect(metrics, now: now);
    if (alerts.isNotEmpty) {
      lines.add('⚠️ Lệch khỏi thường lệ của bạn: '
          '${alerts.take(2).map((a) => a.title).join('; ')}');
    }

    final focus = worstLabel == null
        ? 'Các chỉ số bạn đang theo dõi đều ổn. Hãy giữ thói quen đo đều đặn.'
        : 'Điều đáng chú ý nhất lúc này là $worstLabel. Hỏi mình để biết cách cải thiện.';

    return CoachReply(
      'Tổng quan sức khỏe của bạn:\n\n${lines.join('\n')}\n\n$focus\n\n$disclaimer',
      suggestions: const ['Tóm tắt tuần này', 'Giúp tôi giảm căng thẳng'],
    );
  }

  CoachReply _weekly() {
    String change(double? now7, double? prev7, String unit,
        {int digits = 0, bool lowerIsBetter = false}) {
      if (now7 == null) return 'chưa có dữ liệu';
      final head = '${_num(now7, digits: digits)} $unit';
      if (prev7 == null) return head;
      final diff = now7 - prev7;
      if (diff.abs() < (digits == 0 ? 1 : 0.05)) return '$head (ổn định)';
      final sign = diff > 0 ? '+' : '−';
      final good = lowerIsBetter ? diff < 0 : diff > 0;
      return '$head ($sign${_num(diff.abs(), digits: digits)} so với tuần trước ${good ? '👍' : '⚠️'})';
    }

    final steps = change(_avgSteps(7, 0), _avgSteps(14, 7), 'bước/ngày');
    final sleep = change(
      _avgOf(HealthMetricType.sleep, 7, 0),
      _avgOf(HealthMetricType.sleep, 14, 7),
      'giờ/đêm',
      digits: 1,
    );
    final hr = change(
      _avgOf(HealthMetricType.heartRate, 7, 0),
      _avgOf(HealthMetricType.heartRate, 14, 7),
      'bpm',
      lowerIsBetter: true,
    );
    final weights = _window(HealthMetricType.weight, 7, 0);
    final weightLine = weights.length >= 2
        ? () {
            final diff = weights.first.value - weights.last.value;
            if (diff.abs() < 0.05) return 'ổn định';
            return '${diff > 0 ? '+' : '−'}${diff.abs().toStringAsFixed(1)} kg trong tuần';
          }()
        : 'chưa đủ lần cân';

    final userEntered =
        metrics.where((m) => !m.type.isDerived && m.type != HealthMetricType.steps);
    final measuredDays = <String>{
      for (final m in userEntered)
        if (m.recordedAt.isAfter(now.subtract(const Duration(days: 7))))
          '${m.recordedAt.year}-${m.recordedAt.month}-${m.recordedAt.day}',
    };

    final tips = <String>[];
    final avgSteps = _avgSteps(7, 0);
    if (avgSteps != null && avgSteps < 5000) {
      tips.add('Tuần tới thử thêm 1 buổi đi bộ 15 phút sau bữa tối.');
    }
    final avgSleep = _avgOf(HealthMetricType.sleep, 7, 0);
    if (avgSleep != null && avgSleep < 7) {
      tips.add('Đặt giờ đi ngủ cố định để nâng giấc ngủ lên 7 giờ.');
    }
    if (measuredDays.length < 4) {
      tips.add('Đo và ghi chỉ số ít nhất 4 ngày/tuần để theo dõi xu hướng chính xác hơn.');
    }
    if (tips.isEmpty) tips.add('Bạn đang duy trì rất tốt, cứ giữ nhịp này!');

    return CoachReply(
      '📅 Báo cáo 7 ngày qua\n\n'
      '👟 Bước chân: $steps\n'
      '😴 Giấc ngủ: $sleep\n'
      '❤️ Nhịp tim: $hr\n'
      '⚖️ Cân nặng: $weightLine\n'
      '📝 Số ngày có đo: ${measuredDays.length}/7\n\n'
      'Gợi ý cho tuần tới:\n${tips.map((t) => '• $t').join('\n')}',
      suggestions: const ['Tôi nên làm gì để ngủ ngon hơn?', 'Số bước chân của tôi'],
    );
  }

  CoachReply _anomaly() {
    final alerts = PersonalBaseline.detect(metrics, now: now);
    if (alerts.isEmpty) {
      final count = metrics
          .where((m) => !m.type.isDerived && m.type != HealthMetricType.steps)
          .length;
      return CoachReply(
        count < 10
            ? 'Mình cần thêm dữ liệu để biết thói quen của bạn: ghi chỉ số vài ngày '
                'liên tiếp (ít nhất 6 lần đo trên 5 ngày) thì mình mới phát hiện được '
                'chỉ số nào lệch khỏi mức quen thuộc.'
            : '✅ Mình đã so các chỉ số gần nhất với thói quen của chính bạn và chưa '
                'thấy gì lệch bất thường.\n\n$disclaimer',
        suggestions: const ['Tóm tắt tuần này', 'Mối liên hệ giữa các chỉ số của tôi'],
      );
    }
    final lines = [
      for (final a in alerts)
        '${a.severity == PersonalAlertSeverity.watch ? '🟡' : '🔵'} ${a.title}\n${a.message}',
    ];
    final heartUp = alerts.any(
      (a) => a.type == HealthMetricType.heartRate && a.isIncrease,
    );
    return CoachReply(
      'So với chính thói quen của bạn, mình thấy:\n\n${lines.join('\n\n')}\n\n$disclaimer',
      action: heartUp ? CoachAction.breathing : CoachAction.measureHeartRate,
      suggestions: const ['Mối liên hệ giữa các chỉ số của tôi', 'Giúp tôi giảm căng thẳng'],
    );
  }

  CoachReply _patterns() {
    final found = HealthCorrelations.find(metrics, now: now);
    if (found.isEmpty) {
      return const CoachReply(
        'Mình chưa thấy mối liên hệ nào đủ rõ. Cần ít nhất 7 ngày có đủ cả hai loại dữ '
        'liệu (ví dụ giấc ngủ và nhịp tim) mới so sánh được. Hãy ghi đều đặn thêm vài ngày nhé.',
        suggestions: ['Có gì bất thường trong chỉ số của tôi?'],
      );
    }
    final lines = [
      for (final c in found)
        '${c.emoji} ${c.title} (${c.n} ngày): ${c.message}',
    ];
    return CoachReply(
      'Mình tìm thấy các mối liên hệ trong dữ liệu của bạn:\n\n${lines.join('\n\n')}\n\n'
      'Lưu ý: đây là mối liên hệ thống kê, chưa chắc là nguyên nhân.',
      suggestions: const ['Tôi nên làm gì để ngủ ngon hơn?', 'Số bước chân của tôi'],
    );
  }

  CoachReply _achievements() {
    final p = HealthAchievements.compute(
      metrics,
      todaySteps: stepsToday,
      stepGoal: stepGoal,
      now: now,
    );
    final challenges = [
      for (final c in p.challenges)
        '${c.done ? '✅' : '⬜'} ${c.emoji} ${c.title}: ${c.current > c.target ? c.target : c.current}/${c.target} ${c.unit}',
    ];
    final close = [for (final b in p.badges) if (!b.unlocked) b]
      ..sort((a, b) => b.progress.compareTo(a.progress));
    final next = close.take(2).map((b) => '${b.emoji} ${b.title} (${b.progressText})');
    return CoachReply(
      '🏆 Cấp ${p.level} · ${p.levelTitle} · ${p.points} điểm '
      '(còn ${p.pointsToNext} điểm lên cấp)\n'
      '🔥 Chuỗi ghi chỉ số: ${p.streakDays} ngày\n\n'
      'Thử thách tuần này (còn ${p.daysLeftInWeek} ngày):\n${challenges.join('\n')}\n\n'
      '${next.isEmpty ? 'Bạn đã mở khóa tất cả huy hiệu!' : 'Huy hiệu sắp đạt: ${next.join(', ')}'}',
      suggestions: const ['Tóm tắt tuần này', 'Số bước chân của tôi'],
    );
  }

  CoachReply _bloodPressure() {
    final bp = _latest(HealthMetricType.bloodPressure);
    if (bp == null) {
      return const CoachReply(
        'Bạn chưa ghi số đo huyết áp nào. Hãy đo khi ngồi nghỉ 5 phút, tay ngang '
        'tim, rồi nhập vào mục Thêm chỉ số để mình đánh giá.',
      );
    }
    final sys = bp.value;
    final dia = bp.valueSecondary ?? 0;
    final status = HealthAssessor.bloodPressure(sys, dia);
    final avgSys = _avgOf(HealthMetricType.bloodPressure, 7, 0);
    final trend = avgSys == null
        ? ''
        : '\nTâm thu trung bình 7 ngày: ${_num(avgSys)} mmHg.';

    final String advice;
    switch (status.level) {
      case HealthLevel.normal:
        advice = 'Huyết áp ổn. Duy trì ăn nhạt, vận động đều và ngủ đủ giấc.';
      case HealthLevel.caution:
        advice = 'Bạn đang ở mức cần để ý. Giảm muối (dưới 5 g/ngày), hạn chế đồ '
            'chế biến sẵn, vận động ít nhất 150 phút mỗi tuần và đo lại đều đặn.';
      case HealthLevel.alert:
        advice = 'Mức này cao hơn ngưỡng khuyến nghị. Hãy đo lại sau khi nghỉ 5 '
            'phút, ghi 2 lần/ngày trong một tuần rồi mang kết quả đi khám để được '
            'tư vấn. Nếu kèm đau ngực, khó thở hoặc đau đầu dữ dội, gọi 115.';
      case HealthLevel.unknown:
        advice = 'Chưa đủ dữ liệu để đánh giá.';
    }
    return CoachReply(
      '${_mark(status.level)} Huyết áp gần nhất: ${_num(sys)}/${_num(dia)} mmHg — '
      '${status.label}.$trend\n\n$advice\n\n$disclaimer',
      suggestions: const ['Tình trạng sức khỏe của tôi thế nào?', 'Giúp tôi giảm căng thẳng'],
    );
  }

  CoachReply _heartRate() {
    final hr = _latest(HealthMetricType.heartRate);
    if (hr == null) {
      return const CoachReply(
        'Bạn chưa có số đo nhịp tim. Bạn có thể đo ngay bằng camera: đặt ngón tay '
        'lên camera sau và đèn flash trong 30 giây.',
        action: CoachAction.measureHeartRate,
      );
    }
    final status = HealthAssessor.heartRate(hr.value);
    final avg = _avgOf(HealthMetricType.heartRate, 7, 0);
    final avgLine =
        avg == null ? '' : '\nTrung bình 7 ngày: ${_num(avg)} bpm.';
    final String advice;
    if (hr.value > 100) {
      advice = 'Nhịp tim lúc nghỉ trên 100 có thể do cà phê, căng thẳng, thiếu ngủ '
          'hoặc vừa vận động. Hãy ngồi nghỉ vài phút, thở chậm rồi đo lại. Nếu '
          'thường xuyên nhanh hoặc kèm hồi hộp, chóng mặt, nên đi khám.';
    } else if (hr.value < 60) {
      advice = 'Người tập thể thao thường có nhịp tim nghỉ thấp. Nếu bạn không tập '
          'luyện mà kèm mệt, chóng mặt hoặc ngất, hãy đi khám.';
    } else {
      advice = 'Nhịp tim nghỉ trong khoảng bình thường (60–100 lần/phút).';
    }
    return CoachReply(
      '${_mark(status.level)} Nhịp tim gần nhất: ${_num(hr.value)} bpm — '
      '${status.label}.$avgLine\n\n$advice\n\n$disclaimer',
      action: hr.value > 100 ? CoachAction.breathing : CoachAction.measureHeartRate,
      suggestions: const ['Giúp tôi giảm căng thẳng', 'Tóm tắt tuần này'],
    );
  }

  CoachReply _glucose() {
    final g = _latest(HealthMetricType.bloodGlucose);
    if (g == null) {
      return const CoachReply(
        'Bạn chưa ghi đường huyết. Hãy đo lúc đói (sau 8 giờ không ăn) rồi nhập vào '
        'Thêm chỉ số để mình đánh giá.',
      );
    }
    final status = HealthAssessor.bloodGlucose(g.value);
    final String advice;
    switch (status.level) {
      case HealthLevel.normal:
        advice = 'Đường huyết lúc đói bình thường. Hạn chế nước ngọt và ăn đủ chất xơ để giữ ổn định.';
      case HealthLevel.caution:
        advice = 'Mức hơi cao. Giảm đồ ngọt, tinh bột trắng, tăng rau và đi bộ nhẹ sau bữa ăn. '
            'Nên đo lại vài lần và hỏi bác sĩ về tầm soát tiền đái tháo đường.';
      case HealthLevel.alert:
        advice = g.value < 70
            ? 'Đường huyết thấp: ăn hoặc uống ngay thứ có đường (nước ngọt, kẹo), đo lại sau '
                '15 phút. Nếu không cải thiện hoặc bạn lơ mơ, gọi cấp cứu.'
            : 'Mức này cao hơn ngưỡng. Hãy đi khám để được xét nghiệm lại và tư vấn điều trị.';
      case HealthLevel.unknown:
        advice = 'Chưa đủ dữ liệu để đánh giá.';
    }
    return CoachReply(
      '${_mark(status.level)} Đường huyết gần nhất: ${_num(g.value)} mg/dL — '
      '${status.label}. (Ngưỡng tính theo mức lúc đói.)\n\n$advice\n\n$disclaimer',
      suggestions: const ['Gợi ý ăn uống cho tôi', 'Số bước chân của tôi'],
    );
  }

  CoachReply _sleep() {
    final avg = _avgOf(HealthMetricType.sleep, 7, 0);
    final last = _latest(HealthMetricType.sleep);
    const tips = '• Đi ngủ và thức dậy cùng giờ, kể cả cuối tuần.\n'
        '• Không cà phê sau 14 giờ.\n'
        '• Tắt màn hình 30 phút trước khi ngủ.\n'
        '• Phòng tối, mát; thử bài thở 4-7-8 trong 3 phút.';
    if (avg == null || last == null) {
      return CoachReply(
        'Bạn chưa ghi giấc ngủ. Người lớn nên ngủ 7–9 giờ mỗi đêm. Mẹo ngủ ngon:\n$tips',
        action: CoachAction.breathing,
      );
    }
    final status = HealthAssessor.sleep(avg);
    final shortfall = avg < 7
        ? '\nBạn đang thiếu khoảng ${_num(7 - avg, digits: 1)} giờ mỗi đêm so với mức tối thiểu 7 giờ.'
        : '';
    return CoachReply(
      '${_mark(status.level)} Giấc ngủ trung bình 7 ngày: ${_num(avg, digits: 1)} giờ — '
      '${status.label}. Đêm gần nhất: ${_num(last.value, digits: 1)} giờ.$shortfall\n\n'
      'Mẹo cải thiện:\n$tips\n\n$disclaimer',
      action: CoachAction.breathing,
      suggestions: const ['Giúp tôi giảm căng thẳng', 'Tóm tắt tuần này'],
    );
  }

  CoachReply _weight() {
    final w = _latest(HealthMetricType.weight);
    final bmi = _bmi;
    if (w == null && bmi == null) {
      return const CoachReply(
        'Bạn chưa có cân nặng. Hãy nhập cân nặng và chiều cao để mình tính BMI '
        'và theo dõi xu hướng.',
      );
    }
    final status = bmi == null ? null : HealthAssessor.bmi(bmi);
    final month = _window(HealthMetricType.weight, 30, 0);
    final trend = month.length >= 2
        ? () {
            final diff = month.first.value - month.last.value;
            if (diff.abs() < 0.1) return '\nCân nặng 30 ngày qua gần như không đổi.';
            return '\n30 ngày qua: ${diff > 0 ? 'tăng' : 'giảm'} ${diff.abs().toStringAsFixed(1)} kg.';
          }()
        : '';
    final String advice;
    switch (status?.level) {
      case HealthLevel.normal:
        advice = 'BMI trong khoảng khỏe mạnh. Hãy giữ thói quen ăn uống và vận động.';
      case HealthLevel.caution:
        advice = (bmi ?? 0) < 18.5
            ? 'Bạn đang thiếu cân. Tăng bữa phụ giàu đạm, năng lượng và tập kháng lực nhẹ.'
            : 'Bạn đang thừa cân nhẹ. Giảm khoảng 0,25–0,5 kg mỗi tuần là mức an toàn: '
                'bớt đồ ngọt, tăng rau và đi bộ mỗi ngày.';
      case HealthLevel.alert:
        advice = 'BMI ở mức béo phì (chuẩn châu Á). Nên đặt mục tiêu giảm dần, tăng vận '
            'động và trao đổi với bác sĩ hoặc chuyên gia dinh dưỡng.';
      default:
        advice = 'Chưa đủ dữ liệu để đánh giá.';
    }
    final weightText = w == null ? '' : 'Cân nặng: ${_num(w.value, digits: 1)} kg. ';
    final bmiText = bmi == null
        ? ''
        : 'BMI: ${_num(bmi, digits: 1)} — ${status!.label}.';
    return CoachReply(
      '${status == null ? '⚖️' : _mark(status.level)} $weightText$bmiText$trend\n\n$advice\n\n$disclaimer',
      suggestions: const ['Gợi ý ăn uống cho tôi', 'Số bước chân của tôi'],
    );
  }

  CoachReply _steps() {
    final avg = _avgSteps(7, 0);
    final today = _stepsByDay()['${now.year}-${now.month}-${now.day}'] ?? 0;
    final km = (today * 0.7 / 1000).toStringAsFixed(1);
    final String advice;
    if (today >= 8000) {
      advice = 'Bạn đã đạt mục tiêu 8.000 bước hôm nay, rất tốt!';
    } else {
      advice = 'Còn ${8000 - today} bước nữa là đạt 8.000 bước. Một vòng đi bộ nhanh '
          '${((8000 - today) / 100).round()} phút là đủ.';
    }
    final avgLine = avg == null
        ? ''
        : '\nTrung bình 7 ngày: ${_num(avg)} bước/ngày.';
    return CoachReply(
      '👟 Hôm nay: $today bước (≈ $km km).$avgLine\n\n$advice\n'
      'Mẹo: đi bộ 10 phút sau mỗi bữa ăn giúp ổn định đường huyết và dễ đạt mục tiêu hơn.',
      suggestions: const ['Tóm tắt tuần này', 'Tôi nên làm gì để ngủ ngon hơn?'],
    );
  }

  CoachReply _stress() {
    final hr = _latest(HealthMetricType.heartRate);
    final hrLine = hr != null && hr.value > 90
        ? 'Nhịp tim gần nhất của bạn là ${_num(hr.value)} bpm, hơi nhanh, thở chậm sẽ giúp hạ xuống.\n\n'
        : '';
    return CoachReply(
      '🧘 $hrLine'
      'Thở chậm kích hoạt hệ thần kinh phó giao cảm, giúp tim đập chậm lại và dịu căng thẳng. '
      'Thử bài "Thở thư giãn" 3 phút ngay bây giờ. Ngoài ra:\n'
      '• Đứng dậy vươn vai, đi bộ 5 phút.\n'
      '• Uống nước, tránh cà phê khi đang căng thẳng.\n'
      '• Nói chuyện với một người bạn tin tưởng.\n\n'
      'Nếu căng thẳng kéo dài nhiều tuần, ảnh hưởng ăn ngủ, hãy gặp chuyên gia tâm lý.',
      action: CoachAction.breathing,
      suggestions: const ['Tôi nên làm gì để ngủ ngon hơn?', 'Đo nhịp tim'],
    );
  }

  CoachReply _diet() {
    final bmi = _bmi;
    final bp = _latest(HealthMetricType.bloodPressure);
    final g = _latest(HealthMetricType.bloodGlucose);
    final focus = <String>[];
    if (bp != null &&
        HealthAssessor.bloodPressure(bp.value, bp.valueSecondary ?? 0).level !=
            HealthLevel.normal) {
      focus.add('Giảm muối, nước chấm mặn và đồ ăn chế biến sẵn (huyết áp).');
    }
    if (g != null && HealthAssessor.bloodGlucose(g.value).level != HealthLevel.normal) {
      focus.add('Hạn chế đồ ngọt, nước có đường; ưu tiên gạo lứt, rau và đạm nạc (đường huyết).');
    }
    if (bmi != null && HealthAssessor.bmi(bmi).level == HealthLevel.caution && bmi >= 23) {
      focus.add('Giảm khẩu phần tinh bột trắng và đồ chiên rán (cân nặng).');
    }
    if (focus.isEmpty) {
      focus.add('Chia đĩa ăn: một nửa rau và trái cây, một phần tư đạm, một phần tư tinh bột nguyên cám.');
    }
    return CoachReply(
      '🥗 Gợi ý ăn uống dựa trên số liệu của bạn:\n'
      '${focus.map((f) => '• $f').join('\n')}\n'
      '• Uống đủ khoảng 1,5–2 lít nước mỗi ngày.\n\n'
      'Bạn có thể theo dõi chi tiết ở tab Dinh dưỡng của ứng dụng.\n\n$disclaimer',
      suggestions: const ['Tình trạng sức khỏe của tôi thế nào?', 'Số bước chân của tôi'],
    );
  }

  // ---------------------------------------------------------------------
  // Dành cho mô hình ngôn ngữ (tùy chọn)
  // ---------------------------------------------------------------------

  /// Tóm tắt số liệu dạng chữ để đưa vào câu lệnh cho mô hình ngôn ngữ. Chỉ chứa
  /// số đo, không có tên, email hay định danh người dùng.
  String summaryForPrompt() {
    final lines = <String>[];
    final bp = _latest(HealthMetricType.bloodPressure);
    if (bp != null) {
      lines.add('Huyết áp: ${_num(bp.value)}/${_num(bp.valueSecondary ?? 0)} mmHg '
          '(${HealthAssessor.bloodPressure(bp.value, bp.valueSecondary ?? 0).label})');
    }
    final hr = _latest(HealthMetricType.heartRate);
    if (hr != null) {
      lines.add('Nhịp tim: ${_num(hr.value)} bpm (${HealthAssessor.heartRate(hr.value).label})');
    }
    final g = _latest(HealthMetricType.bloodGlucose);
    if (g != null) {
      lines.add('Đường huyết: ${_num(g.value)} mg/dL (${HealthAssessor.bloodGlucose(g.value).label})');
    }
    final sleep = _avgOf(HealthMetricType.sleep, 7, 0);
    if (sleep != null) lines.add('Giấc ngủ TB 7 ngày: ${_num(sleep, digits: 1)} giờ');
    final bmi = _bmi;
    if (bmi != null) {
      lines.add('BMI: ${_num(bmi, digits: 1)} (${HealthAssessor.bmi(bmi).label})');
    }
    final steps = _avgSteps(7, 0);
    if (steps != null) lines.add('Bước chân TB 7 ngày: ${_num(steps)}');
    lines.add('Bước chân hôm nay: $stepsToday');
    return lines.isEmpty ? 'Chưa có số liệu.' : lines.join('\n');
  }
}

enum _Intent {
  summary(['tinh trang', 'suc khoe cua toi', 'tong quan', 'danh gia', 'co on khong', 'khoe khong']),
  weekly(['tuan', 'bao cao', 'tom tat', '7 ngay']),
  bloodPressure(['huyet ap', 'tang huyet', 'cao huyet', 'tension']),
  heartRate(['nhip tim', 'tim dap', 'tim', 'bpm', 'hoi hop', 'tim nhanh']),
  glucose(['duong huyet', 'tieu duong', 'dai thao duong', 'glucose', 'duong mau']),
  sleep(['ngu', 'mat ngu', 'giac ngu', 'thuc khuya', 'bat ngu']),
  weight(['can nang', 'giam can', 'tang can', 'bmi', 'beo', 'gay', 'thua can']),
  steps(['buoc', 'di bo', 'van dong', 'tap the duc', 'hoat dong']),
  stress(['cang thang', 'stress', 'lo au', 'met moi', 'tho', 'thu gian', 'buon', 'ap luc']),
  diet(['an uong', 'dinh duong', 'thuc don', 'an gi', 'che do an', 'calo', 'muoi']),
  anomaly(['bat thuong', 'la thuong', 'lech', 'canh bao', 'khac thuong', 'vuot nguong', 'dot ngot']),
  patterns(['moi lien he', 'tuong quan', 'lien quan', 'anh huong', 'quy luat', 'phat hien', 'tai sao', 'vi sao', 'nguyen nhan']),
  achievements(['huy hieu', 'thu thach', 'thanh tich', 'cap do', 'diem so', 'chuoi ngay']),
  greeting(['xin chao', 'chao', 'hello', 'hi', 'alo']);

  const _Intent(this.keywords);

  final List<String> keywords;
}
