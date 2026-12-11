import 'dart:convert';

import 'workout.dart';

/// 5 chế độ bấm giờ tập luyện phổ biến.
enum CalisthenicsMode {
  emom(
    'emom',
    'EMOM',
    'Mỗi phút 1 hiệp',
    'Đầu mỗi phút làm đủ số lần đặt ra, thời gian còn dư trong phút dùng để nghỉ.',
  ),
  tabata(
    'tabata',
    'Tabata',
    '20s tập · 10s nghỉ',
    'Xen kẽ tập nhanh và nghỉ ngắn theo số hiệp bạn chọn.',
  ),
  amrap(
    'amrap',
    'AMRAP',
    'Đếm số vòng',
    'Hoàn thành nhiều vòng nhất có thể trong khung giờ cố định.',
  ),
  staticHold(
    'hold',
    'Giữ tĩnh',
    'Đếm giây giữ thế',
    'Phù hợp cho Plank, L-Sit, Trồng chuối, Planche, Front Lever.',
  ),
  pyramid(
    'pyramid',
    'Tháp Reps',
    'Tăng dần 1 → N → 1',
    'Tăng số lần từ 1 lên đỉnh tháp rồi giảm dần về 1.',
  );

  const CalisthenicsMode(
    this.id,
    this.shortTitle,
    this.subtitle,
    this.guide,
  );

  final String id;
  final String shortTitle;
  final String subtitle;
  final String guide;
}

/// Giáo án chi tiết của một ngày tập (Ngày 1..14) bên trong một cấp độ kỹ năng.
class SkillDayPlan {
  final int dayNumber;
  final String title;
  final String focusLabel;
  final List<ConfiguredExercise> exercises;
  final int estimatedMinutes;
  final double averageMet;

  const SkillDayPlan({
    required this.dayNumber,
    required this.title,
    required this.focusLabel,
    required this.exercises,
    required this.estimatedMinutes,
    required this.averageMet,
  });

  List<Map<String, dynamic>> toExerciseMaps() =>
      [for (final e in exercises) e.toExerciseMap()];
}

/// Một bậc tiến triển (Progression Step) trong cây kỹ năng Calisthenics.
class SkillProgressionStep {
  final String id;
  final int level;
  final String name;
  final String englishName;
  final String targetStandard;
  final int targetValue;
  final bool isHold;
  final double met;
  final String exerciseId;
  final List<String> formCues;
  final String commonMistake;
  final int requiredDays;
  final bool isMasterUpgrade;
  final List<ConfiguredExercise> dailyCoreDrills;

  const SkillProgressionStep({
    required this.id,
    required this.level,
    required this.name,
    required this.englishName,
    required this.targetStandard,
    required this.targetValue,
    required this.isHold,
    this.met = 7.0,
    required this.exerciseId,
    required this.formCues,
    required this.commonMistake,
    this.requiredDays = 14,
    this.isMasterUpgrade = false,
    this.dailyCoreDrills = const [],
  });

