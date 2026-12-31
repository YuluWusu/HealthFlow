import 'dart:convert';
import 'dart:math' as math;

import 'workout.dart';

/// 4 trụ cột thực lực Calisthenics theo phương pháp định vị cấp độ Leverage.
enum LeveragePillar {
  push('push', 'Đẩy (Push)', 'Đẩy'),
  pull('pull', 'Kéo (Pull)', 'Kéo'),
  core('core', 'Lõi & Nén (Core)', 'Lõi'),
  legs('legs', 'Chân đơn & Gân kheo (Legs)', 'Chân');

  const LeveragePillar(this.id, this.labelVi, this.shortLabelVi);

  final String id;
  final String labelVi;
  final String shortLabelVi;
}

/// Mẫu chuyển động sinh cơ học chính của một động tác Calisthenics.
enum MovementPattern {
  horizontalPush('horizontal_push', 'Đẩy ngang', LeveragePillar.push, false),
  verticalPush('vertical_push', 'Đẩy dọc', LeveragePillar.push, false),
  horizontalPull('horizontal_pull', 'Kéo ngang', LeveragePillar.pull, true),
  verticalPull('vertical_pull', 'Kéo dọc', LeveragePillar.pull, false),
  coreCompression('core_compression', 'Lõi & Nén hông', LeveragePillar.core, true),
  lowerBody('lower_body', 'Chân & Gân kheo', LeveragePillar.legs, false),
  ringsAndMixed('rings_mixed', 'Vòng treo & Tay thẳng', LeveragePillar.push, true);

  const MovementPattern(
    this.id,
    this.labelVi,
    this.pillar,
    this.isLeverLengthSensitive,
  );

  final String id;
  final String labelVi;
  final LeveragePillar pillar;
  final bool isLeverLengthSensitive;
}

/// Hệ thống phân hạng độ khó Calisthenics 15 bậc (`A` → `H+`) lấy cảm hứng từ Leverage.
/// Full Planche được chuẩn hóa làm mốc tham chiếu `LDI = 100` (Hạng `F`).
enum LeverageGrade {
  a('A', 'Nhập môn', 12, 0xFF10B981),
  aPlus('A+', 'Nhập môn+', 17, 0xFF059669),
  b('B', 'Nền tảng', 23, 0xFF14B8A6),
  bPlus('B+', 'Nền tảng+', 31, 0xFF0D9488),
  c('C', 'Trung cấp', 40, 0xFF0EA5E9),
  cPlus('C+', 'Trung cấp+', 50, 0xFF0284C7),
  d('D', 'Khá giỏi', 61, 0xFF6366F1),
  dPlus('D+', 'Khá giỏi+', 73, 0xFF4F46E5),
  e('E', 'Thành thạo', 84, 0xFFF59E0B),
  ePlus('E+', 'Thành thạo+', 92, 0xFFD97706),
  f('F', 'Chuyên sâu', 100, 0xFFEA580C),
  fPlus('F+', 'Chuyên sâu+', 118, 0xFFDC2626),
  g('G', 'Đỉnh cao', 142, 0xFFB91C1C),
  h('H', 'Siêu đẳng', 175, 0xFF9333EA),
  hPlus('H+', 'Huyền thoại', 215, 0xFF7E22CE);

  const LeverageGrade(
    this.label,
    this.tierTitleVi,
    this.baseLdi,
    this.colorValue,
  );

  final String label;
  final String tierTitleVi;
  final int baseLdi;
  final int colorValue;

  static LeverageGrade fromLdi(int ldi) {
    LeverageGrade best = LeverageGrade.a;
    var bestDiff = (ldi - best.baseLdi).abs();
    for (final g in LeverageGrade.values) {
      final diff = (ldi - g.baseLdi).abs();
      if (diff <= bestDiff) {
        best = g;
        bestDiff = diff;
      }
    }
    return best;
  }

  static LeverageGrade? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final clean = raw.trim().toUpperCase();
    for (final g in LeverageGrade.values) {
      if (g.label == clean || g.name.toUpperCase() == clean) return g;
    }
    return null;
  }
}

/// Trạng thái sẵn sàng của người dùng đối với một động tác / cấp độ kỹ năng.
enum ProgressionReadiness {
  mastered('Đã trong tầm', 0xFF16865B),
  nextMilestone('Mục tiêu kế tiếp', 0xFFF59E0B),
  needsFoundation('Cần nền tảng trước', 0xFFE46F75);

  const ProgressionReadiness(this.labelVi, this.colorValue);

  final String labelVi;
  final int colorValue;
}

