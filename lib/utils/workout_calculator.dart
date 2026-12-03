import '../models/workout.dart';
import 'achievements.dart';

/// Số liệu tổng hợp một ngày tập luyện dùng cho biểu đồ & báo cáo.
class DayWorkoutStat {
  final DateTime date;
  final int sessions;
  final int minutes;
  final int calories;

  const DayWorkoutStat({
    required this.date,
    required this.sessions,
    required this.minutes,
    required this.calories,
  });

  bool get isActive => sessions > 0;
}

/// Thống kê theo nhóm cơ / danh mục bài tập.
class MuscleGroupStat {
  final String category;
  final int sessions;
  final int minutes;
  final int calories;
  final double ratio;

  const MuscleGroupStat({
    required this.category,
    required this.sessions,
    required this.minutes,
    required this.calories,
    required this.ratio,
  });
}

/// Nhận xét / gợi ý huấn luyện tự động dựa trên lịch sử tập luyện.
enum WorkoutInsightTone { positive, info, warning }

class WorkoutInsight {
  final String title;
  final String message;
  final WorkoutInsightTone tone;

  const WorkoutInsight({
    required this.title,
    required this.message,
    this.tone = WorkoutInsightTone.info,
  });
}

/// Thông tin chuỗi ngày tập liên tiếp (Streak) & tiến độ tuần hiện tại.
class WorkoutStreakInfo {
  final int currentStreak;
  final int bestStreak;
  final int totalActiveDays;
  final int thisWeekActiveDays;
  final int weeklyDaysGoal;
  final DateTime weekStart;

  /// Danh sách 7 ngày của tuần hiện tại kèm cờ đã tập hay chưa.
  final List<({DateTime date, bool workedOut, int minutes, int calories})>
      weekDays;

  const WorkoutStreakInfo({
    required this.currentStreak,
    required this.bestStreak,
    required this.totalActiveDays,
    required this.thisWeekActiveDays,
    required this.weeklyDaysGoal,
    required this.weekStart,
    required this.weekDays,
  });

  double get weeklyGoalProgress =>
      weeklyDaysGoal <= 0 ? 0.0 : (thisWeekActiveDays / weeklyDaysGoal).clamp(0.0, 1.0);

  bool get weeklyGoalReached => thisWeekActiveDays >= weeklyDaysGoal;

  static WorkoutStreakInfo empty({
    int weeklyDaysGoal = 4,
    int firstDayOfWeek = DateTime.monday,
    DateTime? now,
  }) {
    final today = _dateOnly(now ?? DateTime.now());
    final start = WorkoutCalculator.startOfWeek(today, firstDayOfWeek);
    return WorkoutStreakInfo(
      currentStreak: 0,
      bestStreak: 0,
      totalActiveDays: 0,
      thisWeekActiveDays: 0,
      weeklyDaysGoal: weeklyDaysGoal,
      weekStart: start,
      weekDays: [
        for (var i = 0; i < 7; i++)
          (
            date: DateTime(start.year, start.month, start.day + i),
            workedOut: false,
            minutes: 0,
            calories: 0,
          ),
      ],
    );
  }
}

/// Tổng hợp phân tích tập luyện trong một khoảng ngày.
class WorkoutPeriodSummary {
  final DateTime from;
  final DateTime to;
  final int totalSessions;
  final int totalMinutes;
  final int totalCalories;
  final int activeDays;
  final List<DayWorkoutStat> dailySeries;
  final List<MuscleGroupStat> muscleBreakdown;
  final List<WorkoutInsight> insights;

  const WorkoutPeriodSummary({
    required this.from,
    required this.to,
    required this.totalSessions,
    required this.totalMinutes,
    required this.totalCalories,
    required this.activeDays,
    required this.dailySeries,
    required this.muscleBreakdown,
    required this.insights,
  });

  double get avgMinutesPerSession =>
      totalSessions == 0 ? 0 : totalMinutes / totalSessions;

  double get avgCaloriesPerSession =>
      totalSessions == 0 ? 0 : totalCalories / totalSessions;
}

