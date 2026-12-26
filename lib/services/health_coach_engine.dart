import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/health_metric.dart';
import '../models/user.dart';
import '../utils/health_assessor.dart';
import '../utils/health_coach.dart';
import '../utils/health_correlations.dart';
import '../utils/health_rule_engine.dart';
import '../utils/health_score.dart';
import '../utils/weight_forecast.dart';
import 'cross_module_intelligence.dart';
import 'health_rag_service.dart';
import 'remote_coach_service.dart';

/// Ngữ cảnh đầy đủ cung cấp cho các chiến lược trả lời của Trợ lý Sức khỏe.
@immutable
class CoachContext {
  CoachContext({
    this.user,
    required List<HealthMetric> metrics,
    required this.holistic,
    this.waterMl = 0,
    this.waterBaseGoalMl = 2000,
    this.ruleEngine,
    this.ragService,
    DateTime? now,
  })  : metrics = List.unmodifiable(metrics),
        now = now ?? DateTime.now();

  final User? user;
  final List<HealthMetric> metrics;
  final HolisticProfileSnapshot holistic;
  final int waterMl;
  final int waterBaseGoalMl;
  final HealthRuleEngine? ruleEngine;
  final HealthRagService? ragService;
  final DateTime now;
}

/// Nhóm ý định được bộ phân loại cục bộ nhận diện.
enum CoachIntent {
  emergency,
  holisticOverview,
  workoutReadiness,
  nutritionAndPostWorkout,
  weightForecast,
  specificMetric,
  hydrationAndRecovery,
  generalFallback,
}

/// Giao diện Strategy chung cho tầng xử lý cục bộ và tầng mở rộng Cloud.
abstract class HealthCoachStrategy {
  String get id;
  String get displayName;

  Future<CoachReply?> respond({
    required String question,
    required CoachContext context,
    List<({bool fromUser, String text})> history = const [],
  });
}

/// Kết quả trả về từ bộ điều phối, ghi rõ đã dùng Cloud hay dự phòng cục bộ.
@immutable
class CoachResponse {
  const CoachResponse({
    required this.reply,
    required this.usedCloud,
    required this.fallbackTriggered,
  });

  final CoachReply reply;
  final bool usedCloud;
  final bool fallbackTriggered;
}

/// Bộ điều phối theo Strategy/Adapter Pattern:
/// 1. Luôn tính câu trả lời lõi qua [LocalHolisticCoachEngine] (100% Offline).
/// 2. Chỉ gọi [CloudLlmEnhancer] khi không khẩn cấp, không bật khóa Offline,
///    và Cloud khả dụng. Mọi lỗi mạng/timeout/429/500 tự rơi về câu trả lời cục bộ.
class HolisticHealthCoachOrchestrator {
  HolisticHealthCoachOrchestrator({
    LocalHolisticCoachEngine? localEngine,
    CloudLlmEnhancer? cloudEnhancer,
  })  : localEngine = localEngine ?? const LocalHolisticCoachEngine(),
        cloudEnhancer = cloudEnhancer ?? CloudLlmEnhancer();

  final LocalHolisticCoachEngine localEngine;
  final CloudLlmEnhancer? cloudEnhancer;

  Future<CoachResponse> ask({
    required String question,
    required CoachContext context,
    bool forceOffline = false,
    List<({bool fromUser, String text})> history = const [],
  }) async {
    final localReply = await localEngine.respond(
      question: question,
      context: context,
      history: history,
    );

    final enhancer = cloudEnhancer;
    if (localReply.urgent ||
        forceOffline ||
        enhancer == null ||
        !enhancer.isAvailable) {
      return CoachResponse(
        reply: localReply,
        usedCloud: false,
        fallbackTriggered: false,
      );
    }

    try {
      final cloudReply = await enhancer.respond(
        question: question,
        context: context,
        history: history,
      );
      if (cloudReply != null && cloudReply.text.trim().isNotEmpty) {
        return CoachResponse(
          reply: CoachReply(
            cloudReply.text.trim(),
            suggestions: localReply.suggestions,
            action: localReply.action,
            urgent: false,
            // Chỉ giữ nguồn thực sự đã được truyền trong prompt lên Cloud.
            sources: cloudReply.sources,
            engineLabel: enhancer.displayName,
          ),
          usedCloud: true,
          fallbackTriggered: false,
        );
      }
    } catch (_) {
      // Dự phòng im lặng về động cơ cục bộ.
    }

    return CoachResponse(
      reply: localReply,
      usedCloud: false,
      fallbackTriggered: true,
    );
  }
}

typedef CloudAskCallback = Future<String?> Function({
  required String question,
  required String dataSummary,
  List<({bool fromUser, String text})> history,
  bool completeResponse,
});

/// Tầng mở rộng diễn đạt tùy chọn qua Gemini API (Optional Cloud Enhancer).
class CloudLlmEnhancer implements HealthCoachStrategy {
  CloudLlmEnhancer({
    this.isConfiguredFn,
    this.askFn,
    this.timeout = const Duration(seconds: 22),
  });

  final bool Function()? isConfiguredFn;
  final CloudAskCallback? askFn;
  final Duration timeout;

  @override
  String get id => 'cloud_llm_enhancer';