/// Kết quả hiệu chỉnh chỉ số độ khó đòn bẩy (LDI) theo nhân trắc học cá nhân.
class PersonalLeverageAssessment {
  const PersonalLeverageAssessment({
    required this.baseLdi,
    required this.effectiveLdi,
    required this.baseGrade,
    required this.effectiveGrade,
    required this.torqueDeltaPercent,
    required this.bodyScalingNoteVi,
  });

  final int baseLdi;
  final int effectiveLdi;
  final LeverageGrade baseGrade;
  final LeverageGrade effectiveGrade;
  final int torqueDeltaPercent;
  final String bodyScalingNoteVi;

  String get formattedDelta =>
      torqueDeltaPercent >= 0 ? '+$torqueDeltaPercent%' : '$torqueDeltaPercent%';
}

/// Bộ tính toán sinh cơ học đòn bẩy Calisthenics (chiều cao, cân nặng & tạ đeo thêm).
class LeverageBiomechanics {
  LeverageBiomechanics._();

  static const double referenceHeightCm = 172.0;
  static const double referenceWeightKg = 68.0;

  static PersonalLeverageAssessment computePersonalLdi({
    required int baseLdi,
    required MovementPattern pattern,
    required bool isStraightArmOrHorizontalLever,
    double? heightCm,
    double? weightKg,
    double addedWeightKg = 0.0,
  }) {
    final safeBase = baseLdi.clamp(6, 260);
    final h = (heightCm != null && heightCm > 120 && heightCm < 230)
        ? heightCm
        : referenceHeightCm;
    final w = (weightKg != null && weightKg > 30 && weightKg < 200)
        ? weightKg
        : referenceWeightKg;
    final totalW = (w + addedWeightKg.clamp(0.0, 120.0));

    final isLeverHeavy =
        isStraightArmOrHorizontalLever || pattern.isLeverLengthSensitive;

    final double rawFactor;
    if (isLeverHeavy) {
      rawFactor = math.pow(h / referenceHeightCm, 1.65).toDouble() *
          math.pow(totalW / referenceWeightKg, 0.45).toDouble();
    } else {
      rawFactor = math.pow(totalW / referenceWeightKg, 0.70).toDouble() *
          math.pow(h / referenceHeightCm, 0.25).toDouble();
    }

    final clampedFactor = rawFactor.clamp(0.78, 1.48);
    final effectiveLdi = (safeBase * clampedFactor).round().clamp(6, 280);
    final torqueDelta = ((clampedFactor - 1.0) * 100).round();

    final hasProfile = heightCm != null && weightKg != null;
    final String note;
    if (!hasProfile) {
      note =
          'Đang dùng chuẩn tham chiếu ${referenceHeightCm.round()} cm · ${referenceWeightKg.round()} kg. Cập nhật chiều cao & cân nặng để tính mô-men lực chính xác.';
    } else if (isLeverHeavy) {
      if (torqueDelta >= 5) {
        note =
            'Đòn bẩy ngang nhạy với chiều cao ${h.round()} cm (${w.round()} kg) · mô-men lực vai/lõi tăng $torqueDelta% so với chuẩn.';
      } else if (torqueDelta <= -5) {
        note =
            'Cánh tay đòn gọn (${h.round()} cm · ${w.round()} kg) giúp giảm khoảng ${torqueDelta.abs()}% mô-men lực ở tư thế giữ ngang.';
      } else {
        note =
            'Tỷ lệ cơ thể (${h.round()} cm · ${w.round()} kg) gần mốc tham chiếu chuẩn cho đòn bẩy tay thẳng.';
      }
    } else {
      if (torqueDelta >= 5) {
        final extraTxt = addedWeightKg > 0
            ? ' + ${addedWeightKg.round()} kg tạ'
            : '';
        note =
            'Tải trọng đẩy/kéo (${w.round()} kg$extraTxt) tăng lực cản khoảng $torqueDelta% so với mốc 68 kg.';
      } else if (torqueDelta <= -5) {
        note =
            'Trọng lượng cơ thể (${w.round()} kg) nhẹ hơn mốc 68 kg, giảm tải tương đối khoảng ${torqueDelta.abs()}%.';
      } else {
        note =
            'Tải trọng cơ thể (${w.round()} kg) cân bằng gần mốc chuẩn của bài tập.';
      }
    }

    return PersonalLeverageAssessment(
      baseLdi: safeBase,
      effectiveLdi: effectiveLdi,
      baseGrade: LeverageGrade.fromLdi(safeBase),
      effectiveGrade: LeverageGrade.fromLdi(effectiveLdi),
      torqueDeltaPercent: torqueDelta,
      bodyScalingNoteVi: note,
    );
  }