/// Bộ huy hiệu thành tích của module Tập luyện.
class WorkoutAchievements {
  final int totalSessions;
  final int totalCalories;
  final int totalMinutes;
  final int bestStreak;
  final int customPlanCount;
  final List<AchievementBadge> badges;

  const WorkoutAchievements({
    required this.totalSessions,
    required this.totalCalories,
    required this.totalMinutes,
    required this.bestStreak,
    required this.customPlanCount,
    required this.badges,
  });

  static const empty = WorkoutAchievements(
    totalSessions: 0,
    totalCalories: 0,
    totalMinutes: 0,
    bestStreak: 0,
    customPlanCount: 0,
    badges: [],
  );

  int get unlockedCount => badges.where((b) => b.unlocked).length;
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Bộ hàm thuần tính toán năng lượng (ACSM MET), chuỗi ngày tập (Streak),
/// phân bổ nhóm cơ, lời khuyên huấn luyện và huy hiệu thành tích.
class WorkoutCalculator {
  const WorkoutCalculator._();

  /// Tính năng lượng đốt cháy (kcal) theo công thức chuẩn ACSM:
  /// `kcal = MET * 3.5 * weightKg / 200 * (durationSeconds / 60)`.
  static int estimateCalories({
    required double met,
    required double weightKg,
    required int durationSeconds,
  }) {
    if (durationSeconds <= 0) return 0;
    final effectiveWeight = weightKg > 0 ? weightKg : 60.0;
    final effectiveMet = met > 0 ? met : 4.0;
    final minutes = durationSeconds / 60.0;
    final kcal = effectiveMet * 3.5 * effectiveWeight / 200.0 * minutes;
    return kcal.round().clamp(1, 10000);
  }

  /// Công thức tính Calo khoa học cho Calisthenics & Street-Lifting:
  /// - Tách pha phát lực (`workSec`, tính trên tổng khối lượng hệ `bodyWeightKg + addedWeightKg`)
  ///   và pha nghỉ hồi phục (`restSec`, `MET_rest = 2.2` trên `bodyWeightKg`).
  /// - Hiệu chỉnh hệ số tải ngoài (`loadFactor = 1 + 0.35 * (added / body)`) vào `workMet`.
  /// - Cộng hiệu ứng tiêu hao oxy sau tập kỵ khí (**EPOC** +6% đến +10%).
  static int estimateCalisthenicsCalories({
    required double baseMet,
    required double bodyWeightKg,
    required int durationSeconds,
    double addedWeightKg = 0.0,
    int? activeWorkSeconds,
    double defaultWorkRatio = 0.55,
    bool isSkillOrExplosive = false,
  }) {
    if (durationSeconds <= 0) return 0;
    final effectiveBody = bodyWeightKg > 0 ? bodyWeightKg : 65.0;
    final safeAdded = addedWeightKg.clamp(0.0, 200.0);
    final systemMass = effectiveBody + safeAdded;
    final effectiveBaseMet = baseMet > 0 ? baseMet : 5.0;
    final loadFactor = 1.0 + 0.35 * (safeAdded / effectiveBody);
    final workMet = (effectiveBaseMet * loadFactor).clamp(2.5, 13.5);

    final workSec =
        (activeWorkSeconds ?? (durationSeconds * defaultWorkRatio).round())
            .clamp(1, durationSeconds);
    final restSec = (durationSeconds - workSec).clamp(0, durationSeconds);

    final workKcal = workMet * 3.5 * systemMass / 200.0 * (workSec / 60.0);
    final restKcal = 2.2 * 3.5 * effectiveBody / 200.0 * (restSec / 60.0);

    final double epoc;
    if (isSkillOrExplosive || workMet >= 7.5 || safeAdded >= 5.0) {
      epoc = 1.10;
    } else if (workMet >= 6.0) {
      epoc = 1.06;
    } else {
      epoc = 1.0;
    }

    return ((workKcal + restKcal) * epoc).round().clamp(1, 10000);
  }

