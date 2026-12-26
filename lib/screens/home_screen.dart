// ignore_for_file: unnecessary_underscores

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, FilteringTextInputFormatter;
import 'package:url_launcher/url_launcher.dart';

import '../data/app_scope.dart';
import '../data/auth_repository.dart';
import '../data/auth_scope.dart';
import '../data/nutrition_repository.dart';
import '../data/workout_repository.dart';
import '../features/meal_planner/screens/meal_plan_result_screen.dart';
import '../features/meal_planner/screens/meal_planner_wizard_screen.dart';
import '../models/health_metric.dart';
import '../models/user.dart';
import '../services/audio_service.dart';
import '../services/cross_module_intelligence.dart';
import '../services/demo_seed_service.dart';
import '../services/meal_reminder_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/home_dashboard/activity_dashboard.dart';
import '../widgets/home_dashboard/body_composition_estimator.dart';
import '../widgets/home_dashboard/health_insights_section.dart';
import '../widgets/home_dashboard/hero_body_dashboard.dart';
import '../widgets/home_dashboard/hydration_tracker.dart';
import '../widgets/home_dashboard/nutrition_visualization.dart';
import '../widgets/home_dashboard/quick_action_buttons.dart';
import '../widgets/home_interactive_hub.dart';
import '../widgets/quick_goal_switcher_sheet.dart';
import '../widgets/smart_health_checkin_card.dart';
import '../widgets/user_avatar.dart';
import 'about_team_screen.dart';
import 'add_food_screen.dart';
import 'breathing_screen.dart';
import 'health_coach_screen.dart';
import 'heart_rate_measure_screen.dart';
import 'step_tracker_screen.dart';
import 'water_screen.dart';

