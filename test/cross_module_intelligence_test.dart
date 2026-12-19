import 'package:flutter_test/flutter_test.dart';

import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/health_repository.dart';
import 'package:healthcare/data/nutrition_repository.dart';
import 'package:healthcare/data/step_tracker.dart';
import 'package:healthcare/data/workout_repository.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:healthcare/models/user.dart';
import 'package:healthcare/models/workout.dart';
import 'package:healthcare/services/cross_module_intelligence.dart';
import 'package:healthcare/utils/health_assessor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 17, 14, 0);

  User makeUser({
    double heightCm = 170,
    double weightKg = 64,
    int dailyCalorieGoal = 2000,
    double? targetWeightKg,
  }) {
    return User(
      id: 'user-1',
      fullName: 'Nguyễn Văn An',
      email: 'an@example.com',
      passwordHash: 'hash',
      heightCm: heightCm,
      weightKg: weightKg,
      dailyCalorieGoal: dailyCalorieGoal,
      targetWeightKg: targetWeightKg,
      createdAt: DateTime(2026, 1, 1),
    );
  }

  HealthMetric metric(
    HealthMetricType type,
    double value, {
    double? valueSecondary,
    DateTime? at,
    String note = '',
  }) {
    return HealthMetric(
      id: '${type.storeName}-${(at ?? now).microsecondsSinceEpoch}',
      userId: 'user-1',
      type: type,
      value: value,
      valueSecondary: valueSecondary,
      recordedAt: at ?? now,
      note: note,
    );
  }

  WorkoutLog workoutLog({
    String name = 'Chạy bộ',
    String category = 'Tim mạch',
    int minutes = 45,
    int calories = 320,
    WorkoutIntensity intensity = WorkoutIntensity.moderate,
    String note = '',
    DateTime? at,
  }) {
    return WorkoutLog(
      id: 'log-${name.hashCode}-${(at ?? now).microsecondsSinceEpoch}',
      userId: 'user-1',
      workoutId: 'w-1',
      workoutName: name,
      minutes: minutes,
      caloriesBurned: calories,
      completedAt: at ?? now,
      category: category,
      intensity: intensity,
      note: note,
    );
  }

  group('Sức khỏe -> Dinh dưỡng & Tập luyện (Huyết áp)', () {
    test('huyết áp mức caution bật lowSodiumPriority, Valsalva warning', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(),
        metrics: [
          metric(HealthMetricType.bloodPressure, 125, valueSecondary: 78),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 1400,
          protein: 70,
          carbs: 170,
          fat: 45,
          calorieGoal: 2000,
        ),
        now: now,
      );

      final nc = snapshot.nutritionConstraints;
      expect(nc.lowSodiumPriority, isTrue);
      expect(nc.sodiumLimitMg, 1500);
      expect(nc.sodiumReason, contains('BYT'));
      expect(nc.sodiumReason, contains('WHO'));
      expect(nc.hasMedicalConstraints, isTrue);
      expect(snapshot.workoutReadiness.avoidValsalvaWarning, isTrue);
      expect(snapshot.workoutReadiness.score, lessThan(100));
    });

    test('huyết áp mức alert hạ trần readiness về recovery', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(),
        metrics: [
          metric(HealthMetricType.bloodPressure, 145, valueSecondary: 92),
          metric(HealthMetricType.sleep, 8.0),
          metric(HealthMetricType.heartRate, 68),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 1500,
          protein: 80,
          carbs: 180,
          fat: 50,
          calorieGoal: 2000,
        ),
        now: now,
      );

      expect(snapshot.nutritionConstraints.lowSodiumPriority, isTrue);
      expect(snapshot.nutritionConstraints.sodiumLimitMg, 1500);
      expect(snapshot.workoutReadiness.avoidValsalvaWarning, isTrue);
      expect(snapshot.workoutReadiness.level, ReadinessLevel.recovery);
    });
  });

  group('Đường huyết -> Dinh dưỡng & An toàn tập luyện', () {
    test('đường huyết đói cao (>= 100) bật lowSugarPriority và highFiberPriority', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(dailyCalorieGoal: 2000),
        metrics: [
          metric(HealthMetricType.bloodGlucose, 132),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 1200,
          protein: 60,
          carbs: 150,
          fat: 40,
          calorieGoal: 2000,
        ),
        now: now,
      );

      final nc = snapshot.nutritionConstraints;
      expect(nc.lowSugarPriority, isTrue);
      expect(nc.highFiberPriority, isTrue);
      expect(nc.sugarLimitG, 25);
      expect(nc.sugarReason, isNotNull);
      expect(snapshot.workoutReadiness.hypoglycemiaRiskWarning, isFalse);
    });

    test('đường huyết thấp (< 70) không bật lowSugarPriority mà cảnh báo tụt đường huyết', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(),
        metrics: [
          metric(HealthMetricType.bloodGlucose, 62),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 1300,
          protein: 60,
          carbs: 160,
          fat: 40,
          calorieGoal: 2000,
        ),
        now: now,
      );

      expect(snapshot.nutritionConstraints.lowSugarPriority, isFalse);
      expect(snapshot.workoutReadiness.hypoglycemiaRiskWarning, isTrue);
      expect(snapshot.workoutReadiness.level, ReadinessLevel.recovery);
    });
  });

  group('BMI -> Hướng điều chỉnh năng lượng', () {
    test('BMI thiếu cân (< 18.5) đề xuất surplus +250 kcal', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(heightCm: 170, weightKg: 49),
        metrics: const [],
        nutritionSummary: NutritionSummary.empty,
        now: now,
      );

      expect(snapshot.nutritionConstraints.bmiStatus.label, 'Thiếu cân');
      expect(snapshot.nutritionConstraints.energyDirection, EnergyDirection.surplus);
      expect(snapshot.nutritionConstraints.suggestedCalorieDeltaKcal, 250);
    });

    test('BMI bình thường (18.5-22.9) đề xuất maintain 0 kcal', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(heightCm: 170, weightKg: 62),
        metrics: const [],
        nutritionSummary: NutritionSummary.empty,
        now: now,
      );

      expect(snapshot.nutritionConstraints.bmiStatus.level, HealthLevel.normal);
      expect(snapshot.nutritionConstraints.energyDirection, EnergyDirection.maintain);
      expect(snapshot.nutritionConstraints.suggestedCalorieDeltaKcal, 0);
    });

    test('BMI thừa cân (23-24.9) đề xuất deficit -300 kcal', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(heightCm: 170, weightKg: 70),
        metrics: const [],
        nutritionSummary: NutritionSummary.empty,
        now: now,
      );

      expect(snapshot.nutritionConstraints.bmiStatus.label, 'Thừa cân');
      expect(snapshot.nutritionConstraints.energyDirection, EnergyDirection.deficit);
      expect(snapshot.nutritionConstraints.suggestedCalorieDeltaKcal, -300);
    });

    test('BMI béo phì (>= 25) đề xuất deficit -400 kcal', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(heightCm: 170, weightKg: 80),
        metrics: const [],
        nutritionSummary: NutritionSummary.empty,
        now: now,
      );

      expect(snapshot.nutritionConstraints.bmiStatus.label, 'Béo phì');
      expect(snapshot.nutritionConstraints.energyDirection, EnergyDirection.deficit);
      expect(snapshot.nutritionConstraints.suggestedCalorieDeltaKcal, -400);
    });
  });

  group('WorkoutReadiness (Ngủ, Nhịp tim/HRV, Nạp năng lượng)', () {
    test('trích xuất HRV từ ghi chú PPG chính xác', () {
      expect(
        CrossModuleIntelligenceEngine.parseHrvFromNote(
          'Đo bằng camera (PPG) · HRV 16 ms',
        ),
        16.0,
      );
      expect(CrossModuleIntelligenceEngine.parseHrvFromNote('Đo thủ công'), isNull);
    });

    test('ngủ < 6h + nhịp tim nhanh + HRV thấp + nạp < 40% calo khi tập nặng', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(dailyCalorieGoal: 2000),
        metrics: [
          metric(HealthMetricType.sleep, 5.2),
          metric(
            HealthMetricType.heartRate,
            106,
            note: 'Đo bằng camera (PPG) · HRV 16 ms',
          ),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 600,
          protein: 30,
          carbs: 70,
          fat: 20,
          calorieGoal: 2000,
        ),
        todayWorkouts: [
          workoutLog(
            name: 'HIIT đốt mỡ',
            intensity: WorkoutIntensity.intense,
            minutes: 40,
            calories: 380,
          ),
        ],
        now: now,
      );

      final r = snapshot.workoutReadiness;
      expect(r.sleepHours, 5.2);
      expect(r.restingHeartRateBpm, 106);
      expect(r.hrvMs, 16);
      expect(r.hypoglycemiaRiskWarning, isTrue);
      expect(r.level, ReadinessLevel.recovery);
      expect(r.score, lessThan(50));
      expect(r.factors.length, greaterThanOrEqualTo(4));
    });
  });

  group('Tập luyện -> Dinh dưỡng (PostWorkoutNutritionAdvice)', () {
    test('không tập luyện trả về advice rỗng và không đổi calorieGoal', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(dailyCalorieGoal: 2100),
        metrics: const [],
        nutritionSummary: const NutritionSummary(
          calories: 1100,
          protein: 55,
          carbs: 130,
          fat: 35,
          calorieGoal: 2100,
        ),
        now: now,
      );

      final p = snapshot.postWorkoutAdvice;
      expect(p.hasWorkoutToday, isFalse);
      expect(p.proteinBoostGrams, 0);
      expect(p.extraWaterMl, 0);
      expect(p.recoveryCaloriesKcal, 0);
      expect(snapshot.calorieGoal, 2100);
    });

    test('nhận diện Calisthenics / Street-Lifting / AI Camera và bù nước ~500ml/giờ', () {
      final caliSnapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(dailyCalorieGoal: 2200),
        metrics: const [],
        nutritionSummary: const NutritionSummary(
          calories: 1600,
          protein: 90,
          carbs: 180,
          fat: 50,
          calorieGoal: 2200,
        ),
        todayWorkouts: [
          workoutLog(
            name: 'AI Camera: Front Lever',
            category: 'Kỹ năng',
            minutes: 60,
            calories: 400,
            intensity: WorkoutIntensity.intense,
            note: 'AI Coach Camera · Giữ chuẩn 00:15',
          ),
        ],
        now: now,
      );

      final cali = caliSnapshot.postWorkoutAdvice;
      expect(cali.hasWorkoutToday, isTrue);
      expect(cali.dominantWorkoutType, 'AI Camera');
      expect(cali.isStrengthOrSkillFocused, isTrue);
      expect(cali.extraWaterMl, 500);
      expect(cali.proteinBoostGrams, inInclusiveRange(25, 35));
      expect(cali.recoveryCaloriesKcal, 260);
      expect(caliSnapshot.calorieGoal, 2200);

      final streetSnapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(dailyCalorieGoal: 2000),
        metrics: const [],
        nutritionSummary: const NutritionSummary(
          calories: 1500,
          protein: 80,
          carbs: 160,
          fat: 45,
          calorieGoal: 2000,
        ),
        todayWorkouts: [
          workoutLog(
            name: 'EMOM · Street-Lifting Pull-up (+15kg)',
            category: 'Kỹ năng',
            minutes: 45,
            calories: 350,
            intensity: WorkoutIntensity.intense,
          ),
        ],
        now: now,
      );

      expect(
        streetSnapshot.postWorkoutAdvice.dominantWorkoutType,
        'Street-Lifting',
      );
      expect(streetSnapshot.postWorkoutAdvice.extraWaterMl, 400);
    });
  });

  group('HolisticInsight sắp xếp ưu tiên và giới hạn tối đa 5 thẻ', () {
    test('giới hạn <= 5 thẻ và sắp xếp alert trước caution/info', () {
      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(
          heightCm: 170,
          weightKg: 82,
          dailyCalorieGoal: 2000,
          targetWeightKg: 68,
        ),
        metrics: [
          metric(
            HealthMetricType.weight,
            80,
            at: now.subtract(const Duration(days: 14)),
          ),
          metric(
            HealthMetricType.weight,
            82,
            at: now,
          ),
          metric(HealthMetricType.bloodPressure, 142, valueSecondary: 92),
          metric(HealthMetricType.bloodGlucose, 130),
          metric(HealthMetricType.sleep, 5.5),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 500,
          protein: 20,
          carbs: 60,
          fat: 15,
          calorieGoal: 2000,
        ),
        todayWorkouts: [
          workoutLog(
            name: 'Calisthenics Skill',
            category: 'Kỹ năng',
            minutes: 45,
            calories: 300,
            intensity: WorkoutIntensity.intense,
          ),
        ],
        now: now,
      );

      expect(snapshot.insights.length, inInclusiveRange(3, 5));
      for (var i = 0; i < snapshot.insights.length - 1; i++) {
        expect(
          snapshot.insights[i].severity.priority,
          greaterThanOrEqualTo(snapshot.insights[i + 1].severity.priority),
        );
      }
      expect(snapshot.insights.first.severity, InsightSeverity.alert);
    });
  });

  group('Tích hợp Repository & AppScope (fromScope / analyze)', () {
    test('đọc dữ liệu đồng bộ từ HealthRepository, NutritionRepository, WorkoutRepository, StepTracker', () async {
      final health = HealthRepository();
      final nutrition = NutritionRepository();
      final workout = WorkoutRepository();
      final steps = StepTracker();
      final appData = AppData(
        health: health,
        nutrition: nutrition,
        workout: workout,
        steps: steps,
      );
      addTearDown(appData.dispose);

      final user = makeUser(heightCm: 170, weightKg: 64, dailyCalorieGoal: 2000);
      await health.load(user.id, heightCm: user.heightCm, seedIfEmpty: false);
      await health.addMetric(
        metric(HealthMetricType.bloodPressure, 135, valueSecondary: 85),
        heightCm: user.heightCm,
      );
      await nutrition.loadCatalog();
      await nutrition.loadDay(userId: user.id, calorieGoal: user.dailyCalorieGoal);
      await workout.loadForUser(user.id, seedIfEmpty: false);
      await workout.addManualLog(
        userId: user.id,
        workoutName: 'Calisthenics Push',
        category: 'Ngực',
        minutes: 30,
        intensity: WorkoutIntensity.moderate,
        userWeightKg: user.weightKg,
        completedAt: now,
      );

      final snapshot = CrossModuleIntelligenceEngine.fromScope(
        user: user,
        appData: appData,
        now: now,
      );

      expect(snapshot.nutritionConstraints.lowSodiumPriority, isTrue);
      expect(snapshot.postWorkoutAdvice.hasWorkoutToday, isTrue);
      expect(snapshot.postWorkoutAdvice.dominantWorkoutType, 'Calisthenics');
      expect(snapshot.postWorkoutAdvice.extraWaterMl, 250);
      expect(snapshot.insights, isNotEmpty);
    });
  });
}
