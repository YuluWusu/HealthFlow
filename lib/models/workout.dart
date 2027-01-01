import 'dart:convert';

import '../utils/workout_calculator.dart';

/// Ảnh mặc định dự phòng khi một bài tập tùy chỉnh không khớp tên trong kho ảnh.
const String kUnifiedWorkoutImage =
    'assets/images/exercise/workout_unified.png';

/// Ánh xạ mã động tác / kỹ năng sang file ảnh thực tế trong `assets/images/exercise/`.
String resolveMovementImage(String slug) {
  final normalized = slug.trim().toLowerCase();
  if (normalized.isEmpty) return kUnifiedWorkoutImage;

  const available = <String>{
    'abs_crunch',
    'archer_pullup',
    'archer_pushup',
    'arm_circles',
    'arm_curls',
    'assisted_pistol_squat',
    'australian_pullup',
    'bird_dog',
    'bulgarian_split_squat',
    'burpees',
    'calf_raises',
    'chin_up',
    'clamshell',
    'commando_pullup',
    'decline_pushup',
    'diamond_pushup',
    'donkey_kicks',
    'dragon_flag',
    'explosive_chest_pullup',
    'explosive_clap_pushup',
    'freestanding_handstand',
    'frog_stand',
    'front_lever_pullup',
    'front_raises',
    'full_back_lever',
    'full_front_lever',
    'full_planche',
    'glute_bridge',
    'good_morning',
    'handstand_pushup',
    'hanging_leg_raise',
    'heel_touches',
    'high_knees',
    'hollow_body_hold',
    'human_flag_hold',
    'inchworm',
    'incline_pushups',
    'iron_cross_hold',
    'jump_squats',
    'knee_pushups',
    'korean_dip',
    'lateral_raises',
    'leg_raises',
    'lsit_hold',
    'maltese_hold',
    'mountain_climbers',
    'opposite_arm_leg_raise',
    'parallel_bar_dip',
    'pike_pushups',
    'pistol_squat',
    'planche_lean_hold',
    'plank',
    'plank_jacks',
    'pseudo_planche_pushup',
    'pushups',
    'reverse_flys',
    'russian_twist',
    'shoulder_taps',
    'shrimp_squat',
    'single_leg_glute_bridge',
    'skaters',
    'skill_front_lever',
    'skill_handstand',
    'skill_lsit',
    'skill_muscle_up',
    'skill_planche',
    'skin_the_cat',
    'squat',
    'standing_chest_squeeze',
    'straight_bar_dip',
    'straight_punches',
    'strict_pullup',
    'sumo_squat',
    'superman',
    'triceps_dips',
    'triceps_extensions',
    'tuck_back_lever',
    'tuck_front_lever_row',
    'tuck_planche',
    'tuck_planche_pushup',
    'up_down_plank',
    'victorian_hold',
    'wall_handstand_hold',
    'wall_pushups',
    'wall_pushups_chest',
    'wall_sit',
    'wide_pullup',
    'windshield_wiper',
    'wrist_curls',
    'wrist_extensions',
    'y_raises',
  };

  const aliases = <String, String>{
    'arm_scissors': 'arm_circles',
    'wide_pushups': 'pushups',
    'lunges': 'bulgarian_split_squat',
    'jumping_jacks': 'high_knees',
    'fire_hydrants': 'donkey_kicks',
    'childs_pose': 'bird_dog',
    'cobra_stretch': 'superman',
    'shadow_boxing': 'straight_punches',
    'plank_shoulder_taps': 'shoulder_taps',
    'bar_muscle_up': 'skill_muscle_up',
    'tuck_front_lever': 'skill_front_lever',
    'front_lever_raise': 'full_front_lever',
    'front_lever_touch': 'front_lever_pullup',
    'sat_hold': 'front_lever_pullup',
    'one_arm_planche_hold': 'full_planche',
    'planche_airplane_hold': 'maltese_hold',
    'tap_swing': 'hanging_leg_raise',
    'swing_180': 'explosive_chest_pullup',
    'swing_360': 'skill_muscle_up',
    'cali_ollie': 'straight_bar_dip',
    'baby_giant': 'skin_the_cat',
    'giant_circle': 'freestanding_handstand',
    'geinger_flip': 'skin_the_cat',
    'tornado_360': 'skill_muscle_up',
    // Mã cây kỹ năng (Skill Trees)
    'planche': 'skill_planche',
    'front_lever': 'skill_front_lever',
    'back_lever': 'full_back_lever',
    'handstand': 'skill_handstand',
    'muscle_up': 'skill_muscle_up',
    'lsit': 'skill_lsit',
    'human_flag': 'human_flag_hold',
    'rings_elite': 'iron_cross_hold',
    'swing_360_tree': 'skill_muscle_up',
    'ollie_bar_hop': 'straight_bar_dip',
    'baby_giant_tree': 'skin_the_cat',
    'geinger_flip_tree': 'explosive_chest_pullup',
    'hspu_90deg': 'handstand_pushup',
    'one_arm_pullup_tree': 'archer_pullup',
    'compression_manna': 'lsit_hold',
    'dragon_flag_core': 'dragon_flag',
    'unilateral_legs': 'pistol_squat',
    // Bài tập mở rộng chuỗi Leverage (Joint Prep, Push/Pull, Core/Compression, Legs)
    'wrist_mobility_flow': 'wrist_extensions',
    'scapular_pushup': 'planche_lean_hold',
    'dead_hang': 'hanging_leg_raise',
    'active_scapular_hang': 'hanging_leg_raise',
    'german_hang': 'skin_the_cat',
    'active_pike_stretch': 'inchworm',
    'thoracic_bridge_prep': 'superman',
    'bench_dip': 'triceps_dips',
    'deep_dip': 'parallel_bar_dip',
    'ring_support_hold': 'parallel_bar_dip',
    'rto_support_hold': 'iron_cross_hold',
    'ring_pushup': 'pushups',
    'ring_dip': 'parallel_bar_dip',
    'tuck_planche_hold': 'tuck_planche',
    'adv_tuck_planche_hold': 'tuck_planche',
    'one_leg_planche_hold': 'tuck_planche_pushup',
    'straddle_planche': 'full_planche',
    'half_lay_planche': 'full_planche',
    'elevated_pike_pushup': 'pike_pushups',
    'crow_pose_hold': 'frog_stand',
    'wall_hspu_negative': 'wall_handstand_hold',
    'wall_hspu': 'handstand_pushup',
    'freestanding_hspu': 'handstand_pushup',
    'deficit_hspu': 'handstand_pushup',
    'ninety_degree_hold': 'tuck_planche_pushup',
    'ninety_degree_pushup': 'handstand_pushup',
    'doorframe_row': 'australian_pullup',
    'elevated_inverted_row': 'australian_pullup',
    'archer_row': 'archer_pullup',
    'negative_pullup': 'strict_pullup',
    'chest_to_bar_pullup': 'explosive_chest_pullup',
    'lsit_pullup': 'strict_pullup',
    'typewriter_pullup': 'archer_pullup',
    'assisted_oap': 'archer_pullup',
    'one_arm_pullup': 'commando_pullup',
    'adv_tuck_front_lever': 'skill_front_lever',
    'one_leg_front_lever': 'skill_front_lever',
    'straddle_front_lever': 'full_front_lever',
    'half_lay_front_lever': 'full_front_lever',
    'adv_tuck_back_lever': 'tuck_back_lever',
    'straddle_back_lever': 'full_back_lever',
    'hefesto_prep': 'korean_dip',
    'dead_bug': 'opposite_arm_leg_raise',
    'seated_pike_compression': 'leg_raises',
    'tuck_lsit': 'lsit_hold',
    'one_leg_lsit': 'lsit_hold',
    'vsit_hold': 'lsit_hold',
    'manna_hold': 'skill_lsit',
    'tuck_dragon_flag': 'dragon_flag',
    'dragon_flag_negative': 'dragon_flag',
    'straddle_dragon_flag': 'dragon_flag',
    'cossack_squat': 'sumo_squat',
    'reverse_nordic_curl': 'donkey_kicks',
    'nordic_hamstring_negative': 'good_morning',
    'nordic_hamstring_curl': 'good_morning',
    'sissy_squat': 'squat',
    'dragon_squat': 'pistol_squat',
    // Bài tập bổ trợ chuyên biệt cho bộ Skill Động (Swing, 360, Ollie, Baby Giant, Geinger)
    'arch_hollow_beat_swing': 'hanging_leg_raise',
    'hook_grip_hang': 'hanging_leg_raise',
    'bar_pop_regrip': 'explosive_chest_pullup',
    'mixed_grip_switch_swing': 'commando_pullup',
    'ground_jump_360_spin': 'jump_squats',
    'hip_to_bar_explosive_pull': 'explosive_chest_pullup',
    'support_cast_push': 'straight_bar_dip',
    'pbar_plyo_hop': 'parallel_bar_dip',
    'back_hip_pullover': 'skin_the_cat',
    'candle_whip_swing': 'hanging_leg_raise',
    'wrist_catch_absorption': 'explosive_clap_pushup',
    'supine_hip_whip_core': 'leg_raises',
  };

  final resolved =
      available.contains(normalized) ? normalized : aliases[normalized];
  if (resolved == null) {
    return kUnifiedWorkoutImage;
  }
  return 'assets/images/exercise/exercise_$resolved.png';
}