  /// Sinh lịch tập cụ thể cho từng ngày `dayNumber` (1..[requiredDays]):
  /// - Tuần 1 (Ngày 1–7): Làm quen form chuẩn, giữ tĩnh & bổ trợ nền tảng.
  /// - Tuần 2 (Ngày 8–13): Tăng thời lượng giữ/reps ~15–20% để sẵn sàng lên cấp.
  /// - Ngày 3, 7, 10: Lồng bài siết lõi & ổn định bả vai giảm quá tải gân khớp.
  /// - Ngày cuối (14): Buổi kiểm tra (Test Day) đủ chuẩn để Up Level!
  SkillDayPlan buildDayPlan(int dayNumber) {
    final safeDay = dayNumber.clamp(1, requiredDays);
    final baseDrills = dailyCoreDrills.isNotEmpty
        ? dailyCoreDrills
        : [
            ConfiguredExercise(
              exerciseId: exerciseId,
              name: name,
              reps: isHold
                  ? '00:${targetValue.clamp(5, 90).toString().padLeft(2, '0')}'
                  : 'x${targetValue.clamp(3, 30)}',
              imageAsset: resolveMovementImage(exerciseId),
              muscleGroup: 'Kỹ năng',
              met: met,
            ),
          ];

    final isDeloadOrControl = safeDay == 3 || safeDay == 7 || safeDay == 10;
    final isTestDay = safeDay == requiredDays;
    final isWeekTwo = safeDay >= 8 && !isTestDay;

    final String focus;
    if (isTestDay) {
      focus = 'Kiểm tra form chuẩn & Chốt lên cấp';
    } else if (isDeloadOrControl) {
      focus = 'Kiểm soát bả vai, gân khớp & giữ chắc trục';
    } else if (isWeekTwo) {
      focus = 'Tuần 2 · Tăng tải giữ tĩnh & phát lực';
    } else {
      focus = 'Tuần 1 · Xây nền tảng kỹ thuật chuẩn';
    }

    String scaleReps(String raw, double multiplier) {
      if (raw.contains(':')) {
        final parts = raw.split(':');
        final m = int.tryParse(parts[0]) ?? 0;
        final s = int.tryParse(parts.length > 1 ? parts[1] : '20') ?? 20;
        final total = ((m * 60 + s) * multiplier).round().clamp(4, 180);
        return '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
      }
      final match = RegExp(r'x(\d+)').firstMatch(raw);
      if (match != null) {
        final cur = int.tryParse(match.group(1)!) ?? 8;
        final next = (cur * multiplier).round().clamp(2, 60);
        return raw.replaceFirst(RegExp(r'x\d+'), 'x$next');
      }
      return raw;
    }

    final multiplier = isTestDay
        ? 1.15
        : isDeloadOrControl
            ? 0.85
            : isWeekTwo
                ? 1.15
                : 1.0;

    final drills = <ConfiguredExercise>[
      for (final d in baseDrills)
        d.copyWith(reps: scaleReps(d.reps, multiplier)),
    ];

    if (isDeloadOrControl) {
      drills.add(
        ConfiguredExercise(
          exerciseId: 'hollow_body_hold',
          name: 'Giữ bụng thuyền kiểm soát trục (Hollow Hold)',
          reps: '00:35',
          imageAsset: resolveMovementImage('hollow_body_hold'),
          muscleGroup: 'Bụng',
          met: 5.5,
        ),
      );
    }

    final activeSec = drills.fold<int>(0, (s, e) => s + e.estimatedSeconds);
    final restSec = drills.length > 1 ? (drills.length - 1) * 55 : 0;
    final mins = ((activeSec + restSec + 60) / 60.0).ceil().clamp(6, 45);
    final avgMet = drills.fold<double>(0.0, (s, e) => s + e.met) / drills.length;

    return SkillDayPlan(
      dayNumber: safeDay,
      title: 'Ngày $safeDay/$requiredDays · $name',
      focusLabel: focus,
      exercises: drills,
      estimatedMinutes: mins,
      averageMet: avgMet,
    );
  }
}

/// Một cây kỹ năng (Skill Progression Tree) kinh điển của Calisthenics.
class CalisthenicsSkillTree {
  final String id;
  final String name;
  final String vietnameseTitle;
  final String focusTag;
  final String imageAsset;
  final String bannerAsset;
  final int accentColorValue;
  final String summary;
  final String prKey;
  final bool isDynamic;
  final List<SkillProgressionStep> steps;

  const CalisthenicsSkillTree({
    required this.id,
    required this.name,
    required this.vietnameseTitle,
    required this.focusTag,
    required this.imageAsset,
    this.bannerAsset = 'assets/images/exercise/bg_skill_mastery.png',
    required this.accentColorValue,
    required this.summary,
    required this.prKey,
    this.isDynamic = false,
    required this.steps,
  });

  List<SkillProgressionStep> get coreSteps =>
      [for (final s in steps) if (!s.isMasterUpgrade) s];

  List<SkillProgressionStep> get masterUpgrades =>
      [for (final s in steps) if (s.isMasterUpgrade) s];
}

