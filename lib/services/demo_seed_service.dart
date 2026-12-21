import '../data/app_scope.dart';
import '../data/auth_repository.dart';
import '../features/meal_planner/models/meal_planner_profile.dart';
import '../models/health_metric.dart';
import '../models/nutrition.dart';
import '../models/user.dart';
import '../models/workout.dart';
import 'adaptive_goal_engine.dart';

/// Nạp bộ dữ liệu mẫu thực tế xuyên suốt cả 3 module (Sức khỏe 21 ngày,
/// Dinh dưỡng 7 ngày món Việt + nước + hồ sơ Smart Meal Planner,
/// Tập luyện 10 buổi + giáo án tự tạo) để người dùng trải nghiệm hoặc demo ngay.
class DemoSeedService {
  const DemoSeedService._();

  static const List<FoodItem> _vnFoods = [
    FoodItem(
      id: 'demo-pho-ga',
      name: 'Phở gà ít béo',
      category: FoodCategory.vietnamese,
      calories: 380,
      protein: 28,
      carbs: 48,
      fat: 8,
      servingLabel: '1 tô',
      sugar: 3,
      sodium: 680,
      fiber: 3,
    ),
    FoodItem(
      id: 'demo-banh-mi-trung',
      name: 'Bánh mì ốp la rau dưa',
      category: FoodCategory.vietnamese,
      calories: 340,
      protein: 15,
      carbs: 42,
      fat: 12,
      servingLabel: '1 ổ',
      sugar: 4,
      sodium: 520,
      fiber: 3.5,
    ),
    FoodItem(
      id: 'demo-com-uc-ga',
      name: 'Cơm gạo lứt ức gà áp chảo',
      category: FoodCategory.vietnamese,
      calories: 470,
      protein: 40,
      carbs: 49,
      fat: 11,
      servingLabel: '1 phần',
      sugar: 2.5,
      sodium: 410,
      fiber: 6,
    ),
    FoodItem(
      id: 'demo-bun-thit-nuong',
      name: 'Bún thịt nướng rau sống',
      category: FoodCategory.vietnamese,
      calories: 490,
      protein: 27,
      carbs: 62,
      fat: 14,
      servingLabel: '1 tô',
      sugar: 8,
      sodium: 740,
      fiber: 4.5,
    ),
    FoodItem(
      id: 'demo-canh-chua-ca',
      name: 'Cơm trắng cá lóc kho tộ & canh chua',
      category: FoodCategory.vietnamese,
      calories: 460,
      protein: 32,
      carbs: 54,
      fat: 11,
      servingLabel: '1 bữa',
      sugar: 6,
      sodium: 690,
      fiber: 4,
    ),
    FoodItem(
      id: 'demo-sua-chua-trai-cay',
      name: 'Sữa chua Hy Lạp & chuối',
      category: FoodCategory.other,
      calories: 185,
      protein: 12,
      carbs: 24,
      fat: 4.5,
      servingLabel: '1 hũ',
      sugar: 11,
      sodium: 75,
      fiber: 2.5,
    ),
    FoodItem(
      id: 'demo-salad-ca-ngu',
      name: 'Salad cá ngừ trứng luộc',
      category: FoodCategory.other,
      calories: 290,
      protein: 28,
      carbs: 12,
      fat: 14,
      servingLabel: '1 đĩa',
      sugar: 3,
      sodium: 360,
      fiber: 5,
    ),
  ];