/// Ánh xạ ảnh nhóm cơ theo cấp độ trong `assets/images/exercise/`.
String resolveMuscleLevelImage(String muscle, WorkoutIntensity intensity) {
  final slug = switch (muscle) {
    'Bụng' || 'Gập bụng (Core)' => 'abs',
    'Cánh tay' => 'arm',
    'Cẳng tay' => 'forearm',
    'Ngực' || 'Hít đất & Dip (Push)' || 'Sức bền' || 'Tăng cơ' => 'chest',
    'Chân' || 'Tập chân (Legs)' || 'Đốt mỡ' || 'Tim mạch' => 'leg',
    'Mông' => 'glutes',
    'Vai & Lưng' || 'Kéo xà (Pull)' || 'Thư giãn' || 'Kỹ năng' =>
      'shoulders_back',
    _ => 'abs',
  };
  final level = switch (intensity) {
    WorkoutIntensity.light => 'beginner',
    WorkoutIntensity.moderate => 'intermediate',
    WorkoutIntensity.intense => 'advanced',
  };
  return 'assets/images/exercise/muscle_${slug}_$level.png';
}

/// Cường độ buổi tập, dùng cho nhãn trên thẻ bài tập và công thức tính MET.
enum WorkoutIntensity {
  light('light', 'Nhẹ', 3.8, 1),
  moderate('moderate', 'Vừa', 6.0, 2),
  intense('intense', 'Cao', 8.5, 3);

