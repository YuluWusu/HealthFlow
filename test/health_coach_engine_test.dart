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
import 'package:healthcare/screens/health_coach_screen.dart';
import 'package:healthcare/services/cross_module_intelligence.dart';
import 'package:healthcare/services/health_coach_engine.dart';
import 'package:healthcare/services/health_rag_service.dart';
import 'package:healthcare/utils/health_coach.dart';
import 'package:healthcare/utils/health_rule_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 17, 16, 0);
  late HealthRuleEngine ruleEngine;
  late HealthRagService ragService;

  setUpAll(() async {
    ruleEngine = await HealthRuleEngine.load();
    ragService = await HealthRagService.load();
  });

  User makeUser() => User(
        id: 'u-1',
        fullName: 'Lê Minh Khôi',
        email: 'khoi@example.com',
        passwordHash: 'hash',
        heightCm: 170,
        weightKg: 72,
        age: 28,
        dailyCalorieGoal: 2000,
        targetWeightKg: 66,
        createdAt: DateTime(2026, 1, 1),
      );

  CoachContext buildContext({
    List<HealthMetric>? metrics,
    int calories = 1200,
    int waterMl = 1000,
    List<WorkoutLog> todayWorkouts = const [],
  }) {
    final user = makeUser();
    final metricList = metrics ??
        [
          HealthMetric(
            id: 'w-old',
            userId: user.id,
            type: HealthMetricType.weight,
            value: 72.5,
            recordedAt: now.subtract(const Duration(days: 14)),
          ),
          HealthMetric(
            id: 'w-now',
            userId: user.id,
            type: HealthMetricType.weight,
            value: 72.0,
            recordedAt: now,
          ),
          HealthMetric(
            id: 'bp-1',
            userId: user.id,
            type: HealthMetricType.bloodPressure,
            value: 136,
            valueSecondary: 86,
            recordedAt: now,
          ),
          HealthMetric(
            id: 'glu-1',
            userId: user.id,
            type: HealthMetricType.bloodGlucose,
            value: 112,
            recordedAt: now,
          ),
          HealthMetric(
            id: 'sleep-1',
            userId: user.id,
            type: HealthMetricType.sleep,
            value: 5.5,
            recordedAt: now,
          ),
          HealthMetric(
            id: 'hr-1',
            userId: user.id,
            type: HealthMetricType.heartRate,
            value: 76,
            recordedAt: now,
            note: 'Đo bằng camera (PPG) · HRV 28 ms',
          ),
        ];

    final nutrition = NutritionSummary(
      calories: calories,
      protein: 65,
      carbs: 140,
      fat: 40,
      calorieGoal: 2000,
    );

    final holistic = CrossModuleIntelligenceEngine.analyzeRaw(
      user: user,
      metrics: metricList,
      nutritionSummary: nutrition,
      waterMl: waterMl,
      todayWorkouts: todayWorkouts,
      todaySteps: 4500,
      now: now,
    );

    return CoachContext(
      user: user,
      metrics: metricList,
      holistic: holistic,
      waterMl: waterMl,
      waterBaseGoalMl: 2400,
      ruleEngine: ruleEngine,
      ragService: ragService,
      now: now,
    );
  }

  group('LocalHolisticCoachEngine Intent Classifier & 8 nhóm câu hỏi', () {
    const engine = LocalHolisticCoachEngine();

    test('nhận diện đúng ý định tiếng Việt có dấu và không dấu', () {
      expect(
        LocalHolisticCoachEngine.classifyIntent('tong quan suc khoe hom nay'),
        CoachIntent.holisticOverview,
      );
      expect(
        LocalHolisticCoachEngine.classifyIntent('hom nay co nen tap nang khong'),
        CoachIntent.workoutReadiness,
      );
      expect(
        LocalHolisticCoachEngine.classifyIntent('tap xong an gi bu dam'),
        CoachIntent.nutritionAndPostWorkout,
      );
      expect(
        LocalHolisticCoachEngine.classifyIntent('tai sao can nang dung yen'),
        CoachIntent.weightForecast,
      );
      expect(
        LocalHolisticCoachEngine.classifyIntent('danh gia huyet ap va bmi'),
        CoachIntent.specificMetric,
      );
      expect(
        LocalHolisticCoachEngine.classifyIntent('can uong them bao nhieu nuoc'),
        CoachIntent.hydrationAndRecovery,
      );
    });

    test('(a) tổng quan sức khỏe hôm nay nêu điểm số, điểm yếu và thẻ ưu tiên', () {
      final reply = engine.respondSync(
        question: 'Tổng quan sức khỏe hôm nay thế nào?',
        context: buildContext(),
      );
      expect(reply.text, contains('Điểm sức khỏe:'));
      expect(reply.text, contains('Ưu tiên hành động'));
    });

    test('(b) tư vấn tập luyện đọc WorkoutReadiness, giấc ngủ < 6h và huyết áp', () {
      final recoveryReply = engine.respondSync(
        question: 'Hôm nay tôi nên tập gì, có nên tập nặng không?',
        context: buildContext(),
      );
      expect(recoveryReply.text, contains('Đánh giá sẵn sàng tập luyện'));
      expect(recoveryReply.text, contains('Valsalva'));
      expect(recoveryReply.action, CoachAction.breathing);

      final readyCtx = buildContext(
        metrics: [
          HealthMetric(
            id: 'sleep-ok',
            userId: 'u-1',
            type: HealthMetricType.sleep,
            value: 8.0,
            recordedAt: now,
          ),
          HealthMetric(
            id: 'hr-ok',
            userId: 'u-1',
            type: HealthMetricType.heartRate,
            value: 68,
            recordedAt: now,
          ),
        ],
      );
      final readyReply = engine.respondSync(
        question: 'Hôm nay tôi nên tập gì, có nên tập nặng không?',
        context: readyCtx,
      );
      expect(readyReply.action, CoachAction.openWorkout);
    });

    test('(c) tư vấn ăn gì & bù đạm hậu tập dẫn tới Smart Meal Planner', () {
      final ctx = buildContext(
        todayWorkouts: [
          WorkoutLog(
            id: 'wlog-1',
            userId: 'u-1',
            workoutId: 'sl',
            workoutName: 'Street-Lifting (+10kg)',
            minutes: 50,
            caloriesBurned: 360,
            completedAt: now,
            category: 'Kỹ năng',
            intensity: WorkoutIntensity.intense,
          ),
        ],
      );
      final reply = engine.respondSync(
        question: 'Hôm nay nên ăn gì và tập xong bù đạm ra sao?',
        context: ctx,
      );
      expect(reply.text, contains('Bù phục hồi vận động'));
      expect(reply.text, contains('Đạm phục hồi thêm'));
      expect(reply.action, CoachAction.openMealPlanner);
      expect(reply.sources, isNotEmpty);
    });

    test('(d) phân tích cân nặng dùng WeightForecast và cán cân calo', () {
      final reply = engine.respondSync(
        question: 'Tại sao cân nặng của tôi thay đổi hoặc đứng yên?',
        context: buildContext(),
      );
      expect(reply.text, contains('Hồi quy tuyến tính'));
      expect(reply.text, contains('72.0 kg'));
      expect(reply.text, contains('Cán cân hôm nay'));
    });

    test('(e) đánh giá chỉ số theo chuẩn y khoa trích nguồn RAG từ health_knowledge.json', () {
      final reply = engine.respondSync(
        question: 'Đánh giá huyết áp và đường huyết theo chuẩn y khoa',
        context: buildContext(),
      );
      expect(reply.text, contains('136/86 mmHg'));
      expect(reply.text, contains('112 mg/dL'));
      expect(reply.sources, anyOf(contains('WHO-01'), contains('ADA-01')));
    });

    test('(f) cân bằng nước uống tách nền 33ml/kg + bù vận động', () {
      final ctx = buildContext(
        waterMl: 1200,
        todayWorkouts: [
          WorkoutLog(
            id: 'wlog-2',
            userId: 'u-1',
            workoutId: 'run',
            workoutName: 'Calisthenics Push',
            minutes: 60,
            caloriesBurned: 350,
            completedAt: now,
            category: 'Ngực',
            intensity: WorkoutIntensity.moderate,
          ),
        ],
      );
      final reply = engine.respondSync(
        question: 'Hôm nay tôi cần uống thêm bao nhiêu nước?',
        context: ctx,
      );
      expect(reply.text, contains('2400 ml nền'));
      expect(reply.text, contains('500 ml bù vận động'));
      expect(reply.action, CoachAction.openWater);
    });

    test('(g) phát hiện dấu hiệu khẩn cấp qua câu hỏi lẫn ngưỡng chỉ số nguy cấp', () {
      final symptomReply = engine.respondSync(
        question: 'Tôi bị đau ngực và khó thở',
        context: buildContext(),
      );
      expect(symptomReply.urgent, isTrue);
      expect(symptomReply.text, contains('115'));

      final metricCrisisReply = engine.respondSync(
        question: 'Huyết áp của tôi hôm nay sao rồi?',
        context: buildContext(
          metrics: [
            HealthMetric(
              id: 'bp-crisis',
              userId: 'u-1',
              type: HealthMetricType.bloodPressure,
              value: 186,
              valueSecondary: 122,
              recordedAt: now,
            ),
          ],
        ),
      );
      expect(metricCrisisReply.urgent, isTrue);
      expect(metricCrisisReply.text, contains('186/122'));
    });

    test('(h) fallback vẫn giữ nguyên khả năng báo cáo tuần và huy hiệu', () {
      final weekly = engine.respondSync(
        question: 'Tóm tắt tuần này',
        context: buildContext(),
      );
      expect(weekly.text, contains('Báo cáo 7 ngày'));
    });
  });

  group('HolisticHealthCoachOrchestrator (Adapter / Fallback)', () {
    test('forceOffline = true bỏ qua Cloud hoàn toàn ngay cả khi Cloud khả dụng', () async {
      var cloudCalled = false;
      final orchestrator = HolisticHealthCoachOrchestrator(
        cloudEnhancer: CloudLlmEnhancer(
          isConfiguredFn: () => true,
          askFn: ({
            required String question,
            required String dataSummary,
            List<({bool fromUser, String text})> history = const [],
            bool completeResponse = false,
          }) async {
            cloudCalled = true;
            return 'Cloud response';
          },
        ),
      );

      final res = await orchestrator.ask(
        question: 'Hôm nay tôi nên tập gì?',
        context: buildContext(),
        forceOffline: true,
      );

      expect(cloudCalled, isFalse);
      expect(res.usedCloud, isFalse);
      expect(res.fallbackTriggered, isFalse);
      expect(res.reply.engineLabel, 'Offline');
    });

    test('lỗi mạng / timeout / 429 ở Cloud tự động rơi về LocalHolisticCoachEngine', () async {
      final orchestrator = HolisticHealthCoachOrchestrator(
        cloudEnhancer: CloudLlmEnhancer(
          isConfiguredFn: () => true,
          askFn: ({
            required String question,
            required String dataSummary,
            List<({bool fromUser, String text})> history = const [],
            bool completeResponse = false,
          }) async {
            throw Exception('HTTP 429 Too Many Requests');
          },
        ),
      );

      final res = await orchestrator.ask(
        question: 'Hôm nay nên ăn gì?',
        context: buildContext(),
        forceOffline: false,
      );

      expect(res.usedCloud, isFalse);
      expect(res.fallbackTriggered, isTrue);
      expect(res.reply.action, CoachAction.openMealPlanner);
      expect(res.reply.text, contains('Tư vấn dinh dưỡng liên thông'));
    });

    test('Cloud thành công giữ nguyên action, suggestions và sources từ tầng cục bộ', () async {
      final orchestrator = HolisticHealthCoachOrchestrator(
        cloudEnhancer: CloudLlmEnhancer(
          isConfiguredFn: () => true,
          askFn: ({
            required String question,
            required String dataSummary,
            List<({bool fromUser, String text})> history = const [],
            bool completeResponse = false,
          }) async =>
              'Câu trả lời diễn đạt mượt mà từ Cloud.',
        ),
      );

      final res = await orchestrator.ask(
        question: 'Đánh giá huyết áp theo chuẩn y khoa',
        context: buildContext(),
        forceOffline: false,
      );

      expect(res.usedCloud, isTrue);
      expect(res.fallbackTriggered, isFalse);
      expect(res.reply.text, 'Câu trả lời diễn đạt mượt mà từ Cloud.');
      expect(res.reply.sources, isNotEmpty);
    });
  });

  group('HealthCoachScreen Widget Tests', () {
    testWidgets('hiển thị Chế độ Tự chủ Cục bộ, công tắc mode và chạm Quick Chip trả lời ngay', (tester) async {
      SharedPreferences.setMockInitialValues({});
      AuthRepository.simulatedLatency = Duration.zero;

      final auth = AuthRepository();
      await auth.login(
        email: InMemoryAccountStore.demoEmail,
        password: InMemoryAccountStore.demoPassword,
      );
      final appData = AppData(
        health: HealthRepository(),
        nutrition: NutritionRepository(),
        workout: WorkoutRepository(),
        steps: StepTracker(),
      );
      addTearDown(appData.dispose);
      addTearDown(auth.dispose);

      await appData.health.load(auth.currentUser!.id, seedIfEmpty: true);
      await appData.nutrition.loadDay(
        userId: auth.currentUser!.id,
        calorieGoal: 2000,
      );
      await appData.workout.loadForUser(auth.currentUser!.id, seedIfEmpty: false);

      await tester.pumpWidget(
        AuthScope(
          repository: auth,
          child: AppScope(
            data: appData,
            child: const MaterialApp(
              home: HealthCoachScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Offline'),
        findsWidgets,
      );
      expect(find.byKey(const ValueKey('coach_mode_toggle')), findsOneWidget);

      final nutritionChip = find.text('Hôm nay nên ăn gì và tập xong bù đạm ra sao?');
      await tester.scrollUntilVisible(
        nutritionChip,
        150,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('coach_quick_chips')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.ensureVisible(nutritionChip);
      await tester.pumpAndSettle();
      expect(nutritionChip, findsOneWidget);
      await tester.tap(nutritionChip);
      await tester.pumpAndSettle();

      expect(find.text('Mở Thực đơn thông minh'), findsOneWidget);
    });
  });

  group('Batch 4 — AI Safety Gate, Citation Grounding & Timeout', () {
    test('cổng an toàn khẩn cấp kích hoạt ngay cả khi hỏi tập luyện không có từ khóa y tế', () {
      final crisisCtx = buildContext(
        metrics: [
          HealthMetric(
            id: 'bp-crisis',
            userId: 'u-1',
            type: HealthMetricType.bloodPressure,
            value: 186,
            valueSecondary: 122,
            recordedAt: now,
          ),
        ],
      );
      expect(
        LocalHolisticCoachEngine.classifyIntent(
          'Hôm nay tôi nên chạy bộ hay hít đất?',
          context: crisisCtx,
        ),
        CoachIntent.emergency,
      );
      final reply = const LocalHolisticCoachEngine().respondSync(
        question: 'Hôm nay tôi nên chạy bộ hay hít đất?',
        context: crisisCtx,
      );
      expect(reply.urgent, isTrue);
      expect(reply.text, contains('186/122'));
    });

    test('CloudLlmEnhancer gửi kèm RAG chunks <= 1500 ký tự và chỉ gắn nguồn thực sự đã gửi', () async {
      String? capturedSummary;
      final orchestrator = HolisticHealthCoachOrchestrator(
        cloudEnhancer: CloudLlmEnhancer(
          isConfiguredFn: () => true,
          askFn: ({
            required String question,
            required String dataSummary,
            List<({bool fromUser, String text})> history = const [],
            bool completeResponse = false,
          }) async {
            capturedSummary = dataSummary;
            return 'Câu trả lời đã được mở rộng.';
          },
        ),
      );

      final groundedRes = await orchestrator.ask(
        question: 'Đánh giá huyết áp và đường huyết theo chuẩn y khoa',
        context: buildContext(),
      );
      expect(groundedRes.usedCloud, isTrue);
      expect(capturedSummary, contains('Ngữ cảnh y khoa tham chiếu:'));
      expect(groundedRes.reply.sources, isNotEmpty);

      // Khi không có ragService/ruleEngine -> sources phải rỗng (không gắn BYT/WHO giả).
      final ungroundedCtx = CoachContext(
        user: makeUser(),
        metrics: buildContext().metrics,
        holistic: buildContext().holistic,
        now: now,
      );
      final ungroundedRes = await orchestrator.ask(
        question: 'Đánh giá huyết áp và đường huyết theo chuẩn y khoa',
        context: ungroundedCtx,
      );
      expect(ungroundedRes.usedCloud, isTrue);
      expect(ungroundedRes.reply.sources, isEmpty);
    });

    test('đánh giá từng chỉ số ghi rõ giả định ngữ cảnh mặc định & timeout 22s', () {
      expect(CloudLlmEnhancer().timeout, const Duration(seconds: 22));
      final reply = const LocalHolisticCoachEngine().respondSync(
        question: 'Đánh giá huyết áp và đường huyết theo chuẩn y khoa',
        context: buildContext(),
      );
      expect(reply.text, contains('giả định đo huyết áp nghỉ ngơi'));
      expect(reply.text, contains('giả định đo đường huyết lúc đói'));
    });
  });
}