/// Giáo án Calisthenics dựng sẵn (dạng Basic Sức bền hoặc Bổ trợ Kỹ năng).
class CalisthenicsPresetWorkout {
  final String id;
  final String title;
  final String subtitle;
  final String category;
  final bool isSupplementary;
  final String? targetSkillName;
  final WorkoutIntensity intensity;
  final int restSeconds;
  final List<ConfiguredExercise> exercises;

  const CalisthenicsPresetWorkout({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    this.isSupplementary = false,
    this.targetSkillName,
    required this.intensity,
    this.restSeconds = 45,
    required this.exercises,
  });

  int get estimatedMinutes {
    if (exercises.isEmpty) return 10;
    final activeSec =
        exercises.fold<int>(0, (sum, e) => sum + e.estimatedSeconds);
    final restTotal =
        exercises.length > 1 ? (exercises.length - 1) * restSeconds : 0;
    return ((activeSec + restTotal + 45) / 60.0).ceil().clamp(5, 120);
  }

  double get averageMet {
    if (exercises.isEmpty) return intensity.met;
    return exercises.fold<double>(0.0, (s, e) => s + e.met) / exercises.length;
  }

  Workout toWorkout({double? weightKg, double addedWeightKg = 0.0}) {
    final plan = CustomWorkoutPlan(
      id: id,
      userId: 'preset',
      name: title,
      description: subtitle,
      category: category,
      intensity: intensity,
      restSeconds: restSeconds,
      exercises: [
        for (final ex in exercises)
          ex.copyWith(addedWeightKg: addedWeightKg),
      ],
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    );
    return Workout(
      id: id,
      name: addedWeightKg > 0
          ? '$title (+${addedWeightKg % 1 == 0 ? addedWeightKg.round() : addedWeightKg.toStringAsFixed(1)}kg)'
          : title,
      durationMinutes: plan.estimatedMinutes,
      caloriesBurned: plan.estimateCalories(weightKg: weightKg),
      intensity: intensity,
      category: category,
      met: averageMet,
      exerciseCount: exercises.length,
      description: subtitle,
      imageAsset: exercises.isNotEmpty
          ? exercises.first.imageAsset
          : kUnifiedWorkoutImage,
      addedWeightKg: addedWeightKg,
    );
  }

  List<Map<String, dynamic>> toExerciseMaps({double addedWeightKg = 0.0}) => [
        for (final ex in exercises)
          ex.copyWith(addedWeightKg: addedWeightKg).toExerciseMap(),
      ];
}

/// Định nghĩa một hạng mục Kỷ lục cá nhân (PR) trong Street Workout.
class PrDefinition {
  final String key;
  final String title;
  final String subtitle;
  final bool isHold;
  final int eliteTarget;

  const PrDefinition({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.isHold,
    required this.eliteTarget,
  });

  String formatValue(int v) => isHold ? '${v}s' : '$v reps';
}

/// Cấp bậc (Rank) Street Workout tính từ kỹ năng đã mở khóa + PR + lịch sử tập.
class StreetWorkoutRank {
  final int level;
  final String title;
  final String englishBadge;
  final int currentXp;
  final int nextLevelXp;

  const StreetWorkoutRank({
    required this.level,
    required this.title,
    required this.englishBadge,
    required this.currentXp,
    required this.nextLevelXp,
  });

  double get progress {
    if (nextLevelXp <= 0) return 1.0;
    return (currentXp / nextLevelXp).clamp(0.0, 1.0);
  }
}

/// Hồ sơ thành tích Calisthenics cá nhân (PRs, các bước Skill đã mở khóa &
/// tiến độ tập từng ngày 14 ngày/level), lưu bền vững trong SQLite `workout_kv`.
class CalisthenicsRecords {
  final Map<String, int> maxReps;
  final Map<String, int> maxHoldSeconds;
  final Set<String> unlockedSteps;
  final Map<String, Set<int>> stepCompletedDays;