  const WorkoutIntensity(this.storeName, this.label, this.met, this.bolts);

  final String storeName;
  final String label;

  /// Chỉ số MET tham chiếu (ACSM) để ước tính năng lượng tiêu hao theo cân nặng.
  final double met;

  /// Số tia sét hiển thị trên thẻ độ khó (1..3).
  final int bolts;

  static WorkoutIntensity fromStoreName(String? value) {
    if (value == null || value.isEmpty) return WorkoutIntensity.light;
    return WorkoutIntensity.values.firstWhere(
      (intensity) => intensity.storeName == value,
      orElse: () => WorkoutIntensity.light,
    );
  }
}

/// Cảm nhận độ khó của người dùng sau khi hoàn thành buổi tập.
enum WorkoutFeedback {
  none('', 'Chưa đánh giá', ''),
  hard('hard', 'Quá khó', '😣'),
  justRight('perfect', 'Đúng rồi', '😊'),
  easy('easy', 'Quá dễ', '😏');

  const WorkoutFeedback(this.storeName, this.label, this.emoji);

  final String storeName;
  final String label;
  final String emoji;

  static WorkoutFeedback fromStoreName(String? value) {
    if (value == null || value.isEmpty) return WorkoutFeedback.none;
    return WorkoutFeedback.values.firstWhere(
      (f) => f.storeName == value,
      orElse: () => WorkoutFeedback.none,
    );
  }
}

/// Bài tập gợi ý hoặc chương trình tập trong danh mục của ứng dụng.
class Workout {
  final String id;
  final String name;
  final int durationMinutes;
  final int caloriesBurned;
  final WorkoutIntensity intensity;

  /// Nhóm bài tập / nhóm cơ, ví dụ `Bụng`, `Ngực`, `Đốt mỡ`, `Thư giãn`.
  final String category;

  /// MET riêng của bài tập (nếu có); mặc định suy từ [intensity].
  final double? met;

  /// Số động tác trong buổi tập (nếu xác định trước).
  final int? exerciseCount;

  /// Mô tả ngắn về mục tiêu hoặc lợi ích của buổi tập.
  final String description;

  /// Ảnh đại diện trong `assets/images/exercise/`.
  final String? imageAsset;

  /// Đánh dấu chương trình do người dùng tự tạo.
  final bool isCustom;

  /// Khối lượng tạ đeo thêm cho Street-Lifting (kg).
  final double addedWeightKg;

  const Workout({
    required this.id,
    required this.name,
    required this.durationMinutes,
    required this.caloriesBurned,
    required this.intensity,
    required this.category,
    this.met,
    this.exerciseCount,
    this.description = '',
    this.imageAsset,
    this.isCustom = false,
    this.addedWeightKg = 0.0,
  });

  double get effectiveMet => met ?? intensity.met;

  /// Nhãn phụ trên thẻ, ví dụ `20 phút · Đốt mỡ`.
  String get subtitle => '$durationMinutes phút · $category';

