import '../models/health_metric.dart';
import 'health_assessor.dart';
import 'steps_summary.dart';

/// Một huy hiệu sức khỏe.
class HealthBadge {
  const HealthBadge({
    required this.id,
    required this.emoji,
    required this.title,
    required this.description,
    required this.progress,
    required this.progressText,
  });

  final String id;
  final String emoji;
  final String title;
  final String description;

  /// Tiến độ 0..1; đạt 1 thì đã mở khóa.
  final double progress;
  final String progressText;

  bool get unlocked => progress >= 1;
}

/// Thử thách của tuần hiện tại (thứ Hai đến Chủ nhật).
class HealthChallenge {
  const HealthChallenge({
    required this.id,
    required this.emoji,
    required this.title,
    required this.unit,
    required this.current,
    required this.target,
  });

  final String id;
  final String emoji;
  final String title;
  final String unit;
  final int current;
  final int target;

  bool get done => current >= target;
  double get progress => (current / target).clamp(0.0, 1.0).toDouble();
}

/// Toàn bộ tiến trình: huy hiệu, thử thách tuần, điểm và cấp độ.
class HealthProgress {
  const HealthProgress({
    required this.badges,
    required this.challenges,
    required this.points,
    required this.level,
    required this.levelTitle,
    required this.pointsToNext,
    required this.streakDays,
    required this.daysLeftInWeek,
  });

  final List<HealthBadge> badges;
  final List<HealthChallenge> challenges;
  final int points;
  final int level;
  final String levelTitle;
  final int pointsToNext;

  /// Số ngày liên tiếp có ghi chỉ số (tính tới hôm nay hoặc hôm qua).
  final int streakDays;

  /// Số ngày còn lại của tuần, tính cả hôm nay.
  final int daysLeftInWeek;

  int get unlockedBadges => badges.where((b) => b.unlocked).length;
  int get completedChallenges => challenges.where((c) => c.done).length;
}

/// Tính huy hiệu và thử thách tuần từ chính dữ liệu sức khỏe. Hàm thuần.
class HealthAchievements {
  const HealthAchievements._();

  static const int pointsPerBadge = 100;
  static const int pointsPerChallenge = 50;
  static const int pointsPerLevel = 150;

  static const List<String> _levelTitles = [
    'Người mới',
    'Người giữ nhịp',
    'Người kiên trì',
    'Chiến binh sức khỏe',
    'Bậc thầy cân bằng',
    'Huyền thoại',
  ];

  static String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

  static DateTime _day(DateTime d, [int offset = 0]) =>
      DateTime(d.year, d.month, d.day + offset);

  /// Chỉ số do người dùng ghi (không tính BMI tự tính và số bước từ cảm biến).
  static bool _isRecorded(HealthMetric m) =>
      !m.type.isDerived && m.type != HealthMetricType.steps;

