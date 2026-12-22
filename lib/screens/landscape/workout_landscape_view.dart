import 'package:flutter/material.dart';

import '../../data/app_scope.dart';
import '../../data/auth_scope.dart';
import '../../data/calisthenics_catalog.dart';
import '../../data/workout_repository.dart';
import '../../design_system/design_system.dart';
import '../../models/workout.dart';
import '../../services/workout_reminder_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/workout_calculator.dart';
import '../../widgets/adaptive_layout.dart';
import '../../widgets/calisthenics_hub_sections.dart';
import '../calisthenics_builder_sheet.dart';
import '../calisthenics_skill_screen.dart';
import '../custom_workout_screens.dart';
import '../workout_history_sheet.dart';
import '../workout_report_sheet.dart';
import '../workout_report_tab.dart';
import '../workout_screen.dart';

/// ============================================================================
/// GIAO DIỆN NẰM NGANG — MODULE TẬP LUYỆN
/// Thiết kế 2 cột tối ưu cho màn hình xoay ngang (`AdaptiveTwoPane`):
/// - Cột trái (5 phần): Điều khiển nhanh, Tiến độ ngày & Mục tiêu tuần,
///   Chương trình tự tạo SQLite, Chuỗi Streak & Nhật ký gần đây.
/// - Cột phải (6 phần): Chuyển đổi tức thì giữa "Bài tập & Nhóm cơ" (gợi ý nhanh,
///   8 nhóm cơ, 3 cấp độ lộ trình) và "Báo cáo & Phân tích" (biểu đồ, nhóm cơ,
///   huy hiệu, cân nặng đồng bộ).
/// ============================================================================
class WorkoutLandscapeView extends StatefulWidget {
  const WorkoutLandscapeView({super.key});

  @override
  State<WorkoutLandscapeView> createState() => _WorkoutLandscapeViewState();
}