  /// Ước tính kcal đốt theo cân nặng thật + tạ đeo thêm (công thức khoa học ACSM + EPOC).
  int estimateCaloriesForWeight(
    double? weightKg, {
    int? minutes,
    double? extraWeightKg,
  }) {
    final mins = (minutes ?? durationMinutes).clamp(1, 600);
    final totalAdded = (extraWeightKg ?? addedWeightKg).clamp(0.0, 200.0);
    if (totalAdded > 0) {
      final body = (weightKg != null && weightKg > 0) ? weightKg : 65.0;
      return WorkoutCalculator.estimateCalisthenicsCalories(
        baseMet: effectiveMet,
        bodyWeightKg: body,
        durationSeconds: mins * 60,
        addedWeightKg: totalAdded,
        isSkillOrExplosive: effectiveMet >= 7.2,
      );
    }
    if (weightKg == null || weightKg <= 0) {
      if (minutes == null || durationMinutes <= 0) return caloriesBurned;
      return ((caloriesBurned / durationMinutes) * mins).round().clamp(1, 5000);
    }
    final kcal = effectiveMet * 3.5 * weightKg / 200.0 * mins;
    return kcal.round().clamp(1, 5000);
  }

  Workout copyWith({
    String? id,
    String? name,
    int? durationMinutes,
    int? caloriesBurned,
    WorkoutIntensity? intensity,
    String? category,
    double? met,
    int? exerciseCount,
    String? description,
    String? imageAsset,
    bool? isCustom,
    double? addedWeightKg,
  }) {
    return Workout(
      id: id ?? this.id,
      name: name ?? this.name,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      caloriesBurned: caloriesBurned ?? this.caloriesBurned,
      intensity: intensity ?? this.intensity,
      category: category ?? this.category,
      met: met ?? this.met,
      exerciseCount: exerciseCount ?? this.exerciseCount,
      description: description ?? this.description,
      imageAsset: imageAsset ?? this.imageAsset,
      isCustom: isCustom ?? this.isCustom,
      addedWeightKg: addedWeightKg ?? this.addedWeightKg,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'duration_minutes': durationMinutes,
      'calories_burned': caloriesBurned,
      'intensity': intensity.storeName,
      'category': category,
    };
  }

  factory Workout.fromMap(Map<String, Object?> map) {
    return Workout(
      id: map['id'] as String,
      name: map['name'] as String,
      durationMinutes: (map['duration_minutes'] as num).toInt(),
      caloriesBurned: (map['calories_burned'] as num).toInt(),
      intensity: WorkoutIntensity.fromStoreName(map['intensity'] as String?),
      category: map['category'] as String? ?? 'Khác',
    );
  }
}

/// Một buổi tập người dùng đã hoàn thành.
class WorkoutLog {
  final String id;
  final String userId;
  final String workoutId;
  final String workoutName;
  final int minutes;
  final int caloriesBurned;
  final DateTime completedAt;

  /// Thời gian tập thực tế tính theo giây (nếu 0 thì suy từ `minutes * 60`).
  final int durationSeconds;

  /// Nhóm cơ / danh mục buổi tập (`Bụng`, `Ngực`, `Đốt mỡ`...).
  final String category;

  /// Cường độ của buổi tập.
  final WorkoutIntensity intensity;

  /// Số động tác đã hoàn thành trong buổi tập.
  final int exercisesCompleted;

  /// Cảm nhận độ khó sau buổi tập.
  final WorkoutFeedback feedback;

  /// Ghi chú cá nhân sau buổi tập.
  final String note;

  const WorkoutLog({
    required this.id,
    required this.userId,
    required this.workoutId,
    required this.workoutName,
    required this.minutes,
    required this.caloriesBurned,
    required this.completedAt,
    this.durationSeconds = 0,
    this.category = 'Khác',
    this.intensity = WorkoutIntensity.moderate,
    this.exercisesCompleted = 0,
    this.feedback = WorkoutFeedback.none,
    this.note = '',
  });

  int get effectiveSeconds =>
      durationSeconds > 0 ? durationSeconds : (minutes * 60);

  String get formattedDuration {
    final s = effectiveSeconds;
    final m = s ~/ 60;
    final rem = s % 60;
    if (rem == 0) return '$m phút';
    if (m == 0) return '$rem giây';
    return '$m phút ${rem.toString().padLeft(2, '0')}s';
  }

  factory WorkoutLog.fromWorkout({
    required String id,
    required String userId,
    required Workout workout,
    required DateTime completedAt,
    int? actualSeconds,
    double? userWeightKg,
    int? overrideCalories,
    int? exercisesCompleted,
    WorkoutFeedback feedback = WorkoutFeedback.none,
    String note = '',
  }) {
    final seconds = actualSeconds != null && actualSeconds > 0
        ? actualSeconds
        : workout.durationMinutes * 60;
    final mins = actualSeconds != null && actualSeconds > 0
        ? ((actualSeconds + 30) ~/ 60).clamp(1, 600)
        : workout.durationMinutes;

    int kcal;
    if (overrideCalories != null && overrideCalories > 0) {
      kcal = overrideCalories;
    } else if (userWeightKg != null && userWeightKg > 0) {
      final rawKcal =
          workout.effectiveMet * 3.5 * userWeightKg / 200.0 * (seconds / 60.0);
      kcal = rawKcal.round().clamp(1, 5000);
    } else if (actualSeconds != null &&
        actualSeconds > 0 &&
        workout.durationMinutes > 0) {
      final ratio = (seconds / 60.0) / workout.durationMinutes;
      kcal = (workout.caloriesBurned * ratio).round().clamp(1, 5000);
    } else {
      kcal = workout.caloriesBurned;
    }

    return WorkoutLog(
      id: id,
      userId: userId,
      workoutId: workout.id,
      workoutName: workout.name,
      minutes: mins,
      caloriesBurned: kcal,
      completedAt: completedAt,
      durationSeconds: seconds,
      category: workout.category,
      intensity: workout.intensity,
      exercisesCompleted: exercisesCompleted ?? workout.exerciseCount ?? 0,
      feedback: feedback,
      note: note,
    );
  }

