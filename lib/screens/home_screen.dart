// ignore_for_file: unnecessary_underscores

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter, HapticFeedback;

import '../data/app_scope.dart';
import '../data/auth_repository.dart';
import '../data/auth_scope.dart';
import '../data/health_repository.dart';
import '../data/nutrition_repository.dart';
import '../data/workout_repository.dart';
import '../features/meal_planner/screens/meal_plan_result_screen.dart';
import '../features/meal_planner/screens/meal_planner_wizard_screen.dart';
import '../models/health_metric.dart';
import '../models/nutrition.dart';
import '../models/user.dart';
import '../services/audio_service.dart';
import '../services/cross_module_intelligence.dart';
import '../services/firebase_bootstrap.dart';
import '../services/meal_reminder_service.dart';
import '../services/step_counter_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../utils/achievements.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/holistic_loop_card.dart';
import '../widgets/home_interactive_hub.dart';
import '../widgets/user_avatar.dart';
import 'add_food_screen.dart';
import 'breathing_screen.dart';
import 'health_coach_screen.dart';
import 'step_tracker_screen.dart';
import 'water_screen.dart';

/// Trang chủ (Dashboard) theo bản thiết kế: lời chào, thẻ năng lượng, các chỉ
/// số sức khỏe, hoạt động trong ngày và lối vào nhanh các mục khác.
class HomeScreen extends StatefulWidget {
  /// Gọi khi người dùng bấm vào lối vào nhanh, để chuyển tab ở màn hình chính.
  final ValueChanged<int>? onNavigate;

