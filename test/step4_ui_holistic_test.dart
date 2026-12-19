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
import 'package:healthcare/models/health_metric.dart';
import 'package:healthcare/models/nutrition.dart';
import 'package:healthcare/models/user.dart';
import 'package:healthcare/models/workout.dart';
import 'package:healthcare/screens/health_standardized_screen.dart';
import 'package:healthcare/screens/home_screen.dart';
import 'package:healthcare/services/cross_module_intelligence.dart';
import 'package:healthcare/theme/app_theme.dart';
import 'package:healthcare/utils/health_rule_engine.dart';
import 'package:healthcare/widgets/holistic_loop_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 17, 15, 0);
  late HealthRuleEngine preloadedEngine;

  setUpAll(() async {
    preloadedEngine = await HealthRuleEngine.load();
  });

  group('HolisticLoopCard UI & Light/Dark Mode', () {
    testWidgets('hiển thị 3 node liên kết, tối đa 2 insight và kích hoạt callback', (tester) async {
      final user = User(
        id: 'u-1',
        fullName: 'Nguyễn Minh',
        email: 'minh@example.com',
        passwordHash: 'h',
        heightCm: 170,
        weightKg: 70,
        dailyCalorieGoal: 2000,
        createdAt: DateTime(2026, 1, 1),
      );

      final snapshot = CrossModuleIntelligenceEngine.analyzeRaw(
        user: user,
        metrics: [
          HealthMetric(
            id: 'bp-1',
            userId: user.id,
            type: HealthMetricType.bloodPressure,
            value: 142,
            valueSecondary: 92,
            recordedAt: now,
          ),
        ],
        nutritionSummary: const NutritionSummary(
          calories: 1200,
          protein: 65,
          carbs: 150,
          fat: 35,
          calorieGoal: 2000,
        ),
        todayWorkouts: [
          WorkoutLog(
            id: 'w-1',
            userId: user.id,
            workoutId: 'ai-1',
            workoutName: 'AI Camera: Push-up',
            minutes: 30,
            caloriesBurned: 240,
            completedAt: now,
            category: 'Ngực',
            intensity: WorkoutIntensity.intense,
          ),
        ],
        now: now,
      );

      int? tappedTab;
      var mealPlannerOpened = false;

      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        tappedTab = null;
        mealPlannerOpened = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: HolisticLoopCard(
                  snapshot: snapshot,
                  onNavigateTab: (tab) => tappedTab = tab,
                  onOpenMealPlanner: () => mealPlannerOpened = true,
                ),
              ),
            ),
          ),
        );

        expect(find.text('Vòng Tuần Hoàn Sức Khỏe Hôm Nay'), findsOneWidget);
        expect(find.text('100% Offline AI'), findsOneWidget);
        expect(find.text('Sức khỏe'), findsOneWidget);
        expect(find.text('Dinh dưỡng'), findsOneWidget);
        expect(find.text('Tập luyện'), findsOneWidget);
        expect(find.text('1200/2000 kcal'), findsOneWidget);
        expect(find.text('Đốt 240 kcal · 30p'), findsOneWidget);

        await tester.tap(find.text('Tập luyện'));
        expect(tappedTab, 2);

        await tester.tap(find.text('Gợi ý thực đơn ít muối'));
        expect(mealPlannerOpened, isTrue);
      }
    });
  });

  group('HomeScreen phản ứng tức thì qua Listenable.merge', () {
    testWidgets('cập nhật HolisticLoopCard ngay khi thêm PPG nhịp tim, bữa ăn và buổi tập AI Camera', (tester) async {
      SharedPreferences.setMockInitialValues({});
      AuthRepository.simulatedLatency = Duration.zero;

      final auth = AuthRepository();
      await auth.login(
        email: InMemoryAccountStore.demoEmail,
        password: InMemoryAccountStore.demoPassword,
      );
      final user = auth.currentUser!;

      final appData = AppData(
        health: HealthRepository(),
        nutrition: NutritionRepository(),
        workout: WorkoutRepository(),
        steps: StepTracker(),
      );
      addTearDown(appData.dispose);
      addTearDown(auth.dispose);

      await appData.health.load(user.id, heightCm: user.heightCm, seedIfEmpty: false);
      await appData.nutrition.loadDay(
        userId: user.id,
        calorieGoal: user.dailyCalorieGoal,
      );
      await appData.workout.loadForUser(user.id, seedIfEmpty: false);

      await tester.pumpWidget(
        AuthScope(
          repository: auth,
          child: AppScope(
            data: appData,
            child: const MaterialApp(
              home: HomeScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Vòng Tuần Hoàn Sức Khỏe Hôm Nay'), findsOneWidget);
      expect(find.text('Đốt 0 kcal · 0p'), findsOneWidget);

      // Ghi nhận thêm cân nặng + đo PPG nhịp tim + ghi bữa ăn + ghi buổi tập AI Camera.
      await appData.health.addMetric(
        HealthMetric(
          id: 'hr-ppg-1',
          userId: user.id,
          type: HealthMetricType.heartRate,
          value: 74,
          recordedAt: DateTime.now(),
          note: 'Đo bằng camera (PPG) · HRV 42 ms',
        ),
        heightCm: user.heightCm,
      );
      await appData.nutrition.addFood(
        userId: user.id,
        food: const FoodItem(
          id: 'f-test',
          name: 'Ức gà luộc',
          category: FoodCategory.vietnamese,
          calories: 320,
          protein: 35,
          carbs: 0,
          fat: 5,
          servingLabel: '1 phần',
        ),
        slot: MealSlot.lunch,
        calorieGoal: user.dailyCalorieGoal,
      );
      await appData.workout.addManualLog(
        userId: user.id,
        workoutName: 'AI Camera: Push-up',
        category: 'Ngực',
        minutes: 25,
        intensity: WorkoutIntensity.intense,
        customCalories: 210,
      );
      await tester.pump();

      expect(
        find.text('320/${user.dailyCalorieGoal} kcal'),
        findsWidgets,
      );
      expect(find.text('Đốt 210 kcal · 25p'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('HealthStandardizedScreen', () {
    testWidgets('tự động tính và điền sẵn tuổi từ birthDate trong AuthScope và hiển thị khuyến cáo mới', (tester) async {
      SharedPreferences.setMockInitialValues({});
      AuthRepository.simulatedLatency = Duration.zero;

      final auth = AuthRepository();
      await auth.login(
        email: InMemoryAccountStore.demoEmail,
        password: InMemoryAccountStore.demoPassword,
      );
      final dob = DateTime(1996, 1, 1);
      await auth.updateProfile(birthDate: dob);
      final expectedAge = auth.currentUser!.age;

      addTearDown(auth.dispose);

      await tester.pumpWidget(
        AuthScope(
          repository: auth,
          child: MaterialApp(
            home: HealthStandardizedScreen(
              initialEngine: preloadedEngine,
              metrics: [
                HealthMetric(
                  id: 'bp-s1',
                  userId: auth.currentUser!.id,
                  type: HealthMetricType.bloodPressure,
                  value: 118,
                  valueSecondary: 76,
                  recordedAt: now,
                ),
                HealthMetric(
                  id: 'hr-s1',
                  userId: auth.currentUser!.id,
                  type: HealthMetricType.heartRate,
                  value: 72,
                  recordedAt: now,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Tuổi tự động điền từ birthDate và giữ nguyên khi chuyển sang chỉ số khác.
      expect(find.widgetWithText(TextField, '$expectedAge'), findsOneWidget);
      expect(
        find.text('Tự động tính từ ngày sinh trong hồ sơ (có thể chỉnh sửa).'),
        findsOneWidget,
      );

      await tester.tap(find.byType(DropdownButton<HealthMetricType>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Nhịp tim').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.widgetWithText(TextField, '$expectedAge'), findsOneWidget);
      final disclaimerFinder = find.text(
        'Kết quả đối chiếu theo tài liệu tham chiếu công khai nhằm mục đích giáo dục sức khỏe, không thay thế chẩn đoán bác sĩ.',
      );
      await tester.scrollUntilVisible(
        disclaimerFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(disclaimerFinder, findsOneWidget);
    });

    testWidgets('khi chưa có birthDate thì để trống ô tuổi để nhập tay', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: HealthStandardizedScreen(
            initialEngine: preloadedEngine,
            metrics: [
              HealthMetric(
                id: 'bp-s2',
                userId: 'u-anon',
                type: HealthMetricType.bloodPressure,
                value: 120,
                valueSecondary: 80,
                recordedAt: now,
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final helperFinder = find.text(
        'Nhập tuổi (chưa cập nhật ngày sinh trong hồ sơ).',
      );
      await tester.scrollUntilVisible(
        helperFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(helperFinder, findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller?.text, isEmpty);
    });
  });
}
