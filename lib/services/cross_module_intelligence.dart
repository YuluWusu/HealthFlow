import 'package:flutter/foundation.dart';

import '../data/app_scope.dart';
import '../data/health_repository.dart';
import '../data/nutrition_repository.dart';
import '../data/step_tracker.dart';
import '../data/workout_repository.dart';
import '../models/health_metric.dart';
import '../models/nutrition.dart';
import '../models/user.dart';
import '../models/workout.dart';
import '../utils/health_assessor.dart';
import '../utils/health_score.dart';
import '../utils/weight_forecast.dart';
import 'adaptive_goal_engine.dart';

/// Ba module cốt lõi tham gia vòng tuần hoàn suy luận liên thông.
enum HolisticModule {
  health('Sức khỏe'),
  nutrition('Dinh dưỡng'),
  workout('Tập luyện');

  const HolisticModule(this.label);

  final String label;
}

/// Mức độ ưu tiên của thẻ hành động liên thông.
enum InsightSeverity {
  alert(3),
  caution(2),
  info(1),
  positive(0);

  const InsightSeverity(this.priority);

  final int priority;
}

/// Hành động điều hướng nhanh từ thẻ gợi ý liên thông.
enum HolisticActionType {
  openMealPlanner,
  logMeal,
  logWater,
  openWorkout,
  startRecoveryWorkout,
  openHealthMetrics,
  openBreathing,
  openCoach,
}

/// Hướng điều chỉnh năng lượng đề xuất dựa trên BMI và mục tiêu cơ thể.
enum EnergyDirection {
  deficit('Giảm năng lượng nhẹ'),
  maintain('Duy trì cân bằng'),
  surplus('Tăng năng lượng lành mạnh');

  const EnergyDirection(this.label);

  final String label;
}

/// Mức sẵn sàng vận động trong ngày.
enum ReadinessLevel {
  high('Sẵn sàng cao'),
  moderate('Tập vừa phải'),
  recovery('Ưu tiên phục hồi');

  const ReadinessLevel(this.label);

  final String label;
}

/// Ràng buộc và ưu tiên dinh dưỡng suy ra từ chỉ số Sức khỏe.
@immutable
class NutritionConstraints {
  const NutritionConstraints({
    required this.lowSodiumPriority,
    required this.sodiumLimitMg,
    this.sodiumReason,
    required this.lowSugarPriority,
    required this.sugarLimitG,
    required this.highFiberPriority,
    this.sugarReason,
    required this.energyDirection,
    required this.suggestedCalorieDeltaKcal,
    this.energyReason,
    this.bmiValue,
    required this.bmiStatus,
    required this.bloodPressureStatus,
    required this.bloodGlucoseStatus,
  });

  final bool lowSodiumPriority;
  final int sodiumLimitMg;
  final String? sodiumReason;
  final bool lowSugarPriority;
  final double sugarLimitG;
  final bool highFiberPriority;
  final String? sugarReason;
  final EnergyDirection energyDirection;
  final int suggestedCalorieDeltaKcal;
  final String? energyReason;
  final double? bmiValue;
  final HealthStatus bmiStatus;
  final HealthStatus bloodPressureStatus;
  final HealthStatus bloodGlucoseStatus;

  bool get hasMedicalConstraints => lowSodiumPriority || lowSugarPriority;
}

/// Đánh giá mức độ sẵn sàng tập luyện tổng hợp từ Sức khỏe và Dinh dưỡng.
@immutable
class WorkoutReadiness {
  WorkoutReadiness({
    required this.score,
    required this.level,
    required this.avoidValsalvaWarning,
    required this.hypoglycemiaRiskWarning,
    this.sleepHours,
    this.restingHeartRateBpm,
    this.hrvMs,
    required this.calorieIntakeRatio,
    required List<String> factors,
    required this.recommendation,
  }) : factors = List.unmodifiable(factors);

  final int score;
  final ReadinessLevel level;
  final bool avoidValsalvaWarning;
  final bool hypoglycemiaRiskWarning;
  final double? sleepHours;
  final double? restingHeartRateBpm;
  final double? hrvMs;
  final double calorieIntakeRatio;
  final List<String> factors;
  final String recommendation;
}

/// Khuyến nghị bù dinh dưỡng hậu tập mà không làm sai lệch `calorieGoal` gốc.
@immutable
class PostWorkoutNutritionAdvice {
  const PostWorkoutNutritionAdvice({
    required this.hasWorkoutToday,
    required this.caloriesBurnedToday,
    required this.workoutMinutesToday,
    required this.dominantWorkoutType,
    required this.isStrengthOrSkillFocused,
    required this.recoveryCaloriesKcal,
    required this.proteinBoostGrams,
    required this.extraWaterMl,
    required this.refuelWindowLabel,
    required this.summaryText,
  });