class _WorkoutLandscapeViewState extends State<WorkoutLandscapeView> {
  int _rightPaneMode = 0; // 0: Bài tập & Nhóm cơ | 1: Báo cáo & Phân tích
  int _rightSectionMode = 0; // 0: Nhóm cơ (Basic & Tạ) | 1: Kỹ năng
  int _skillSubTab = 0; // 0: Skill Tĩnh | 1: Skill Động | 2: Bổ trợ Skill
  int _selectedMuscleIndex = 0;
  double _streetLiftingKg = 0.0;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final auth = AuthScope.of(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/exercise/workout_emerald_hero.jpg',
          fit: BoxFit.cover,
          cacheWidth: 960,
          errorBuilder: (_, _, _) => const DecoratedBox(
            decoration: BoxDecoration(gradient: HFColors.emeraldHeroGradient),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: [0.0, 0.42, 0.78, 1.0],
              colors: [
                Color(0xD9075A40),
                Color(0xCC16865B),
                Color(0xCC1E6B5C),
                Color(0xD90B2E24),
              ],
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: SafeArea(
            left: false,
            right: false,
            child: ListenableBuilder(
              listenable: Listenable.merge([
                app.workout,
                auth,
                WorkoutReminderService.instance,
              ]),
              builder: (context, _) {
                final userWeightKg = auth.currentUser?.weightKg;
                return AdaptiveTwoPane(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
                  leftFlex: 5,
                  rightFlex: 6,
                  gap: 20,
                  left: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _LandscapeHeaderBar(workout: app.workout),
                      const SizedBox(height: 12),
                      _LandscapeWeeklyGoalCard(workout: app.workout),
                      const SizedBox(height: 14),
                      _LandscapeCustomPlansCard(
                        workout: app.workout,
                        userWeightKg: userWeightKg,
                      ),
                      const SizedBox(height: 14),
                      _LandscapeRecentHistoryCard(workout: app.workout),
                    ],
                  ),
                  right: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _RightModeSwitcher(
                        selectedMode: _rightPaneMode,
                        onChanged: (mode) =>
                            setState(() => _rightPaneMode = mode),
                      ),
                      const SizedBox(height: 14),
                      if (_rightPaneMode == 0)
                        _LandscapeDiscoverPane(
                          workout: app.workout,
                          userWeightKg: userWeightKg,
                          sectionMode: _rightSectionMode,
                          onSelectSection: (p) =>
                              setState(() => _rightSectionMode = p),
                          skillSubTab: _skillSubTab,
                          onSelectSkillSubTab: (t) =>
                              setState(() => _skillSubTab = t),
                          streetLiftingKg: _streetLiftingKg,
                          onChangeWeight: (w) =>
                              setState(() => _streetLiftingKg = w),
                          selectedMuscleIndex: _selectedMuscleIndex,
                          onSelectMuscle: (idx) =>
                              setState(() => _selectedMuscleIndex = idx),
                        )
                      else
                        WorkoutReportTab(
                          workout: app.workout,
                          shrinkWrapEmbedded: true,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

// ── Thanh tiêu đề & công cụ nhanh (Cột trái) ─────────────────────────────────

class _LandscapeHeaderBar extends StatelessWidget {
  const _LandscapeHeaderBar({required this.workout});

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final reminderActive = WorkoutReminderService.instance.config.enabled;

    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bài tập',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Nhóm cơ · Sức bền · Kỹ năng',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _GlassActionBtn(
          tooltip: 'Thư viện động tác',
          icon: Icons.search_rounded,
          onTap: () => showExerciseEncyclopediaSheet(context, workout),
        ),
        const SizedBox(width: 6),
        _GlassActionBtn(
          tooltip: 'Ghi nhanh buổi tập',
          icon: Icons.add_circle_outline_rounded,
          onTap: () => showQuickLogWorkoutSheet(context, workout),
        ),
        const SizedBox(width: 6),
        _GlassActionBtn(
          tooltip: 'Xuất báo cáo PDF / CSV',
          icon: Icons.ios_share_rounded,
          onTap: () => showWorkoutReportSheet(context, workout),
        ),
        const SizedBox(width: 6),
        _GlassActionBtn(
          tooltip: 'Nhắc nhở tập luyện hằng ngày',
          icon: reminderActive
              ? Icons.notifications_active_rounded
              : Icons.notifications_none_rounded,
          badgeDot: reminderActive,
          onTap: () => showWorkoutReminderSheet(context),
        ),
      ],
    );
  }
}

class _GlassActionBtn extends StatelessWidget {
  const _GlassActionBtn({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.badgeDot = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool badgeDot;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          alignment: Alignment.center,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(icon, size: 19, color: Colors.white),
              if (badgeDot)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppTheme.orange,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Thẻ Mục tiêu hàng tuần & Tiến độ hôm nay (Cột trái) ───────────────────────

class _LandscapeWeeklyGoalCard extends StatelessWidget {
  const _LandscapeWeeklyGoalCard({required this.workout});

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final settings = workout.goalSettings;
    final streak = workout.streakInfo;
    final labels =
        WorkoutCalculator.weekdayShortLabels(settings.firstDayOfWeek);
    final now = DateTime.now();

    return GestureDetector(
      onTap: () => editWeeklyGoalSettings(context, workout),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppTheme.softShadow(opacity: 0.06),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Mục tiêu hàng tuần',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${streak.thisWeekActiveDays}/${settings.weeklyDaysGoal} ngày',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.edit_rounded,
                  size: 14,
                  color: AppTheme.textSecondary.withValues(alpha: 0.55),
                ),
              ],
            ),
            if (streak.currentStreak > 0) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.orange.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      size: 13,
                      color: HFColors.calorie,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Chuỗi ${streak.currentStreak} ngày liên tiếp',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: HFColors.calorie,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final circleSize =
                    ((constraints.maxWidth / 7) - 4).clamp(18.0, 30.0);
                return Row(
                  children: List.generate(7, (i) {
                    final dayItem = streak.weekDays[i];
                    final isToday = dayItem.date.year == now.year &&
                        dayItem.date.month == now.month &&
                        dayItem.date.day == now.day;

                    return Expanded(
                      child: Column(
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: isToday
                                    ? AppTheme.primary
                                    : AppTheme.textSecondary
                                        .withValues(alpha: 0.75),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          if (dayItem.workedOut)
                            Container(
                              width: circleSize,
                              height: circleSize,
                              decoration: const BoxDecoration(
                                color: AppTheme.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: (circleSize * 0.56).clamp(11.0, 17.0),
                              ),
                            )
                          else if (isToday)
                            Container(
                              width: circleSize,
                              height: circleSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppTheme.primary,
                                  width: 1.8,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${dayItem.date.day}',
                                  style: const TextStyle(
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            )
                          else
                            SizedBox(
                              width: circleSize,
                              height: circleSize,
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${dayItem.date.day}',
                                    style: const TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  }),
                );
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: AppTheme.orange,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '${workout.caloriesBurnedToday} kcal',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${workout.minutesToday}/${workout.effectiveDailyMinuteGoal}p hôm nay (${workout.goalPercent}%)',
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: workout.goalProgress,
                      minHeight: 6,
                      backgroundColor: Colors.black12,
                      valueColor:
                          const AlwaysStoppedAnimation(AppTheme.primary),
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

// ── Thẻ Chương trình tự tạo lưu SQLite (Cột trái) ─────────────────────────────

class _LandscapeCustomPlansCard extends StatelessWidget {
  const _LandscapeCustomPlansCard({
    required this.workout,
    required this.userWeightKg,
  });

  final WorkoutRepository workout;
  final double? userWeightKg;

  @override
  Widget build(BuildContext context) {
    final plans = workout.customPlans;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF47B881), AppTheme.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => openCustomWorkoutListScreen(context),
            borderRadius: BorderRadius.circular(14),
            child: Row(
              children: [
                const Icon(
                  Icons.dashboard_customize_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Lộ trình tự tạo của bạn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      plans.isEmpty ? 'Tạo mới' : 'Quản lý (${plans.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (plans.isEmpty)
            const Text(
              'Tự ghép hít đất, kéo xà, squat và đặt giờ nghỉ riêng.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white70,
                height: 1.35,
              ),
            )
          else
            for (final plan in plans.take(2))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: InkWell(
                  onTap: () {
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CustomWorkoutDetailScreen(
                          repository: workout,
                          planId: plan.id,
                        ),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.play_circle_fill_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            plan.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${plan.exercises.length} bài · ~${plan.estimateCalories(weightKg: userWeightKg)} kcal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// ── Thẻ Nhật ký gần đây & Kỷ lục Streak (Cột trái) ───────────────────────────

class _LandscapeRecentHistoryCard extends StatelessWidget {
  const _LandscapeRecentHistoryCard({required this.workout});

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final streak = workout.streakInfo;
    final recent = workout.allLogs.take(3).toList();

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Nhật ký & Kỷ lục',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryOf(context),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: InkWell(
                  onTap: () => openWorkoutHistoryScreen(context, workout),
                  child: const Text(
                    'Lịch tháng >',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.elevatedSurfaceOf(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 15,
                        color: HFColors.calorie,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Chuỗi: ${streak.currentStreak} ngày',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.elevatedSurfaceOf(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.emoji_events_rounded,
                        size: 15,
                        color: HFColors.warning,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Kỷ lục: ${streak.bestStreak} ngày',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (recent.isEmpty)
            const Text(
              'Chưa có buổi tập nào được lưu. Chọn một lộ trình bên phải hoặc bấm dấu (+) để ghi nhanh.',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
                height: 1.35,
              ),
            )
          else
            for (final log in recent)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        log.workoutName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${log.minutes}p · ${log.caloriesBurned} kcal',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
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

// ── Chuyển đổi chế độ Cột phải ────────────────────────────────────────────────

class _RightModeSwitcher extends StatelessWidget {
  const _RightModeSwitcher({
    required this.selectedMode,
    required this.onChanged,
  });

  final int selectedMode;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          _tabItem(
            index: 0,
            icon: Icons.fitness_center_rounded,
            label: 'Bài tập & Nhóm cơ',
          ),
          _tabItem(
            index: 1,
            icon: Icons.insights_rounded,
            label: 'Báo cáo & Phân tích',
          ),
        ],
      ),
    );
  }

  Widget _tabItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final active = selectedMode == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: active ? AppTheme.primary : Colors.white70,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: active ? AppTheme.primary : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Nội dung Khám phá Bài tập & Nhóm cơ (Cột phải - Chế độ 0) ────────────────

class _LandscapeDiscoverPane extends StatelessWidget {
  const _LandscapeDiscoverPane({
    required this.workout,
    required this.userWeightKg,
    required this.sectionMode,
    required this.onSelectSection,
    required this.skillSubTab,
    required this.onSelectSkillSubTab,
    required this.streetLiftingKg,
    required this.onChangeWeight,
    required this.selectedMuscleIndex,
    required this.onSelectMuscle,
  });

  final WorkoutRepository workout;
  final double? userWeightKg;
  final int sectionMode;
  final ValueChanged<int> onSelectSection;
  final int skillSubTab;
  final ValueChanged<int> onSelectSkillSubTab;
  final double streetLiftingKg;
  final ValueChanged<double> onChangeWeight;
  final int selectedMuscleIndex;
  final ValueChanged<int> onSelectMuscle;

  static const List<String> _filters = [
    'Bụng',
    'Kéo xà (Pull)',
    'Hít đất & Dip (Push)',
    'Gập bụng (Core)',
    'Tập chân (Legs)',
    'Sức bền',
    'Ngực',
    'Vai & Lưng',
    'Cánh tay',
    'Toàn thân',
    'Mông',
    'Cẳng tay',
  ];

  @override
  Widget build(BuildContext context) {
    final safeIdx = selectedMuscleIndex.clamp(0, _filters.length - 1);
    final selected = _filters[safeIdx];
    final showSkillsSection = sectionMode == 1;
    final isEndurance = selected == 'Sức bền';

    final matchingBasic = CalisthenicsCatalog.basicWorkouts
        .where((p) => p.category == selected)
        .toList();

    final List<Workout> levelWorkouts;
    if (showSkillsSection) {
      levelWorkouts = const [];
    } else if (isEndurance) {
      levelWorkouts = [
        for (final w in workout.catalog)
          w.copyWith(addedWeightKg: streetLiftingKg),
      ];
    } else {
      levelWorkouts = [
        for (final p in matchingBasic)
          p.toWorkout(
            weightKg: userWeightKg,
            addedWeightKg: streetLiftingKg,
          ),
        Workout(
          id: '${selected}_beginner',
          name: '$selected Người bắt đầu',
          durationMinutes: 16,
          caloriesBurned: 85,
          intensity: WorkoutIntensity.light,
          category: selected,
          met: 4.5,
          exerciseCount: 4,
          addedWeightKg: streetLiftingKg,
        ),
        Workout(
          id: '${selected}_intermediate',
          name: '$selected Trung bình',
          durationMinutes: 25,
          caloriesBurned: 155,
          intensity: WorkoutIntensity.moderate,
          category: selected,
          met: 6.4,
          exerciseCount: 5,
          addedWeightKg: streetLiftingKg,
        ),
        Workout(
          id: '${selected}_advanced',
          name: '$selected Nâng cao',
          durationMinutes: 22,
          caloriesBurned: 210,
          intensity: WorkoutIntensity.intense,
          category: selected,
          met: 8.4,
          exerciseCount: 6,
          addedWeightKg: streetLiftingKg,
        ),
      ];
    }

    const sectionLabels = ['Nhóm cơ', 'Kỹ năng'];
    const skillTabs = ['Skill Tĩnh', 'Skill Động', 'Bổ trợ Skill'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.end,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => showCalisthenicsBuilderSheet(context, workout),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '+ Tạo nhanh',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => showCalisthenicsPrBoardSheet(context, workout),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.emoji_events_rounded,
                        size: 13,
                        color: Color(0xFFFDE68A),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Kỷ lục',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CalisthenicsModesStrip(workout: workout, lightHeader: true),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (var i = 0; i < sectionLabels.length; i++)
              GestureDetector(
                onTap: () => onSelectSection(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: sectionMode == i
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    sectionLabels[i],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: sectionMode == i
                          ? HFColors.primary
                          : Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (!showSkillsSection) ...[
          StreetLiftingWeightCard(
            addedWeightKg: streetLiftingKg,
            onChanged: onChangeWeight,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(_filters.length, (idx) {
              final isSelected = idx == safeIdx;
              return GestureDetector(
                onTap: () => onSelectMuscle(idx),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected ? AppTheme.primary : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    _filters[idx],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? AppTheme.primary : Colors.white,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          for (final item in levelWorkouts)
            _LandscapeWorkoutLevelCard(
              workout: item,
              estimatedKcal: item.estimateCaloriesForWeight(
                userWeightKg,
                extraWeightKg: streetLiftingKg,
              ),
              completedToday: workout.isCompletedToday(item.id),
              onTap: () => openWorkoutDetailScreen(context, workout, item),
            ),
        ] else ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (var i = 0; i < skillTabs.length; i++)
                GestureDetector(
                  onTap: () => onSelectSkillSubTab(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: skillSubTab == i
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      skillTabs[i],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: skillSubTab == i
                            ? HFColors.primary
                            : Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const AiPoseCoachBannerCard(compact: true),
          const SizedBox(height: 12),
          if (skillSubTab == 0)
            UnifiedSkillCardsList(workout: workout, isDynamic: false)
          else if (skillSubTab == 1)
            UnifiedSkillCardsList(workout: workout, isDynamic: true)
          else
            UnifiedSupplementaryWorkoutsList(workout: workout),
        ],
      ],
    );
  }
}

class _LandscapeWorkoutLevelCard extends StatelessWidget {
  const _LandscapeWorkoutLevelCard({
    required this.workout,
    required this.estimatedKcal,
    required this.completedToday,
    required this.onTap,
  });

  final Workout workout;
  final int estimatedKcal;
  final bool completedToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final exerciseCount = workout.exerciseCount ?? 4;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: AppTheme.surfaceOf(context),
          borderRadius: BorderRadius.circular(18),
          boxShadow: AppTheme.softShadow(opacity: 0.04),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                resolveMuscleLevelImage(workout.category, workout.intensity),
                width: 64,
                height: 64,
                cacheWidth: 160,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: 64,
                  height: 64,
                  color: AppTheme.lightGreen,
                  child: const Icon(
                    Icons.fitness_center_rounded,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          workout.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      if (completedToday)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: 12,
                                color: HFColors.primary,
                              ),
                              SizedBox(width: 3),
                              Text(
                                'Đã tập',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: HFColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${workout.durationMinutes} phút • $exerciseCount bài tập • ~$estimatedKcal kcal',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: List.generate(
                      3,
                      (idx) => Icon(
                        Icons.bolt_rounded,
                        size: 15,
                        color: idx < workout.intensity.bolts
                            ? AppTheme.primary
                            : AppTheme.textSecondary.withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