  @override
  String get displayName => 'Online';

  bool get isAvailable =>
      isConfiguredFn != null ? isConfiguredFn!() : RemoteCoachService.isConfigured;

  @override
  Future<CoachReply?> respond({
    required String question,
    required CoachContext context,
    List<({bool fromUser, String text})> history = const [],
  }) async {
    if (!isAvailable) return null;

    final grounded =
        LocalHolisticCoachEngine.buildGroundedSummaryForPrompt(context);
    try {
      final Future<String?> future = askFn != null
          ? askFn!(
              question: question,
              dataSummary: grounded.summary,
              history: history,
              completeResponse: true,
            )
          : RemoteCoachService.ask(
              question: question,
              dataSummary: grounded.summary,
              history: history,
              completeResponse: true,
            );
      final text = await future.timeout(timeout);
      if (text == null || text.trim().isEmpty) return null;
      return CoachReply(
        text.trim(),
        sources: grounded.sourceIds,
        engineLabel: displayName,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Trợ lý Sức khỏe Cục bộ Thông minh 100% Offline:
/// - Phân loại ý định tiếng Việt có dấu & không dấu theo trọng số.
/// - Liên thông trực tiếp `HolisticProfileSnapshot` + `HealthRuleEngine` +
///   `HealthRagService` + `WeightForecast` + `HealthCorrelations`.
class LocalHolisticCoachEngine implements HealthCoachStrategy {
  const LocalHolisticCoachEngine();

  @override
  String get id => 'local_holistic_engine';

  @override
  String get displayName => 'Offline';

  /// Các câu hỏi gợi ý nhanh giúp kiểm tra ngay suy luận liên thông 3 module.
  static const List<String> quickQuestions = [
    'Tổng quan sức khỏe hôm nay thế nào?',
    'Hôm nay tôi nên tập gì, có nên tập nặng không?',
    'Hôm nay nên ăn gì và tập xong bù đạm ra sao?',
    'Tại sao cân nặng của tôi thay đổi hoặc đứng yên?',
    'Đánh giá huyết áp và đường huyết theo chuẩn y khoa',
    'Hôm nay tôi cần uống thêm bao nhiêu nước?',
  ];

  static const List<String> _extraEmergencyPhrases = [
    'khung hoang huyet ap',
    'huyet ap tang vot',
    'ha duong huyet nang',
    'choang vang ngat',
    'mat y thuc',
  ];

  @override
  Future<CoachReply> respond({
    required String question,
    required CoachContext context,
    List<({bool fromUser, String text})> history = const [],
  }) async {
    return respondSync(question: question, context: context);
  }

  /// Phiên bản đồng bộ phục vụ gọi nhanh và kiểm thử.
  CoachReply respondSync({
    required String question,
    required CoachContext context,
  }) {
    final trimmed = question.trim();
    if (trimmed.isEmpty) {
      return _answerHolisticOverview(context);
    }

    final intent = classifyIntent(trimmed, context: context);
    switch (intent) {
      case CoachIntent.emergency:
        return _answerEmergency(trimmed, context);
      case CoachIntent.holisticOverview:
        return _answerHolisticOverview(context);
      case CoachIntent.workoutReadiness:
        return _answerWorkoutReadiness(context);
      case CoachIntent.nutritionAndPostWorkout:
        return _answerNutritionAndPostWorkout(context);
      case CoachIntent.weightForecast:
        return _answerWeightForecast(context);
      case CoachIntent.specificMetric:
        return _answerSpecificMetric(trimmed, context);
      case CoachIntent.hydrationAndRecovery:
        return _answerHydration(context);
      case CoachIntent.generalFallback:
        return _answerViaLegacyOrFallback(trimmed, context);
    }
  }

  /// Phân loại ý định tiếng Việt (có dấu & không dấu) bằng trọng số từ khóa & đồng nghĩa.
  static CoachIntent classifyIntent(
    String question, {
    CoachContext? context,
  }) {
    final words = _paddedWords(question);

    if (HealthCoach.isEmergency(question) ||
        _extraEmergencyPhrases.any((p) => words.contains(' $p '))) {
      return CoachIntent.emergency;
    }

    // Cổng an toàn sinh hiệu nguy cấp: luôn kiểm tra trước và độc lập với từ khóa
    // (kể cả khi người dùng chỉ hỏi tập luyện/vận động mà không nhắc từ khóa y tế).
    if (context != null && _hasCriticalMetricCrisis(context.metrics)) {
      return CoachIntent.emergency;
    }

    final scores = <CoachIntent, int>{
      CoachIntent.holisticOverview: _scoreKeywords(words, const {
        'tong quan': 6,
        'hom nay the nao': 6,
        'tinh trang suc khoe': 6,
        'diem suc khoe': 6,
        'diem yeu': 5,
        'can cai thien': 5,
        'tom tat hom nay': 5,
        'danh gia chung': 5,
        'suc khoe hom nay': 5,
        'toan dien': 4,
      }),
      CoachIntent.workoutReadiness: _scoreKeywords(words, const {
        'tap gi': 6,
        'tap luyen': 4,
        'nen tap': 6,
        'tap nang': 6,
        'san sang tap': 7,
        'co nen tap': 6,
        'calisthenics': 5,
        'street lifting': 5,
        'ai camera': 5,
        'giao an': 4,
        'nghi ngoi': 3,
        'gian co': 4,
        'valsalva': 5,
      }),
      CoachIntent.nutritionAndPostWorkout: _scoreKeywords(words, const {
        'an gi': 6,
        'nen an': 6,
        'thuc don': 6,
        'bua an': 5,
        'dinh duong': 5,
        'tap xong': 6,
        'hau tap': 6,
        'bu dam': 6,
        'protein': 5,
        'dam': 3,
        'calo': 4,
        'muoi': 4,
        'natri': 4,
        'meal planner': 6,
      }),
      CoachIntent.weightForecast: _scoreKeywords(words, const {
        'can nang': 5,
        'dung yen': 6,
        'khong giam': 6,
        'tai sao tang': 6,
        'tai sao giam': 6,
        'du bao can': 7,
        'bao nhieu tuan': 5,
        'tuong quan': 4,
        'giam can': 4,
        'tang can': 4,
        'beo len': 4,
        'sut can': 4,
      }),
      CoachIntent.specificMetric: _scoreKeywords(words, const {
        'bmi': 6,
        'chi so khoi': 6,
        'huyet ap': 6,
        'tam thu': 5,
        'tam truong': 5,
        'nhip tim': 6,
        'ppg': 6,
        'hrv': 6,
        'rmssd': 6,
        'duong huyet': 6,
        'glucose': 5,
        'giac ngu': 5,
        'ngu it': 4,
        'mat ngu': 4,
        'chuan y khoa': 5,
        'who': 4,
        'byt': 4,
      }),
      CoachIntent.hydrationAndRecovery: _scoreKeywords(words, const {
        'uong nuoc': 7,
        'nuoc uong': 7,
        'du nuoc': 7,
        'bu nuoc': 7,
        'bao nhieu nuoc': 7,
        'ml nuoc': 6,
        'lit nuoc': 6,
        'khat nuoc': 5,
        'phuc hoi nuoc': 6,
      }),
    };

    CoachIntent bestIntent = CoachIntent.generalFallback;
    var bestScore = 0;
    for (final entry in scores.entries) {
      if (entry.value > bestScore) {
        bestScore = entry.value;
        bestIntent = entry.key;
      }
    }

    return bestScore >= 4 ? bestIntent : CoachIntent.generalFallback;
  }

  static String _paddedWords(String input) {
    final cleaned =
        HealthCoach.normalize(input).replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
    return ' $cleaned ';
  }

  static int _scoreKeywords(String paddedWords, Map<String, int> weights) {
    var total = 0;
    for (final entry in weights.entries) {
      if (paddedWords.contains(' ${entry.key} ')) {
        total += entry.value;
      }
    }
    return total;
  }

  static bool _hasCriticalMetricCrisis(List<HealthMetric> metrics) {
    HealthMetric? latestOf(HealthMetricType type) {
      HealthMetric? best;
      for (final m in metrics) {
        if (m.type != type) continue;
        if (best == null || m.recordedAt.isAfter(best.recordedAt)) {
          best = m;
        }
      }
      return best;
    }

    final bp = latestOf(HealthMetricType.bloodPressure);
    if (bp != null &&
        (bp.value >= 180 || (bp.valueSecondary ?? 0) >= 120)) {
      return true;
    }
    final glu = latestOf(HealthMetricType.bloodGlucose);
    if (glu != null && (glu.value < 54 || glu.value >= 250)) {
      return true;
    }
    final hr = latestOf(HealthMetricType.heartRate);
    if (hr != null && (hr.value >= 150 || hr.value < 40)) {
      return true;
    }
    return false;
  }

  CoachReply _answerEmergency(String question, CoachContext context) {
    final bp = _latest(context.metrics, HealthMetricType.bloodPressure);
    final glu = _latest(context.metrics, HealthMetricType.bloodGlucose);
    final hr = _latest(context.metrics, HealthMetricType.heartRate);

    final alerts = <String>[];
    if (bp != null && (bp.value >= 180 || (bp.valueSecondary ?? 0) >= 120)) {
      alerts.add('• Huyết áp ở mức khủng hoảng (${bp.displayValue})');
    }
    if (glu != null && glu.value < 54) {
      alerts.add('• Hạ đường huyết mức nặng (${glu.displayValue})');
    } else if (glu != null && glu.value >= 250) {
      alerts.add('• Đường huyết tăng rất cao (${glu.displayValue})');
    }
    if (hr != null && (hr.value >= 150 || hr.value < 40)) {
      alerts.add('• Nhịp tim bất thường nghiêm trọng (${hr.displayValue})');
    }

    final detail = alerts.isEmpty
        ? 'Phát hiện dấu hiệu cảnh báo khẩn cấp trong mô tả của bạn.'
        : 'Phát hiện chỉ số ở ngưỡng nguy cấp:\n${alerts.join('\n')}';

    return CoachReply(
      '🚨 CẢNH BÁO KHẨN CẤP\n\n'
      '$detail\n\n'
      '• Ngừng ngay mọi vận động gắng sức và ngồi hoặc nằm nghỉ ở tư thế an toàn.\n'
      '• Nếu có đau ngực, khó thở, chóng mặt, vã mồ hôi hoặc lơ mơ: gọi cấp cứu 115 hoặc nhờ người thân đưa tới cơ sở y tế gần nhất ngay lập tức.\n\n'
      '${HealthCoach.disclaimer}',
      urgent: true,
      sources: const ['WHO-01', 'ADA-02'],
      suggestions: const [
        'Đánh giá huyết áp và đường huyết theo chuẩn y khoa',
        'Tổng quan sức khỏe hôm nay thế nào?',
      ],
      engineLabel: displayName,
    );
  }

  CoachReply _answerHolisticOverview(CoachContext context) {
    final snap = context.holistic;
    final score = snap.healthScore;
    final buf = StringBuffer('📊 Tổng quan liên thông 3 module hôm nay:\n\n');

    if (score.isReady && score.value != null) {
      buf.writeln(
        '• Điểm sức khỏe: ${score.value}/100 (${score.band?.label ?? ''}).',
      );
      if (score.deductions.isNotEmpty) {
        final top = score.deductions.take(2).map(
              (d) => '${d.label} (${d.statusLabel}, -${d.deduction}đ)',
            );
        buf.writeln('• Điểm yếu cần cải thiện: ${top.join('; ')}.');
      } else {
        buf.writeln('• Các chỉ số cơ thể hiện tại đều trong ngưỡng ổn định.');
      }
    } else {
      buf.writeln(
        '• Điểm sức khỏe: chưa đủ tối thiểu ${HealthScoreCalculator.minMeasured} chỉ số trong 30 ngày gần nhất.',
      );
    }

    buf.writeln(
      '• Dinh dưỡng: đã nạp ${snap.caloriesConsumedToday}/${snap.calorieGoal} kcal · '
      'Nước ${context.waterMl}/${context.waterBaseGoalMl + snap.postWorkoutAdvice.extraWaterMl} ml.',
    );
    buf.writeln(
      '• Tập luyện: sẵn sàng ${snap.workoutReadiness.score}/100 (${snap.workoutReadiness.level.label}) · '
      'Đã tập ${snap.workoutMinutesToday} phút (${snap.caloriesBurnedToday} kcal) · '
      '${snap.todaySteps}/${snap.stepGoal} bước.',
    );

    if (snap.insights.isNotEmpty) {
      buf.writeln('\nƯu tiên hành động hôm nay:');
      for (final insight in snap.insights.take(3)) {
        buf.writeln(
          '• [${insight.sourceModule.label} → ${insight.targetModule.label}] ${insight.title}',
        );
      }
    }
    buf.write('\n${HealthCoach.disclaimer}');

    return CoachReply(
      buf.toString(),
      action: snap.workoutReadiness.level == ReadinessLevel.recovery
          ? CoachAction.breathing
          : CoachAction.openWorkout,
      suggestions: const [
        'Hôm nay tôi nên tập gì, có nên tập nặng không?',
        'Hôm nay nên ăn gì và tập xong bù đạm ra sao?',
        'Hôm nay tôi cần uống thêm bao nhiêu nước?',
      ],
      engineLabel: displayName,
    );
  }

  CoachReply _answerWorkoutReadiness(CoachContext context) {
    final snap = context.holistic;
    final r = snap.workoutReadiness;
    final buf = StringBuffer(
      '🏋️ Đánh giá sẵn sàng tập luyện hôm nay: ${r.score}/100 (${r.level.label})\n\n',
    );
    for (final factor in r.factors) {
      buf.writeln('• $factor');
    }
    buf.writeln('\nKhuyến nghị hành động:');
    buf.writeln('• ${r.recommendation}');
    if (r.avoidValsalvaWarning) {
      buf.writeln(
        '• Lưu ý huyết áp: giảm mức tạ Street-Lifting, thở đều theo nhịp, tuyệt đối tránh nín thở Valsalva.',
      );
    }
    if (r.hypoglycemiaRiskWarning) {
      buf.writeln(
        '• Lưu ý năng lượng: ăn nhẹ tinh bột dễ tiêu (chuối, bánh mì, yến mạch) trước khi tập để tránh tụt đường huyết.',
      );
    }
    buf.write('\n${HealthCoach.disclaimer}');

    final action = r.hypoglycemiaRiskWarning
        ? CoachAction.openMealPlanner
        : (r.level == ReadinessLevel.recovery
            ? CoachAction.breathing
            : CoachAction.openWorkout);

    return CoachReply(
      buf.toString(),
      action: action,
      suggestions: const [
        'Hôm nay nên ăn gì và tập xong bù đạm ra sao?',
        'Hôm nay tôi cần uống thêm bao nhiêu nước?',
        'Tổng quan sức khỏe hôm nay thế nào?',
      ],
      engineLabel: displayName,
    );
  }

  CoachReply _answerNutritionAndPostWorkout(CoachContext context) {
    final snap = context.holistic;
    final nc = snap.nutritionConstraints;
    final post = snap.postWorkoutAdvice;
    final remaining = snap.calorieGoal - snap.caloriesConsumedToday;

    final buf = StringBuffer('🥗 Tư vấn dinh dưỡng liên thông hôm nay:\n\n');
    if (remaining >= 0) {
      buf.writeln(
        '• Năng lượng nền: đã nạp ${snap.caloriesConsumedToday}/${snap.calorieGoal} kcal (còn $remaining kcal).',
      );
    } else {
      buf.writeln(
        '• Năng lượng nền: đã nạp ${snap.caloriesConsumedToday}/${snap.calorieGoal} kcal (vượt ${remaining.abs()} kcal).',
      );
    }

    if (nc.lowSodiumPriority && nc.sodiumReason != null) {
      buf.writeln('• Ràng buộc huyết áp: ${nc.sodiumReason}');
    }
    if (nc.lowSugarPriority && nc.sugarReason != null) {
      buf.writeln('• Ràng buộc đường huyết: ${nc.sugarReason}');
    }
    if (nc.energyReason != null) {
      buf.writeln('• Hướng năng lượng (BMI): ${nc.energyReason}');
    }

    if (post.hasWorkoutToday) {
      buf.writeln(
        '\n🔥 Bù phục hồi vận động (${post.dominantWorkoutType} · ${post.workoutMinutesToday} phút, đốt ${post.caloriesBurnedToday} kcal):',
      );
      buf.writeln(
        '• Đạm phục hồi thêm: +${post.proteinBoostGrams}g (${post.refuelWindowLabel}).',
      );
      buf.writeln(
        '• Gợi ý bù năng lượng phục hồi: ~${post.recoveryCaloriesKcal} kcal (tách riêng, không làm lệch TDEE nền).',
      );
      buf.writeln('• Nước uống bù tập: +${post.extraWaterMl} ml.');
    } else {
      buf.writeln(
        '\n• Hôm nay chưa có buổi tập: giữ mức đạm cân đối theo mục tiêu nền hoặc mở Thực đơn thông minh để chọn món phù hợp.',
      );
    }
    buf.write('\n${HealthCoach.disclaimer}');

    final sources = <String>[
      if (nc.lowSodiumPriority) 'BYT-06',
      if (nc.lowSugarPriority) 'ADA-01',
    ];

    return CoachReply(
      buf.toString(),
      action: CoachAction.openMealPlanner,
      sources: sources,
      suggestions: const [
        'Hôm nay tôi nên tập gì, có nên tập nặng không?',
        'Hôm nay tôi cần uống thêm bao nhiêu nước?',
        'Tại sao cân nặng của tôi thay đổi hoặc đứng yên?',
      ],
      engineLabel: displayName,
    );
  }

  CoachReply _answerWeightForecast(CoachContext context) {
    final snap = context.holistic;
    final forecast = snap.weightForecast ??
        WeightForecast.compute(
          context.metrics,
          asOf: context.now,
          targetKg: context.user?.targetWeightKg,
        );
    final correlations = HealthCorrelations.find(
      context.metrics,
      now: context.now,
      limit: 2,
    );

    final buf = StringBuffer('⚖️ Phân tích xu hướng cân nặng & tương quan:\n\n');
    if (forecast != null) {
      final slopeAbs = forecast.slopeKgPerWeek.abs().toStringAsFixed(2);
      final trendDesc = forecast.slopeKgPerWeek.abs() < WeightForecast.flatKgPerWeek
          ? 'gần như đứng yên ($slopeAbs kg/tuần)'
          : (forecast.slopeKgPerWeek < 0
              ? 'đang giảm ~$slopeAbs kg/tuần'
              : 'đang tăng ~$slopeAbs kg/tuần');
      buf.writeln(
        '• Hồi quy tuyến tính (${forecast.sampleCount} lần cân trong ${forecast.spanDays} ngày): '
        'cân nặng hiện tại ${forecast.currentKg.toStringAsFixed(1)} kg, $trendDesc.',
      );
      buf.writeln(
        '• Dự báo sau ${forecast.horizonWeeks} tuần (nếu giữ nhịp hiện tại): ${forecast.projectedKg.toStringAsFixed(1)} kg.',
      );
      if (forecast.targetKg != null) {
        final stateMsg = switch (forecast.targetState) {
          ForecastTargetState.reached =>
            'Đã tiệm cận mục tiêu ${forecast.targetKg!.toStringAsFixed(1)} kg.',
          ForecastTargetState.onTrack =>
            'Đang đi đúng hướng mục tiêu ${forecast.targetKg!.toStringAsFixed(1)} kg '
                '(ước tính ~${forecast.weeksToTarget?.toStringAsFixed(1)} tuần nữa).',
          ForecastTargetState.flat =>
            'Cân nặng đang đi ngang so với mục tiêu ${forecast.targetKg!.toStringAsFixed(1)} kg; cần rà soát lại calo nạp và cường độ vận động.',
          ForecastTargetState.wrongWay =>
            'Đang đi ngược hướng mục tiêu ${forecast.targetKg!.toStringAsFixed(1)} kg; cần điều chỉnh thâm hụt/dư calo hợp lý.',
          ForecastTargetState.none => '',
        };
        if (stateMsg.isNotEmpty) buf.writeln('• $stateMsg');
      }
    } else {
      buf.writeln(
        '• Chưa đủ dữ liệu cân nặng trải trên ít nhất ${WeightForecast.minSpanDays} ngày để hồi quy xu hướng.',
      );
    }

    final netCalories = snap.caloriesConsumedToday - snap.caloriesBurnedToday;
    buf.writeln(
      '• Cán cân hôm nay: nạp ${snap.caloriesConsumedToday} kcal − đốt tập ${snap.caloriesBurnedToday} kcal = '
      '$netCalories kcal (mục tiêu nền ${snap.calorieGoal} kcal).',
    );

    if (correlations.isNotEmpty) {
      buf.writeln('\nMối liên hệ tìm thấy từ lịch sử của bạn:');
      for (final c in correlations) {
        buf.writeln('• ${c.emoji} ${c.title}: ${c.message}');
      }
    }
    buf.write('\n${HealthCoach.disclaimer}');

    return CoachReply(
      buf.toString(),
      action: CoachAction.openMealPlanner,
      sources: const ['WHO-03'],
      suggestions: const [
        'Hôm nay nên ăn gì và tập xong bù đạm ra sao?',
        'Tổng quan sức khỏe hôm nay thế nào?',
      ],
      engineLabel: displayName,
    );
  }

  CoachReply _answerSpecificMetric(String question, CoachContext context) {
    final w = _paddedWords(question);
    final asksBp = _containsAny(w, const ['huyet ap', 'tam thu', 'tam truong']);
    final asksGlu = _containsAny(w, const ['duong huyet', 'glucose']);
    final asksHr = _containsAny(w, const ['nhip tim', 'ppg', 'hrv', 'rmssd']);
    final asksSleep = _containsAny(w, const ['giac ngu', 'ngu it', 'mat ngu']);
    final asksBmi = _containsAny(w, const ['bmi', 'chi so khoi']);

    final requestedTypes = <HealthMetricType>[
      if (asksBp) HealthMetricType.bloodPressure,
      if (asksGlu) HealthMetricType.bloodGlucose,
      if (asksHr) HealthMetricType.heartRate,
      if (asksSleep) HealthMetricType.sleep,
      if (asksBmi) HealthMetricType.bmi,
    ];
    if (requestedTypes.isEmpty) {
      requestedTypes.addAll(const [
        HealthMetricType.bloodPressure,
        HealthMetricType.bloodGlucose,
        HealthMetricType.bmi,
      ]);
    }

    final buf = StringBuffer('🩺 Đánh giá chỉ số đối chiếu chuẩn y khoa:\n\n');
    final citedIds = <String>{};
    CoachAction? suggestedAction;

    for (final type in requestedTypes) {
      final assessment = _assessSingleMetric(type, context);
      buf.writeln(assessment.line);
      for (final chunk in assessment.chunks) {
        citedIds.add(chunk.sourceId);
        buf.writeln(
          '  ↳ [${chunk.sourceId} · ${chunk.document}] ${chunk.text}',
        );
      }
      suggestedAction ??= assessment.action;
    }

    buf.write('\n${HealthCoach.disclaimer}');

    return CoachReply(
      buf.toString(),
      action: suggestedAction,
      sources: citedIds.toList(growable: false),
      suggestions: const [
        'Hôm nay tôi nên tập gì, có nên tập nặng không?',
        'Hôm nay nên ăn gì và tập xong bù đạm ra sao?',
        'Tổng quan sức khỏe hôm nay thế nào?',
      ],
      engineLabel: displayName,
    );
  }

  ({String line, List<HealthKnowledgeChunk> chunks, CoachAction? action})
      _assessSingleMetric(HealthMetricType type, CoachContext context) {
    final userAge = context.user?.age ?? 25;
    final adultCtx = <String, Object?>{
      'age_years': userAge >= 18 ? userAge : 25,
      'pregnant': false,
      'adult_asian': true,
    };

    if (type == HealthMetricType.bmi) {
      final bmi = context.holistic.nutritionConstraints.bmiValue;
      if (bmi == null || bmi <= 0) {
        return (
          line: '• Chỉ số BMI: chưa có đủ cân nặng và chiều cao.',
          chunks: const [],
          action: null,
        );
      }
      final status = HealthAssessor.bmi(bmi);
      final chunks = _retrieveChunks(
        context: context,
        metricName: 'bmi',
        value: bmi,
        ruleCtx: adultCtx,
      );
      return (
        line: '• Chỉ số BMI: ${bmi.toStringAsFixed(1)} (${status.label}).',
        chunks: chunks.take(1).toList(),
        action: status.level == HealthLevel.normal
            ? null
            : CoachAction.openMealPlanner,
      );
    }

    final record = _latest(context.metrics, type);
    if (record == null) {
      return (
        line: '• ${type.label}: chưa có số đo được ghi nhận.',
        chunks: const [],
        action: type == HealthMetricType.heartRate
            ? CoachAction.measureHeartRate
            : null,
      );
    }

    final status = HealthAssessor.assess(record);
    final normalizedNote = HealthCoach.normalize(record.note);
    final assumptionNote = switch (type) {
      HealthMetricType.bloodPressure
          when !_containsAny(_paddedWords(normalizedNote), const [
            'nghi',
            'phong kham',
            'clinic',
            'tai nha',
            'home',
          ]) =>
        ' · giả định đo huyết áp nghỉ ngơi/tại phòng khám',
      HealthMetricType.bloodGlucose
          when !_containsAny(_paddedWords(normalizedNote), const [
            'doi',
            'fasting',
            'sau an',
            'post',
          ]) =>
        ' · giả định đo đường huyết lúc đói',
      HealthMetricType.heartRate
          when !_containsAny(_paddedWords(normalizedNote), const [
            'nghi',
            'rest',
            'sau tap',
            'chay',
            'tap luyen',
          ]) =>
        ' · giả định nhịp tim nghỉ ngơi',
      _ => '',
    };
    final ruleCtx = switch (type) {
      HealthMetricType.bloodPressure => {
          ...adultCtx,
          'measurement_setting': 'clinic',
        },
      HealthMetricType.bloodGlucose => {
          ...adultCtx,
          'glucose_context': 'fasting_venous_plasma',
        },
      HealthMetricType.heartRate => {...adultCtx, 'resting': true},
      _ => adultCtx,
    };

    final chunks = _retrieveChunks(
      context: context,
      metricName: type.storeName,
      value: record.value,
      valueSecondary: record.valueSecondary,
      ruleCtx: ruleCtx,
    );

    var extra = '';
    if (type == HealthMetricType.heartRate) {
      final hrv = CrossModuleIntelligenceEngine.parseHrvFromNote(record.note);
      if (hrv != null) {
        extra = ' · HRV ${hrv.round()} ms';
      }
    }

    final action = switch (type) {
      HealthMetricType.heartRate when status.level != HealthLevel.normal =>
        CoachAction.breathing,
      HealthMetricType.bloodPressure when status.level != HealthLevel.normal =>
        CoachAction.openMealPlanner,
      HealthMetricType.bloodGlucose when status.level != HealthLevel.normal =>
        CoachAction.openMealPlanner,
      _ => null,
    };

    return (
      line:
          '• ${type.label}: ${record.displayValue}$extra (${status.label}$assumptionNote).',
      chunks: chunks.take(1).toList(),
      action: action,
    );
  }

  List<HealthKnowledgeChunk> _retrieveChunks({
    required CoachContext context,
    required String metricName,
    required double value,
    double? valueSecondary,
    required Map<String, Object?> ruleCtx,
  }) {
    final engine = context.ruleEngine;
    final rag = context.ragService;
    if (engine == null || rag == null) return const [];
    final ruleResult = engine.evaluate(
      metric: metricName,
      value: value,
      valueSecondary: valueSecondary,
      context: ruleCtx,
    );
    return rag.retrieve(metric: metricName, result: ruleResult, engine: engine);
  }

  CoachReply _answerHydration(CoachContext context) {
    final post = context.holistic.postWorkoutAdvice;
    final baseGoal = context.waterBaseGoalMl;
    final extra = post.extraWaterMl;
    final totalGoal = baseGoal + extra;
    final remain = (totalGoal - context.waterMl).clamp(0, totalGoal);

    final buf = StringBuffer('💧 Cân bằng nước uống & phục hồi hôm nay:\n\n');
    buf.writeln('• Đã uống: ${context.waterMl} ml / $totalGoal ml.');
    buf.writeln(
      '• Cơ cấu mục tiêu: $baseGoal ml nền (33 ml/kg)${extra > 0 ? ' + $extra ml bù vận động (${post.dominantWorkoutType} ${post.workoutMinutesToday} phút)' : ''}.',
    );
    if (remain == 0) {
      buf.writeln('• Bạn đã đạt đủ mục tiêu nước hôm nay!');
    } else {
      buf.writeln(
        '• Còn thiếu $remain ml (khoảng ${(remain / 250).ceil()} cốc 250 ml). Hãy chia nhỏ uống đều trong ngày.',
      );
    }
    buf.write('\n${HealthCoach.disclaimer}');

    return CoachReply(
      buf.toString(),
      action: CoachAction.openWater,
      suggestions: const [
        'Hôm nay nên ăn gì và tập xong bù đạm ra sao?',
        'Hôm nay tôi nên tập gì, có nên tập nặng không?',
      ],
      engineLabel: displayName,
    );
  }

  CoachReply _answerViaLegacyOrFallback(String question, CoachContext context) {
    final legacy = HealthCoach(
      metrics: context.metrics,
      heightCm: context.user?.heightCm,
      weightKg: context.user?.weightKg,
      stepsToday: context.holistic.todaySteps,
      stepGoal: context.holistic.stepGoal,
      now: context.now,
    );
    final reply = legacy.answer(question);
    return CoachReply(
      reply.text,
      suggestions: reply.suggestions.isEmpty ? quickQuestions.take(4).toList() : reply.suggestions,
      action: reply.action,
      urgent: reply.urgent,
      engineLabel: displayName,
    );
  }

  static HealthMetric? _latest(
    List<HealthMetric> metrics,
    HealthMetricType type,
  ) {
    HealthMetric? best;
    for (final m in metrics) {
      if (m.type != type) continue;
      if (best == null || m.recordedAt.isAfter(best.recordedAt)) {
        best = m;
      }
    }
    return best;
  }

  static bool _containsAny(String paddedWords, List<String> keywords) =>
      keywords.any((k) => paddedWords.contains(' $k '));

  /// Tạo bản tóm tắt ẩn danh (không tên/email) kèm tối đa 3 đoạn RAG ngắn
  /// (≤ 1.500 ký tự) và danh sách mã nguồn thực sự đã được đưa vào prompt.
  static ({String summary, List<String> sourceIds})
      buildGroundedSummaryForPrompt(
    CoachContext context, {
    int maxChunks = 3,
    int maxRagChars = 1500,
  }) {
    final snap = context.holistic;
    final legacy = HealthCoach(
      metrics: context.metrics,
      heightCm: context.user?.heightCm,
      weightKg: context.user?.weightKg,
      stepsToday: snap.todaySteps,
      stepGoal: snap.stepGoal,
      now: context.now,
    );
    final buf = StringBuffer(legacy.summaryForPrompt());
    buf.writeln();
    buf.writeln(
      'Sẵn sàng tập luyện: ${snap.workoutReadiness.score}/100 (${snap.workoutReadiness.level.label}).',
    );
    buf.writeln(
      'Calo hôm nay: ${snap.caloriesConsumedToday}/${snap.calorieGoal} kcal; '
      'Tập luyện: ${snap.workoutMinutesToday} phút (${snap.caloriesBurnedToday} kcal).',
    );
    buf.writeln(
      'Nước uống: ${context.waterMl}/${context.waterBaseGoalMl + snap.postWorkoutAdvice.extraWaterMl} ml.',
    );
    if (snap.nutritionConstraints.lowSodiumPriority) {
      buf.writeln(
        'Ràng buộc: ưu tiên ít muối <= ${snap.nutritionConstraints.sodiumLimitMg} mg Natri/ngày.',
      );
    }
    if (snap.nutritionConstraints.lowSugarPriority) {
      buf.writeln(
        'Ràng buộc: ưu tiên ít đường, giàu chất xơ.',
      );
    }

    final ragChunks = _collectRagChunksForPrompt(context, maxChunks: maxChunks);
    final includedSources = <String>[];
    if (ragChunks.isNotEmpty) {
      final ragBuf = StringBuffer();
      for (final chunk in ragChunks) {
        final line = '- [${chunk.sourceId} · ${chunk.document}] ${chunk.text}';
        final nextLen = ragBuf.length + line.length + 1;
        if (nextLen > maxRagChars) break;
        ragBuf.writeln(line);
        if (!includedSources.contains(chunk.sourceId)) {
          includedSources.add(chunk.sourceId);
        }
      }
      if (includedSources.isNotEmpty) {
        buf.writeln('\nNgữ cảnh y khoa tham chiếu:');
        buf.write(ragBuf.toString().trimRight());
      }
    }

    return (
      summary: buf.toString(),
      sourceIds: List.unmodifiable(includedSources),
    );
  }

  static List<HealthKnowledgeChunk> _collectRagChunksForPrompt(
    CoachContext context, {
    required int maxChunks,
  }) {
    final engine = context.ruleEngine;
    final rag = context.ragService;
    if (engine == null || rag == null) return const [];

    final userAge = context.user?.age ?? 25;
    final adultCtx = <String, Object?>{
      'age_years': userAge >= 18 ? userAge : 25,
      'pregnant': false,
      'adult_asian': true,
    };

    final candidates = <HealthKnowledgeChunk>[];
    void addFor(
      String metricName,
      double value, {
      double? valueSecondary,
      required Map<String, Object?> ruleCtx,
    }) {
      if (candidates.length >= maxChunks) return;
      final result = engine.evaluate(
        metric: metricName,
        value: value,
        valueSecondary: valueSecondary,
        context: ruleCtx,
      );
      final chunks = rag.retrieve(
        metric: metricName,
        result: result,
        engine: engine,
      );
      if (chunks.isNotEmpty) {
        final top = chunks.first;
        if (!candidates.any((c) => c.id == top.id)) {
          candidates.add(top);
        }
      }
    }

    final bp = _latest(context.metrics, HealthMetricType.bloodPressure);
    if (bp != null) {
      addFor(
        HealthMetricType.bloodPressure.storeName,
        bp.value,
        valueSecondary: bp.valueSecondary,
        ruleCtx: {...adultCtx, 'measurement_setting': 'clinic'},
      );
    }
    final glu = _latest(context.metrics, HealthMetricType.bloodGlucose);
    if (glu != null) {
      addFor(
        HealthMetricType.bloodGlucose.storeName,
        glu.value,
        ruleCtx: {...adultCtx, 'glucose_context': 'fasting_venous_plasma'},
      );
    }
    final bmi = context.holistic.nutritionConstraints.bmiValue;
    if (bmi != null && bmi > 0) {
      addFor('bmi', bmi, ruleCtx: adultCtx);
    }
    final hr = _latest(context.metrics, HealthMetricType.heartRate);
    if (hr != null) {
      addFor(
        HealthMetricType.heartRate.storeName,
        hr.value,
        ruleCtx: {...adultCtx, 'resting': true},
      );
    }
    return candidates;
  }

  /// Tạo bản tóm tắt ẩn danh (không tên/email) gửi cho CloudLlmEnhancer khi bật.
  static String buildSummaryForPrompt(CoachContext context) =>
      buildGroundedSummaryForPrompt(context).summary;
}
