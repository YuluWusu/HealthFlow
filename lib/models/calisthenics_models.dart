import 'dart:convert';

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
  });
}

/// Một cây kỹ năng (Skill Progression Tree) kinh điển của Calisthenics.
class CalisthenicsSkillTree {
  final String id;
  final String name;
  final String vietnameseTitle;
  final String focusTag;
  final String imageAsset;
  final int accentColorValue;
  final String summary;
  final String prKey;
  final List<SkillProgressionStep> steps;

  const CalisthenicsSkillTree({
    required this.id,
    required this.name,
    required this.vietnameseTitle,
    required this.focusTag,
    required this.imageAsset,
    required this.accentColorValue,
    required this.summary,
    required this.prKey,
    required this.steps,
  });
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

/// Hồ sơ thành tích Calisthenics cá nhân (PRs & các bước Skill đã mở khóa),
/// lưu bền vững trong SQLite `workout_kv` và đồng bộ tự động qua `WorkoutStore`.
class CalisthenicsRecords {
  final Map<String, int> maxReps;
  final Map<String, int> maxHoldSeconds;
  final Set<String> unlockedSteps;

  const CalisthenicsRecords({
    this.maxReps = const {},
    this.maxHoldSeconds = const {},
    this.unlockedSteps = const {},
  });

  int valueOf(String key, {required bool isHold}) =>
      isHold ? (maxHoldSeconds[key] ?? 0) : (maxReps[key] ?? 0);

  bool isUnlocked(String stepId) => unlockedSteps.contains(stepId);

  int unlockedCountForTree(CalisthenicsSkillTree tree) =>
      tree.steps.where((s) => unlockedSteps.contains(s.id)).length;

  CalisthenicsRecords toggleStep(String stepId) {
    final next = Set<String>.from(unlockedSteps);
    if (!next.remove(stepId)) {
      next.add(stepId);
    }
    return CalisthenicsRecords(
      maxReps: maxReps,
      maxHoldSeconds: maxHoldSeconds,
      unlockedSteps: next,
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
      );
    } else {
      final next = Map<String, int>.from(maxReps);
      next[key] = safe;
      return CalisthenicsRecords(
        maxReps: next,
        maxHoldSeconds: maxHoldSeconds,
        unlockedSteps: unlockedSteps,
      );
    }
  }

  /// Tính điểm thực lực Street Workout & xếp hạng vận động viên.
  StreetWorkoutRank computeRank({int completedSessions = 0}) {
    var xp = unlockedSteps.length * 40 + completedSessions * 10;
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
      );
    } catch (_) {
      return const CalisthenicsRecords();
    }
  }
}