  WorkoutLog copyWith({
    String? id,
    String? userId,
    String? workoutId,
    String? workoutName,
    int? minutes,
    int? caloriesBurned,
    DateTime? completedAt,
    int? durationSeconds,
    String? category,
    WorkoutIntensity? intensity,
    int? exercisesCompleted,
    WorkoutFeedback? feedback,
    String? note,
  }) {
    return WorkoutLog(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      workoutId: workoutId ?? this.workoutId,
      workoutName: workoutName ?? this.workoutName,
      minutes: minutes ?? this.minutes,
      caloriesBurned: caloriesBurned ?? this.caloriesBurned,
      completedAt: completedAt ?? this.completedAt,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      category: category ?? this.category,
      intensity: intensity ?? this.intensity,
      exercisesCompleted: exercisesCompleted ?? this.exercisesCompleted,
      feedback: feedback ?? this.feedback,
      note: note ?? this.note,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'workout_id': workoutId,
      'workout_name': workoutName,
      'minutes': minutes,
      'calories_burned': caloriesBurned,
      'completed_at': completedAt.millisecondsSinceEpoch,
      'duration_seconds': effectiveSeconds,
      'category': category,
      'intensity': intensity.storeName,
      'exercises_completed': exercisesCompleted,
      'feedback': feedback.storeName,
      'note': note,
    };
  }

  factory WorkoutLog.fromMap(Map<String, Object?> map) {
    final mins = (map['minutes'] as num?)?.toInt() ?? 0;
    final durSec = (map['duration_seconds'] as num?)?.toInt() ?? (mins * 60);
    return WorkoutLog(
      id: map['id'] as String,
      userId: (map['user_id'] as String?) ?? '',
      workoutId: (map['workout_id'] as String?) ?? 'custom',
      workoutName: (map['workout_name'] as String?) ?? 'Bài tập',
      minutes: mins,
      caloriesBurned: (map['calories_burned'] as num?)?.toInt() ?? 0,
      completedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['completed_at'] as num?)?.toInt() ?? 0,
      ),
      durationSeconds: durSec,
      category: (map['category'] as String?)?.isNotEmpty == true
          ? map['category'] as String
          : 'Khác',
      intensity: WorkoutIntensity.fromStoreName(map['intensity'] as String?),
      exercisesCompleted: (map['exercises_completed'] as num?)?.toInt() ?? 0,
      feedback: WorkoutFeedback.fromStoreName(map['feedback'] as String?),
      note: (map['note'] as String?) ?? '',
    );
  }
}

/// Một động tác chi tiết trong thư viện bài tập (kèm hướng dẫn kỹ thuật, hít thở, lỗi sai).
class ExerciseItem {
  final String id;
  final String name;
  final String englishName;
  final String muscleGroup;
  final List<String> secondaryMuscles;
  final String defaultReps;
  final double met;
  final WorkoutIntensity difficulty;
  final String equipment;
  final String imageAsset;
  final List<String> steps;
  final String breathingTip;
  final String commonMistake;
  final String source;

  const ExerciseItem({
    required this.id,
    required this.name,
    this.englishName = '',
    required this.muscleGroup,
    this.secondaryMuscles = const [],
    required this.defaultReps,
    this.met = 5.0,
    this.difficulty = WorkoutIntensity.light,
    this.equipment = 'Không dụng cụ',
    required this.imageAsset,
    this.steps = const [],
    this.breathingTip = '',
    this.commonMistake = '',
    this.source = 'local',
  });

  bool get isTimeBased => defaultReps.contains(':');

