import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/nutrition_repository.dart';
import '../design_system/design_system.dart';
import '../features/meal_planner/screens/meal_plan_result_screen.dart';
import '../features/meal_planner/screens/meal_planner_wizard_screen.dart';
import '../services/cross_module_intelligence.dart';
import '../services/health_coach_engine.dart';
import '../services/health_rag_service.dart';
import '../services/remote_coach_service.dart';
import '../services/voice_input.dart';
import '../theme/app_theme.dart';
import '../utils/health_coach.dart';
import '../utils/health_rule_engine.dart';
import '../utils/health_score.dart';
import 'breathing_screen.dart';
import 'heart_rate_measure_screen.dart';
import 'water_screen.dart';
import 'workout_screen.dart';

class _Message {
  const _Message({
    required this.fromUser,
    required this.text,
    this.suggestions = const [],
    this.action,
    this.urgent = false,
    this.viaCloud = false,
    this.fallbackTriggered = false,
    this.sources = const [],
    this.engineLabel = 'Offline',
  });

  final bool fromUser;
  final String text;
  final List<String> suggestions;
  final CoachAction? action;
  final bool urgent;
  final bool viaCloud;
  final bool fallbackTriggered;
  final List<String> sources;
  final String engineLabel;
}

/// Trợ lý Sức khỏe Cục bộ Thông minh: xử lý 100% Offline qua
/// [LocalHolisticCoachEngine], kết hợp tùy chọn [CloudLlmEnhancer] (Gemini API).
class HealthCoachScreen extends StatefulWidget {
  const HealthCoachScreen({
    super.key,
    this.initialQuestion,
    this.orchestrator,
  });

  /// Câu hỏi tự gửi ngay khi mở màn hình (ví dụ "Tóm tắt tuần này").
  final String? initialQuestion;

  /// Cho phép tiêm bộ điều phối tùy chỉnh khi kiểm thử.
  final HolisticHealthCoachOrchestrator? orchestrator;

  @override
  State<HealthCoachScreen> createState() => _HealthCoachScreenState();
}