  final bool hasWorkoutToday;
  final int caloriesBurnedToday;
  final int workoutMinutesToday;
  final String dominantWorkoutType;
  final bool isStrengthOrSkillFocused;
  final int recoveryCaloriesKcal;
  final int proteinBoostGrams;
  final int extraWaterMl;
  final String refuelWindowLabel;
  final String summaryText;
}

/// Một thẻ hành động ưu tiên giải thích quan hệ nhân quả giữa các module.
@immutable
class HolisticInsight {
  const HolisticInsight({
    required this.id,
    required this.title,
    required this.reason,
    required this.sourceModule,
    required this.targetModule,
    required this.severity,
    required this.actionType,
    required this.actionLabel,
  });

  final String id;
  final String title;
  final String reason;
  final HolisticModule sourceModule;
  final HolisticModule targetModule;
  final InsightSeverity severity;
  final HolisticActionType actionType;
  final String actionLabel;
}

/// Ảnh chụp toàn diện thời gian thực kết nối Sức khỏe – Dinh dưỡng – Tập luyện.
@immutable
class HolisticProfileSnapshot {
  HolisticProfileSnapshot({
    required this.generatedAt,
    required this.nutritionConstraints,
    required this.workoutReadiness,
    required this.postWorkoutAdvice,
    required List<HolisticInsight> insights,
    required this.healthScore,
    this.weightForecast,
    required this.todaySteps,
    required this.stepGoal,
    required this.caloriesConsumedToday,
    required this.calorieGoal,
    required this.caloriesBurnedToday,
    required this.workoutMinutesToday,
    this.userGoalLabel = 'Giữ dáng',
    this.bmiValue,
    this.bmiLabel = '',
    this.recommendedBurnKcal = 250,
    this.recommendedWorkoutMinutes = 30,
    this.adaptiveExplanation = '',
  }) : insights = List.unmodifiable(insights);

  final DateTime generatedAt;
  final NutritionConstraints nutritionConstraints;
  final WorkoutReadiness workoutReadiness;
  final PostWorkoutNutritionAdvice postWorkoutAdvice;
  final List<HolisticInsight> insights;
  final HealthScore healthScore;
  final WeightForecast? weightForecast;
  final int todaySteps;
  final int stepGoal;
  final int caloriesConsumedToday;
  final int calorieGoal;
  final int caloriesBurnedToday;
  final int workoutMinutesToday;
  final String userGoalLabel;
  final double? bmiValue;
  final String bmiLabel;
  final int recommendedBurnKcal;
  final int recommendedWorkoutMinutes;
  final String adaptiveExplanation;
}

/// Tầng suy luận liên thông 100% offline giữa 3 module Sức khỏe – Dinh dưỡng – Tập luyện.
class CrossModuleIntelligenceEngine {
  const CrossModuleIntelligenceEngine._();

  static final RegExp _hrvPattern = RegExp(
    r'HRV\s*(\d+(?:\.\d+)?)\s*ms',
    caseSensitive: false,
  );

  /// Tạo snapshot trực tiếp từ [AppData] và hồ sơ [User].
  static HolisticProfileSnapshot fromScope({
    required User? user,
    required AppData appData,
    DateTime? now,
  }) {
    return analyze(
      user: user,
      health: appData.health,
      nutrition: appData.nutrition,
      workout: appData.workout,
      steps: appData.steps,
      now: now,
    );
  }