  /// Kiểm tra nếu tài khoản demo còn trống dữ liệu thì tự động nạp đầy đủ.
  static Future<void> ensureRichDemoData({
    required User user,
    required AppData appData,
    AuthRepository? auth,
    bool force = false,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // 1. Sức khỏe 21 ngày (cân nặng giảm dần có dao động tự nhiên, huyết áp, nhịp tim + HRV, giấc ngủ, đường huyết, bước chân)
    final hasEnoughHealth = appData.health.metrics.length >= 25;
    if (force || !hasEnoughHealth) {
      await _seedHealth21Days(user, appData, today);
    }

    // 2. Dinh dưỡng 7 ngày + hôm nay (sáng, trưa, phụ) + nước + MealPlannerProfile
    final hasTodayMeals = appData.nutrition.todayEntries.isNotEmpty;
    if (force || !hasTodayMeals) {
      await _seedNutrition7Days(user, appData, today);
    }

    // 3. Tập luyện 10 buổi (bao gồm 1 buổi hôm nay) + 2 giáo án tùy chỉnh
    final hasWorkouts = appData.workout.allLogs.length >= 5;
    if (force || !hasWorkouts) {
      await _seedWorkouts(user, appData, today);
    }

    // 4. Đồng bộ mục tiêu calo thích ứng nếu người dùng bấm "Nạp dữ liệu mẫu" thủ công
    if (force && auth != null) {
      final plan = AdaptiveGoalEngine.compute(user);
      await auth.updateProfile(
        healthGoal: user.healthGoal,
        dailyCalorieGoal: plan.recommendedCalorieGoal,
      );
      final updated = auth.currentUser;
      if (updated != null) {
        await appData.nutrition.syncWithUserProfile(
          updated,
          dietModeOverride: plan.dietMode,
        );
      }
    }
  }

  static Future<void> _seedHealth21Days(
    User user,
    AppData appData,
    DateTime today,
  ) async {
    // 4 mốc cân nặng trong 21 ngày (65.4 -> 63.8 kg)
    final weightDays = [20, 14, 7, 1];
    final weights = [65.4, 64.9, 64.3, 63.8];
    for (var i = 0; i < weightDays.length; i++) {
      final d = today.subtract(Duration(days: weightDays[i]));
      await appData.health.upsertQuiet(
        HealthMetric(
          id: 'demo_weight_${d.year}_${d.month}_${d.day}_${user.id}',
          userId: user.id,
          type: HealthMetricType.weight,
          value: weights[i],
          recordedAt: DateTime(d.year, d.month, d.day, 6, 40),
          note: 'Cân sáng sớm, bụng đói',
        ),
      );
    }

    // Giấc ngủ 14 ngày gần nhất (ổn định 6.5–8.0 giờ, có 1 đêm ngủ ngắn 5.5h để thấy hệ thống phản ứng)
    const sleepPattern = [
      7.5, 7.0, 6.5, 7.5, 8.0, 7.0, 6.0,
      7.5, 7.0, 6.5, 7.5, 7.0, 5.5, 7.5,
    ];
    for (var i = 0; i < sleepPattern.length; i++) {
      final dayAgo = sleepPattern.length - i;
      final d = today.subtract(Duration(days: dayAgo));
      await appData.health.upsertQuiet(
        HealthMetric(
          id: 'demo_sleep_${d.year}_${d.month}_${d.day}_${user.id}',
          userId: user.id,
          type: HealthMetricType.sleep,
          value: sleepPattern[i],
          recordedAt: DateTime(d.year, d.month, d.day, 6, 30),
          note: 'Xác nhận nhanh buổi sáng',
        ),
      );
    }

    // Nhịp tim nghỉ kèm HRV mỗi 2 ngày
    const hrValues = [74.0, 72.0, 70.0, 71.0, 69.0, 68.0, 69.0];
    const hrvValues = [42, 46, 51, 48, 54, 57, 55];
    for (var i = 0; i < hrValues.length; i++) {
      final d = today.subtract(Duration(days: (hrValues.length - i) * 2));
      await appData.health.upsertQuiet(
        HealthMetric(
          id: 'demo_hr_${d.year}_${d.month}_${d.day}_${user.id}',
          userId: user.id,
          type: HealthMetricType.heartRate,
          value: hrValues[i],
          recordedAt: DateTime(d.year, d.month, d.day, 7, 10),
          note: 'Đo sáng nghỉ 5p · HRV ${hrvValues[i]} ms',
        ),
      );
    }

    // Huyết áp 4 lần trong 21 ngày (có 1 lần hơi cao nhẹ để demo ràng buộc muối)
    final bpData = [
      (daysAgo: 18, sys: 122.0, dia: 78.0),
      (daysAgo: 12, sys: 124.0, dia: 80.0),
      (daysAgo: 6, sys: 119.0, dia: 76.0),
      (daysAgo: 1, sys: 118.0, dia: 75.0),
    ];
    for (final bp in bpData) {
      final d = today.subtract(Duration(days: bp.daysAgo));
      await appData.health.upsertQuiet(
        HealthMetric(
          id: 'demo_bp_${d.year}_${d.month}_${d.day}_${user.id}',
          userId: user.id,
          type: HealthMetricType.bloodPressure,
          value: bp.sys,
          valueSecondary: bp.dia,
          recordedAt: DateTime(d.year, d.month, d.day, 7, 25),
          note: 'Buổi sáng nghỉ ngơi',
        ),
      );
    }

    // Đường huyết đói 2 lần
    for (final item in const [
      (daysAgo: 15, val: 92.0),
      (daysAgo: 2, val: 88.0),
    ]) {
      final d = today.subtract(Duration(days: item.daysAgo));
      await appData.health.upsertQuiet(
        HealthMetric(
          id: 'demo_glu_${d.year}_${d.month}_${d.day}_${user.id}',
          userId: user.id,
          type: HealthMetricType.bloodGlucose,
          value: item.val,
          recordedAt: DateTime(d.year, d.month, d.day, 6, 55),
          note: 'Lúc đói sáng ≥8h',
        ),
      );
    }

    // Bước chân 7 ngày gần nhất
    const stepValues = [6820.0, 8450.0, 7210.0, 9320.0, 6100.0, 8890.0, 5640.0];
    for (var i = 0; i < stepValues.length; i++) {
      final dayAgo = stepValues.length - 1 - i;
      final d = today.subtract(Duration(days: dayAgo));
      final dateKey =
          '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
      await appData.health.upsertQuiet(
        HealthMetric(
          id: 'steps_${dateKey}_${user.id}',
          userId: user.id,
          type: HealthMetricType.steps,
          value: stepValues[i],
          recordedAt: dayAgo == 0
              ? DateTime.now()
              : DateTime(d.year, d.month, d.day, 22, 0),
          note: 'Nhật ký bước chân',
        ),
      );
    }

    await appData.health.load(
      user.id,
      heightCm: user.heightCm,
      seedIfEmpty: false,
    );
  }

  static Future<void> _seedNutrition7Days(
    User user,
    AppData appData,
    DateTime today,
  ) async {
    final calGoal = user.dailyCalorieGoal > 0 ? user.dailyCalorieGoal : 1750;

    // 6 ngày trước đó (mỗi ngày sáng + trưa + tối để biểu đồ thống kê đầy đặn)
    for (var daysAgo = 6; daysAgo >= 1; daysAgo--) {
      final d = today.subtract(Duration(days: daysAgo));
      await appData.nutrition.addFood(
        userId: user.id,
        food: _vnFoods[daysAgo % 2],
        slot: MealSlot.breakfast,
        calorieGoal: calGoal,
        eatenAt: DateTime(d.year, d.month, d.day, 7, 30),
      );
      await appData.nutrition.addFood(
        userId: user.id,
        food: _vnFoods[2 + (daysAgo % 2)],
        slot: MealSlot.lunch,
        calorieGoal: calGoal,
        eatenAt: DateTime(d.year, d.month, d.day, 12, 15),
      );
      await appData.nutrition.addFood(
        userId: user.id,
        food: _vnFoods[daysAgo.isEven ? 4 : 6],
        slot: MealSlot.dinner,
        calorieGoal: calGoal,
        eatenAt: DateTime(d.year, d.month, d.day, 18, 45),
      );
    }

    // Hôm nay: Sáng + Trưa + Bữa phụ (để lại bữa tối cho người dùng trải nghiệm thêm món!)
    await appData.nutrition.addFood(
      userId: user.id,
      food: _vnFoods[0], // Phở gà ít béo
      slot: MealSlot.breakfast,
      calorieGoal: calGoal,
      eatenAt: DateTime(today.year, today.month, today.day, 7, 30),
    );
    await appData.nutrition.addFood(
      userId: user.id,
      food: _vnFoods[2], // Cơm gạo lứt ức gà
      slot: MealSlot.lunch,
      calorieGoal: calGoal,
      eatenAt: DateTime(today.year, today.month, today.day, 12, 20),
    );
    await appData.nutrition.addFood(
      userId: user.id,
      food: _vnFoods[5], // Sữa chua Hy Lạp & chuối
      slot: MealSlot.snack,
      calorieGoal: calGoal,
      eatenAt: DateTime(today.year, today.month, today.day, 15, 40),
    );

    if (appData.nutrition.waterMl < 1000) {
      await appData.nutrition.addWater(
        userId: user.id,
        deltaMl: 1250 - appData.nutrition.waterMl,
      );
    }

    await appData.nutrition.saveMealPlannerProfile(
      MealPlannerProfile(
        adults: 1,
        children: 0,
        diet: 'eat_clean',
        hasCalorieGoal: true,
        dailyCalorieTarget: calGoal,
        budgetVnd: 420000,
        vibes: const ['quick_easy', 'healthy'],
        userId: user.id,
        updatedAt: DateTime.now(),
      ),
      userId: user.id,
    );

    await appData.nutrition.loadDay(userId: user.id, calorieGoal: calGoal);
  }

  static Future<void> _seedWorkouts(
    User user,
    AppData appData,
    DateTime today,
  ) async {
    final weight = user.weightKg > 0 ? user.weightKg : 63.8;
    final sessions = [
      (daysAgo: 12, name: 'Toàn thân cơ bản', cat: 'Toàn thân', mins: 35, met: 5.5),
      (daysAgo: 10, name: 'Đẩy ngực & Vai', cat: 'Ngực', mins: 30, met: 5.0),
      (daysAgo: 8, name: 'Đi bộ nhanh buổi sáng', cat: 'Cardio', mins: 40, met: 4.5),
      (daysAgo: 6, name: 'Lưng & Kéo xà hỗ trợ', cat: 'Lưng', mins: 35, met: 5.8),
      (daysAgo: 5, name: 'Chân & Mông săn chắc', cat: 'Chân', mins: 32, met: 5.5),
      (daysAgo: 3, name: 'Core & Plank bền bỉ', cat: 'Bụng', mins: 25, met: 4.2),
      (daysAgo: 2, name: 'Cardio đốt mỡ nhẹ', cat: 'Cardio', mins: 30, met: 6.0),
      (daysAgo: 1, name: 'Thân trên & Giãn cơ', cat: 'Toàn thân', mins: 38, met: 5.2),
      (daysAgo: 0, name: 'Hít đất & Squat tại nhà', cat: 'Toàn thân', mins: 28, met: 5.5),
    ];

    for (final s in sessions) {
      final d = today.subtract(Duration(days: s.daysAgo));
      await appData.workout.addManualLog(
        userId: user.id,
        workoutName: s.name,
        category: s.cat,
        minutes: s.mins,
        intensity: s.met >= 5.5
            ? WorkoutIntensity.intense
            : WorkoutIntensity.moderate,
        userWeightKg: weight,
        completedAt: DateTime(d.year, d.month, d.day, 17, 30),
        note: 'Buổi tập mẫu theo lộ trình cá nhân',
      );
    }

    if (appData.workout.customPlans.isEmpty) {
      await appData.workout.saveCustomPlan(
        userId: user.id,
        name: 'Giữ dáng 30 phút tại nhà',
        description: 'Gợi ý gọn nhẹ phù hợp sau giờ học hoặc làm việc',
        category: 'Toàn thân',
        intensity: WorkoutIntensity.moderate,
        restSeconds: 45,
        exercises: const [
          ConfiguredExercise(
            exerciseId: 'pushups',
            name: 'Hít đất cơ bản',
            reps: '12',
            imageAsset: 'assets/images/exercise/pushups.png',
            muscleGroup: 'Ngực',
            met: 5.0,
          ),
          ConfiguredExercise(
            exerciseId: 'squat',
            name: 'Squat trọng lượng cơ thể',
            reps: '15',
            imageAsset: 'assets/images/exercise/squat.png',
            muscleGroup: 'Chân',
            met: 5.5,
          ),
          ConfiguredExercise(
            exerciseId: 'plank',
            name: 'Plank giữ thẳng lưng',
            reps: '00:45',
            imageAsset: 'assets/images/exercise/plank.png',
            muscleGroup: 'Bụng',
            met: 3.8,
          ),
        ],
      );
      await appData.workout.saveCustomPlan(
        userId: user.id,
        name: 'Giãn cơ buổi tối 15 phút',
        description: 'Thả lỏng cổ vai gáy và hỗ trợ ngủ sâu hơn',
        category: 'Phục hồi',
        intensity: WorkoutIntensity.light,
        restSeconds: 20,
        exercises: const [
          ConfiguredExercise(
            exerciseId: 'arm_circles',
            name: 'Xoay khớp vai & giãn lưng',
            reps: '00:45',
            imageAsset: 'assets/images/exercise/arm_circles.png',
            muscleGroup: 'Toàn thân',
            met: 2.5,
          ),
        ],
      );
    }
  }
}