  /// Chuyển sang Map tương thích với `ActiveWorkoutScreen` và bộ chỉnh sửa.
  Map<String, dynamic> toExerciseMap({String? customReps}) {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'reps': customReps ?? defaultReps,
      'image': imageAsset,
      'muscleGroup': muscleGroup,
      'met': met,
    };
  }

  factory ExerciseItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final rawImg = json['imageAsset'] as String?;
    final resolvedImg =
        (rawImg == null || rawImg.isEmpty || rawImg == kUnifiedWorkoutImage)
            ? resolveMovementImage(id)
            : rawImg;
    return ExerciseItem(
      id: id,
      name: json['name'] as String,
      englishName: json['englishName'] as String? ?? '',
      muscleGroup: json['muscleGroup'] as String? ?? 'Bụng',
      secondaryMuscles:
          List<String>.from(json['secondaryMuscles'] as List? ?? const []),
      defaultReps: json['defaultReps'] as String? ?? 'x12',
      met: (json['met'] as num?)?.toDouble() ?? 5.0,
      difficulty: WorkoutIntensity.fromStoreName(json['difficulty'] as String?),
      equipment: json['equipment'] as String? ?? 'Không dụng cụ',
      imageAsset: resolvedImg,
      steps: List<String>.from(json['steps'] as List? ?? const []),
      breathingTip: json['breathingTip'] as String? ?? '',
      commonMistake: json['commonMistake'] as String? ?? '',
      source: json['source'] as String? ?? 'local',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'englishName': englishName,
      'muscleGroup': muscleGroup,
      'secondaryMuscles': secondaryMuscles,
      'defaultReps': defaultReps,
      'met': met,
      'difficulty': difficulty.storeName,
      'equipment': equipment,
      'imageAsset': imageAsset,
      'steps': steps,
      'breathingTip': breathingTip,
      'commonMistake': commonMistake,
      'source': source,
    };
  }
}

/// Một động tác được cấu hình trong chương trình tập tùy chỉnh.
class ConfiguredExercise {
  final String exerciseId;
  final String name;
  final String reps;
  final String imageAsset;
  final String muscleGroup;
  final double met;
  final double addedWeightKg;

  const ConfiguredExercise({
    required this.exerciseId,
    required this.name,
    required this.reps,
    required this.imageAsset,
    this.muscleGroup = 'Tùy chỉnh',
    this.met = 5.5,
    this.addedWeightKg = 0.0,
  });

  bool get isTimeBased => reps.contains(':');

  String get displayNameWithWeight {
    if (addedWeightKg <= 0) return name;
    final kgLabel = addedWeightKg % 1 == 0
        ? '${addedWeightKg.round()}'
        : addedWeightKg.toStringAsFixed(1);
    return '$name (+${kgLabel}kg)';
  }

  /// Thời lượng ước tính của 1 hiệp động tác (giây).
  int get estimatedSeconds {
    if (isTimeBased) {
      final parts = reps.split(':');
      if (parts.length == 2) {
        final m = int.tryParse(parts[0]) ?? 0;
        final s = int.tryParse(parts[1]) ?? 30;
        return (m * 60 + s).clamp(5, 3600);
      }
    }
    final match = RegExp(r'x(\d+)').firstMatch(reps);
    final count = match != null ? (int.tryParse(match.group(1)!) ?? 12) : 12;
    // Trung bình ~3 giây mỗi lần lặp (nếu "mỗi bên" thì x1.6).
    final perSide = reps.toLowerCase().contains('mỗi bên') ? 1.6 : 1.0;
    return (count * 3 * perSide).round().clamp(15, 600);
  }

  ConfiguredExercise copyWith({
    String? exerciseId,
    String? name,
    String? reps,
    String? imageAsset,
    String? muscleGroup,
    double? met,
    double? addedWeightKg,
  }) {
    return ConfiguredExercise(
      exerciseId: exerciseId ?? this.exerciseId,
      name: name ?? this.name,
      reps: reps ?? this.reps,
      imageAsset: imageAsset ?? this.imageAsset,
      muscleGroup: muscleGroup ?? this.muscleGroup,
      met: met ?? this.met,
      addedWeightKg: addedWeightKg ?? this.addedWeightKg,
    );
  }

  Map<String, dynamic> toExerciseMap() {
    return <String, dynamic>{
      'id': exerciseId,
      'name': name,
      'reps': reps,
      'image': imageAsset,
      'muscleGroup': muscleGroup,
      'met': met,
      'addedWeightKg': addedWeightKg,
    };
  }

  factory ConfiguredExercise.fromExerciseMap(Map<String, dynamic> map) {
    final name = (map['name'] as String?) ?? 'Bài tập';
    final id = (map['id'] as String?) ??
        'ex-${name.toLowerCase().replaceAll(' ', '_')}';
    final rawImg = map['image'] as String?;
    final resolvedImg =
        (rawImg == null || rawImg.isEmpty || rawImg == kUnifiedWorkoutImage)
            ? resolveMovementImage(id)
            : rawImg;
    return ConfiguredExercise(
      exerciseId: id,
      name: name,
      reps: (map['reps'] as String?) ?? 'x12',
      imageAsset: resolvedImg,
      muscleGroup: (map['muscleGroup'] as String?) ?? 'Tùy chỉnh',
      met: (map['met'] as num?)?.toDouble() ?? 5.5,
      addedWeightKg: (map['addedWeightKg'] as num?)?.toDouble() ??
          (map['added_weight_kg'] as num?)?.toDouble() ??
          0.0,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': exerciseId,
      'name': name,
      'reps': reps,
      'image': imageAsset,
      'muscle_group': muscleGroup,
      'met': met,
      'added_weight_kg': addedWeightKg,
    };
  }