  static HealthProgress compute(
    List<HealthMetric> metrics, {
    required int todaySteps,
    required int stepGoal,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final today = _day(at);
    final recorded = [for (final m in metrics) if (_isRecorded(m)) m];

    final recordedDays = {for (final m in recorded) _key(m.recordedAt)};

    // Chuỗi ngày liên tiếp có ghi chỉ số, tính lùi từ hôm nay (hoặc hôm qua).
    var streak = 0;
    var cursor = recordedDays.contains(_key(today)) ? today : _day(today, -1);
    while (recordedDays.contains(_key(cursor))) {
      streak++;
      cursor = _day(cursor, -1);
    }

    final weekStart = _day(today, -(at.weekday - 1));
    final week = [
      for (final m in metrics)
        if (!m.recordedAt.isBefore(weekStart) && !m.recordedAt.isAfter(at)) m,
    ];

    final stepsMonth = StepsSummary.lastDays(
      metrics,
      todaySteps: todaySteps,
      now: at,
      days: 30,
    );

    // --- Huy hiệu --------------------------------------------------------
    final last7 = [
      for (final m in recorded)
        if (m.recordedAt.isAfter(_day(today, -6)) && !m.recordedAt.isAfter(at)) m,
    ];
    final typesLast7 = {for (final m in last7) m.type};

    final bpLast14 = [
      for (final m in recorded)
        if (m.type == HealthMetricType.bloodPressure &&
            m.recordedAt.isAfter(_day(today, -13)))
          m,
    ];
    final bpNormal = bpLast14
        .where((m) => HealthAssessor.assess(m).level == HealthLevel.normal)
        .length;

    final sleep7 = [
      for (final m in last7)
        if (m.type == HealthMetricType.sleep) m.value,
    ];
    final sleepAvg =
        sleep7.isEmpty ? 0.0 : sleep7.reduce((a, b) => a + b) / sleep7.length;
    final sleepGood = sleep7.length >= 5 && sleepAvg >= 7 && sleepAvg <= 9;

    final maxSteps = stepsMonth.fold<int>(0, (a, b) => a > b ? a : b);
    final stepStreak = StepsSummary.streak(stepsMonth, stepGoal);
    final usedCamera = metrics.any(
      (m) => m.type == HealthMetricType.heartRate && m.note.contains('PPG'),
    );

    double ratio(num value, num target) =>
        (value / target).clamp(0.0, 1.0).toDouble();

    final badges = <HealthBadge>[
      HealthBadge(
        id: 'first',
        emoji: '🌱',
        title: 'Khởi đầu',
        description: 'Ghi chỉ số sức khỏe đầu tiên.',
        progress: recorded.isEmpty ? 0 : 1,
        progressText: recorded.isEmpty ? '0/1' : '1/1',
      ),
      HealthBadge(
        id: 'streak7',
        emoji: '🔥',
        title: 'Bền bỉ 7 ngày',
        description: 'Ghi chỉ số 7 ngày liên tiếp.',
        progress: ratio(streak, 7),
        progressText: '${streak > 7 ? 7 : streak}/7 ngày',
      ),
      HealthBadge(
        id: 'streak30',
        emoji: '🏅',
        title: 'Kiên trì 30 ngày',
        description: 'Ghi chỉ số 30 ngày liên tiếp.',
        progress: ratio(streak, 30),
        progressText: '${streak > 30 ? 30 : streak}/30 ngày',
      ),
      HealthBadge(
        id: 'allround',
        emoji: '🧩',
        title: 'Toàn diện',
        description: 'Ghi ít nhất 4 loại chỉ số khác nhau trong 7 ngày.',
        progress: ratio(typesLast7.length, 4),
        progressText: '${typesLast7.length > 4 ? 4 : typesLast7.length}/4 loại',
      ),
      HealthBadge(
        id: 'bp5',
        emoji: '💓',
        title: 'Huyết áp ổn định',
        description: '5 lần đo huyết áp bình thường trong 14 ngày.',
        progress: ratio(bpNormal, 5),
        progressText: '${bpNormal > 5 ? 5 : bpNormal}/5 lần',
      ),
      HealthBadge(
        id: 'sleep',
        emoji: '😴',
        title: 'Ngủ ngon',
        description: 'Ngủ trung bình 7–9 giờ, ghi đủ 5 đêm trong 7 ngày.',
        progress: sleepGood ? 1 : ratio(sleep7.length, 5) * 0.9,
        progressText: '${sleep7.length > 5 ? 5 : sleep7.length}/5 đêm',
      ),
      HealthBadge(
        id: 'steps10k',
        emoji: '👟',
        title: 'Vạn bước',
        description: 'Đi từ 10.000 bước trong một ngày.',
        progress: ratio(maxSteps, 10000),
        progressText: '${maxSteps > 10000 ? 10000 : maxSteps}/10.000',
      ),
      HealthBadge(
        id: 'stepstreak',
        emoji: '🚶',
        title: 'Chuỗi vận động',
        description: 'Đạt mục tiêu bước chân 7 ngày liên tiếp.',
        progress: ratio(stepStreak, 7),
        progressText: '${stepStreak > 7 ? 7 : stepStreak}/7 ngày',
      ),
      HealthBadge(
        id: 'camera',
        emoji: '📷',
        title: 'Nhịp tim bằng camera',
        description: 'Đo nhịp tim bằng camera ít nhất một lần.',
        progress: usedCamera ? 1 : 0,
        progressText: usedCamera ? '1/1' : '0/1',
      ),
    ];

    // --- Thử thách tuần --------------------------------------------------
    int daysWith(bool Function(HealthMetric) test) =>
        {for (final m in week) if (test(m)) _key(m.recordedAt)}.length;

    final stepsWeek = StepsSummary.lastDays(
      metrics,
      todaySteps: todaySteps,
      now: at,
      days: at.weekday,
    );

    final pool = <HealthChallenge>[
      HealthChallenge(
        id: 'steps',
        emoji: '👟',
        title: 'Đạt mục tiêu bước chân',
        unit: 'ngày',
        current: stepsWeek.where((s) => s >= stepGoal).length,
        target: 4,
      ),
      HealthChallenge(
        id: 'bp',
        emoji: '💓',
        title: 'Đo huyết áp',
        unit: 'ngày',
        current: daysWith((m) => m.type == HealthMetricType.bloodPressure),
        target: 3,
      ),
      HealthChallenge(
        id: 'sleep',
        emoji: '😴',
        title: 'Ngủ từ 7 giờ trở lên',
        unit: 'đêm',
        current: daysWith(
          (m) => m.type == HealthMetricType.sleep && m.value >= 7,
        ),
        target: 4,
      ),
      HealthChallenge(
        id: 'hr',
        emoji: '❤️',
        title: 'Đo nhịp tim',
        unit: 'lần',
        current: week.where((m) => m.type == HealthMetricType.heartRate).length,
        target: 3,
      ),
      HealthChallenge(
        id: 'log',
        emoji: '📝',
        title: 'Ghi chỉ số',
        unit: 'ngày',
        current: daysWith(_isRecorded),
        target: 5,
      ),
    ];

    // Mỗi tuần xoay 3 thử thách trong 5 để luôn có cái mới.
    // Tính bằng UTC để giờ mùa hè không làm lệch số ngày; 01/01/2024 là thứ Hai.
    final weekIndex = DateTime.utc(weekStart.year, weekStart.month, weekStart.day)
            .difference(DateTime.utc(2024, 1, 1))
            .inDays ~/
        7;
    final challenges = [
      for (var k = 0; k < 3; k++) pool[(weekIndex + k) % pool.length],
    ];

    final unlocked = badges.where((b) => b.unlocked).length;
    final completed = challenges.where((c) => c.done).length;
    final points = unlocked * pointsPerBadge + completed * pointsPerChallenge;
    final level = 1 + points ~/ pointsPerLevel;
    final titleIndex = level - 1 < _levelTitles.length ? level - 1 : _levelTitles.length - 1;

    return HealthProgress(
      badges: badges,
      challenges: challenges,
      points: points,
      level: level,
      levelTitle: _levelTitles[titleIndex],
      pointsToNext: pointsPerLevel - points % pointsPerLevel,
      streakDays: streak,
      daysLeftInWeek: 8 - at.weekday,
    );
  }
}
