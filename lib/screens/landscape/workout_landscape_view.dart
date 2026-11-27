import 'package:flutter/material.dart';

import '../../data/app_scope.dart';
import '../../data/auth_scope.dart';
import '../../data/exercise_catalog_source.dart';
import '../../data/workout_repository.dart';
import '../../models/workout.dart';
import '../../services/workout_reminder_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/workout_calculator.dart';
import '../../widgets/adaptive_layout.dart';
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
  int _selectedMuscleIndex = 0;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final auth = AuthScope.of(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/exercise/workout_hero_bg.png',
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          errorBuilder: (_, _, _) =>
              const ColoredBox(color: Color(0xFF162019)),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xA6000000), Color(0xD9000000)],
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
                      const SizedBox(height: 14),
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
                'Tập luyện',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Theo dõi vận động & lộ trình cá nhân',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _GlassActionBtn(
          tooltip: 'Kho 52+ động tác & Tra cứu WGER',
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
                child: Text(
                  '🔥 Chuỗi ${streak.currentStreak} ngày liên tiếp',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.orange,
                  ),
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
              'Ghép 52+ động tác chuẩn, tùy chỉnh số lần lặp và giờ nghỉ lưu bền vững vào SQLite.',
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Nhật ký & Kỷ lục',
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
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '🔥 Chuỗi: ${streak.currentStreak} ngày',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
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
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '🏆 Kỷ lục: ${streak.bestStreak} ngày',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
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
    required this.selectedMuscleIndex,
    required this.onSelectMuscle,
  });

  final WorkoutRepository workout;
  final double? userWeightKg;
  final int selectedMuscleIndex;
  final ValueChanged<int> onSelectMuscle;

  @override
  Widget build(BuildContext context) {
    final groups = ExerciseCatalogSource.muscleGroups;
    final safeIdx = selectedMuscleIndex.clamp(0, groups.length - 1);
    final selectedMuscle = groups[safeIdx];

    final levelWorkouts = [
      Workout(
        id: '${selectedMuscle}_beginner',
        name: '$selectedMuscle Người bắt đầu',
        durationMinutes: 16,
        caloriesBurned: 85,
        intensity: WorkoutIntensity.light,
        category: selectedMuscle,
        met: 4.0,
        exerciseCount: 4,
      ),
      Workout(
        id: '${selectedMuscle}_intermediate',
        name: '$selectedMuscle Trung bình',
        durationMinutes: 25,
        caloriesBurned: 155,
        intensity: WorkoutIntensity.moderate,
        category: selectedMuscle,
        met: 6.0,
        exerciseCount: 5,
      ),
      Workout(
        id: '${selectedMuscle}_advanced',
        name: '$selectedMuscle Nâng cao',
        durationMinutes: 22,
        caloriesBurned: 210,
        intensity: WorkoutIntensity.intense,
        category: selectedMuscle,
        met: 8.2,
        exerciseCount: 6,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (workout.catalog.isNotEmpty) ...[
          const Text(
            'Gợi ý nhanh hôm nay',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 98,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: workout.catalog.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = workout.catalog[index];
                final kcal = item.estimateCaloriesForWeight(userWeightKg);
                final done = workout.isCompletedToday(item.id);

                return GestureDetector(
                  onTap: () => openWorkoutDetailScreen(context, workout, item),
                  child: Container(
                    width: 184,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.category,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (done)
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: AppTheme.primary,
                              ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.durationMinutes}p · ~$kcal kcal · ${item.intensity.label}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],

        const Text(
          'Cơ thể tập trung',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(groups.length, (idx) {
            final isSelected = idx == safeIdx;
            return GestureDetector(
              onTap: () => onSelectMuscle(idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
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
                  groups[idx],
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected ? AppTheme.primary : Colors.white,
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 14),

        // Thẻ tiêu đề nhóm cơ đang chọn
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 96,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  resolveMuscleLevelImage(selectedMuscle, WorkoutIntensity.light),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.black.withValues(alpha: 0.75),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedMuscle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${ExerciseCatalogSource.instance.byMuscle(selectedMuscle).length} động tác chuẩn · Chọn cấp độ bên dưới để bắt đầu',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        for (final item in levelWorkouts)
          _LandscapeWorkoutLevelCard(
            workout: item,
            estimatedKcal: item.estimateCaloriesForWeight(userWeightKg),
            completedToday: workout.isCompletedToday(item.id),
            onTap: () => openWorkoutDetailScreen(context, workout, item),
          ),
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
          color: Colors.white,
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
                          child: const Text(
                            '✓ Đã tập',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primary,
                            ),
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