  factory ConfiguredExercise.fromMap(Map<String, Object?> map) {
    final name = (map['name'] as String?) ?? 'Bài tập';
    final id = (map['id'] as String?) ??
        'ex-${name.toLowerCase().replaceAll(' ', '_')}';
    final rawImg = map['image'] as String?;
    final resolvedImg =
        (rawImg == null || rawImg.isEmpty || rawImg == kUnifiedWorkoutImage)
            ? resolveMovementImage(id)
            : rawImg;
    return ConfiguredExercise(
      exerciseId: id,
      name: name,
      reps: (map['reps'] as String?) ?? 'x12',
      imageAsset: resolvedImg,
      muscleGroup: (map['muscle_group'] as String?) ??
          (map['muscleGroup'] as String?) ??
          'Tùy chỉnh',
      met: (map['met'] as num?)?.toDouble() ?? 5.5,
      addedWeightKg: (map['added_weight_kg'] as num?)?.toDouble() ??
          (map['addedWeightKg'] as num?)?.toDouble() ??
          0.0,
    );
  }
}

/// Chương trình tập luyện tự thiết kế của người dùng, lưu bền vững trong SQLite & Cloud.
class CustomWorkoutPlan {
  final String id;
  final String userId;
  final String name;
  final String description;
  final String category;
  final WorkoutIntensity intensity;
  final int restSeconds;
  final List<ConfiguredExercise> exercises;
  final DateTime createdAt;

  const CustomWorkoutPlan({
    required this.id,
    required this.userId,
    required this.name,
    this.description = '',
    this.category = 'Tùy chỉnh',
    this.intensity = WorkoutIntensity.moderate,
    this.restSeconds = 30,
    required this.exercises,
    required this.createdAt,
  });

  /// Tổng thời gian ước tính (phút), tính cả thời gian nghỉ giữa các bài.
  int get estimatedMinutes {
    if (exercises.isEmpty) return 1;
    final activeSec =
        exercises.fold<int>(0, (sum, e) => sum + e.estimatedSeconds);
    final restTotal =
        exercises.length > 1 ? (exercises.length - 1) * restSeconds : 0;
    return ((activeSec + restTotal + 45) / 60.0).ceil().clamp(1, 300);
  }

  double get averageMet {
    if (exercises.isEmpty) return intensity.met;
    final sum = exercises.fold<double>(0, (acc, e) => acc + e.met);
    return sum / exercises.length;
  }

  int estimateCalories({double? weightKg}) {
    if (exercises.isEmpty) return 10;
    final body = (weightKg != null && weightKg > 0) ? weightKg : 65.0;
    final activeSec =
        exercises.fold<int>(0, (sum, e) => sum + e.estimatedSeconds);
    final restTotal =
        exercises.length > 1 ? (exercises.length - 1) * restSeconds : 0;
    final totalSec = (activeSec + restTotal + 45).clamp(30, 18000);
    final avgAddedWeight = exercises.fold<double>(
          0.0,
          (sum, e) => sum + e.addedWeightKg * e.estimatedSeconds,
        ) /
        (activeSec > 0 ? activeSec : 1);

    return WorkoutCalculator.estimateCalisthenicsCalories(
      baseMet: averageMet,
      bodyWeightKg: body,
      durationSeconds: totalSec,
      addedWeightKg: avgAddedWeight,
      activeWorkSeconds: activeSec,
      isSkillOrExplosive: averageMet >= 7.2 || avgAddedWeight > 0,
    ).clamp(10, 5000);
  }

  double get averageAddedWeightKg {
    if (exercises.isEmpty) return 0.0;
    return exercises.fold<double>(0.0, (s, e) => s + e.addedWeightKg) /
        exercises.length;
  }

  Workout toWorkout({double? weightKg}) {
    return Workout(
      id: id,
      name: name,
      durationMinutes: estimatedMinutes,
      caloriesBurned: estimateCalories(weightKg: weightKg),
      intensity: intensity,
      category: category,
      met: averageMet,
      exerciseCount: exercises.length,
      description: description,
      imageAsset: exercises.isNotEmpty ? exercises.first.imageAsset : null,
      isCustom: true,
      addedWeightKg: averageAddedWeightKg,
    );
  }

  List<Map<String, dynamic>> toExerciseMaps() =>
      exercises.map((e) => e.toExerciseMap()).toList();