class _HealthCoachScreenState extends State<HealthCoachScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_Message> _messages = [];
  final VoiceInput _voice = VoiceInput();

  late final HolisticHealthCoachOrchestrator _orchestrator;
  HealthRuleEngine? _ruleEngine;
  HealthRagService? _ragService;

  bool _forceOffline = !RemoteCoachService.isConfigured;
  bool _thinking = false;
  bool _started = false;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    _orchestrator = widget.orchestrator ?? HolisticHealthCoachOrchestrator();
    _loadKnowledgeAssets();
  }

  Future<void> _loadKnowledgeAssets() async {
    try {
      final results = await Future.wait([
        HealthRuleEngine.load(),
        HealthRagService.load(),
      ]);
      if (!mounted) return;
      setState(() {
        _ruleEngine = results[0] as HealthRuleEngine;
        _ragService = results[1] as HealthRagService;
      });
    } catch (_) {
      // Bỏ qua nếu môi trường test không nạp asset bundle; engine vẫn chạy bình thường.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final ctx = _buildContext();
    final welcome = _orchestrator.localEngine.respondSync(
      question: 'Tổng quan sức khỏe hôm nay thế nào?',
      context: ctx,
    );
    _messages.add(
      _Message(
        fromUser: false,
        text: welcome.text,
        suggestions: LocalHolisticCoachEngine.quickQuestions,
        action: welcome.action,
        urgent: welcome.urgent,
        sources: welcome.sources,
        engineLabel: welcome.engineLabel,
      ),
    );
    final first = widget.initialQuestion;
    if (first != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(first));
    }
  }

  @override
  void dispose() {
    _voice.dispose();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  CoachContext _buildContext() {
    final app = AppScope.of(context);
    final user = AuthScope.of(context, listen: false).currentUser;
    final now = DateTime.now();
    final holistic = CrossModuleIntelligenceEngine.fromScope(
      user: user,
      appData: app,
      now: now,
    );
    final baseWaterGoal = NutritionRepository.waterGoalFor(user?.weightKg ?? 55);
    return CoachContext(
      user: user,
      metrics: app.health.metrics,
      holistic: holistic,
      waterMl: app.nutrition.waterMl,
      waterBaseGoalMl: baseWaterGoal,
      ruleEngine: _ruleEngine,
      ragService: _ragService,
      now: now,
    );
  }

  Future<void> _toggleVoice() async {
    if (_listening) {
      await _voice.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final ok = await _voice.init(
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Thiết bị không dùng được nhận dạng giọng nói hoặc chưa cấp quyền micro.',
          ),
        ),
      );
      return;
    }
    setState(() => _listening = true);
    await _voice.listen(
      onResult: (text, isFinal) {
        if (!mounted) return;
        _controller.text = text;
        if (isFinal) {
          setState(() => _listening = false);
          _send(text);
        }
      },
    );
  }

  void _toggleMode() {
    final cloudAvailable = _orchestrator.cloudEnhancer?.isAvailable ?? false;
    if (_forceOffline && !cloudAvailable) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              'Chưa có kết nối trực tuyến: trợ lý đang trả lời Offline.',
            ),
          ),
        );
      return;
    }
    setState(() {
      _forceOffline = !_forceOffline;
    });
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _thinking) return;
    _controller.clear();

    final coachContext = _buildContext();
    final history = [
      for (final m in _messages) (fromUser: m.fromUser, text: m.text),
    ];

    setState(() {
      _messages.add(_Message(fromUser: true, text: text));
      _thinking = true;
    });
    _scrollToEnd();

    final response = await _orchestrator.ask(
      question: text,
      context: coachContext,
      forceOffline: _forceOffline,
      history: history,
    );

    if (!mounted) return;
    final r = response.reply;
    setState(() {
      _messages.add(
        _Message(
          fromUser: false,
          text: r.text,
          suggestions: r.suggestions.isEmpty
              ? LocalHolisticCoachEngine.quickQuestions
              : r.suggestions,
          action: r.action,
          urgent: r.urgent,
          viaCloud: response.usedCloud,
          fallbackTriggered: response.fallbackTriggered,
          sources: r.sources,
          engineLabel: r.engineLabel,
        ),
      );
      _thinking = false;
    });
    _scrollToEnd();
  }

  void _runAction(CoachAction action) {
    final app = AppScope.of(context);
    final user = AuthScope.of(context, listen: false).currentUser;

    final Widget page = switch (action) {
      CoachAction.measureHeartRate => const HeartRateMeasureScreen(),
      CoachAction.breathing => const BreathingScreen(),
      CoachAction.openWorkout => const WorkoutScreen(),
      CoachAction.openWater => const WaterScreen(),
      CoachAction.openMealPlanner =>
        app.nutrition.loadMealPlannerProfile(userId: user?.id) != null
            ? const MealPlanResultScreen()
            : const MealPlannerWizardScreen(),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final cloudAvailable = _orchestrator.cloudEnhancer?.isAvailable ?? false;
    final usingCloud = !_forceOffline && cloudAvailable;
    final modeLabel = usingCloud ? 'Online' : 'Offline';

    final last = _messages.isEmpty ? null : _messages.last;
    final quickChips = (last != null && !last.fromUser && last.suggestions.isNotEmpty)
        ? last.suggestions
        : LocalHolisticCoachEngine.quickQuestions;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [HFColors.deepEmerald, Color(0xFF0A2E22), Color(0xFF061B14)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          toolbarHeight: isLandscape ? 44 : kToolbarHeight,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          iconTheme: const IconThemeData(color: Colors.white),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
          elevation: 0,
          title: Row(
            children: [
              const Flexible(
                child: Text(
                  'Trợ lý AI sức khỏe',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (isLandscape) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    usingCloud ? 'Online' : 'Offline',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: InkWell(
                key: const ValueKey('coach_mode_toggle'),
                onTap: _toggleMode,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: usingCloud
                        ? Colors.amber.withValues(alpha: 0.22)
                        : Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: usingCloud
                          ? Colors.amber.withValues(alpha: 0.55)
                          : Colors.white30,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        usingCloud
                            ? Icons.auto_awesome_rounded
                            : Icons.lock_outline_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        usingCloud ? 'Online' : 'Offline',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          bottom: null,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Builder(
                builder: (context) {
                  final app = AppScope.of(context);
                  final user = AuthScope.of(context, listen: false).currentUser;
                  final score = HealthScoreCalculator.calculate(
                    app.health.metrics,
                    asOf: DateTime.now(),
                    bmi: user?.bmi,
                  );
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.11),
                      borderRadius: HFRadius.medium,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              modeLabel,
                              style: const TextStyle(
                                color: HFColors.emeraldDarkAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Chỉ số ổn định ${score.clinicalItems.where((i) => i.measured && i.deduction == 0).length}/${score.clinicalItems.where((i) => i.measured).length} · Tập ${app.workout.minutesToday}p · Nước ${app.nutrition.waterMl}ml · ${app.nutrition.summary.calories} kcal',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Tham khảo cá nhân · Không thay thế chẩn đoán bác sĩ.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white60,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                itemCount: _messages.length + (_thinking ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == _messages.length) return const _TypingBubble();
                  return _Bubble(
                    message: _messages[index],
                    onAction: _runAction,
                  );
                },
              ),
            ),
            if (!_thinking && quickChips.isNotEmpty)
              SizedBox(
                height: 44,
                child: ListView.separated(
                  key: const ValueKey('coach_quick_chips'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: quickChips.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => ActionChip(
                    label: Text(quickChips[i]),
                    labelStyle: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    backgroundColor: Colors.white.withValues(alpha: 0.94),
                    side: BorderSide.none,
                    onPressed: () => _send(quickChips[i]),
                  ),
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        style: const TextStyle(color: AppTheme.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'Hỏi về sức khỏe, tập luyện, thực đơn...',
                          hintStyle: const TextStyle(
                            color: AppTheme.textSecondary,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: _listening ? 'Dừng nghe' : 'Hỏi bằng giọng nói',
                      style: IconButton.styleFrom(
                        backgroundColor:
                            _listening ? AppTheme.danger : Colors.white,
                      ),
                      onPressed: _thinking ? null : _toggleVoice,
                      icon: Icon(
                        _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                        color: _listening ? Colors.white : AppTheme.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                      ),
                      onPressed: _thinking ? null : () => _send(_controller.text),
                      icon: const Icon(Icons.send_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.onAction});

  final _Message message;
  final void Function(CoachAction action) onAction;

  @override
  Widget build(BuildContext context) {
    final mine = message.fromUser;
    final maxWidth = MediaQuery.of(context).size.width * 0.84;
    final background = mine
        ? AppTheme.primary
        : message.urgent
            ? const Color(0xFFFFE4E4)
            : Colors.white.withValues(alpha: 0.96);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 4),
            bottomRight: Radius.circular(mine ? 4 : 18),
          ),
          border: message.urgent
              ? Border.all(color: AppTheme.danger, width: 1.5)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      message.viaCloud ? 'Online' : 'Offline',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: message.urgent ? AppTheme.danger : AppTheme.primary,
                      ),
                    ),
                    if (message.fallbackTriggered)
                      const Text(
                        '· Dự phòng cục bộ',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            Text(
              message.text,
              style: TextStyle(
                height: 1.42,
                fontSize: 13.8,
                color: mine ? Colors.white : AppTheme.textPrimary,
              ),
            ),
            if (!mine && message.sources.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final src in message.sources)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.lightGreen,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Nguồn: $src',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (message.action != null) ...[
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () => onAction(message.action!),
                icon: Icon(_iconForAction(message.action!), size: 18),
                label: Text(_labelForAction(message.action!)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static IconData _iconForAction(CoachAction action) => switch (action) {
        CoachAction.breathing => Icons.self_improvement_rounded,
        CoachAction.measureHeartRate => Icons.monitor_heart_outlined,
        CoachAction.openMealPlanner => Icons.restaurant_menu_rounded,
        CoachAction.openWorkout => Icons.fitness_center_rounded,
        CoachAction.openWater => Icons.water_drop_rounded,
      };

  static String _labelForAction(CoachAction action) => switch (action) {
        CoachAction.breathing => 'Thở thư giãn ngay',
        CoachAction.measureHeartRate => 'Đo nhịp tim bằng camera',
        CoachAction.openMealPlanner => 'Mở Thực đơn thông minh',
        CoachAction.openWorkout => 'Mở Tập luyện',
        CoachAction.openWater => 'Bù nước uống',
      };
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const SizedBox(
          width: 36,
          height: 14,
          child: LinearProgressIndicator(
            color: AppTheme.primary,
            backgroundColor: Colors.transparent,
          ),
        ),
      ),
    );
  }
}