  /// Tóm tắt ngắn gọn giải thích cơ chế tính calo khoa học để hiển thị cho người dùng.
  static String calorieScienceSummary({
    required double bodyWeightKg,
    double addedWeightKg = 0.0,
    required double met,
  }) {
    final w = (bodyWeightKg > 0 ? bodyWeightKg : 65.0).round();
    final added = addedWeightKg > 0
        ? ' + Tạ ${addedWeightKg % 1 == 0 ? addedWeightKg.round() : addedWeightKg.toStringAsFixed(1)}kg'
        : '';
    return 'Chuẩn ACSM + EPOC · Cơ thể ${w}kg$added · MET ${met.toStringAsFixed(1)}';
  }

  /// Ngày bắt đầu tuần chứa [day], hỗ trợ Thứ Hai (`DateTime.monday`) hoặc
  /// Chủ Nhật (`DateTime.sunday`).
  static DateTime startOfWeek(DateTime day, int firstDayOfWeek) {
    final clean = _dateOnly(day);
    if (firstDayOfWeek == DateTime.sunday) {
      final offset = clean.weekday % 7; // CN (7) -> 0, T2 (1) -> 1...
      return DateTime(clean.year, clean.month, clean.day - offset);
    }
    final offset = clean.weekday - 1; // T2 (1) -> 0, CN (7) -> 6
    return DateTime(clean.year, clean.month, clean.day - offset);
  }

  /// Nhãn ngắn của các thứ trong tuần theo `firstDayOfWeek`.
  static List<String> weekdayShortLabels(int firstDayOfWeek) {
    if (firstDayOfWeek == DateTime.sunday) {
      return const ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];
    }
    return const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  }