  CustomWorkoutPlan copyWith({
    String? id,
    String? userId,
    String? name,
    String? description,
    String? category,
    WorkoutIntensity? intensity,
    int? restSeconds,
    List<ConfiguredExercise>? exercises,
    DateTime? createdAt,
  }) {
    return CustomWorkoutPlan(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      intensity: intensity ?? this.intensity,
      restSeconds: restSeconds ?? this.restSeconds,
      exercises: exercises ?? this.exercises,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'description': description,
      'category': category,
      'intensity': intensity.storeName,
      'rest_seconds': restSeconds,
      'exercises_json': jsonEncode([for (final e in exercises) e.toMap()]),
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory CustomWorkoutPlan.fromMap(Map<String, Object?> map) {
    final rawJson = map['exercises_json'] as String? ?? '[]';
    var parsed = <ConfiguredExercise>[];
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is List) {
        parsed = [
          for (final item in decoded)
            if (item is Map)
              ConfiguredExercise.fromMap(Map<String, Object?>.from(item)),
        ];
      }
    } catch (_) {}

    return CustomWorkoutPlan(
      id: map['id'] as String,
      userId: (map['user_id'] as String?) ?? '',
      name: (map['name'] as String?) ?? 'Chương trình mới',
      description: (map['description'] as String?) ?? '',
      category: (map['category'] as String?) ?? 'Tùy chỉnh',
      intensity: WorkoutIntensity.fromStoreName(map['intensity'] as String?),
      restSeconds: (map['rest_seconds'] as num?)?.toInt() ?? 30,
      exercises: parsed,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

/// Cấu hình mục tiêu & trải nghiệm tập luyện cá nhân của người dùng.
class WorkoutGoalSettings {
  /// Số ngày mục tiêu tập mỗi tuần (1..7).
  final int weeklyDaysGoal;

  /// Ngày bắt đầu tuần: `DateTime.monday` (1) hoặc `DateTime.sunday` (7).
  final int firstDayOfWeek;

  /// Mục tiêu số phút tập mỗi ngày (mặc định 60 phút, đồng bộ với Dashboard).
  final int dailyMinuteGoal;

  /// Thời gian nghỉ mặc định giữa các động tác (giây).
  final int defaultRestSeconds;

  /// Thời gian đếm ngược chuẩn bị vào bài đầu tiên (giây).
  final int prepSeconds;

  const WorkoutGoalSettings({
    this.weeklyDaysGoal = 4,
    this.firstDayOfWeek = DateTime.monday,
    this.dailyMinuteGoal = 60,
    this.defaultRestSeconds = 30,
    this.prepSeconds = 15,
  });

  String get firstDayLabel =>
      firstDayOfWeek == DateTime.sunday ? 'Chủ Nhật' : 'Thứ Hai';

  WorkoutGoalSettings copyWith({
    int? weeklyDaysGoal,
    int? firstDayOfWeek,
    int? dailyMinuteGoal,
    int? defaultRestSeconds,
    int? prepSeconds,
  }) {
    return WorkoutGoalSettings(
      weeklyDaysGoal: (weeklyDaysGoal ?? this.weeklyDaysGoal).clamp(1, 7),
      firstDayOfWeek: firstDayOfWeek == DateTime.sunday
          ? DateTime.sunday
          : (firstDayOfWeek == DateTime.monday
              ? DateTime.monday
              : this.firstDayOfWeek),
      dailyMinuteGoal: (dailyMinuteGoal ?? this.dailyMinuteGoal).clamp(10, 300),
      defaultRestSeconds:
          (defaultRestSeconds ?? this.defaultRestSeconds).clamp(5, 180),
      prepSeconds: (prepSeconds ?? this.prepSeconds).clamp(5, 60),
    );
  }

  String encode() =>
      '$weeklyDaysGoal|$firstDayOfWeek|$dailyMinuteGoal|$defaultRestSeconds|$prepSeconds';

  static WorkoutGoalSettings decode(String? raw) {
    if (raw == null || raw.isEmpty) return const WorkoutGoalSettings();
    final parts = raw.split('|');
    if (parts.length < 2) return const WorkoutGoalSettings();
    return WorkoutGoalSettings(
      weeklyDaysGoal: (int.tryParse(parts[0]) ?? 4).clamp(1, 7),
      firstDayOfWeek: (int.tryParse(parts[1]) ?? DateTime.monday) ==
              DateTime.sunday
          ? DateTime.sunday
          : DateTime.monday,
      dailyMinuteGoal:
          parts.length >= 3 ? (int.tryParse(parts[2]) ?? 60).clamp(10, 300) : 60,
      defaultRestSeconds: parts.length >= 4
          ? (int.tryParse(parts[3]) ?? 30).clamp(5, 180)
          : 30,
      prepSeconds: parts.length >= 5
          ? (int.tryParse(parts[4]) ?? 15).clamp(5, 60)
          : 15,
    );
  }
}