  /// Tổng hợp tín hiệu từ các repository hiện hành.
  static HolisticProfileSnapshot analyze({
    required User? user,
    required HealthRepository health,
    required NutritionRepository nutrition,
    required WorkoutRepository workout,
    required StepTracker steps,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final dayLogs = _logsForDay(
      allLogs: workout.allLogs,
      todayLogs: workout.todayLogs,
      day: referenceNow,
    );
    final latestStepMetric = _latestMetricOnDay(
      health.metrics,
      HealthMetricType.steps,
      referenceNow,
    );
    final effectiveSteps = steps.todaySteps > 0
        ? steps.todaySteps
        : (latestStepMetric?.value.round() ?? 0);

    return analyzeRaw(
      user: user,
      metrics: health.metrics,
      nutritionSummary: nutrition.todaySummary,
      waterMl: nutrition.todayWaterMl,
      todayWorkouts: dayLogs,
      todaySteps: effectiveSteps,
      stepGoal: steps.goal,
      now: referenceNow,
    );
  }

  /// Hàm thuần phân tích từ dữ liệu thô, thuận tiện cho tính toán nền và unit test.
  static HolisticProfileSnapshot analyzeRaw({
    required User? user,
    required List<HealthMetric> metrics,
    required NutritionSummary nutritionSummary,
    int waterMl = 0,
    List<WorkoutLog> todayWorkouts = const [],
    int todaySteps = 0,
    int stepGoal = StepTracker.defaultGoal,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final validMetrics = metrics
        .where((m) => !m.recordedAt.isAfter(referenceNow))
        .toList(growable: false);

    final effectiveCalorieGoal = nutritionSummary.calorieGoal > 0
        ? nutritionSummary.calorieGoal
        : (user != null && user.dailyCalorieGoal > 0
            ? user.dailyCalorieGoal
            : 2000);

    final latestBp = _latestMetric(validMetrics, HealthMetricType.bloodPressure);
    final latestGlucose =
        _latestMetric(validMetrics, HealthMetricType.bloodGlucose);
    final latestHr = _latestMetric(validMetrics, HealthMetricType.heartRate);
    final latestSleep = _latestMetric(validMetrics, HealthMetricType.sleep);
    final latestWeight = _latestMetric(validMetrics, HealthMetricType.weight);
    final latestBmiMetric = _latestMetric(validMetrics, HealthMetricType.bmi);

    final double? effectiveBmi = _resolveBmi(
      user: user,
      latestWeight: latestWeight,
      latestBmiMetric: latestBmiMetric,
    );

    final constraints = _evaluateNutritionConstraints(
      calorieGoal: effectiveCalorieGoal,
      latestBp: latestBp,
      latestGlucose: latestGlucose,
      effectiveBmi: effectiveBmi,
    );

    final readiness = _evaluateWorkoutReadiness(
      calorieGoal: effectiveCalorieGoal,
      caloriesConsumedToday: nutritionSummary.calories,
      latestBp: latestBp,
      bpStatus: constraints.bloodPressureStatus,
      latestGlucose: latestGlucose,
      latestHr: latestHr,
      latestSleep: latestSleep,
      todayWorkouts: todayWorkouts,
      now: referenceNow,
    );

    final postWorkout = _evaluatePostWorkoutAdvice(
      todayWorkouts: todayWorkouts,
      energyDirection: constraints.energyDirection,
      waterMl: waterMl,
    );

    final healthScore = HealthScoreCalculator.calculate(
      validMetrics,
      asOf: referenceNow,
      bmi: effectiveBmi,
    );
    final weightForecast = WeightForecast.compute(
      validMetrics,
      asOf: referenceNow,
      targetKg: user?.targetWeightKg,
    );

    final insights = _buildInsights(
      constraints: constraints,
      readiness: readiness,
      postWorkout: postWorkout,
      nutritionSummary: nutritionSummary,
      calorieGoal: effectiveCalorieGoal,
      waterMl: waterMl,
      todaySteps: todaySteps,
      stepGoal: stepGoal,
      weightForecast: weightForecast,
    );

    final adaptivePlan = user != null
        ? AdaptiveGoalEngine.compute(
            user,
            overrideWeightKg: latestWeight?.value,
            bloodPressureStatus: constraints.bloodPressureStatus,
            bloodGlucoseStatus: constraints.bloodGlucoseStatus,
          )
        : null;

    return HolisticProfileSnapshot(
      generatedAt: referenceNow,
      nutritionConstraints: constraints,
      workoutReadiness: readiness,
      postWorkoutAdvice: postWorkout,
      insights: insights,
      healthScore: healthScore,
      weightForecast: weightForecast,
      todaySteps: todaySteps,
      stepGoal: stepGoal,
      caloriesConsumedToday: nutritionSummary.calories,
      calorieGoal: effectiveCalorieGoal,
      caloriesBurnedToday: postWorkout.caloriesBurnedToday,
      workoutMinutesToday: postWorkout.workoutMinutesToday,
      userGoalLabel: adaptivePlan?.userGoal ?? (user?.healthGoal ?? 'Giữ dáng'),
      bmiValue: effectiveBmi,
      bmiLabel: adaptivePlan?.bmiLabel ?? constraints.bmiStatus.label,
      recommendedBurnKcal: adaptivePlan?.recommendedDailyBurnKcal ?? 250,
      recommendedWorkoutMinutes:
          adaptivePlan?.recommendedWorkoutMinutesPerDay ?? 30,
      adaptiveExplanation: adaptivePlan?.adaptiveExplanation ?? '',
    );
  }

  /// Trích xuất giá trị HRV (RMSSD, đơn vị ms) từ ghi chú đo nhịp tim PPG.
  static double? parseHrvFromNote(String note) {
    final match = _hrvPattern.firstMatch(note);
    if (match == null) return null;
    return double.tryParse(match.group(1) ?? '');
  }

  static NutritionConstraints _evaluateNutritionConstraints({
    required int calorieGoal,
    required HealthMetric? latestBp,
    required HealthMetric? latestGlucose,
    required double? effectiveBmi,
  }) {
    final bpStatus = latestBp == null
        ? HealthStatus.noData
        : HealthAssessor.assess(latestBp);
    final lowSodiumPriority = bpStatus.level == HealthLevel.caution ||
        bpStatus.level == HealthLevel.alert;
    final sodiumLimitMg = lowSodiumPriority ? 1500 : 2000;
    final sodiumReason = lowSodiumPriority
        ? 'Huyết áp gần nhất ở mức ${bpStatus.label.toLowerCase()} '
            '(${latestBp!.displayValue}). Theo khuyến nghị của Bộ Y tế (BYT) và WHO, '
            'cần giới hạn Natri chặt hơn (<= 1.500 mg/ngày) để hỗ trợ ổn định thành mạch.'
        : null;

    final glucoseStatus = latestGlucose == null
        ? HealthStatus.noData
        : HealthAssessor.assess(latestGlucose);
    final isHighGlucose =
        latestGlucose != null && latestGlucose.value >= 100;
    final sugarShare = isHighGlucose ? 0.05 : 0.10;
    final sugarLimitG = (calorieGoal * sugarShare / 4).roundToDouble();
    final sugarReason = isHighGlucose
        ? 'Đường huyết lúc đói ở mức ${glucoseStatus.label.toLowerCase()} '
            '(${latestGlucose.displayValue}). Nên ưu tiên món ít đường tinh luyện '
            '(<= ${sugarLimitG.round()}g/ngày) và tăng rau xanh giàu chất xơ.'
        : null;

    final bmiStatus = (effectiveBmi == null || effectiveBmi <= 0)
        ? HealthStatus.noData
        : HealthAssessor.bmi(effectiveBmi);

    EnergyDirection direction = EnergyDirection.maintain;
    int calorieDelta = 0;
    String? energyReason;
    if (effectiveBmi != null && effectiveBmi > 0) {
      final roundedBmi = (effectiveBmi * 10).round() / 10;
      if (roundedBmi >= 25.0) {
        direction = EnergyDirection.deficit;
        calorieDelta = -400;
        energyReason =
            'BMI ${roundedBmi.toStringAsFixed(1)} thuộc nhóm béo phì chuẩn Châu Á: '
            'đề xuất thâm hụt khoảng 400 kcal/ngày và ưu tiên đạm nạc + chất xơ.';
      } else if (roundedBmi >= 23.0) {
        direction = EnergyDirection.deficit;
        calorieDelta = -300;
        energyReason =
            'BMI ${roundedBmi.toStringAsFixed(1)} thuộc nhóm thừa cân chuẩn Châu Á: '
            'đề xuất thâm hụt nhẹ 300 kcal/ngày kết hợp vận động đều.';
      } else if (roundedBmi < 18.5) {
        direction = EnergyDirection.surplus;
        calorieDelta = 250;
        energyReason =
            'BMI ${roundedBmi.toStringAsFixed(1)} thuộc nhóm thiếu cân chuẩn Châu Á: '
            'đề xuất dư nhẹ 250 kcal/ngày, tăng đạm và tinh bột phức để phục hồi cân nặng.';
      }
    }

    return NutritionConstraints(
      lowSodiumPriority: lowSodiumPriority,
      sodiumLimitMg: sodiumLimitMg,
      sodiumReason: sodiumReason,
      lowSugarPriority: isHighGlucose,
      sugarLimitG: sugarLimitG,
      highFiberPriority: isHighGlucose || direction == EnergyDirection.deficit,
      sugarReason: sugarReason,
      energyDirection: direction,
      suggestedCalorieDeltaKcal: calorieDelta,
      energyReason: energyReason,
      bmiValue: effectiveBmi,
      bmiStatus: bmiStatus,
      bloodPressureStatus: bpStatus,
      bloodGlucoseStatus: glucoseStatus,
    );
  }

  static WorkoutReadiness _evaluateWorkoutReadiness({
    required int calorieGoal,
    required int caloriesConsumedToday,
    required HealthMetric? latestBp,
    required HealthStatus bpStatus,
    required HealthMetric? latestGlucose,
    required HealthMetric? latestHr,
    required HealthMetric? latestSleep,
    required List<WorkoutLog> todayWorkouts,
    required DateTime now,
  }) {
    var score = 100;
    final factors = <String>[];

    final sleepHours = latestSleep?.value;
    if (sleepHours != null) {
      if (sleepHours < 5.0) {
        score -= 30;
        factors.add(
          'Ngủ quá ít (${sleepHours.toStringAsFixed(1)} giờ) làm giảm mạnh khả năng phục hồi.',
        );
      } else if (sleepHours < 6.0) {
        score -= 20;
        factors.add(
          'Ngủ dưới 6 giờ (${sleepHours.toStringAsFixed(1)} giờ), phản xạ và sức bền suy giảm.',
        );
      } else if (sleepHours < 7.0) {
        score -= 8;
        factors.add(
          'Giấc ngủ hơi ngắn (${sleepHours.toStringAsFixed(1)} giờ), nên giữ nhịp tập vừa phải.',
        );
      }
    }

    final restingHr = latestHr?.value;
    final hrvMs = latestHr == null ? null : parseHrvFromNote(latestHr.note);
    if (restingHr != null) {
      final hrStatus = HealthAssessor.heartRate(restingHr);
      if (hrStatus.level != HealthLevel.normal) {
        score -= 15;
        factors.add(
          'Nhịp tim nghỉ ${restingHr.round()} bpm (${hrStatus.label.toLowerCase()}).',
        );
      }
    }
    if (hrvMs != null && hrvMs < 20) {
      score -= 18;
      factors.add(
        'HRV thấp (${hrvMs.round()} ms) cho thấy hệ thần kinh đang căng thẳng hoặc quá tải.',
      );
    }

    final avoidValsalvaWarning = bpStatus.level == HealthLevel.caution ||
        bpStatus.level == HealthLevel.alert;
    if (bpStatus.level == HealthLevel.alert) {
      score -= 25;
      factors.add(
        'Huyết áp ở mức ${bpStatus.label.toLowerCase()} (${latestBp!.displayValue}): '
        'tránh nín thở (Valsalva) và không nâng tạ quá nặng.',
      );
    } else if (bpStatus.level == HealthLevel.caution) {
      score -= 10;
      factors.add(
        'Huyết áp hơi cao (${latestBp!.displayValue}): chú ý thở đều khi gồng lực.',
      );
    }

    final intakeRatio =
        calorieGoal > 0 ? caloriesConsumedToday / calorieGoal : 0.0;
    final hasIntenseWorkout = todayWorkouts.any(
      (log) => log.intensity == WorkoutIntensity.intense,
    );
    final isLowGlucose = latestGlucose != null && latestGlucose.value < 70;
    final underFueledDaytime = intakeRatio < 0.40 && now.hour >= 11;
    final underFueledWithIntense = intakeRatio < 0.40 && hasIntenseWorkout;
    final hypoglycemiaRiskWarning =
        isLowGlucose || underFueledWithIntense || underFueledDaytime;

    if (isLowGlucose) {
      score -= 30;
      factors.add(
        'Đường huyết thấp (${latestGlucose.displayValue}): cần bổ sung tinh bột nhanh trước khi vận động.',
      );
    } else if (underFueledWithIntense) {
      score -= 22;
      factors.add(
        'Mới nạp ${(intakeRatio * 100).round()}% mục tiêu calo nhưng đã/đang tập cường độ cao: nguy cơ tụt đường huyết.',
      );
    } else if (underFueledDaytime) {
      score -= 12;
      factors.add(
        'Năng lượng nạp trong ngày mới đạt ${(intakeRatio * 100).round()}% (< 40%): tránh tập quá sức khi bụng đói.',
      );
    }

    score = score.clamp(0, 100);

    var level = score >= 75
        ? ReadinessLevel.high
        : (score >= 50 ? ReadinessLevel.moderate : ReadinessLevel.recovery);

    // An toàn y khoa: huyết áp alert hoặc đường huyết < 70 luôn hạ trần về phục hồi.
    if (bpStatus.level == HealthLevel.alert || isLowGlucose) {
      level = ReadinessLevel.recovery;
    }

    if (factors.isEmpty) {
      factors.add(
        'Giấc ngủ, tim mạch và mức nạp năng lượng đều ổn định để tập hiệu quả.',
      );
    }

    final recommendation = switch (level) {
      ReadinessLevel.high =>
        'Cơ thể sẵn sàng cao: phù hợp tập Calisthenics, kỹ năng hoặc cường độ khá.',
      ReadinessLevel.moderate =>
        'Nên chọn cường độ vừa phải, giữ nhịp thở đều và lắng nghe cơ thể.',
      ReadinessLevel.recovery =>
        'Ưu tiên đi bộ nhẹ, giãn cơ, hít thở hoặc nghỉ ngơi phục hồi.',
    };

    return WorkoutReadiness(
      score: score,
      level: level,
      avoidValsalvaWarning: avoidValsalvaWarning,
      hypoglycemiaRiskWarning: hypoglycemiaRiskWarning,
      sleepHours: sleepHours,
      restingHeartRateBpm: restingHr,
      hrvMs: hrvMs,
      calorieIntakeRatio: intakeRatio,
      factors: factors,
      recommendation: recommendation,
    );
  }

  static PostWorkoutNutritionAdvice _evaluatePostWorkoutAdvice({
    required List<WorkoutLog> todayWorkouts,
    required EnergyDirection energyDirection,
    required int waterMl,
  }) {
    final caloriesBurned =
        todayWorkouts.fold<int>(0, (sum, l) => sum + l.caloriesBurned);
    final minutes = todayWorkouts.fold<int>(0, (sum, l) => sum + l.minutes);

    if (todayWorkouts.isEmpty || minutes <= 0) {
      return const PostWorkoutNutritionAdvice(
        hasWorkoutToday: false,
        caloriesBurnedToday: 0,
        workoutMinutesToday: 0,
        dominantWorkoutType: 'Chưa tập',
        isStrengthOrSkillFocused: false,
        recoveryCaloriesKcal: 0,
        proteinBoostGrams: 0,
        extraWaterMl: 0,
        refuelWindowLabel: 'Chưa cần bù hậu tập',
        summaryText:
            'Hôm nay chưa ghi nhận buổi tập nào; giữ mục tiêu dinh dưỡng nền theo TDEE.',
      );
    }

    final classification = _classifyWorkouts(todayWorkouts);
    final hasIntense = todayWorkouts.any(
      (l) => l.intensity == WorkoutIntensity.intense,
    );
    final isStrengthOrSkill = classification.isStrengthOrSkill;

    // Bù phục hồi vận động hiển thị tách biệt, không tự cộng vào calorieGoal nền.
    final factor = switch (energyDirection) {
      EnergyDirection.deficit => 0.50,
      EnergyDirection.maintain => 0.65,
      EnergyDirection.surplus => 0.80,
    };
    final recoveryCalories =
        ((caloriesBurned * factor) / 10).round() * 10;

    final int proteinBoost;
    if (isStrengthOrSkill || hasIntense) {
      final raw = 15 + (minutes / 60 * 15).round() + (hasIntense ? 5 : 0);
      proteinBoost = raw.clamp(15, 35);
    } else {
      final raw = 10 + (minutes / 60 * 10).round();
      proteinBoost = raw.clamp(10, 25);
    }

    // ~500 ml mỗi giờ tập, làm tròn bội số 50 ml (tối thiểu 150 ml nếu tập >= 10 phút).
    final rawWater = ((minutes / 60.0 * 500) / 50).round() * 50;
    final extraWaterMl = minutes >= 10 ? rawWater.clamp(150, 1500) : rawWater;

    final refuelWindow = (isStrengthOrSkill || hasIntense)
        ? 'Trong 30–60 phút sau tập'
        : 'Trong 45–90 phút sau tập';

    final summaryText =
        'Bù phục hồi vận động (${classification.label} · $minutes phút, '
        'đốt $caloriesBurned kcal): ưu tiên thêm +${proteinBoost}g đạm, '
        '+$extraWaterMl ml nước ($refuelWindow) và cân nhắc nạp bù ~$recoveryCalories kcal '
        'tùy mục tiêu cân nặng (đã uống $waterMl ml hôm nay).';

    return PostWorkoutNutritionAdvice(
      hasWorkoutToday: true,
      caloriesBurnedToday: caloriesBurned,
      workoutMinutesToday: minutes,
      dominantWorkoutType: classification.label,
      isStrengthOrSkillFocused: isStrengthOrSkill,
      recoveryCaloriesKcal: recoveryCalories,
      proteinBoostGrams: proteinBoost,
      extraWaterMl: extraWaterMl,
      refuelWindowLabel: refuelWindow,
      summaryText: summaryText,
    );
  }

  static List<HolisticInsight> _buildInsights({
    required NutritionConstraints constraints,
    required WorkoutReadiness readiness,
    required PostWorkoutNutritionAdvice postWorkout,
    required NutritionSummary nutritionSummary,
    required int calorieGoal,
    required int waterMl,
    required int todaySteps,
    required int stepGoal,
    required WeightForecast? weightForecast,
  }) {
    final items = <HolisticInsight>[];

    if (constraints.lowSodiumPriority) {
      final bpAlert =
          constraints.bloodPressureStatus.level == HealthLevel.alert;
      items.add(
        HolisticInsight(
          id: 'bp_to_nutrition_and_workout',
          title: bpAlert
              ? 'Kiểm soát Natri <= 1.500mg & tập nhẹ an toàn'
              : 'Ưu tiên giảm muối & kiểm soát nhịp thở khi tập',
          reason:
              'Từ chỉ số ${constraints.bloodPressureStatus.label} (${HolisticModule.health.label}): '
              'hạn chế Natri <= ${constraints.sodiumLimitMg} mg/ngày theo BYT/WHO và tránh nín thở '
              'Valsalva hoặc nâng tạ quá nặng khi vận động.',
          sourceModule: HolisticModule.health,
          targetModule: HolisticModule.nutrition,
          severity: bpAlert ? InsightSeverity.alert : InsightSeverity.caution,
          actionType: HolisticActionType.openMealPlanner,
          actionLabel: 'Gợi ý thực đơn ít muối',
        ),
      );
    }

    if (readiness.hypoglycemiaRiskWarning) {
      final isLowBg = constraints.bloodGlucoseStatus.level == HealthLevel.alert &&
          constraints.bloodGlucoseStatus.label == 'Thấp';
      items.add(
        HolisticInsight(
          id: 'nutrition_to_workout_hypo',
          title: isLowBg
              ? 'Đường huyết thấp: tạm hoãn tập nặng'
              : 'Nạp năng lượng thấp (< 40%): tránh tập cường độ cao',
          reason: isLowBg
              ? 'Đường huyết đang thấp (${HolisticModule.health.label}): '
                  'cần nạp nhẹ tinh bột trước khi vận động để tránh choáng hoặc hạ đường huyết.'
              : 'Bạn mới nạp ${(readiness.calorieIntakeRatio * 100).round()}% mục tiêu '
                  '($calorieGoal kcal) ở ${HolisticModule.nutrition.label}: '
                  'tập nặng lúc này dễ gây tụt đường huyết và hụt sức.',
          sourceModule: HolisticModule.nutrition,
          targetModule: HolisticModule.workout,
          severity: InsightSeverity.alert,
          actionType: HolisticActionType.logMeal,
          actionLabel: 'Bổ sung bữa nhẹ',
        ),
      );
    }

    if (constraints.lowSugarPriority) {
      items.add(
        HolisticInsight(
          id: 'glucose_to_nutrition',
          title: 'Siết đường tinh luyện & tăng chất xơ',
          reason:
              'Đường huyết đói ở mức ${constraints.bloodGlucoseStatus.label} '
              '(${HolisticModule.health.label}): ưu tiên món ít đường '
              '(<= ${constraints.sugarLimitG.round()}g/ngày) và rau củ giàu xơ để ổn định đường huyết.',
          sourceModule: HolisticModule.health,
          targetModule: HolisticModule.nutrition,
          severity:
              constraints.bloodGlucoseStatus.level == HealthLevel.alert
                  ? InsightSeverity.alert
                  : InsightSeverity.caution,
          actionType: HolisticActionType.openMealPlanner,
          actionLabel: 'Chọn món ít đường',
        ),
      );
    }

    if (readiness.level == ReadinessLevel.recovery &&
        !constraints.lowSodiumPriority &&
        !readiness.hypoglycemiaRiskWarning) {
      items.add(
        HolisticInsight(
          id: 'health_to_workout_recovery',
          title: 'Điểm sẵn sàng ${readiness.score}/100: nên tập phục hồi',
          reason: readiness.factors.first,
          sourceModule: HolisticModule.health,
          targetModule: HolisticModule.workout,
          severity: InsightSeverity.caution,
          actionType: HolisticActionType.startRecoveryWorkout,
          actionLabel: 'Tập nhẹ / Hít thở',
        ),
      );
    }

    if (postWorkout.hasWorkoutToday) {
      items.add(
        HolisticInsight(
          id: 'workout_to_post_nutrition',
          title:
              'Bù phục hồi sau ${postWorkout.dominantWorkoutType}: +${postWorkout.proteinBoostGrams}g đạm',
          reason:
              'Bạn đã tập ${postWorkout.workoutMinutesToday} phút (${postWorkout.caloriesBurnedToday} kcal): '
              'nên bổ sung thêm ${postWorkout.proteinBoostGrams}g đạm và '
              '${postWorkout.extraWaterMl} ml nước ${postWorkout.refuelWindowLabel.toLowerCase()} '
              'để phục hồi cơ bắp (không làm lệch TDEE nền).',
          sourceModule: HolisticModule.workout,
          targetModule: HolisticModule.nutrition,
          severity: InsightSeverity.info,
          actionType: waterMl < 1500
              ? HolisticActionType.logWater
              : HolisticActionType.logMeal,
          actionLabel: waterMl < 1500 ? 'Bù nước ngay' : 'Ghi bữa phục hồi',
        ),
      );
    }

    if (constraints.energyReason != null &&
        constraints.energyDirection != EnergyDirection.maintain) {
      items.add(
        HolisticInsight(
          id: 'bmi_to_nutrition_energy',
          title: 'Điều chỉnh năng lượng theo BMI (${constraints.bmiStatus.label})',
          reason: constraints.energyReason!,
          sourceModule: HolisticModule.health,
          targetModule: HolisticModule.nutrition,
          severity: constraints.bmiStatus.level == HealthLevel.alert
              ? InsightSeverity.caution
              : InsightSeverity.info,
          actionType: HolisticActionType.openMealPlanner,
          actionLabel: 'Tối ưu thực đơn',
        ),
      );
    }

    if (weightForecast != null &&
        weightForecast.targetState == ForecastTargetState.wrongWay) {
      items.add(
        HolisticInsight(
          id: 'forecast_to_nutrition_adjust',
          title: 'Xu hướng cân nặng đang lệch mục tiêu',
          reason:
              'Dữ liệu ${HolisticModule.health.label} cho thấy tốc độ ${weightForecast.slopeKgPerWeek.toStringAsFixed(2)} kg/tuần '
              'đang ngược hướng mục tiêu (${weightForecast.targetKg?.toStringAsFixed(1)} kg): '
              'nên rà lại khẩu phần calo và lịch vận động.',
          sourceModule: HolisticModule.health,
          targetModule: HolisticModule.nutrition,
          severity: InsightSeverity.caution,
          actionType: HolisticActionType.openCoach,
          actionLabel: 'Xem phân tích Coach',
        ),
      );
    }

    if (items.isEmpty) {
      final stepRatio = stepGoal > 0 ? todaySteps / stepGoal : 0.0;
      items.add(
        HolisticInsight(
          id: 'holistic_positive_sync',
          title: '3 module đang cân bằng tốt (${readiness.score}/100 sẵn sàng)',
          reason:
              'Chỉ số sức khỏe ổn định, đã nạp ${nutritionSummary.calories}/$calorieGoal kcal '
              'và đạt ${(stepRatio * 100).round()}% mục tiêu bước chân hôm nay.',
          sourceModule: HolisticModule.health,
          targetModule: HolisticModule.workout,
          severity: InsightSeverity.positive,
          actionType: HolisticActionType.openWorkout,
          actionLabel: 'Bắt đầu buổi tập',
        ),
      );
    }

    items.sort((a, b) => b.severity.priority.compareTo(a.severity.priority));
    return List.unmodifiable(items.take(5).toList(growable: false));
  }

  static HealthMetric? _latestMetric(
    List<HealthMetric> metrics,
    HealthMetricType type,
  ) {
    HealthMetric? latest;
    for (final metric in metrics) {
      if (metric.type != type) continue;
      if (latest == null || metric.recordedAt.isAfter(latest.recordedAt)) {
        latest = metric;
      }
    }
    return latest;
  }

  static HealthMetric? _latestMetricOnDay(
    List<HealthMetric> metrics,
    HealthMetricType type,
    DateTime day,
  ) {
    HealthMetric? latest;
    for (final metric in metrics) {
      if (metric.type != type || !_isSameDay(metric.recordedAt, day)) continue;
      if (latest == null || metric.recordedAt.isAfter(latest.recordedAt)) {
        latest = metric;
      }
    }
    return latest;
  }

  static List<WorkoutLog> _logsForDay({
    required List<WorkoutLog> allLogs,
    required List<WorkoutLog> todayLogs,
    required DateTime day,
  }) {
    if (allLogs.isNotEmpty) {
      return allLogs
          .where((log) => _isSameDay(log.completedAt, day))
          .toList(growable: false);
    }
    if (_isSameDay(day, DateTime.now())) {
      return todayLogs;
    }
    return const [];
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static double? _resolveBmi({
    required User? user,
    required HealthMetric? latestWeight,
    required HealthMetric? latestBmiMetric,
  }) {
    if (latestWeight != null &&
        user != null &&
        user.heightCm > 0) {
      final computed = HealthAssessor.calculateBmi(
        latestWeight.value,
        user.heightCm,
      );
      if (computed != null && computed > 0) return computed;
    }
    if (latestBmiMetric != null && latestBmiMetric.value > 0) {
      return latestBmiMetric.value;
    }
    if (user != null && user.bmi > 0) {
      return user.bmi;
    }
    return null;
  }

  static ({String label, bool isStrengthOrSkill}) _classifyWorkouts(
    List<WorkoutLog> logs,
  ) {
    var hasAiCamera = false;
    var hasStreetLifting = false;
    var hasCalisthenics = false;
    var hasStrengthCategory = false;

    for (final log in logs) {
      final combined =
          '${log.workoutName} ${log.category} ${log.note}'.toLowerCase();
      if (combined.contains('ai camera') ||
          combined.contains('ai coach camera')) {
        hasAiCamera = true;
      }
      if (combined.contains('street-lifting') ||
          combined.contains('street lifting') ||
          combined.contains('weighted') ||
          combined.contains('+kg') ||
          combined.contains('tạ đeo')) {
        hasStreetLifting = true;
      }
      if (combined.contains('calisthenics') ||
          combined.contains('front lever') ||
          combined.contains('planche') ||
          combined.contains('muscle up') ||
          combined.contains('emom') ||
          combined.contains('amrap') ||
          combined.contains('tabata') ||
          log.category == 'Kỹ năng') {
        hasCalisthenics = true;
      }
      if (log.category.contains('Ngực') ||
          log.category.contains('Lưng') ||
          log.category.contains('Chân') ||
          log.category.contains('Tăng cơ') ||
          log.category.contains('Push') ||
          log.category.contains('Pull')) {
        hasStrengthCategory = true;
      }
    }

    if (hasAiCamera) {
      return (label: 'AI Camera', isStrengthOrSkill: true);
    }
    if (hasStreetLifting) {
      return (label: 'Street-Lifting', isStrengthOrSkill: true);
    }
    if (hasCalisthenics) {
      return (label: 'Calisthenics', isStrengthOrSkill: true);
    }
    if (hasStrengthCategory) {
      return (label: 'Tập sức mạnh', isStrengthOrSkill: true);
    }
    return (label: 'Tập luyện chung', isStrengthOrSkill: false);
  }
}