  const HomeScreen({
    super.key,
    this.onNavigate,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _pulseController;
  late final List<Animation<double>> _entranceOpacities;
  late final List<Animation<Offset>> _entranceSlides;

  /// Cache ảnh đại diện để tránh giật khi vẽ lại.
  ImageProvider? _cachedAvatarImage;
  String? _lastAvatarPath;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _entranceOpacities = List.generate(12, (index) {
      final delay = (index * 0.08).clamp(0.0, 0.6);
      final end = (delay + 0.4).clamp(0.0, 1.0);
      return CurvedAnimation(
        parent: _entranceController,
        curve: Interval(delay, end, curve: Curves.easeOutCubic),
      );
    });
    _entranceSlides = [
      for (final anim in _entranceOpacities)
        Tween<Offset>(
          begin: const Offset(0, 0.08),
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

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  /// Chuẩn bị và cache sẵn ảnh đại diện cho người dùng (hỗ trợ cả Base64 cloud).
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

  /// Lời chào theo thời gian trong ngày.
  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Chào buổi sáng';
    if (hour < 18) return 'Chào buổi chiều';
    return 'Chào buổi tối';
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final user = auth.currentUser;

    // `AppData` được lấy không theo dõi thay đổi; dữ liệu được vẽ lại nhờ
    // các `ListenableBuilder` bên dưới nên phạm vi vẽ lại hẹp.
    final app = AppScope.of(context);

    return Scaffold(
      endDrawer: _buildNotificationDrawer(context),
      body: SafeArea(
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
            final isLandscape = AdaptiveLayout.isLandscape(context);
            if (isLandscape) {
              return AdaptiveTwoPane(
                    leftFlex: 5,
                    rightFlex: 6,
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                    left: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildAnimatedChild(
                          0,
                          _buildHeader(context, app, user, compact: true),
                        ),
                        const SizedBox(height: 14),
                        _buildAnimatedChild(
                          1,
                          SmartToolsBentoStrip(
                            onQuickWeight: user == null
                                ? null
                                : () => _quickLogWeight(context, app, user),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildAnimatedChild(
                          2,
                          VitalityCompanionCard(app: app, user: user),
                        ),
                        const SizedBox(height: 14),
                        _buildAnimatedChild(
                          3,
                          EnergyBubbleTankCard(app: app, user: user),
                        ),
                        const SizedBox(height: 14),
                        _buildAnimatedChild(
                          3,
                          MoodEnergyCheckInCard(
                            app: app,
                            user: user,
                            onNavigateTab: widget.onNavigate,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildAnimatedChild(
                          4,
                          DailyMiniQuestCard(userId: user?.id),
                        ),
                        const SizedBox(height: 16),
                        _buildAnimatedChild(9, _buildQuickAccess()),
                        const SizedBox(height: 14),
                        _buildAnimatedChild(10, const _DailyTip()),
                      ],
                    ),
                    right: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildAnimatedChild(1, _buildStatsRow(app, activeUser)),
                        const SizedBox(height: 14),
                        _buildAnimatedChild(
                          2,
                          _buildHolisticLoopCard(
                            context,
                            app,
                            activeUser,
                            holistic,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildAnimatedChild(
                          2,
                          _CalorieCard(
                            summary: app.nutrition.summary,
                            burnedCalories: app.workout.caloriesBurnedToday,
                            onTap: () {
                              AudioService().playTap();
                              widget.onNavigate?.call(3);
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildAnimatedChild(
                          3,
                          _ActivityRow(
                            minutesToday: app.workout.minutesToday,
                            goalPercent: app.workout.goalPercent,
                            caloriesBurned: app.workout.caloriesBurnedToday,
                            onTap: () {
                              AudioService().playTap();
                              widget.onNavigate?.call(2);
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                        _buildAnimatedChild(4, _buildHealthSection(app, user)),
                        const SizedBox(height: 18),
                        _buildAnimatedChild(5, _buildMealSection(app)),
                        const SizedBox(height: 18),
                        _buildAnimatedChild(6, _buildMacroSection(app)),
                        const SizedBox(height: 18),
                        _buildAnimatedChild(7, _buildWaterSection(app, user)),
                        const SizedBox(height: 18),
                        _buildAnimatedChild(8, _buildAchievementSection(app)),
                      ],
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                  children: [
                    _buildAnimatedChild(0, _buildHeader(context, app, user)),
                    const SizedBox(height: 16),
                    _buildAnimatedChild(
                      1,
                      SmartToolsBentoStrip(
                        onQuickWeight: user == null
                            ? null
                            : () => _quickLogWeight(context, app, user),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildAnimatedChild(1, _buildStatsRow(app, activeUser)),
                    const SizedBox(height: 16),
                    _buildAnimatedChild(
                      2,
                      _buildHolisticLoopCard(
                        context,
                        app,
                        activeUser,
                        holistic,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _buildAnimatedChild(
                      2,
                      VitalityCompanionCard(app: app, user: user),
                    ),
                    const SizedBox(height: 16),
                    _buildAnimatedChild(
                      2,
                      EnergyBubbleTankCard(app: app, user: user),
                    ),
                    const SizedBox(height: 16),
                    _buildAnimatedChild(
                      2,
                      MoodEnergyCheckInCard(
                        app: app,
                        user: user,
                        onNavigateTab: widget.onNavigate,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildAnimatedChild(
                      3,
                      DailyMiniQuestCard(userId: user?.id),
                    ),
                    const SizedBox(height: 18),
                    _buildAnimatedChild(
                      3,
                      _CalorieCard(
                        summary: app.nutrition.summary,
                        burnedCalories: app.workout.caloriesBurnedToday,
                        onTap: () {
                          AudioService().playTap();
                          widget.onNavigate?.call(3);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildAnimatedChild(
                      3,
                      _ActivityRow(
                        minutesToday: app.workout.minutesToday,
                        goalPercent: app.workout.goalPercent,
                        caloriesBurned: app.workout.caloriesBurnedToday,
                        onTap: () {
                          AudioService().playTap();
                          widget.onNavigate?.call(2);
                        },
                      ),
                    ),
                    const SizedBox(height: 22),
                    _buildAnimatedChild(4, _buildHealthSection(app, user)),
                    const SizedBox(height: 22),
                    _buildAnimatedChild(5, _buildMealSection(app)),
                    const SizedBox(height: 22),
                    _buildAnimatedChild(6, _buildMacroSection(app)),
                    const SizedBox(height: 22),
                    _buildAnimatedChild(7, _buildWaterSection(app, user)),
                    const SizedBox(height: 22),
                    _buildAnimatedChild(8, _buildAchievementSection(app)),
                    const SizedBox(height: 22),
                    _buildAnimatedChild(9, _buildQuickAccess()),
                    const SizedBox(height: 18),
                    _buildAnimatedChild(10, const _DailyTip()),
                  ],
                );
          },
        ),
      ),
    );
  }

  /// Hiệu ứng xuất hiện lệch giờ cho từng phần tử (tự tắt khi chạy xong).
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

  // ---------------------------------------------------------------------------
  // Header
  // ---------------------------------------------------------------------------

  Widget _buildHeader(
    BuildContext context,
    AppData app,
    User? user, {
    bool compact = false,
  }) {
    final now = DateTime.now();
    const weekdays = [
      'Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm',
      'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật',
    ];

    final weekday = weekdays[now.weekday - 1];
    final date = '$weekday, ${now.day}/${now.month}/${now.year}';
    final displayName = user?.effectiveDisplayName ?? 'bạn';
    final avatarImage = _getAvatarImage(user);
    final greeting = _getGreeting();
    final wellnessScore = computeDailyWellnessScore(app: app, user: user);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Thanh thông tin mảnh gọn phía trên (không chiếm chiều cao dư thừa)
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                color: AppTheme.textSecondaryOf(context),
                size: 13.5,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondaryOf(context),
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _StorageStatusChip(
                onTap: () {
                  AudioService().playTap();
                  widget.onNavigate?.call(4);
                },
              ),
            ],
          ),
        ),
        // Bento Hero Card hiện đại kèm Điểm Sinh Lực 0-100
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image(
                    image: const ResizeImage(
                      AssetImage('assets/images/auth/auth_bg.jpg'),
                      height: 400,
                    ),
                    fit: BoxFit.cover,
                    color: Colors.black.withValues(alpha: 0.42),
                    colorBlendMode: BlendMode.darken,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(compact ? 16 : 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$greeting,',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$displayName 👋',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 20 : 23,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: -0.5,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _GlassButton(
                            icon: Icons.notifications_active_rounded,
                            onTap: () => Scaffold.of(context).openEndDrawer(),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () {
                              AudioService().playTap();
                              widget.onNavigate?.call(4);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: 0.7),
                                    Colors.white.withValues(alpha: 0.2),
                                  ],
                                ),
                              ),
                              child: CircleAvatar(
                                radius: compact ? 20 : 22,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.2),
                                backgroundImage: avatarImage,
                                onBackgroundImageError: (_, __) {},
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          DailyWellnessScoreBadge(score: wellnessScore),
                          if (user != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.flag_rounded,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    user.healthGoal,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHolisticLoopCard(
    BuildContext context,
    AppData app,
    User? user,
    HolisticProfileSnapshot holistic,
  ) {
    return HolisticLoopCard(
      snapshot: holistic,
      onNavigateTab: widget.onNavigate,
      onOpenMealPlanner: () {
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
      },
      onOpenWater: () {
        AudioService().playTap();
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const WaterScreen()),
        );
      },
      onOpenCoach: () {
        AudioService().playTap();
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const HealthCoachScreen()),
        );
      },
      onOpenBreathing: () {
        AudioService().playTap();
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const BreathingScreen()),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Stats Row – 3 chỉ số mini nổi bật ngay dưới header
  // ---------------------------------------------------------------------------

  Widget _buildStatsRow(AppData app, User? user) {
    final summary = app.nutrition.summary;
    final waterMl = app.nutrition.waterMl;
    final waterGoal = NutritionRepository.waterGoalFor(user?.weightKg ?? 55);
    final waterPercent = waterGoal > 0
        ? ((waterMl / waterGoal) * 100).round().clamp(0, 999)
        : 0;

    return Row(
      children: [
        Expanded(
          child: _MiniStatCard(
            icon: Icons.local_fire_department_rounded,
            label: 'Calo nạp',
            value: '${summary.calories}',
            unit: 'kcal',
            color: AppTheme.orange,
            background: AppTheme.lightOrange,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MiniStatCard(
            icon: Icons.fitness_center_rounded,
            label: 'Đã đốt',
            value: '${app.workout.caloriesBurnedToday}',
            unit: 'kcal',
            color: AppTheme.pink,
            background: AppTheme.lightPink,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MiniStatCard(
            icon: Icons.water_drop_rounded,
            label: 'Nước',
            value: '$waterPercent',
            unit: '%',
            color: AppTheme.blue,
            background: AppTheme.lightBlue,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Health Section
  // ---------------------------------------------------------------------------

  Widget _buildHealthSection(AppData app, User? user) {
    return Column(
      children: [
        _SectionHeading(
          title: 'Chỉ số sức khỏe',
          actionText: 'Xem tất cả',
          onAction: () {
            AudioService().playTap();
            widget.onNavigate?.call(1);
          },
        ),
        const SizedBox(height: 12),
        _HealthOverview(
          health: app.health,
          bmi: user?.bmi ?? 0,
          bmiLabel: user?.bmiLabel ?? 'Chưa có dữ liệu',
          onTapWeight: user == null
              ? null
              : () => _quickLogWeight(context, app, user),
        ),
        if (user != null) ...[
          const SizedBox(height: 12),
          _StepCounterCard(user: user, health: app.health),
        ],
      ],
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

  // ---------------------------------------------------------------------------
  // Meal Summary Section
  // ---------------------------------------------------------------------------

  Widget _buildMealSection(AppData app) {
    return Column(
      children: [
        _SectionHeading(
          title: 'Thói quen hôm nay',
          actionText: 'Dinh dưỡng',
          onAction: () {
            AudioService().playTap();
            widget.onNavigate?.call(3);
          },
        ),
        const SizedBox(height: 12),
        _MealSummaryCard(
          nutrition: app.nutrition,
          onTapSlot: (slot) {
            AudioService().playTap();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AddFoodScreen(initialSlot: slot),
              ),
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Macro nutrients breakdown
  // ---------------------------------------------------------------------------

  Widget _buildMacroSection(AppData app) {
    final summary = app.nutrition.summary;
    return Column(
      children: [
        const _SectionHeading(
          title: 'Phân bổ chất dinh dưỡng',
          subtitle: 'Tỉ lệ Protein – Carbs – Fat',
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surfaceOf(context),
            borderRadius: BorderRadius.circular(22),
            boxShadow: AppTheme.softShadow(opacity: 0.04),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 90,
                height: 90,
                child: CustomPaint(
                  painter: _MacroRingPainter(
                    proteinPercent: summary.proteinPercent,
                    carbsPercent: summary.carbsPercent,
                    fatPercent: summary.fatPercent,
                  ),
                  child: Center(
                    child: Text(
                      '${summary.calories}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryOf(context),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: [
                    _MacroRow(
                      label: 'Protein',
                      grams: summary.protein,
                      percent: summary.proteinPercent,
                      color: AppTheme.blue,
                    ),
                    const SizedBox(height: 12),
                    _MacroRow(
                      label: 'Carbs',
                      grams: summary.carbs,
                      percent: summary.carbsPercent,
                      color: AppTheme.orange,
                    ),
                    const SizedBox(height: 12),
                    _MacroRow(
                      label: 'Fat',
                      grams: summary.fat,
                      percent: summary.fatPercent,
                      color: AppTheme.pink,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Water Section
  // ---------------------------------------------------------------------------

  Widget _buildWaterSection(AppData app, User? user) {
    final waterMl = app.nutrition.waterMl;
    final weightKg = user?.weightKg ?? 55;
    final waterGoal = NutritionRepository.waterGoalFor(weightKg);
    final waterProgress =
        waterGoal > 0 ? (waterMl / waterGoal).clamp(0.0, 1.0) : 0.0;
    final waterPercent = (waterProgress * 100).round();
    final cups = (waterMl / (app.nutrition.cupMl)).ceil();

    return Column(
      children: [
        _SectionHeading(
          title: 'Nước uống hôm nay',
          actionText: 'Chi tiết',
          onAction: () {
            AudioService().playTap();
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WaterScreen()),
            );
          },
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              colors: AppTheme.isDark(context)
                  ? [
                      AppTheme.blue.withValues(alpha: 0.18),
                      AppTheme.darkSurface,
                    ]
                  : [
                      AppTheme.blue.withValues(alpha: 0.08),
                      AppTheme.lightBlue,
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: AppTheme.blue.withValues(alpha: 0.18),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final scale = 1.0 + (_pulseController.value * 0.05);
                    return Transform.scale(
                      scale: scale,
                      child: child,
                    );
                  },
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: waterProgress,
                            strokeWidth: 7,
                            strokeCap: StrokeCap.round,
                            backgroundColor: AppTheme.blue.withValues(alpha: 0.15),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                                AppTheme.blue),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.water_drop_rounded,
                                color: AppTheme.blue, size: 18),
                            const SizedBox(height: 2),
                            Text(
                              '$waterPercent%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.blue,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: '$waterMl',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryOf(context),
                              fontFamily: AppTheme.fontFamily,
                            ),
                          ),
                          TextSpan(
                            text: ' / $waterGoal ml',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondaryOf(context),
                              fontFamily: AppTheme.fontFamily,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: waterProgress,
                        minHeight: 6,
                        backgroundColor: AppTheme.blue.withValues(alpha: 0.12),
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(AppTheme.blue),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Đã uống $cups cốc · Mục tiêu $waterGoal ml',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondaryOf(context),
                            ),
                          ),
                        ),
                        if (user != null)
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              HapticFeedback.selectionClick();
                              AudioService().playTap();
                              final messenger = ScaffoldMessenger.of(context);
                              final cup = app.nutrition.cupMl;
                              await app.nutrition.addWater(
                                userId: user.id,
                                deltaMl: cup,
                              );
                              if (!mounted) return;
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text('Đã thêm +$cup ml nước'),
                                    action: SnackBarAction(
                                      label: 'Hoàn tác',
                                      onPressed: () =>
                                          app.nutrition.undoWater(userId: user.id),
                                    ),
                                  ),
                                );
                            },
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 15),
                            label: Text(
                              '+${app.nutrition.cupMl}ml',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Achievements & Streak Section
  // ---------------------------------------------------------------------------

  Widget _buildAchievementSection(AppData app) {
    final ach = app.nutrition.achievements;
    return Column(
      children: [
        _SectionHeading(
          title: 'Thành tích & Chuỗi ngày',
          subtitle: 'Tổng hợp kỷ luật ghi nhật ký của bạn',
          actionText: 'Chi tiết',
          onAction: () {
            AudioService().playTap();
            widget.onNavigate?.call(3);
          },
        ),
        const SizedBox(height: 12),
        _AchievementSummaryCard(achievements: ach),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Quick Access
  // ---------------------------------------------------------------------------

  Widget _buildQuickAccess() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: 'Khám phá',
          subtitle: 'Truy cập nhanh các tính năng',
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _QuickAccessCard(
                title: 'Sức khỏe',
                subtitle: 'Chỉ số',
                icon: Icons.favorite_rounded,
                color: AppTheme.pink,
                background: AppTheme.lightPink,
                onTap: () {
                  AudioService().playTap();
                  widget.onNavigate?.call(1);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAccessCard(
                title: 'Tập luyện',
                subtitle: 'Bài tập',
                icon: Icons.fitness_center_rounded,
                color: AppTheme.primary,
                background: AppTheme.lightGreen,
                onTap: () {
                  AudioService().playTap();
                  widget.onNavigate?.call(2);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAccessCard(
                title: 'Dinh dưỡng',
                subtitle: 'Thực đơn',
                icon: Icons.restaurant_rounded,
                color: AppTheme.orange,
                background: AppTheme.lightOrange,
                onTap: () {
                  AudioService().playTap();
                  widget.onNavigate?.call(3);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAccessCard(
                title: 'Định lượng',
                subtitle: 'Thức ăn',
                icon: Icons.scale_rounded,
                color: AppTheme.blue,
                background: AppTheme.lightBlue,
                onTap: () {
                  AudioService().playTap();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AddFoodScreen(initialByGrams: true),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Notification Drawer (tổng hợp nhắc nhở thật + tiến độ trong ngày + đồng bộ)
  // ---------------------------------------------------------------------------

  Widget _buildNotificationDrawer(BuildContext context) {
    return _DynamicNotificationDrawer(
      onOpenSettings: () {
        Navigator.of(context).pop();
        widget.onNavigate?.call(4);
      },
    );
  }
}

class _StorageStatusChip extends StatelessWidget {
  const _StorageStatusChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cloudActive = FirebaseBootstrap.isAvailable &&
        FirebaseBootstrap.auth?.currentUser != null;
    final bgColor = cloudActive
        ? AppTheme.tintOf(context, AppTheme.lightGreen, AppTheme.primary)
        : AppTheme.tintOf(context, AppTheme.lightBlue, AppTheme.blue);
    final fgColor = cloudActive ? AppTheme.primary : AppTheme.blue;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              cloudActive ? Icons.cloud_done_rounded : Icons.verified_outlined,
              size: 13,
              color: fgColor,
            ),
            const SizedBox(width: 5),
            Text(
              cloudActive ? 'Đã đồng bộ' : 'Đã lưu trên máy',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AchievementSummaryCard extends StatelessWidget {
  const _AchievementSummaryCard({required this.achievements});

  final NutritionAchievements achievements;

  @override
  Widget build(BuildContext context) {
    final unlocked = achievements.badges.where((b) => b.unlocked).toList();
    final totalBadges =
        achievements.badges.isEmpty ? 7 : achievements.badges.length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.tintOf(
                    context,
                    AppTheme.lightOrange,
                    AppTheme.orange,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.local_fire_department_rounded,
                  color: AppTheme.orange,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${achievements.currentStreak} ngày liên tiếp',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Kỷ lục: ${achievements.bestStreak} ngày · ${achievements.unlockedCount}/$totalBadges huy hiệu',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (unlocked.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final badge in unlocked.take(4))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.tintOf(
                        context,
                        AppTheme.lightGreen,
                        AppTheme.primary,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${badge.emoji} ${badge.title}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.isDark(context)
                            ? AppTheme.darkTextPrimary
                            : AppTheme.primaryDark,
                      ),
                    ),
                  ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 10),
            Text(
              'Ghi lại bữa ăn mỗi ngày để mở khóa các huy hiệu đầu tiên.',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondaryOf(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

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

    // 1. Tiến độ nước uống thực tế
    final waterGoal = NutritionRepository.waterGoalFor(user?.weightKg ?? 55);
    final waterMissing = waterGoal - app.nutrition.waterMl;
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

    // 2. Tiến độ calo thực tế
    final summary = app.nutrition.summary;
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

    // 3. Tiến độ tập luyện thực tế
    final minsLeft =
        WorkoutRepository.dailyMinuteGoal - app.workout.minutesToday;
    items.add(
      _NotificationTile(
        title: minsLeft > 0 ? 'Mục tiêu vận động' : 'Hoàn thành mục tiêu tập luyện!',
        subtitle: minsLeft > 0
            ? 'Còn $minsLeft phút nữa để đạt ${WorkoutRepository.dailyMinuteGoal} phút vận động hôm nay.'
            : 'Bạn đã tập ${app.workout.minutesToday} phút và đốt ${app.workout.caloriesBurnedToday} kcal.',
        time: 'Hôm nay',
        icon: Icons.fitness_center_rounded,
        color: AppTheme.pink,
      ),
    );

    // 4. Lịch nhắc bữa ăn đang bật từ SQLite
    final activeReminders = _reminders?.entries
            .where((e) => e.value.enabled)
            .toList() ??
        const [];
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

    // 5. Trạng thái đồng bộ dữ liệu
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

// =============================================================================
// SHARED PRIVATE WIDGETS
// =============================================================================

/// Nút kính mờ trong header.
class _GlassButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _GlassButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
              width: 1,
            ),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

/// Thẻ thống kê nhỏ 3 cột.
class _MiniStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color color;
  final Color background;

  const _MiniStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.tintOf(context, background, color),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 8),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
                TextSpan(
                  text: ' $unit',
                  style: TextStyle(
                    fontSize: 10,
                    color: color.withValues(alpha: 0.7),
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tiêu đề một nhóm nội dung, kèm liên kết hành động bên phải nếu có.
class _SectionHeading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionText;
  final VoidCallback? onAction;

  const _SectionHeading({
    required this.title,
    this.subtitle,
    this.actionText,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondaryOf(context),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (actionText != null)
          GestureDetector(
            onTap: onAction,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.tintOf(
                  context,
                  AppTheme.lightGreen,
                  AppTheme.primary,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                '',
                style: TextStyle(fontSize: 0),
              ),
            ).copyActionChild(actionText!),
          ),
      ],
    );
  }
}

extension on Container {
  Widget copyActionChild(String label) {
    return Container(
      padding: padding,
      decoration: decoration,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: AppTheme.primary,
        ),
      ),
    );
  }
}

/// Thẻ năng lượng đã nạp trong ngày (tính Net Calories: trừ ăn vào + cộng bù tập luyện).
class _CalorieCard extends StatelessWidget {
  final NutritionSummary summary;
  final int burnedCalories;
  final VoidCallback? onTap;

  const _CalorieCard({
    required this.summary,
    this.burnedCalories = 0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final consumed = summary.calories;
    final target = summary.calorieGoal;
    final effectiveBudget = target + burnedCalories;
    final progress =
        effectiveBudget > 0 ? (consumed / effectiveBudget).clamp(0.0, 1.0) : 0.0;
    final percent = (progress * 100).round();
    final remaining = effectiveBudget - consumed;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.25),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                // Background image (tối ưu GPU, không dùng ImageFilter.blur trong ScrollView)
                Positioned.fill(
                  child: Image(
                    image: const ResizeImage(
                      AssetImage('assets/images/welcome/welcome_food.jpg'),
                      width: 800,
                    ),
                    fit: BoxFit.cover,
                    color: Colors.black.withValues(alpha: 0.25),
                    colorBlendMode: BlendMode.darken,
                  ),
                ),
                // Gradient overlay cho phép hình nền hiện rõ hơn
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppTheme.primaryDark.withValues(alpha: 0.70),
                          AppTheme.primary.withValues(alpha: 0.40),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
                ),
                // Content
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.17),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.local_fire_department_rounded,
                              color: Colors.white,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Tổng calo hôm nay',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$percent%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _formatThousands(consumed),
                                  style: const TextStyle(
                                    fontSize: 36,
                                    height: 1.1,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '/ ${_formatThousands(target)} kcal',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.white.withValues(alpha: 0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 82,
                            height: 82,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox.expand(
                                  child: CircularProgressIndicator(
                                    value: progress,
                                    strokeWidth: 8,
                                    strokeCap: StrokeCap.round,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.2),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.restaurant_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$percent%',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor:
                              Colors.white.withValues(alpha: 0.2),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              Colors.white),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            remaining >= 0
                                ? Icons.arrow_downward_rounded
                                : Icons.arrow_upward_rounded,
                            color: Colors.white70,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              remaining >= 0
                                  ? 'Còn lại ${_formatThousands(remaining)} kcal'
                                      '${burnedCalories > 0 ? ' (đã bù +$burnedCalories từ tập luyện)' : ''}'
                                  : 'Đã vượt ${_formatThousands(-remaining)} kcal',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Định dạng 1250 thành 1,250 cho dễ đọc, giống bản thiết kế.
  static String _formatThousands(int value) {
    final text = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
      buffer.write(text[i]);
    }
    return value < 0 ? '-$buffer' : buffer.toString();
  }
}

/// Hai thẻ nhỏ về vận động và năng lượng đã đốt.
class _ActivityRow extends StatelessWidget {
  final int minutesToday;
  final int goalPercent;
  final int caloriesBurned;
  final VoidCallback? onTap;

  const _ActivityRow({
    required this.minutesToday,
    required this.goalPercent,
    required this.caloriesBurned,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _SmallInfoCard(
            icon: Icons.directions_walk_rounded,
            iconColor: AppTheme.primary,
            iconBackground: AppTheme.lightGreen,
            title: 'Vận động hôm nay',
            value: '$minutesToday phút',
            note: 'Mục tiêu ${WorkoutRepository.dailyMinuteGoal} phút',
            progress: (minutesToday / WorkoutRepository.dailyMinuteGoal)
                .clamp(0.0, 1.0),
            progressColor: AppTheme.primary,
            onTap: onTap,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _SmallInfoCard(
            icon: Icons.local_fire_department_outlined,
            iconColor: AppTheme.orange,
            iconBackground: AppTheme.lightOrange,
            title: 'Năng lượng đốt',
            value: '$caloriesBurned kcal',
            note: 'Hoàn thành $goalPercent%',
            progress: (goalPercent / 100.0).clamp(0.0, 1.0),
            progressColor: AppTheme.orange,
            onTap: onTap,
          ),
        ),
      ],
    );
  }
}

class _SmallInfoCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String value;
  final String note;
  final double progress;
  final Color progressColor;
  final VoidCallback? onTap;

  const _SmallInfoCard({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.value,
    required this.note,
    required this.progress,
    required this.progressColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tintBg = AppTheme.tintOf(context, iconBackground, iconColor);
    return Material(
      color: AppTheme.surfaceOf(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: tintBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: iconColor, size: 20),
                  ),
                  const Spacer(),
                  Text(
                    '${(progress * 100).round()}%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: iconColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: tintBg,
                  valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                note,
                style: TextStyle(
                  fontSize: 10.5,
                  color: iconColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hai chỉ số nổi bật: cân nặng (chạm để ghi nhanh) và BMI.
class _HealthOverview extends StatelessWidget {
  final HealthRepository health;
  final double bmi;
  final String bmiLabel;
  final VoidCallback? onTapWeight;

  const _HealthOverview({
    required this.health,
    required this.bmi,
    required this.bmiLabel,
    this.onTapWeight,
  });

  @override
  Widget build(BuildContext context) {
    final isLoading = health.isLoading;
    final weight = health.latestOf(HealthMetricType.weight);
    final trend = health.trendOf(HealthMetricType.weight);

    return Row(
      children: [
        Expanded(
          child: _HealthMetricCard(
            icon: Icons.monitor_weight_outlined,
            title: 'Cân nặng',
            value: isLoading
                ? '...'
                : (weight == null ? '--' : weight.value.toStringAsFixed(1)),
            unit: 'kg',
            note: isLoading
                ? 'Đang nạp dữ liệu...'
                : (onTapWeight != null ? '${trend.display} · Chạm để ghi' : trend.display),
            noteColor:
                trend.isDecrease ? AppTheme.primary : AppTheme.textSecondary,
            iconColor: AppTheme.blue,
            iconBackground: AppTheme.lightBlue,
            onTap: onTapWeight,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _HealthMetricCard(
            icon: Icons.accessibility_new_rounded,
            title: 'BMI',
            value: bmi <= 0 ? '--' : bmi.toStringAsFixed(1),
            unit: bmiLabel,
            note: 'Theo chiều cao và cân nặng',
            noteColor: AppTheme.textSecondary,
            iconColor: AppTheme.primary,
            iconBackground: AppTheme.lightGreen,
          ),
        ),
      ],
    );
  }
}

class _HealthMetricCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final String unit;
  final String note;
  final Color noteColor;
  final Color iconColor;
  final Color iconBackground;
  final VoidCallback? onTap;

  const _HealthMetricCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.unit,
    required this.note,
    required this.noteColor,
    required this.iconColor,
    required this.iconBackground,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceOf(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: AppTheme.softShadow(opacity: 0.04),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 21),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                value,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                unit,
                style: TextStyle(
                  fontSize: 11,
                  color: iconColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: noteColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hộp thoại cập nhật nhanh cân nặng (tự quản lý vòng đời [TextEditingController]
/// trong `State.dispose` để không bao giờ gây lỗi màn hình đỏ khi đóng hộp thoại).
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

/// Thẻ theo dõi & cộng nhanh số bước chân hằng ngày (chạm vào để mở màn hình Đi bộ).
class _StepCounterCard extends StatelessWidget {
  const _StepCounterCard({required this.user, required this.health});

  final User user;
  final HealthRepository health;

  @override
  Widget build(BuildContext context) {
    final tracker = AppScope.of(context).steps;
    return ListenableBuilder(
      listenable: Listenable.merge([
        tracker,
        StepCounterService.instance,
        health,
      ]),
      builder: (context, _) {
        final steps = math.max(
          tracker.todaySteps,
          StepCounterService.instance.todaySteps,
        );
        final goal = tracker.goal;
        final progress = (steps / goal).clamp(0.0, 1.0);
        final kcalEstimate = (steps * 0.04).round();

        return Material(
          color: AppTheme.surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              AudioService().playTap();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const StepTrackerScreen(),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: AppTheme.softShadow(opacity: 0.04),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppTheme.lightGreen,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.directions_walk_rounded,
                          color: AppTheme.primary,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$steps / $goal bước',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimaryOf(context),
                              ),
                            ),
                            Text(
                              '~$kcalEstimate kcal · Chạm mở giao diện Đi bộ',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondaryOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ActionChip(
                        label: const Text('+500'),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          tracker.addManualSteps(
                            500,
                            userId: user.id,
                            health: health,
                          );
                          StepCounterService.instance.addSteps(
                            user.id,
                            500,
                            health: health,
                            heightCm: user.heightCm,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppTheme.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppTheme.lightGreen,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Tóm tắt các bữa ăn đã ghi trong ngày — chạm vào từng bữa để mở thẳng
/// màn thêm món cho đúng bữa đó.
class _MealSummaryCard extends StatelessWidget {
  final NutritionRepository nutrition;
  final ValueChanged<MealSlot>? onTapSlot;

  const _MealSummaryCard({required this.nutrition, this.onTapSlot});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(opacity: 0.04),
      ),
      child: Column(
        children: [
          for (final slot in MealSlot.values) ...[
            if (slot != MealSlot.values.first)
              const Divider(height: 1, indent: 60),
            _MealRow(
              title: slot.label,
              description: nutrition.mealDescription(slot),
              calories: nutrition.mealCalories(slot),
              onTap: onTapSlot == null ? null : () => onTapSlot!(slot),
            ),
          ],
        ],
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  final String title;
  final String description;
  final int calories;
  final VoidCallback? onTap;

  const _MealRow({
    required this.title,
    required this.description,
    required this.calories,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasFood = calories > 0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: hasFood ? AppTheme.lightGreen : Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                hasFood
                    ? Icons.check_circle_outline_rounded
                    : Icons.add_circle_outline_rounded,
                size: 19,
                color: hasFood ? AppTheme.primary : AppTheme.textSecondaryOf(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: hasFood ? AppTheme.lightGreen : Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$calories kcal',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: hasFood ? AppTheme.primary : AppTheme.textSecondaryOf(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAccessCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  const _QuickAccessCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceOf(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppTheme.tintOf(context, background, color),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  color: AppTheme.textSecondaryOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyTip extends StatelessWidget {
  const _DailyTip();

  static const List<String> _tips = [
    'Uống đủ 2 lít nước mỗi ngày giúp cơ thể tỉnh táo và hỗ trợ trao đổi chất tốt hơn.',
    'Đi bộ nhanh 20 phút sau bữa tối giúp tiêu hóa tốt và ngủ ngon hơn.',
    'Ăn đủ rau xanh trong mỗi bữa để bổ sung chất xơ và vitamin cho cơ thể.',
    'Ngủ đủ 7-8 tiếng mỗi đêm là cách đơn giản nhất để phục hồi năng lượng.',
    'Khởi động kỹ trước khi tập để tránh chấn thương không đáng có.',
    'Hạn chế đồ uống có đường, thay bằng nước lọc hoặc trà xanh.',
    'Chia nhỏ bữa ăn giúp kiểm soát cơn đói và ổn định đường huyết.',
  ];

  @override
  Widget build(BuildContext context) {
    final tip = _tips[DateTime.now().day % _tips.length];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: AppTheme.isDark(context)
              ? [
                  AppTheme.primary.withValues(alpha: 0.18),
                  AppTheme.darkSurface,
                ]
              : [
                  AppTheme.primary.withValues(alpha: 0.08),
                  AppTheme.lightGreen,
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.18),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.lightbulb_rounded,
              color: AppTheme.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mẹo sức khỏe hôm nay',
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  tip,
                  style: TextStyle(
                    color: AppTheme.textSecondaryOf(context),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String time;
  final IconData icon;
  final Color color;

  const _NotificationTile({
    required this.title,
    required this.subtitle,
    required this.time,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: AppTheme.isDark(context) ? 0.1 : 0.05),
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

// =============================================================================
// MACRO RING PAINTER
// =============================================================================

/// Vẽ vòng tròn tỉ lệ chất dinh dưỡng (Protein / Carbs / Fat).
class _MacroRingPainter extends CustomPainter {
  final double proteinPercent;
  final double carbsPercent;
  final double fatPercent;

  _MacroRingPainter({
    required this.proteinPercent,
    required this.carbsPercent,
    required this.fatPercent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    const strokeWidth = 10.0;
    const startAngle = -math.pi / 2;

    final bgPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.08)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    final total = proteinPercent + carbsPercent + fatPercent;
    if (total <= 0) return;

    final segments = [
      (proteinPercent, AppTheme.blue),
      (carbsPercent, AppTheme.orange),
      (fatPercent, AppTheme.pink),
    ];

    double currentAngle = startAngle;
    for (final (percent, color) in segments) {
      if (percent <= 0) continue;
      final sweep = percent * 2 * math.pi;
      final paint = Paint()
        ..color = color
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        currentAngle,
        sweep,
        false,
        paint,
      );
      currentAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _MacroRingPainter oldDelegate) {
    return proteinPercent != oldDelegate.proteinPercent ||
        carbsPercent != oldDelegate.carbsPercent ||
        fatPercent != oldDelegate.fatPercent;
  }
}

/// Dòng hiển thị macro: label – progress bar – gram.
class _MacroRow extends StatelessWidget {
  final String label;
  final double grams;
  final double percent;
  final Color color;

  const _MacroRow({
    required this.label,
    required this.grams,
    required this.percent,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 50,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percent.clamp(0, 1),
              minHeight: 5,
              backgroundColor: color.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 46,
          child: Text(
            '${grams.toStringAsFixed(0)}g',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryOf(context),
            ),
          ),
        ),
      ],
    );
  }
}
