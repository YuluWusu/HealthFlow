import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthcare/data/account_store.dart';
import 'package:healthcare/data/app_scope.dart';
import 'package:healthcare/data/auth_repository.dart';
import 'package:healthcare/data/auth_scope.dart';
import 'package:healthcare/data/health_repository.dart';
import 'package:healthcare/data/nutrition_repository.dart';
import 'package:healthcare/data/step_tracker.dart';
import 'package:healthcare/data/workout_repository.dart';
import 'package:healthcare/features/meal_planner/models/meal_planner_profile.dart';
import 'package:healthcare/features/meal_planner/models/smart_recipe.dart';
import 'package:healthcare/features/meal_planner/screens/meal_plan_result_screen.dart';
import 'package:healthcare/features/meal_planner/services/smart_meal_planner_engine.dart';
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:healthcare/models/user.dart';
import 'package:healthcare/models/workout.dart';
import 'package:healthcare/screens/water_screen.dart';
import 'package:healthcare/services/cross_module_intelligence.dart';
import 'package:healthcare/widgets/workout_readiness_banner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 17, 15, 0);

  User makeUser({double weightKg = 60}) {
    return User(
      id: 'user-1',
      fullName: 'Trần Minh Quân',
      email: 'quan@example.com',
      passwordHash: 'hash',
      heightCm: 170,
      weightKg: weightKg,
      dailyCalorieGoal: 2000,
      createdAt: DateTime(2026, 1, 1),
    );
  }

  SmartRecipe makeRecipe({
    required String id,
    required String name,
    String description = '',
    double protein = 18,
    double carbs = 40,
    double fiber = 2,
    List<String> diets = const ['none'],
    List<String> vibes = const ['family'],
    List<String> tags = const [],
  }) {
    return SmartRecipe(
      id: id,
      name: name,
      description: description,
      meals: const ['lunch', 'dinner'],
      caloriesPerServing: 450,
      protein: protein,
      carbs: carbs,
      fat: 12,
      fiber: fiber,
      diets: diets,
      vibes: vibes,
      ingredientTags: tags,
    );
  }

  const baseProfile = MealPlannerProfile(
    selectedDays: [1],
    selectedMeals: ['lunch'],
    vibes: ['family'],
  );

  group('SmartMealPlannerEngine liên thông HolisticProfileSnapshot', () {
    test('lowSodiumPriority ưu tiên món thanh đạm, trừ điểm món chiên mặn và gắn tag huyết áp', () {
      final lightRecipe = makeRecipe(
        id: 'light-steamed',
        name: 'Cá hấp gừng thanh đạm',
        diets: const ['none', 'eat_clean'],
        vibes: const ['family', 'fresh'],
      );
      final saltyRecipe = makeRecipe(
        id: 'salty-fried',
        name: 'Ba chỉ kho mặn chiên giòn',
        description: 'Kho tiêu mặn ăn với cơm trắng',
        tags: const ['fish_sauce'],
      );

      final holistic = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(),
        metrics: [
          HealthMetric(
            id: 'bp-1',
            userId: 'user-1',
            type: HealthMetricType.bloodPressure,
            value: 142,
            valueSecondary: 92,
            recordedAt: now,
          ),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 1200,
          protein: 60,
          carbs: 150,
          fat: 35,
          calorieGoal: 2000,
        ),
        now: now,
      );

      final lightScore = SmartMealPlannerEngine.scoreRecipe(
        recipe: lightRecipe,
        profile: baseProfile,
        mealType: 'lunch',
        holistic: holistic,
      );
      final saltyScore = SmartMealPlannerEngine.scoreRecipe(
        recipe: saltyRecipe,
        profile: baseProfile,
        mealType: 'lunch',
        holistic: holistic,
      );

      expect(lightScore, greaterThan(saltyScore));
      expect(
        SmartMealPlannerEngine.holisticTagsFor(lightRecipe, holistic),
        contains('Tốt cho huyết áp'),
      );

      final plan = SmartMealPlannerEngine.generate(
        catalog: [saltyRecipe, lightRecipe],
        profile: baseProfile,
        holistic: holistic,
      );
      expect(plan.days.first.meals.first.recipe.id, 'light-steamed');
      expect(
        plan.days.first.meals.first.holisticTags,
        contains('Tốt cho huyết áp'),
      );
      expect(plan.holisticHighlights, isNotEmpty);
    });

    test('lowSugarPriority ưu tiên món giàu xơ ít đường và gắn tag kiểm soát đường huyết', () {
      final fiberRich = makeRecipe(
        id: 'fiber-bowl',
        name: 'Cơm gạo lứt ức gà bông cải',
        protein: 32,
        carbs: 32,
        fiber: 6.5,
        diets: const ['none', 'eat_clean'],
      );
      final sweetHighCarb = makeRecipe(
        id: 'sweet-carb',
        name: 'Chè bánh ngọt caramel sữa đặc',
        carbs: 78,
        fiber: 1.0,
      );

      final holistic = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(),
        metrics: [
          HealthMetric(
            id: 'glu-1',
            userId: 'user-1',
            type: HealthMetricType.bloodGlucose,
            value: 132,
            recordedAt: now,
          ),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 1300,
          protein: 65,
          carbs: 150,
          fat: 40,
          calorieGoal: 2000,
        ),
        now: now,
      );

      final fiberScore = SmartMealPlannerEngine.scoreRecipe(
        recipe: fiberRich,
        profile: baseProfile,
        mealType: 'lunch',
        holistic: holistic,
      );
      final sweetScore = SmartMealPlannerEngine.scoreRecipe(
        recipe: sweetHighCarb,
        profile: baseProfile,
        mealType: 'lunch',
        holistic: holistic,
      );

      expect(fiberScore, greaterThan(sweetScore));
      expect(
        SmartMealPlannerEngine.holisticTagsFor(fiberRich, holistic),
        contains('Kiểm soát đường huyết'),
      );

      final plan = SmartMealPlannerEngine.generate(
        catalog: [sweetHighCarb, fiberRich],
        profile: baseProfile,
        holistic: holistic,
      );
      expect(plan.days.first.meals.first.recipe.id, 'fiber-bowl');
      expect(
        plan.holisticHighlights.any((h) => h.contains('kiểm soát đường huyết')),
        isTrue,
      );
    });

    test('tập Street-Lifting ưu tiên món giàu đạm phục hồi và hiển thị banner ở MealPlanResultScreen', () async {
      final highProtein = makeRecipe(
        id: 'hp-beef',
        name: 'Bò áp chảo khoai lang',
        protein: 36,
        carbs: 38,
        fiber: 4.0,
        vibes: const ['family', 'high_protein'],
      );
      final lowProtein = makeRecipe(
        id: 'lp-noodle',
        name: 'Mì xào rau củ',
        protein: 10,
        carbs: 55,
        fiber: 2.5,
      );

      final holistic = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(),
        metrics: const [],
        nutritionSummary: const NutritionSummary(
          calories: 1400,
          protein: 70,
          carbs: 160,
          fat: 45,
          calorieGoal: 2000,
        ),
        todayWorkouts: [
          WorkoutLog(
            id: 'sl-1',
            userId: 'user-1',
            workoutId: 'sl',
            workoutName: 'Street-Lifting Pull-up (+15kg)',
            minutes: 50,
            caloriesBurned: 380,
            completedAt: now,
            category: 'Kỹ năng',
            intensity: WorkoutIntensity.intense,
          ),
        ],
        now: now,
      );

      final plan = SmartMealPlannerEngine.generate(
        catalog: [lowProtein, highProtein],
        profile: baseProfile,
        holistic: holistic,
      );

      expect(plan.days.first.meals.first.recipe.id, 'hp-beef');
      expect(
        plan.days.first.meals.first.holisticTags,
        contains('Giàu đạm phục hồi'),
      );
      expect(
        plan.holisticHighlights.any((h) => h.contains('giàu đạm phục hồi')),
        isTrue,
      );
    });

    testWidgets('MealPlanResultScreen hiển thị banner ưu tiên đạm và tag món ăn', (tester) async {
      final highProtein = makeRecipe(
        id: 'hp-chicken',
        name: 'Ức gà áp chảo',
        protein: 34,
        vibes: const ['family', 'high_protein'],
      );
      final holistic = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(),
        metrics: const [],
        nutritionSummary: const NutritionSummary(
          calories: 1400,
          protein: 70,
          carbs: 160,
          fat: 45,
          calorieGoal: 2000,
        ),
        todayWorkouts: [
          WorkoutLog(
            id: 'sl-2',
            userId: 'user-1',
            workoutId: 'sl',
            workoutName: 'Street-Lifting Dip (+10kg)',
            minutes: 45,
            caloriesBurned: 340,
            completedAt: now,
            category: 'Kỹ năng',
            intensity: WorkoutIntensity.intense,
          ),
        ],
        now: now,
      );

      final plan = SmartMealPlannerEngine.generate(
        catalog: [highProtein],
        profile: baseProfile,
        holistic: holistic,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MealPlanResultScreen(initialPlan: plan),
        ),
      );
      await tester.pump();

      expect(
        find.text('Cá nhân hóa theo Sức khỏe & Tập luyện hôm nay', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.textContaining('giàu đạm phục hồi', skipOffstage: false), findsWidgets);
    });
  });

  group('WorkoutReadinessBanner UI', () {
    testWidgets('hiển thị cảnh báo cụ thể khi ngủ < 6h, huyết áp cao và nạp calo thấp', (tester) async {
      final holistic = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(),
        metrics: [
          HealthMetric(
            id: 'sleep-1',
            userId: 'user-1',
            type: HealthMetricType.sleep,
            value: 5.0,
            recordedAt: now,
          ),
          HealthMetric(
            id: 'bp-2',
            userId: 'user-1',
            type: HealthMetricType.bloodPressure,
            value: 145,
            valueSecondary: 92,
            recordedAt: now,
          ),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 500,
          protein: 20,
          carbs: 60,
          fat: 15,
          calorieGoal: 2000,
        ),
        now: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: WorkoutReadinessBanner(
                readiness: holistic.workoutReadiness,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Thể lực hôm nay'), findsOneWidget);
      expect(find.textContaining('Ưu tiên phục hồi'), findsOneWidget);
      expect(find.textContaining('Street-Lifting'), findsOneWidget);
      expect(find.textContaining('Valsalva'), findsOneWidget);
      expect(find.textContaining('ăn nhẹ tinh bột'), findsOneWidget);
    });

    testWidgets('hiển thị khuyến khích tập đúng giáo án / AI Coach Camera khi trạng thái tốt', (tester) async {
      final holistic = CrossModuleIntelligenceEngine.analyzeRaw(
        user: makeUser(),
        metrics: [
          HealthMetric(
            id: 'sleep-2',
            userId: 'user-1',
            type: HealthMetricType.sleep,
            value: 8.0,
            recordedAt: now,
          ),
          HealthMetric(
            id: 'hr-1',
            userId: 'user-1',
            type: HealthMetricType.heartRate,
            value: 66,
            recordedAt: now,
          ),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 1400,
          protein: 75,
          carbs: 170,
          fat: 45,
          calorieGoal: 2000,
        ),
        now: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: WorkoutReadinessBanner(
                readiness: holistic.workoutReadiness,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Thể lực hôm nay'), findsOneWidget);
      expect(find.textContaining('Sẵn sàng cao'), findsOneWidget);
      expect(find.textContaining('camera tập luyện'), findsOneWidget);
    });
  });

  group('WaterScreen tách mục tiêu nền + bù vận động', () {
    testWidgets('hiển thị mục tiêu nền 33ml/kg cộng lượng bù vận động hôm nay', (tester) async {
      SharedPreferences.setMockInitialValues({});
      AuthRepository.simulatedLatency = Duration.zero;

      final auth = AuthRepository();
      await auth.login(
        email: InMemoryAccountStore.demoEmail,
        password: InMemoryAccountStore.demoPassword,
      );
      await auth.updateProfile(weightKg: 60);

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
      addTearDown(auth.dispose);

      await nutrition.loadDay(
        userId: auth.currentUser!.id,
        calorieGoal: 2000,
      );
      await workout.loadForUser(auth.currentUser!.id, seedIfEmpty: false);
      await workout.addManualLog(
        userId: auth.currentUser!.id,
        workoutName: 'Calisthenics Push',
        category: 'Ngực',
        minutes: 60,
        intensity: WorkoutIntensity.moderate,
        userWeightKg: 60,
      );

      await tester.pumpWidget(
        AuthScope(
          repository: auth,
          child: AppScope(
            data: appData,
            child: const MaterialApp(
              home: WaterScreen(),
            ),
          ),
        ),
      );
      await tester.pump();

      // 60 kg * 33 ml/kg = 2000 ml (2,0 L) + 60 phút tập = +500 ml => 2,5 L.
      expect(find.textContaining('/ 2,5 L'), findsOneWidget);
      expect(
        find.text('Mục tiêu nền 2,0 L (33 ml/kg) + bù vận động +500 ml'),
        findsOneWidget,
      );
    });
  });
}