  /// So sánh cấp độ bài tập với trình độ hiện tại của người dùng trên cùng trụ cột.
  static ProgressionReadiness evaluateReadiness({
    required LeverageGrade exerciseGrade,
    required LeverageGrade userPillarGrade,
  }) {
    final gap = exerciseGrade.index - userPillarGrade.index;
    if (gap <= 0) return ProgressionReadiness.mastered;
    if (gap <= 2) return ProgressionReadiness.nextMilestone;
    return ProgressionReadiness.needsFoundation;
  }

  /// Tóm tắt nhanh ảnh hưởng nhân trắc học tổng quát trên hồ sơ người dùng.
  static String profileScalingSummary({
    double? heightCm,
    double? weightKg,
  }) {
    if (heightCm == null || weightKg == null) {
      return 'Đang dùng mốc chuẩn 172 cm · 68 kg — cập nhật hồ sơ để cá nhân hóa chỉ số đòn bẩy.';
    }
    final h = heightCm.round();
    final w = weightKg.round();
    final leverDelta =
        ((math.pow(heightCm / referenceHeightCm, 1.65) - 1.0) * 100).round();
    final loadDelta =
        ((math.pow(weightKg / referenceWeightKg, 0.70) - 1.0) * 100).round();
    final leverText = leverDelta >= 4
        ? 'đòn bẩy ngang nặng hơn ~$leverDelta%'
        : leverDelta <= -4
            ? 'đòn bẩy ngang lợi hơn ~${leverDelta.abs()}%'
            : 'đòn bẩy ngang cân bằng';
    final loadText = loadDelta >= 4
        ? 'tải đẩy/kéo nặng hơn ~$loadDelta%'
        : loadDelta <= -4
            ? 'tải đẩy/kéo nhẹ hơn ~${loadDelta.abs()}%'
            : 'tải đẩy/kéo chuẩn';
    return '$h cm · $w kg — $leverText, $loadText so với mốc chuẩn.';
  }
}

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
  final LeverageGrade? grade;
  final int? baseLdi;
  final List<String> prerequisiteExerciseIds;
  final String biomechanicsNote;
  final String jointPrepNote;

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
    this.grade,
    this.baseLdi,
    this.prerequisiteExerciseIds = const [],
    this.biomechanicsNote = '',
    this.jointPrepNote = '',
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
  final Map<String, String> pillarGrades;
  final DateTime? levelTestedAt;

  const CalisthenicsRecords({
    this.maxReps = const {},
    this.maxHoldSeconds = const {},
    this.unlockedSteps = const {},
    this.stepCompletedDays = const {},
    this.pillarGrades = const {},
    this.levelTestedAt,
  });

  /// Cấp độ đã lưu từ bài kiểm tra thực lực; trả `null` nếu người dùng chưa làm test.
  LeverageGrade? testedGradeFor(LeveragePillar pillar) =>
      LeverageGrade.tryParse(pillarGrades[pillar.id]);

  bool get hasCompletedLevelTest =>
      LeveragePillar.values.any((p) => testedGradeFor(p) != null);

  /// Cấp độ hiệu lực của 1 trụ cột: ưu tiên kết quả Level Test; nếu chưa test thì
  /// suy luận thông minh từ kỷ lục PR & các bậc kỹ năng đã mở khóa.
  LeverageGrade effectiveGradeFor(LeveragePillar pillar) {
    final tested = testedGradeFor(pillar);
    if (tested != null) return tested;

    switch (pillar) {
      case LeveragePillar.push:
        final pushup = maxReps['pushup'] ?? 0;
        final dip = maxReps['dip'] ?? 0;
        final planche = maxHoldSeconds['planche'] ?? 0;
        final hs = maxHoldSeconds['handstand'] ?? 0;
        if (planche >= 10 || unlockedSteps.contains('planche_6_full')) {
          return LeverageGrade.f;
        }
        if (planche >= 6 || unlockedSteps.contains('planche_4_straddle')) {
          return LeverageGrade.e;
        }
        if (hs >= 30 || dip >= 25 || unlockedSteps.contains('planche_2_advtuck')) {
          return LeverageGrade.cPlus;
        }
        if (dip >= 15 || pushup >= 35 || unlockedSteps.contains('planche_1_tuck')) {
          return LeverageGrade.c;
        }
        if (dip >= 8 || pushup >= 20) return LeverageGrade.b;
        if (pushup >= 10) return LeverageGrade.aPlus;
        return LeverageGrade.a;

      case LeveragePillar.pull:
        final pullup = maxReps['pullup'] ?? 0;
        final mu = maxReps['muscleup'] ?? 0;
        final fl = maxHoldSeconds['front_lever'] ?? 0;
        if (fl >= 10 || unlockedSteps.contains('fl_5_full')) {
          return LeverageGrade.e;
        }
        if (fl >= 5 || unlockedSteps.contains('fl_3_straddle')) {
          return LeverageGrade.d;
        }
        if (mu >= 5 || unlockedSteps.contains('mu_3_strict')) {
          return LeverageGrade.cPlus;
        }
        if (mu >= 1 || pullup >= 14) return LeverageGrade.c;
        if (pullup >= 8) return LeverageGrade.b;
        if (pullup >= 3) return LeverageGrade.aPlus;
        return LeverageGrade.a;

      case LeveragePillar.core:
        final lsit = maxHoldSeconds['lsit'] ?? 0;
        if (lsit >= 25 || unlockedSteps.contains('manna_5_vsit')) {
          return LeverageGrade.d;
        }
        if (lsit >= 15 || unlockedSteps.contains('dflag_4_full')) {
          return LeverageGrade.c;
        }
        if (lsit >= 8 || unlockedSteps.contains('dflag_2_tuck')) {
          return LeverageGrade.b;
        }
        if (lsit >= 4) return LeverageGrade.aPlus;
        return LeverageGrade.a;

      case LeveragePillar.legs:
        if (unlockedSteps.contains('legs_6_dragon')) {
          return LeverageGrade.dPlus;
        }
        if (unlockedSteps.contains('legs_5_nordic')) {
          return LeverageGrade.d;
        }
        if (unlockedSteps.contains('legs_4_shrimp')) {
          return LeverageGrade.c;
        }
        if (unlockedSteps.contains('legs_3_pistol')) {
          return LeverageGrade.b;
        }
        if (unlockedSteps.contains('legs_2_assisted')) {
          return LeverageGrade.aPlus;
        }
        return LeverageGrade.a;
    }
  }

  /// Cấp độ tổng thể trung bình từ 4 trụ cột Đẩy · Kéo · Lõi · Chân.
  LeverageGrade get overallLeverageGrade {
    final indices = [
      for (final p in LeveragePillar.values) effectiveGradeFor(p).index,
    ];
    final avg = (indices.reduce((a, b) => a + b) / indices.length).round();
    return LeverageGrade.values[avg.clamp(0, LeverageGrade.values.length - 1)];
  }

  CalisthenicsRecords withLevelTestGrades(
    Map<LeveragePillar, LeverageGrade> grades, {
    DateTime? testedAt,
  }) {
    final next = Map<String, String>.from(pillarGrades);
    for (final entry in grades.entries) {
      next[entry.key.id] = entry.value.label;
    }
    return CalisthenicsRecords(
      maxReps: maxReps,
      maxHoldSeconds: maxHoldSeconds,
      unlockedSteps: unlockedSteps,
      stepCompletedDays: stepCompletedDays,
      pillarGrades: next,
      levelTestedAt: testedAt ?? DateTime.now(),
    );
  }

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
      pillarGrades: pillarGrades,
      levelTestedAt: levelTestedAt,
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
      pillarGrades: pillarGrades,
      levelTestedAt: levelTestedAt,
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
        pillarGrades: pillarGrades,
        levelTestedAt: levelTestedAt,
      );
    } else {
      final next = Map<String, int>.from(maxReps);
      next[key] = safe;
      return CalisthenicsRecords(
        maxReps: next,
        maxHoldSeconds: maxHoldSeconds,
        unlockedSteps: unlockedSteps,
        stepCompletedDays: stepCompletedDays,
        pillarGrades: pillarGrades,
        levelTestedAt: levelTestedAt,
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
      if (pillarGrades.isNotEmpty) 'pillar_grades': pillarGrades,
      if (levelTestedAt != null)
        'level_tested_at': levelTestedAt!.toIso8601String(),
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
      final gradesRaw = decoded['pillar_grades'];
      final testedAtRaw = decoded['level_tested_at']?.toString();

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

      final parsedGrades = <String, String>{};
      if (gradesRaw is Map) {
        for (final entry in gradesRaw.entries) {
          final parsed = LeverageGrade.tryParse(entry.value?.toString());
          if (parsed != null) {
            parsedGrades[entry.key.toString()] = parsed.label;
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
        pillarGrades: parsedGrades,
        levelTestedAt:
            testedAtRaw != null ? DateTime.tryParse(testedAtRaw) : null,
      );
    } catch (_) {
      return const CalisthenicsRecords();
    }
  }
}