  const CalisthenicsRecords({
    this.maxReps = const {},
    this.maxHoldSeconds = const {},
    this.unlockedSteps = const {},
    this.stepCompletedDays = const {},
  });

  int valueOf(String key, {required bool isHold}) =>
      isHold ? (maxHoldSeconds[key] ?? 0) : (maxReps[key] ?? 0);

  bool isUnlocked(String stepId) => unlockedSteps.contains(stepId);

  Set<int> completedDaysForStep(String stepId) =>
      stepCompletedDays[stepId] ?? const <int>{};

  int completedDayCount(String stepId) => completedDaysForStep(stepId).length;

  int nextPendingDay(SkillProgressionStep step) {
    final done = completedDaysForStep(step.id);
    for (var d = 1; d <= step.requiredDays; d++) {
      if (!done.contains(d)) return d;
    }
    return step.requiredDays;
  }

  /// Kiểm tra bậc kỹ năng đã mở khóa quyền tập theo chuỗi tiến cấp hay chưa:
  /// - Bậc đầu tiên luôn mở sẵn.
  /// - Bậc kế tiếp trong `coreSteps` mở khi đã vượt qua bậc liền trước.
  /// - Các biến thể nâng cấp (`isMasterUpgrade`) mở khi đã đạt Full Form ở cuối `coreSteps`.
  bool isStepPlayable(
    CalisthenicsSkillTree tree,
    SkillProgressionStep step,
  ) {
    if (isUnlocked(step.id)) return true;
    final core = tree.coreSteps;
    if (core.isEmpty) return true;
    if (!step.isMasterUpgrade) {
      final idx = core.indexWhere((s) => s.id == step.id);
      if (idx <= 0) return true;
      return isUnlocked(core[idx - 1].id);
    }
    return isUnlocked(core.last.id);
  }

  int unlockedCountForTree(CalisthenicsSkillTree tree) =>
      tree.steps.where((s) => unlockedSteps.contains(s.id)).length;

  /// Bậc hiện tại người dùng đang luyện tập trong cây kỹ năng.
  SkillProgressionStep currentFocusStep(CalisthenicsSkillTree tree) {
    final core = tree.coreSteps;
    for (final step in core) {
      if (!isUnlocked(step.id)) return step;
    }
    return core.isNotEmpty ? core.last : tree.steps.first;
  }

  CalisthenicsRecords toggleStep(String stepId) {
    final next = Set<String>.from(unlockedSteps);
    if (!next.remove(stepId)) {
      next.add(stepId);
    }
    return CalisthenicsRecords(
      maxReps: maxReps,
      maxHoldSeconds: maxHoldSeconds,
      unlockedSteps: next,
      stepCompletedDays: stepCompletedDays,
    );
  }

  /// Đánh dấu hoàn thành `dayNumber` trong lộ trình `requiredDays` (14 ngày) của `step`.
  /// Khi đạt đủ số ngày (`>= step.requiredDays`), tự động mở khóa `step.id` (Up Level).
  CalisthenicsRecords markStepDayCompleted(
    SkillProgressionStep step,
    int dayNumber,
  ) {
    final safeDay = dayNumber.clamp(1, step.requiredDays);
    final nextDaysMap = <String, Set<int>>{
      for (final e in stepCompletedDays.entries)
        e.key: Set<int>.from(e.value),
    };
    final daySet = nextDaysMap.putIfAbsent(step.id, () => <int>{});
    daySet.add(safeDay);

    final nextUnlocked = Set<String>.from(unlockedSteps);
    if (daySet.length >= step.requiredDays) {
      nextUnlocked.add(step.id);
    }

    return CalisthenicsRecords(
      maxReps: maxReps,
      maxHoldSeconds: maxHoldSeconds,
      unlockedSteps: nextUnlocked,
      stepCompletedDays: nextDaysMap,
    );
  }