/// Trang chủ Premium Health & Fitness Dashboard theo định hướng concept:
/// - Nền núi sương mù xanh emerald dịu mắt (hỗ trợ cả Light & Dark Mode).
/// - Hero trung tâm với mô hình cơ thể 3D + vòng tròn Calo + 4 chỉ số cơ thể nổi.
/// - Cụm nút chức năng hình tròn phát sáng (Orb Quick Actions).
/// - Biểu đồ Donut dinh dưỡng, Spline hoạt động 7 ngày, sóng nước Hydration,
///   gợi ý sức khỏe cá nhân thực tế và biểu đồ xu hướng cân nặng.
class HomeScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigate;

  const HomeScreen({
    super.key,
    this.onNavigate,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final List<Animation<double>> _entranceOpacities;
  late final List<Animation<Offset>> _entranceSlides;

  ImageProvider? _cachedAvatarImage;
  String? _lastAvatarPath;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
    _entranceOpacities = List.generate(7, (index) {
      final delay = (index * 0.06).clamp(0.0, 0.42);
      final end = (delay + 0.48).clamp(0.0, 1.0);
      return CurvedAnimation(
        parent: _entranceController,
        curve: Interval(delay, end, curve: Curves.easeOutCubic),
      );
    });
    _entranceSlides = [
      for (final anim in _entranceOpacities)
        Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(anim),
    ];
    _entranceController
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {});
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  ImageProvider _getAvatarImage(User? user) {
    final cacheKey = '${user?.avatarPath}|${user?.avatarBase64}|${user?.gender}';
    if (cacheKey == _lastAvatarPath && _cachedAvatarImage != null) {
      return _cachedAvatarImage!;
    }
    _lastAvatarPath = cacheKey;
    final image = resolveUserAvatarImage(user, resizeWidth: 150);
    _cachedAvatarImage = image;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) precacheImage(image, context);
    });
    return image;
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Chào buổi sáng!';
    if (hour < 18) return 'Chào buổi chiều!';
    return 'Chào buổi tối!';
  }

  String _datePillLabel() {
    final now = DateTime.now();
    return 'Hôm nay · ${now.day}/${now.month}';
  }

  List<int> _last7DayBurnedCalories(WorkoutRepository workout) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final byDay = <DateTime, int>{};
    for (final log in workout.allLogs) {
      final d = DateTime(
        log.completedAt.year,
        log.completedAt.month,
        log.completedAt.day,
      );
      byDay[d] = (byDay[d] ?? 0) + log.caloriesBurned;
    }
    return [
      for (var i = 6; i >= 0; i--)
        () {
          final day = today.subtract(Duration(days: i));
          return byDay[day] ?? (i == 0 ? workout.caloriesBurnedToday : 0);
        }(),
    ];
  }

  void _showWellnessCornerSheet(
    BuildContext context,
    AppData app,
    User? user,
  ) {
    AudioService().playSlide();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.backgroundOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          maxChildSize: 0.94,
          minChildSize: 0.45,
          builder: (_, controller) {
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.borderColorOf(sheetContext),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Góc Thư giãn & Năng lượng',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimaryOf(sheetContext),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Theo dõi tâm trạng, sinh lực và nhiệm vụ nhỏ trong ngày.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondaryOf(sheetContext),
                  ),
                ),
                const SizedBox(height: 16),
                VitalityCompanionCard(app: app, user: user),
                const SizedBox(height: 14),
                EnergyBubbleTankCard(app: app, user: user),
                const SizedBox(height: 14),
                MoodEnergyCheckInCard(
                  app: app,
                  user: user,
                  onNavigateTab: (idx) {
                    Navigator.of(sheetContext).pop();
                    widget.onNavigate?.call(idx);
                  },
                ),
                const SizedBox(height: 14),
                DailyMiniQuestCard(userId: user?.id),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _openWebPortal(BuildContext context) async {
    AudioService().playTap();
    final uri = Uri.parse(kHuitCalisthenicsWebUrl);
    final customLauncher = AboutTeamScreen.debugUrlLauncher;
    final launched = customLauncher != null
        ? await customLauncher(uri)
        : await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      await Clipboard.setData(
        const ClipboardData(text: kHuitCalisthenicsWebUrl),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Đã sao chép đường dẫn trang web vào bộ nhớ tạm.'),
          ),
        );
    }
  }

  Future<void> _seedDemoData(
    BuildContext context,
    AppData app,
    User user,
  ) async {
    AudioService().playTap();
    final auth = AuthScope.of(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Đang nạp dữ liệu mẫu thực tế...')),
    );
    await DemoSeedService.ensureRichDemoData(
      user: user,
      appData: app,
      auth: auth,
      force: true,
    );
    AudioService().playSuccess();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Đã nạp đầy đủ dữ liệu sức khỏe, bữa ăn và tập luyện!'),
        ),
      );
  }

  Future<void> _quickLogWeight(
    BuildContext context,
    AppData app,
    User user,
  ) async {
    final auth = AuthScope.of(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final latest = app.health.latestOf(HealthMetricType.weight);
    final initialWeight = latest?.value ?? user.weightKg;
    final saved = await showDialog<double>(
      context: context,
      builder: (_) => _QuickWeightDialog(initialWeight: initialWeight),
    );
    if (saved == null || !mounted) return;
    try {
      final metric = await auth.updateProfile(
        weightKg: saved,
        recordWeightMetric: true,
      );
      if (metric != null) {
        await app.health.load(
          user.id,
          heightCm: user.heightCm,
          seedIfEmpty: user.email == 'minhanh@gmail.com',
        );
      }
      if (mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Đã ghi nhận cân nặng ${saved.toStringAsFixed(1)} kg.',
              ),
            ),
          );
      }
    } on AuthException catch (e) {
      if (mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  void _openMealPlanner(BuildContext context, AppData app, User? user) {
    AudioService().playTap();
    final hasProfile =
        app.nutrition.loadMealPlannerProfile(userId: user?.id) != null;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => hasProfile
            ? const MealPlanResultScreen()
            : const MealPlannerWizardScreen(),
      ),
    );
  }

  Widget _buildAnimatedChild(int index, Widget child) {
    if (_entranceController.isCompleted) return child;
    final safeIdx = index.clamp(0, _entranceOpacities.length - 1);
    return FadeTransition(
      opacity: _entranceOpacities[safeIdx],
      child: SlideTransition(
        position: _entranceSlides[safeIdx],
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final app = AppScope.of(context);
    final isDark = AppTheme.isDark(context);

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0A1310) : const Color(0xFFF1F7F4),
      drawer: _HomeExplorerDrawer(
        app: app,
        user: auth.currentUser,
        avatarImage: _getAvatarImage(auth.currentUser),
        onNavigateTab: (idx) {
          Navigator.of(context).pop();
          widget.onNavigate?.call(idx);
        },
        onOpenGoalSwitcher: () {
          Navigator.of(context).pop();
          showQuickGoalSwitcherSheet(context);
        },
        onOpenWellnessCorner: () {
          Navigator.of(context).pop();
          _showWellnessCornerSheet(context, app, auth.currentUser);
        },
        onOpenWebPortal: () {
          Navigator.of(context).pop();
          _openWebPortal(context);
        },
        onSeedDemo: () {
          final currentUser = auth.currentUser;
          Navigator.of(context).pop();
          if (currentUser != null) {
            _seedDemoData(context, app, currentUser);
          }
        },
      ),
      endDrawer: _DynamicNotificationDrawer(
        onOpenSettings: () {
          Navigator.of(context).pop();
          widget.onNavigate?.call(4);
        },
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Soft misty emerald-mint scenic backdrop spanning the upper viewport
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 360,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/home/home_misty_backdrop.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: 960,
                  errorBuilder: (_, __, ___) => DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isDark
                            ? const [Color(0xFF0C3427), Color(0xFF0A1310)]
                            : const [Color(0xFF2B7A5C), Color(0xFFF1F7F4)],
                      ),
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.55, 1.0],
                      colors: isDark
                          ? const [
                              Color(0xA6082018),
                              Color(0xD90A1310),
                              Color(0xFF0A1310),
                            ]
                          : const [
                              Color(0x45164E3A),
                              Color(0x33ECF7F2),
                              Color(0xFFF1F7F4),
                            ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            child: ListenableBuilder(
              listenable: Listenable.merge([
                app.health,
                app.nutrition,
                app.workout,
                app.steps,
                auth,
              ]),
              builder: (context, _) {
                final activeUser = auth.currentUser;
                final holistic = CrossModuleIntelligenceEngine.fromScope(
                  user: activeUser,
                  appData: app,
                );
                final bodySnapshot = BodyCompositionSnapshot.fromData(
                  user: activeUser,
                  health: app.health,
                );
                final macroTargets = app.nutrition.macroTargets(
                  activeUser?.healthGoal ?? 'Giữ dáng',
                );
                final baseWaterGoal = NutritionRepository.waterGoalFor(
                  bodySnapshot.weightKg ?? activeUser?.weightKg ?? 55,
                );
                final extraWater = holistic.postWorkoutAdvice.extraWaterMl;
                final weightPoints = app.health.metrics
                    .where((m) => m.type == HealthMetricType.weight)
                    .toList(growable: false);
                final isLandscape = AdaptiveLayout.isLandscape(context);

                final topBar = _buildTopGreetingBar(
                  context,
                  activeUser,
                  compact: isLandscape,
                );

                final heroBody = _buildAnimatedChild(
                  0,
                  HeroBodyDashboard(
                    consumedCalories: app.nutrition.todaySummary.calories,
                    calorieGoal: holistic.calorieGoal,
                    burnedCalories: holistic.caloriesBurnedToday,
                    body: bodySnapshot,
                    dateLabel: _datePillLabel(),
                    onTapDatePill: () {
                      AudioService().playTap();
                      showQuickGoalSwitcherSheet(context);
                    },
                    onTapCalories: () {
                      AudioService().playTap();
                      widget.onNavigate?.call(3);
                    },
                    onTapWeight: activeUser == null
                        ? null
                        : () => _quickLogWeight(context, app, activeUser),
                    onTapBody: () => showBodyCompositionSheet(
                      context,
                      snapshot: bodySnapshot,
                      onQuickWeight: activeUser == null
                          ? null
                          : () => _quickLogWeight(context, app, activeUser),
                      onOpenHealth: () => widget.onNavigate?.call(1),
                    ),
                    onViewDetails: () {
                      AudioService().playTap();
                      widget.onNavigate?.call(1);
                    },
                  ),
                );

                final quickActions = _buildAnimatedChild(
                  1,
                  QuickActionButtons(
                    onNutrition: () => widget.onNavigate?.call(3),
                    onWorkout: () => widget.onNavigate?.call(2),
                    onBody: () => widget.onNavigate?.call(1),
                    onQuickWeight: activeUser == null
                        ? null
                        : () => _quickLogWeight(context, app, activeUser),
                    onHeartRate: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HeartRateMeasureScreen(),
                      ),
                    ),
                    onSteps: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const StepTrackerScreen(),
                      ),
                    ),
                    onCoach: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HealthCoachScreen(),
                      ),
                    ),
                    onBreathing: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BreathingScreen(),
                      ),
                    ),
                  ),
                );

                final nutritionCard = _buildAnimatedChild(
                  2,
                  NutritionVisualization(
                    summary: app.nutrition.todaySummary,
                    calorieGoal: holistic.calorieGoal,
                    targets: macroTargets,
                    onCustomize: () {
                      AudioService().playTap();
                      showQuickGoalSwitcherSheet(context);
                    },
                    onTapCard: () {
                      AudioService().playTap();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AddFoodScreen(),
                        ),
                      );
                    },
                  ),
                );

                final activityCard = _buildAnimatedChild(
                  3,
                  ActivityDashboard(
                    burnedToday: holistic.caloriesBurnedToday,
                    minutesToday: holistic.workoutMinutesToday,
                    todaySteps: holistic.todaySteps,
                    weeklyCalories: _last7DayBurnedCalories(app.workout),
                    onViewDetails: () {
                      AudioService().playTap();
                      widget.onNavigate?.call(2);
                    },
                  ),
                );

                final hydrationCard = _buildAnimatedChild(
                  4,
                  HydrationTracker(
                    waterMl: app.nutrition.todayWaterMl,
                    goalMl: baseWaterGoal + extraWater,
                    extraWorkoutMl: extraWater,
                    onTapCard: () {
                      AudioService().playTap();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const WaterScreen(),
                        ),
                      );
                    },
                    onAddWater: (ml) async {
                      if (activeUser == null) return;
                      await app.nutrition.addWater(
                        userId: activeUser.id,
                        deltaMl: ml,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text('Đã thêm +$ml ml nước'),
                            action: SnackBarAction(
                              label: 'Hoàn tác',
                              onPressed: () =>
                                  app.nutrition.undoWater(userId: activeUser.id),
                            ),
                          ),
                        );
                    },
                  ),
                );

                final checkinCard = _buildAnimatedChild(
                  5,
                  SmartHealthCheckinCard(
                    compact: true,
                    onLogMetric: (_) => widget.onNavigate?.call(1),
                  ),
                );

                final insightsCard = _buildAnimatedChild(
                  6,
                  HealthInsightsSection(
                    snapshot: holistic,
                    weightPoints: weightPoints,
                    onNavigateTab: widget.onNavigate,
                    onOpenHealth: () => widget.onNavigate?.call(1),
                    onOpenMealPlanner: () =>
                        _openMealPlanner(context, app, activeUser),
                    onOpenWater: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const WaterScreen(),
                      ),
                    ),
                    onOpenCoach: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HealthCoachScreen(),
                      ),
                    ),
                    onOpenBreathing: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BreathingScreen(),
                      ),
                    ),
                  ),
                );

                if (isLandscape) {
                  return AdaptiveTwoPane(
                    leftFlex: 5,
                    rightFlex: 6,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    gap: 14,
                    left: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        topBar,
                        const SizedBox(height: 10),
                        heroBody,
                        const SizedBox(height: 12),
                        quickActions,
                      ],
                    ),
                    right: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        nutritionCard,
                        const SizedBox(height: 12),
                        activityCard,
                        const SizedBox(height: 12),
                        hydrationCard,
                        const SizedBox(height: 12),
                        checkinCard,
                        const SizedBox(height: 12),
                        insightsCard,
                      ],
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: [
                    topBar,
                    const SizedBox(height: 12),
                    heroBody,
                    const SizedBox(height: 14),
                    quickActions,
                    const SizedBox(height: 14),
                    nutritionCard,
                    const SizedBox(height: 14),
                    activityCard,
                    const SizedBox(height: 14),
                    hydrationCard,
                    const SizedBox(height: 12),
                    checkinCard,
                    const SizedBox(height: 14),
                    insightsCard,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopGreetingBar(
    BuildContext context,
    User? user, {
    bool compact = false,
  }) {
    final displayName = user?.effectiveDisplayName ?? 'bạn';
    final avatarImage = _getAvatarImage(user);

    return Row(
      children: [
        Builder(
          builder: (btnCtx) => _GlassCircleButton(
            key: const ValueKey('home_open_left_drawer_btn'),
            icon: Icons.menu_rounded,
            tooltip: 'Mở menu khám phá',
            onTap: () {
              AudioService().playSlide();
              Scaffold.of(btnCtx).openDrawer();
            },
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: () {
            AudioService().playTap();
            widget.onNavigate?.call(4);
          },
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.85),
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 10,
                ),
              ],
            ),
            child: CircleAvatar(
              radius: compact ? 18 : 21,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              backgroundImage: avatarImage,
              onBackgroundImageError: (_, __) {},
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 17 : 19,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -0.3,
                  shadows: [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
              Text(
                _getGreeting(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.90),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Builder(
          builder: (btnCtx) => _GlassCircleButton(
            icon: Icons.notifications_rounded,
            tooltip: 'Thông báo',
            showBadge: true,
            onTap: () {
              AudioService().playSlide();
              Scaffold.of(btnCtx).openEndDrawer();
            },
          ),
        ),
      ],
    );
  }
}

class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.showBadge = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final bool showBadge;

  @override
  Widget build(BuildContext context) {
    final btn = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.42),
              width: 1,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              if (showBadge)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

// =============================================================================
// LEFT DRAWER — Khám phá & Điều phối nhanh
// =============================================================================

class _HomeExplorerDrawer extends StatelessWidget {
  const _HomeExplorerDrawer({
    required this.app,
    required this.user,
    required this.avatarImage,
    required this.onNavigateTab,
    required this.onOpenGoalSwitcher,
    required this.onOpenWellnessCorner,
    required this.onOpenWebPortal,
    required this.onSeedDemo,
  });

  final AppData app;
  final User? user;
  final ImageProvider avatarImage;
  final ValueChanged<int> onNavigateTab;
  final VoidCallback onOpenGoalSwitcher;
  final VoidCallback onOpenWellnessCorner;
  final VoidCallback onOpenWebPortal;
  final VoidCallback onSeedDemo;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final u = user;

    return Drawer(
      backgroundColor: AppTheme.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(26)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              decoration: BoxDecoration(
                color: AppTheme.tintOf(
                  context,
                  AppTheme.lightGreen,
                  AppTheme.primary,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: Colors.white,
                        backgroundImage: avatarImage,
                        onBackgroundImageError: (_, __) {},
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u?.effectiveDisplayName ?? 'HealthFlow',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                            Text(
                              u != null
                                  ? '${u.heightCm.round()} cm · ${u.weightKg.toStringAsFixed(1)} kg · BMI ${u.bmi.toStringAsFixed(1)}'
                                  : 'Chưa cập nhật hồ sơ',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (u != null) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: onOpenGoalSwitcher,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(38),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.tune_rounded, size: 17),
                      label: Text(
                        'Mục tiêu: ${u.healthGoal}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _DrawerItem(
                    icon: Icons.spa_outlined,
                    color: AppTheme.purple,
                    title: 'Góc Thư giãn & Năng lượng',
                    subtitle: 'Tâm trạng, sinh lực & nhiệm vụ nhỏ',
                    onTap: onOpenWellnessCorner,
                  ),
                  const Divider(height: 12, indent: 16, endIndent: 16),
                  _DrawerItem(
                    icon: Icons.favorite_outline_rounded,
                    color: AppTheme.pink,
                    title: 'Sức khỏe',
                    onTap: () => onNavigateTab(1),
                  ),
                  _DrawerItem(
                    icon: Icons.fitness_center_rounded,
                    color: AppTheme.primary,
                    title: 'Tập luyện',
                    onTap: () => onNavigateTab(2),
                  ),
                  _DrawerItem(
                    icon: Icons.restaurant_menu_rounded,
                    color: AppTheme.orange,
                    title: 'Dinh dưỡng',
                    onTap: () => onNavigateTab(3),
                  ),
                  _DrawerItem(
                    icon: Icons.water_drop_outlined,
                    color: AppTheme.blue,
                    title: 'Nước uống',
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const WaterScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerItem(
                    icon: Icons.directions_walk_rounded,
                    color: AppTheme.primary,
                    title: 'Đi bộ & Bước chân',
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StepTrackerScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerItem(
                    icon: Icons.chat_bubble_outline_rounded,
                    color: AppTheme.blue,
                    title: 'Trợ lý sức khỏe',
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const HealthCoachScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 12, indent: 16, endIndent: 16),
                  _DrawerItem(
                    icon: Icons.public_rounded,
                    color: AppTheme.blue,
                    title: 'Trang Web HealthFlow',
                    onTap: onOpenWebPortal,
                  ),
                  _DrawerItem(
                    icon: Icons.groups_outlined,
                    color: AppTheme.primary,
                    title: 'Thông tin nhà sáng lập',
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AboutTeamScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerItem(
                    icon: Icons.auto_fix_high_rounded,
                    color: AppTheme.orange,
                    title: 'Nạp dữ liệu mẫu thực tế',
                    onTap: onSeedDemo,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: Icon(icon, color: color, size: 22),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimaryOf(context),
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondaryOf(context),
              ),
            ),
      onTap: onTap,
    );
  }
}

// =============================================================================
// RIGHT DRAWER — Thông báo & Tiến độ trong ngày
// =============================================================================

class _DynamicNotificationDrawer extends StatefulWidget {
  const _DynamicNotificationDrawer({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  State<_DynamicNotificationDrawer> createState() =>
      _DynamicNotificationDrawerState();
}

class _DynamicNotificationDrawerState extends State<_DynamicNotificationDrawer> {
  Map<ReminderKind, ReminderConfig>? _reminders;

  @override
  void initState() {
    super.initState();
    MealReminderService().load().then((value) {
      if (mounted) setState(() => _reminders = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context, listen: true);
    final user = AuthScope.of(context).currentUser;

    final items = <Widget>[];

    final waterGoal = NutritionRepository.waterGoalFor(user?.weightKg ?? 55);
    final waterMissing = waterGoal - app.nutrition.todayWaterMl;
    items.add(
      _NotificationTile(
        title: waterMissing > 0 ? 'Nhắc uống nước hôm nay' : 'Đạt mục tiêu nước!',
        subtitle: waterMissing > 0
            ? 'Bạn còn thiếu $waterMissing ml để đạt $waterGoal ml hôm nay.'
            : 'Tuyệt vời! Bạn đã uống đủ $waterGoal ml hôm nay.',
        time: 'Hôm nay',
        icon: Icons.water_drop_rounded,
        color: AppTheme.blue,
      ),
    );

    final summary = app.nutrition.todaySummary;
    items.add(
      _NotificationTile(
        title: summary.remainingCalories >= 0
            ? 'Năng lượng còn lại hôm nay'
            : 'Đã vượt mục tiêu calo',
        subtitle: summary.remainingCalories >= 0
            ? 'Bạn còn ${summary.remainingCalories} kcal trong mục tiêu ${summary.calorieGoal} kcal.'
            : 'Bạn đã nạp vượt ${-summary.remainingCalories} kcal so với mục tiêu.',
        time: 'Cập nhật trực tiếp',
        icon: Icons.local_fire_department_rounded,
        color: AppTheme.orange,
      ),
    );

    final minsLeft =
        WorkoutRepository.dailyMinuteGoal - app.workout.minutesToday;
    items.add(
      _NotificationTile(
        title: minsLeft > 0
            ? 'Mục tiêu vận động'
            : 'Hoàn thành mục tiêu tập luyện!',
        subtitle: minsLeft > 0
            ? 'Còn $minsLeft phút nữa để đạt ${WorkoutRepository.dailyMinuteGoal} phút vận động hôm nay.'
            : 'Bạn đã tập ${app.workout.minutesToday} phút và đốt ${app.workout.caloriesBurnedToday} kcal.',
        time: 'Hôm nay',
        icon: Icons.fitness_center_rounded,
        color: AppTheme.pink,
      ),
    );

    final activeReminders =
        _reminders?.entries.where((e) => e.value.enabled).toList() ?? const [];
    for (final entry in activeReminders) {
      items.add(
        _NotificationTile(
          title: 'Lịch nhắc ${entry.key.label.toLowerCase()}',
          subtitle: entry.key.body,
          time: 'Hằng ngày lúc ${entry.value.timeLabel}',
          icon: Icons.alarm_on_rounded,
          color: AppTheme.primary,
        ),
      );
    }

    final sync = SyncService.instance;
    items.add(
      _NotificationTile(
        title: sync.isCloudSessionActive
            ? 'Đồng bộ dữ liệu đám mây'
            : 'Sao lưu trên thiết bị',
        subtitle: sync.lastMessage ??
            'Dữ liệu sức khỏe và bữa ăn luôn được lưu tự động. Chạm bên dưới để mở Cài đặt sao lưu.',
        time: sync.isCloudSessionActive ? 'Đang hoạt động' : 'Tự động lưu',
        icon: sync.isCloudSessionActive
            ? Icons.cloud_done_rounded
            : Icons.verified_outlined,
        color: AppTheme.purple,
      ),
    );

    return Drawer(
      backgroundColor: AppTheme.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.08),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.tintOf(
                        context,
                        AppTheme.lightGreen,
                        AppTheme.primary,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.notifications_active_rounded,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Thông báo',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryOf(context),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: items,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: OutlinedButton.icon(
                onPressed: widget.onOpenSettings,
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('Cài đặt nhắc nhở & đồng bộ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickWeightDialog extends StatefulWidget {
  const _QuickWeightDialog({required this.initialWeight});

  final double initialWeight;

  @override
  State<_QuickWeightDialog> createState() => _QuickWeightDialogState();
}

class _QuickWeightDialogState extends State<_QuickWeightDialog> {
  late final TextEditingController _ctrl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.initialWeight > 0
          ? widget.initialWeight.toStringAsFixed(1)
          : '',
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final w = double.tryParse(_ctrl.text.trim().replaceAll(',', '.'));
    if (w == null || w < 10 || w > 300) {
      setState(() => _errorText = 'Nhập cân nặng hợp lệ từ 10 đến 300 kg.');
      return;
    }
    Navigator.of(context).pop(w);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Ghi nhanh cân nặng'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
        ],
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: 'Cân nặng hiện tại',
          suffixText: 'kg',
          errorText: _errorText,
          prefixIcon: const Icon(Icons.monitor_weight_outlined, size: 20),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.title,
    required this.subtitle,
    required this.time,
    required this.icon,
    required this.color,
  });

  final String title;
  final String subtitle;
  final String time;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: AppTheme.isDark(context) ? 0.12 : 0.06),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppTheme.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondaryOf(context),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    time,
                    style: TextStyle(
                      fontSize: 11,
                      color: color.withValues(alpha: 0.9),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