  /// Chuẩn hóa chuỗi tiếng Việt về không dấu chữ thường để tìm kiếm nhanh
  /// (ví dụ gõ `"gap bung"` tìm được `"Gập bụng cơ bản"`).
  static String normalizeVietnamese(String input) {
    var s = input.toLowerCase().trim();
    const groups = <String, String>{
      'a': 'àáạảãâầấậẩẫăằắặẳẵ',
      'e': 'èéẹẻẽêềếệểễ',
      'i': 'ìíịỉĩ',
      'o': 'òóọỏõôồốộổỗơờớợởỡ',
      'u': 'ùúụủũưừứựửữ',
      'y': 'ỳýỵỷỹ',
      'd': 'đ',
    };
    groups.forEach((ascii, chars) {
      for (var i = 0; i < chars.length; i++) {
        s = s.replaceAll(chars[i], ascii);
      }
    });
    return s.replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Tính chuỗi ngày tập liên tiếp hiện tại, kỷ lục cá nhân và điểm danh tuần.
  static WorkoutStreakInfo computeStreak(
    Iterable<WorkoutLog> logs, {
    int weeklyDaysGoal = 4,
    int firstDayOfWeek = DateTime.monday,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = _dateOnly(ref);
    final perDayMinutes = <DateTime, int>{};
    final perDayCalories = <DateTime, int>{};

    for (final log in logs) {
      if (log.completedAt.isAfter(ref.add(const Duration(days: 1)))) continue;
      final d = _dateOnly(log.completedAt);
      perDayMinutes[d] = (perDayMinutes[d] ?? 0) + log.minutes;
      perDayCalories[d] = (perDayCalories[d] ?? 0) + log.caloriesBurned;
    }

    final activeDates = perDayMinutes.keys.toList()..sort();

    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final d in activeDates) {
      if (prev != null &&
          d == DateTime(prev.year, prev.month, prev.day + 1)) {
        run += 1;
      } else {
        run = 1;
      }
      if (run > best) best = run;
      prev = d;
    }

    var current = 0;
    var cursor = perDayMinutes.containsKey(today)
        ? today
        : DateTime(today.year, today.month, today.day - 1);
    while (perDayMinutes.containsKey(cursor)) {
      current += 1;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    if (current > best) best = current;

    final weekStart = startOfWeek(today, firstDayOfWeek);
    var weekActive = 0;
    final weekDays =
        <({DateTime date, bool workedOut, int minutes, int calories})>[];
    for (var i = 0; i < 7; i++) {
      final d = DateTime(weekStart.year, weekStart.month, weekStart.day + i);
      final worked = perDayMinutes.containsKey(d);
      if (worked) weekActive++;
      weekDays.add((
        date: d,
        workedOut: worked,
        minutes: perDayMinutes[d] ?? 0,
        calories: perDayCalories[d] ?? 0,
      ));
    }

    return WorkoutStreakInfo(
      currentStreak: current,
      bestStreak: best,
      totalActiveDays: activeDates.length,
      thisWeekActiveDays: weekActive,
      weeklyDaysGoal: weeklyDaysGoal,
      weekStart: weekStart,
      weekDays: weekDays,
    );
  }

  /// Phân tích nhật ký tập luyện trong khoảng `[from, to]` (tính cả 2 đầu ngày).
  static WorkoutPeriodSummary summarizePeriod(
    Iterable<WorkoutLog> logs, {
    required DateTime from,
    required DateTime to,
    int weeklyDaysGoal = 4,
  }) {
    final startDay = _dateOnly(from);
    final endDay = _dateOnly(to);
    final endExclusive =
        DateTime(endDay.year, endDay.month, endDay.day + 1);

    final filtered = [
      for (final log in logs)
        if (!log.completedAt.isBefore(startDay) &&
            log.completedAt.isBefore(endExclusive))
          log,
    ];

    final dayMap = <DateTime, ({int sessions, int minutes, int calories})>{};
    final catMap = <String, ({int sessions, int minutes, int calories})>{};

    var totalMinutes = 0;
    var totalCalories = 0;

    for (final log in filtered) {
      final d = _dateOnly(log.completedAt);
      final curDay = dayMap[d] ?? (sessions: 0, minutes: 0, calories: 0);
      dayMap[d] = (
        sessions: curDay.sessions + 1,
        minutes: curDay.minutes + log.minutes,
        calories: curDay.calories + log.caloriesBurned,
      );

      final cat = _normalizeCategoryLabel(log.category, log.workoutName);
      final curCat = catMap[cat] ?? (sessions: 0, minutes: 0, calories: 0);
      catMap[cat] = (
        sessions: curCat.sessions + 1,
        minutes: curCat.minutes + log.minutes,
        calories: curCat.calories + log.caloriesBurned,
      );

      totalMinutes += log.minutes;
      totalCalories += log.caloriesBurned;
    }

    final dailySeries = <DayWorkoutStat>[];
    for (var d = startDay;
        !d.isAfter(endDay);
        d = DateTime(d.year, d.month, d.day + 1)) {
      final item = dayMap[d];
      dailySeries.add(
        DayWorkoutStat(
          date: d,
          sessions: item?.sessions ?? 0,
          minutes: item?.minutes ?? 0,
          calories: item?.calories ?? 0,
        ),
      );
    }

    final totalSessions = filtered.length;
    final muscleBreakdown = [
      for (final e in catMap.entries)
        MuscleGroupStat(
          category: e.key,
          sessions: e.value.sessions,
          minutes: e.value.minutes,
          calories: e.value.calories,
          ratio: totalMinutes > 0
              ? (e.value.minutes / totalMinutes).clamp(0.0, 1.0)
              : (totalSessions > 0
                  ? (e.value.sessions / totalSessions).clamp(0.0, 1.0)
                  : 0.0),
        ),
    ]..sort((a, b) => b.minutes.compareTo(a.minutes));

    final insights = _buildInsights(
      filtered: filtered,
      muscleBreakdown: muscleBreakdown,
      activeDays: dayMap.length,
      totalDays: dailySeries.length,
      totalMinutes: totalMinutes,
      weeklyDaysGoal: weeklyDaysGoal,
    );

    return WorkoutPeriodSummary(
      from: startDay,
      to: endDay,
      totalSessions: totalSessions,
      totalMinutes: totalMinutes,
      totalCalories: totalCalories,
      activeDays: dayMap.length,
      dailySeries: dailySeries,
      muscleBreakdown: muscleBreakdown,
      insights: insights,
    );
  }

  static String _normalizeCategoryLabel(String category, String workoutName) {
    final trimmed = category.trim();
    if (trimmed.isNotEmpty && trimmed != 'Khác' && trimmed != 'TÙY CHỈNH') {
      if (trimmed.toUpperCase() == 'TÙY CHỈNH') return 'Tùy chỉnh';
      return trimmed;
    }
    final lower = normalizeVietnamese(workoutName);
    if (lower.contains('bung') || lower.contains('plank')) return 'Bụng';
    if (lower.contains('nguc') || lower.contains('chong day')) return 'Ngực';
    if (lower.contains('chan') || lower.contains('squat')) return 'Chân';
    if (lower.contains('mong')) return 'Mông';
    if (lower.contains('vai') || lower.contains('lung')) return 'Vai & Lưng';
    if (lower.contains('cang tay')) return 'Cẳng tay';
    if (lower.contains('tay')) return 'Cánh tay';
    if (lower.contains('yoga') || lower.contains('gian co')) return 'Thư giãn';
    if (lower.contains('cardio') ||
        lower.contains('chay') ||
        lower.contains('di bo')) {
      return 'Tim mạch';
    }
    return trimmed == 'TÙY CHỈNH' ? 'Tùy chỉnh' : 'Toàn thân';
  }

  static List<WorkoutInsight> _buildInsights({
    required List<WorkoutLog> filtered,
    required List<MuscleGroupStat> muscleBreakdown,
    required int activeDays,
    required int totalDays,
    required int totalMinutes,
    required int weeklyDaysGoal,
  }) {
    if (filtered.isEmpty) {
      return const [
        WorkoutInsight(
          title: 'Bắt đầu hành trình vận động',
          message:
              'Chỉ cần 15 phút tập nhẹ hôm nay cũng giúp kích hoạt trao đổi chất và cải thiện giấc ngủ.',
          tone: WorkoutInsightTone.info,
        ),
      ];
    }

    final out = <WorkoutInsight>[];

    // 1. Đánh giá tần suất tập luyện (khuyến nghị WHO >= 150 phút/tuần).
    final expectedDays =
        ((totalDays / 7.0) * weeklyDaysGoal).round().clamp(1, totalDays);
    if (activeDays >= expectedDays) {
      out.add(
        WorkoutInsight(
          title: 'Duy trì kỷ luật rất tốt!',
          message:
              'Bạn đã tập $activeDays ngày ($totalMinutes phút) trong kỳ này — đạt mục tiêu đề ra.',
          tone: WorkoutInsightTone.positive,
        ),
      );
    } else {
      out.add(
        WorkoutInsight(
          title: 'Tăng thêm nhịp vận động',
          message:
              'Bạn đã tập $activeDays/$expectedDays ngày mục tiêu. Hãy xen kẽ thêm các buổi 15 phút để giữ chuỗi thói quen.',
          tone: WorkoutInsightTone.info,
        ),
      );
    }

    // 2. Cân bằng nhóm cơ.
    if (muscleBreakdown.length >= 2 && muscleBreakdown.first.ratio >= 0.65) {
      final top = muscleBreakdown.first;
      out.add(
        WorkoutInsight(
          title: 'Cân bằng nhóm cơ',
          message:
              'Nhóm "${top.category}" đang chiếm ${(top.ratio * 100).round()}% thời lượng. Hãy kết hợp thêm Chân, Vai & Lưng hoặc Cardio để cơ thể phát triển đồng đều.',
          tone: WorkoutInsightTone.warning,
        ),
      );
    } else if (muscleBreakdown.length == 1 && filtered.length >= 3) {
      out.add(
        WorkoutInsight(
          title: 'Đa dạng hóa bài tập',
          message:
              'Tất cả buổi tập gần đây đều tập trung vào "${muscleBreakdown.first.category}". Xen kẽ nhóm cơ khác giúp cơ bắp có 48h phục hồi tối ưu.',
          tone: WorkoutInsightTone.warning,
        ),
      );
    }

    // 3. Cảm nhận độ khó từ người dùng.
    final hardCount =
        filtered.where((l) => l.feedback == WorkoutFeedback.hard).length;
    final easyCount =
        filtered.where((l) => l.feedback == WorkoutFeedback.easy).length;
    if (hardCount >= 2 && hardCount >= filtered.length / 2) {
      out.add(
        const WorkoutInsight(
          title: 'Chú ý phục hồi cơ bắp',
          message:
              'Nhiều buổi tập gần đây được bạn đánh giá "Quá khó". Hãy tăng thời gian nghỉ lên 45 giây hoặc xen 1 buổi Giãn cơ / Yoga.',
          tone: WorkoutInsightTone.warning,
        ),
      );
    } else if (easyCount >= 2 && easyCount >= filtered.length / 2) {
      out.add(
        const WorkoutInsight(
          title: 'Sẵn sàng nâng cấp độ!',
          message:
              'Cơ thể bạn đã thích nghi tốt ("Quá dễ"). Hãy thử chuyển sang mức Trung bình / Nâng cao để bứt phá thể lực.',
          tone: WorkoutInsightTone.positive,
        ),
      );
    }

    return out;
  }

  /// Tính danh sách huy hiệu thành tích từ toàn bộ nhật ký và chương trình tự tạo.
  static WorkoutAchievements computeAchievements({
    required Iterable<WorkoutLog> allLogs,
    required int customPlanCount,
    DateTime? now,
  }) {
    final list = allLogs.toList();
    final totalSessions = list.length;
    final totalCalories =
        list.fold<int>(0, (sum, l) => sum + l.caloriesBurned);
    final totalMinutes = list.fold<int>(0, (sum, l) => sum + l.minutes);
    final streak = computeStreak(list, now: now);

    AchievementBadge badge({
      required String id,
      required String emoji,
      required String title,
      required String desc,
      required num current,
      required num target,
    }) {
      return AchievementBadge(
        id: id,
        emoji: emoji,
        title: title,
        description: desc,
        unlocked: current >= target,
        progress: (current / target).clamp(0.0, 1.0).toDouble(),
      );
    }

    return WorkoutAchievements(
      totalSessions: totalSessions,
      totalCalories: totalCalories,
      totalMinutes: totalMinutes,
      bestStreak: streak.bestStreak,
      customPlanCount: customPlanCount,
      badges: [
        badge(
          id: 'wk-first',
          emoji: '👟',
          title: 'Bước khởi đầu',
          desc: 'Hoàn thành buổi tập đầu tiên',
          current: totalSessions,
          target: 1,
        ),
        badge(
          id: 'wk-streak-3',
          emoji: '🔥',
          title: 'Giữ lửa 3 ngày',
          desc: 'Tập luyện 3 ngày liên tiếp',
          current: streak.bestStreak,
          target: 3,
        ),
        badge(
          id: 'wk-streak-7',
          emoji: '🌟',
          title: 'Chiến binh tuần lễ',
          desc: 'Tập luyện 7 ngày liên tiếp',
          current: streak.bestStreak,
          target: 7,
        ),
        badge(
          id: 'wk-sessions-10',
          emoji: '💪',
          title: 'Bền bỉ 10 buổi',
          desc: 'Hoàn thành tổng cộng 10 buổi tập',
          current: totalSessions,
          target: 10,
        ),
        badge(
          id: 'wk-kcal-1000',
          emoji: '⚡',
          title: 'Đốt 1.000 kcal',
          desc: 'Tích lũy đốt cháy 1.000 kcal',
          current: totalCalories,
          target: 1000,
        ),
        badge(
          id: 'wk-kcal-5000',
          emoji: '🏆',
          title: 'Lò năng lượng',
          desc: 'Tích lũy đốt cháy 5.000 kcal',
          current: totalCalories,
          target: 5000,
        ),
        badge(
          id: 'wk-mins-300',
          emoji: '⏱️',
          title: '300 phút rèn luyện',
          desc: 'Tích lũy 300 phút vận động',
          current: totalMinutes,
          target: 300,
        ),
        badge(
          id: 'wk-custom-1',
          emoji: '🛠️',
          title: 'HLV của chính mình',
          desc: 'Tạo ít nhất 1 chương trình tập tùy chỉnh',
          current: customPlanCount,
          target: 1,
        ),
      ],
    );
  }
}