  CalisthenicsRecords withRecord({
    required String key,
    required int value,
    required bool isHold,
  }) {
    final safe = value.clamp(0, 10000);
    if (isHold) {
      final next = Map<String, int>.from(maxHoldSeconds);
      next[key] = safe;
      return CalisthenicsRecords(
        maxReps: maxReps,
        maxHoldSeconds: next,
        unlockedSteps: unlockedSteps,
        stepCompletedDays: stepCompletedDays,
      );
    } else {
      final next = Map<String, int>.from(maxReps);
      next[key] = safe;
      return CalisthenicsRecords(
        maxReps: next,
        maxHoldSeconds: maxHoldSeconds,
        unlockedSteps: unlockedSteps,
        stepCompletedDays: stepCompletedDays,
      );
    }
  }

  /// Tính điểm thực lực Street Workout & xếp hạng vận động viên.
  StreetWorkoutRank computeRank({int completedSessions = 0}) {
    final totalDaysLogged = stepCompletedDays.values.fold<int>(
      0,
      (sum, set) => sum + set.length,
    );
    var xp = unlockedSteps.length * 40 +
        totalDaysLogged * 5 +
        completedSessions * 10;
    for (final v in maxReps.values) {
      if (v > 0) xp += (v * 2).clamp(5, 120);
    }
    for (final v in maxHoldSeconds.values) {
      if (v > 0) xp += (v * 2).clamp(5, 120);
    }

    if (xp >= 900) {
      return StreetWorkoutRank(
        level: 5,
        title: 'Thành thạo nâng cao',
        englishBadge: 'Cấp 5',
        currentXp: xp,
        nextLevelXp: xp,
      );
    }
    if (xp >= 550) {
      return StreetWorkoutRank(
        level: 4,
        title: 'Vững kỹ thuật',
        englishBadge: 'Cấp 4',
        currentXp: xp,
        nextLevelXp: 900,
      );
    }
    if (xp >= 280) {
      return StreetWorkoutRank(
        level: 3,
        title: 'Nền tảng tốt',
        englishBadge: 'Cấp 3',
        currentXp: xp,
        nextLevelXp: 550,
      );
    }
    if (xp >= 100) {
      return StreetWorkoutRank(
        level: 2,
        title: 'Đang tiến bộ',
        englishBadge: 'Cấp 2',
        currentXp: xp,
        nextLevelXp: 280,
      );
    }
    return StreetWorkoutRank(
      level: 1,
      title: 'Khởi đầu',
      englishBadge: 'Cấp 1',
      currentXp: xp,
      nextLevelXp: 100,
    );
  }

  String encode() {
    return jsonEncode({
      'max_reps': maxReps,
      'max_holds': maxHoldSeconds,
      'unlocked_steps': unlockedSteps.toList(),
      'step_days': {
        for (final e in stepCompletedDays.entries)
          e.key: (e.value.toList()..sort()),
      },
    });
  }

  factory CalisthenicsRecords.decode(String? raw) {
    if (raw == null || raw.isEmpty) return const CalisthenicsRecords();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const CalisthenicsRecords();
      final repsRaw = decoded['max_reps'];
      final holdsRaw = decoded['max_holds'];
      final stepsRaw = decoded['unlocked_steps'];
      final daysRaw = decoded['step_days'];

      final parsedDays = <String, Set<int>>{};
      if (daysRaw is Map) {
        for (final entry in daysRaw.entries) {
          if (entry.value is List) {
            parsedDays[entry.key.toString()] = {
              for (final d in entry.value as List)
                if (d is num) d.toInt(),
            };
          }
        }
      }

      return CalisthenicsRecords(
        maxReps: repsRaw is Map
            ? {
                for (final e in repsRaw.entries)
                  e.key.toString(): (e.value as num?)?.toInt() ?? 0,
              }
            : const {},
        maxHoldSeconds: holdsRaw is Map
            ? {
                for (final e in holdsRaw.entries)
                  e.key.toString(): (e.value as num?)?.toInt() ?? 0,
              }
            : const {},
        unlockedSteps: stepsRaw is List
            ? {for (final item in stepsRaw) item.toString()}
            : const {},
        stepCompletedDays: parsedDays,
      );
    } catch (_) {
      return const CalisthenicsRecords();
    }
  }
}
