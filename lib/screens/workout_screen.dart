import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/exercise_catalog_source.dart';
import '../data/workout_repository.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../services/workout_reminder_service.dart';
import '../theme/app_theme.dart';
import '../utils/workout_calculator.dart';
import '../widgets/adaptive_layout.dart';
import 'active_workout_screen.dart';
import 'custom_workout_screens.dart';
import 'exercise_detail_sheet.dart';
import 'workout_history_sheet.dart';
import 'workout_report_tab.dart';

class WorkoutScreen extends StatelessWidget {
  const WorkoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final auth = AuthScope.of(context);

    return DefaultTabController(
      length: 2,
      child: _WorkoutBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            centerTitle: false,
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            title: const Text(
              'Tập luyện',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
            actions: [
              IconButton(
                tooltip: 'Từ điển 52+ bài tập & Tra cứu WGER',
                icon: const Icon(Icons.search_rounded, color: Colors.white),
                onPressed: () =>
                    showExerciseEncyclopediaSheet(context, app.workout),
              ),
              IconButton(
                tooltip: 'Ghi nhanh buổi tập',
                icon: const Icon(
                  Icons.add_circle_outline_rounded,
                  color: Colors.white,
                ),
                onPressed: () => showQuickLogWorkoutSheet(context, app.workout),
              ),
              ListenableBuilder(
                listenable: WorkoutReminderService.instance,
                builder: (context, _) {
                  final active = WorkoutReminderService.instance.config.enabled;
                  return IconButton(
                    tooltip: 'Nhắc nhở tập luyện hằng ngày',
                    onPressed: () => showWorkoutReminderSheet(context),
                    icon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          active
                              ? Icons.notifications_active_rounded
                              : Icons.notifications_none_rounded,
                          color: Colors.white,
                        ),
                        if (active)
                          Positioned(
                            right: -1,
                            top: -1,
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
                  );
                },
              ),
              const SizedBox(width: 4),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(52),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TabBar(
                  dividerColor: Colors.transparent,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white70,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicatorPadding: const EdgeInsets.symmetric(vertical: 4),
                  indicator: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  labelStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                  unselectedLabelStyle: const TextStyle(fontSize: 13.5),
                  tabs: const [
                    Tab(text: 'Tổng quan'),
                    Tab(text: 'Báo cáo'),
                  ],
                ),
              ),
            ),
          ),
          body: ListenableBuilder(
            listenable: Listenable.merge([app.workout, auth]),
            builder: (context, _) {
              return TabBarView(
                children: [
                  _OverviewTab(workout: app.workout),
                  WorkoutReportTab(workout: app.workout),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WorkoutBackdrop extends StatelessWidget {
  const _WorkoutBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        SizedBox.expand(
          child: Image.asset(
            'assets/images/exercise/workout_hero_bg.png',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x88000000), Color(0xCC000000)],
            ),
          ),
          child: SizedBox.expand(),
        ),
        child,
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  TAB 1 – TỔNG QUAN
// ═══════════════════════════════════════════════════════════════════════════════

class _OverviewTab extends StatelessWidget {
  final WorkoutRepository workout;

  const _OverviewTab({required this.workout});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        _WeeklyGoalSection(workout: workout),
        const SizedBox(height: 22),
        if (workout.catalog.isNotEmpty) ...[
          _SuggestedCatalogSection(workout: workout),
          const SizedBox(height: 22),
        ],
        _BodyFocusAndWorkouts(workout: workout),
        const SizedBox(height: 22),
        _CustomWorkoutSection(workout: workout),
      ],
    );
  }
}

// ── Mục tiêu hàng tuần & tiến độ ngày thực tế (SQLite persisted) ─────────────

Future<WorkoutGoalSettings?> _showWeeklyGoalSheet(
  BuildContext context,
  WorkoutGoalSettings current,
) {
  return showModalBottomSheet<WorkoutGoalSettings>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    builder: (_) => _WeeklyGoalSheet(current: current),
  );
}

/// Mở bảng cấu hình mục tiêu tuần & phút tập ngày và lưu trực tiếp vào SQLite.
Future<void> editWeeklyGoalSettings(
  BuildContext context,
  WorkoutRepository workout,
) async {
  final user = AuthScope.of(context, listen: false).currentUser;
  final result = await _showWeeklyGoalSheet(context, workout.goalSettings);
  if (result != null && user != null) {
    await workout.updateGoalSettings(user.id, result);
    await AudioService().playSuccess();
  }
}

class _WeeklyGoalSheet extends StatefulWidget {
  final WorkoutGoalSettings current;
  const _WeeklyGoalSheet({required this.current});

  @override
  State<_WeeklyGoalSheet> createState() => _WeeklyGoalSheetState();
}

class _WeeklyGoalSheetState extends State<_WeeklyGoalSheet> {
  late int _selectedDays;
  late int _firstDayOfWeek;
  late int _dailyMinuteGoal;

  @override
  void initState() {
    super.initState();
    _selectedDays = widget.current.weeklyDaysGoal;
    _firstDayOfWeek = widget.current.firstDayOfWeek;
    _dailyMinuteGoal = widget.current.dailyMinuteGoal;
  }

  void _submit() {
    Navigator.pop(
      context,
      widget.current.copyWith(
        weeklyDaysGoal: _selectedDays,
        firstDayOfWeek: _firstDayOfWeek,
        dailyMinuteGoal: _dailyMinuteGoal,
      ),
    );
  }

  Widget _buildDaysSelector({bool compact = false}) {
    final boxSize = compact ? 48.0 : 54.0;
    return Column(
      crossAxisAlignment:
          compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Text(
          'Đặt mục tiêu hàng tuần của bạn',
          textAlign: compact ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 20 : 23,
            fontWeight: FontWeight.w900,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tập luyện ít nhất 3–4 ngày mỗi tuần giúp duy trì trao đổi chất và sức bền tim mạch.',
          textAlign: compact ? TextAlign.left : TextAlign.center,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.textSecondary,
            height: 1.4,
          ),
        ),
        SizedBox(height: compact ? 18 : 26),
        Row(
          mainAxisAlignment:
              compact ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: const [
            Text('🎯', style: TextStyle(fontSize: 16)),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Số ngày tập luyện mỗi tuần',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: compact ? WrapAlignment.start : WrapAlignment.center,
          children: List.generate(7, (index) {
            final day = index + 1;
            final isSelected = day == _selectedDays;
            return GestureDetector(
              onTap: () => setState(() => _selectedDays = day),
              child: Container(
                width: boxSize,
                height: boxSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? AppTheme.primary : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.primary
                        : AppTheme.textSecondary.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.white : Colors.black,
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildMinuteAndWeekSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                '⏱️ Mục tiêu mỗi ngày',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '$_dailyMinuteGoal phút / ngày',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
        Slider(
          value: _dailyMinuteGoal.toDouble(),
          min: 15,
          max: 120,
          divisions: 21,
          activeColor: AppTheme.primary,
          onChanged: (v) => setState(() => _dailyMinuteGoal = v.round()),
        ),
        const SizedBox(height: 10),
        const Text(
          '🗓️ Ngày bắt đầu tuần',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.textSecondary.withValues(alpha: 0.25),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: _firstDayOfWeek,
              isExpanded: true,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
              items: const [
                DropdownMenuItem(
                  value: DateTime.monday,
                  child: Text('Thứ Hai'),
                ),
                DropdownMenuItem(
                  value: DateTime.sunday,
                  child: Text('Chủ Nhật'),
                ),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _firstDayOfWeek = val);
              },
            ),
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
              elevation: 0,
            ),
            child: const Text(
              'Lưu mục tiêu',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape = AdaptiveLayout.isLandscape(context);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: isLandscape
            ? const Text(
                'Cài đặt mục tiêu tập luyện',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              )
            : null,
      ),
      body: SafeArea(
        child: isLandscape
            ? AdaptiveTwoPane(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                leftFlex: 5,
                rightFlex: 5,
                gap: 28,
                left: _buildDaysSelector(compact: true),
                right: _buildMinuteAndWeekSettings(),
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 24).clamp(
                          0.0,
                          double.infinity,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            children: [
                              _buildDaysSelector(),
                              const SizedBox(height: 22),
                              const Divider(color: Colors.black12),
                              const SizedBox(height: 16),
                            ],
                          ),
                          _buildMinuteAndWeekSettings(),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _WeeklyGoalSection extends StatelessWidget {
  final WorkoutRepository workout;
  const _WeeklyGoalSection({required this.workout});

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
        padding: const EdgeInsets.all(16),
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
                Expanded(
                  child: Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'Mục tiêu hàng tuần',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      if (streak.currentStreak > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.orange.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '🔥 ${streak.currentStreak} ngày',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.orange,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${streak.thisWeekActiveDays}/${settings.weeklyDaysGoal} ngày',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppTheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.edit,
                      size: 14,
                      color: AppTheme.textSecondary.withValues(alpha: 0.5),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (i) {
                final dayItem = streak.weekDays[i];
                final isToday = dayItem.date.year == now.year &&
                    dayItem.date.month == now.month &&
                    dayItem.date.day == now.day;

                return Column(
                  children: [
                    Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: isToday
                            ? AppTheme.primary
                            : AppTheme.textSecondary.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (dayItem.workedOut)
                      Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: AppTheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 18,
                        ),
                      )
                    else if (isToday)
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.primary,
                            width: 1.8,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${dayItem.date.day}',
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: Center(
                          child: Text(
                            '${dayItem.date.day}',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              }),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                        size: 18,
                        color: AppTheme.orange,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${workout.caloriesBurnedToday} kcal',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 17,
                              color: AppTheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${workout.minutesToday}/${workout.effectiveDailyMinuteGoal} phút hôm nay (${workout.goalPercent}%)',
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
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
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

// ── Gợi ý bài tập nhanh từ Catalog (SQLite) ──────────────────────────────────

class _SuggestedCatalogSection extends StatelessWidget {
  const _SuggestedCatalogSection({required this.workout});

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Gợi ý nhanh hôm nay',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            InkWell(
              onTap: () => openWorkoutHistoryScreen(context, workout),
              child: const Text(
                'Nhật ký >',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.white70,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: workout.catalog.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = workout.catalog[index];
              final kcal = item.estimateCaloriesForWeight(user?.weightKg);
              final done = workout.isCompletedToday(item.id);

              return GestureDetector(
                onTap: () => _openWorkoutDetail(context, workout, item),
                child: Container(
                  width: 196,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              item.category,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (done)
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 18,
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
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.durationMinutes} phút · ~$kcal kcal · ${item.intensity.label}',
                        style: const TextStyle(
                          fontSize: 11.5,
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
      ],
    );
  }
}

// ── Cơ thể tập trung (8 nhóm cơ) ──────────────────────────────────────────────

class _BodyFocusAndWorkouts extends StatefulWidget {
  final WorkoutRepository workout;
  const _BodyFocusAndWorkouts({required this.workout});

  @override
  State<_BodyFocusAndWorkouts> createState() => _BodyFocusAndWorkoutsState();
}

class _BodyFocusAndWorkoutsState extends State<_BodyFocusAndWorkouts> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final groups = ExerciseCatalogSource.muscleGroups;
    final selectedMuscle = groups[_selectedIndex];

    final workouts = [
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
        const Text(
          'Cơ thể tập trung',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: groups.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final isSelected = index == _selectedIndex;
              final label = groups[index];
              return GestureDetector(
                onTap: () => setState(() => _selectedIndex = index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected ? AppTheme.primary : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? AppTheme.primary : Colors.white,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 122,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  resolveMuscleLevelImage(selectedMuscle, WorkoutIntensity.light),
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (_, _, _) => Container(
                    color: Colors.white.withValues(alpha: 0.15),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 28),
                    child: const Icon(
                      Icons.fitness_center_rounded,
                      color: Colors.white54,
                      size: 56,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.black.withValues(alpha: 0.72),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedMuscle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${ExerciseCatalogSource.instance.byMuscle(selectedMuscle).length} động tác chuẩn · Chọn cấp độ để bắt đầu',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (final item in workouts)
          _WorkoutTile(
            workout: item,
            estimatedKcal: item.estimateCaloriesForWeight(user?.weightKg),
            completedToday: widget.workout.isCompletedToday(item.id),
            onStart: () => _openWorkoutDetail(context, widget.workout, item),
          ),
      ],
    );
  }
}

class _CustomWorkoutSection extends StatelessWidget {
  const _CustomWorkoutSection({required this.workout});

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final count = workout.customPlans.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Tùy chỉnh bài tập',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => openCustomWorkoutListScreen(context),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF53C28B), AppTheme.primary],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TẠO LỘ TRÌNH\nRIÊNG CỦA BẠN',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        count > 0
                            ? 'Đã lưu $count chương trình trong SQLite'
                            : 'Ghép 52+ động tác chuẩn & tự đặt giờ nghỉ',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'MỞ NGAY',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.dashboard_customize_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  MÀN HÌNH CHI TIẾT LỘ TRÌNH BÀI TẬP
// ═══════════════════════════════════════════════════════════════════════════════

/// Mở màn hình chi tiết lộ trình bài tập (dùng chung cho cả màn hình dọc & ngang).
Future<void> openWorkoutDetailScreen(
  BuildContext context,
  WorkoutRepository repository,
  Workout workout,
) {
  return Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => _WorkoutDetailScreen(
        repository: repository,
        workout: workout,
      ),
    ),
  );
}

void _openWorkoutDetail(
  BuildContext context,
  WorkoutRepository repository,
  Workout workout,
) {
  openWorkoutDetailScreen(context, repository, workout);
}

class _WorkoutDetailScreen extends StatefulWidget {
  final WorkoutRepository repository;
  final Workout workout;

  const _WorkoutDetailScreen({
    required this.repository,
    required this.workout,
  });

  @override
  State<_WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<_WorkoutDetailScreen> {
  late int _restSeconds;

  @override
  void initState() {
    super.initState();
    _restSeconds = widget.repository.goalSettings.defaultRestSeconds;
  }

  List<ExerciseItem> get _exercises {
    final muscleItems =
        ExerciseCatalogSource.instance.byMuscle(widget.workout.category);
    final count = widget.workout.exerciseCount ??
        (widget.workout.intensity == WorkoutIntensity.light
            ? 4
            : widget.workout.intensity == WorkoutIntensity.moderate
                ? 5
                : 6);
    return muscleItems.take(count).toList();
  }

  Future<void> _cloneAndCustomize() async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final configured = [
      for (final ex in _exercises)
        ConfiguredExercise(
          exerciseId: ex.id,
          name: ex.name,
          reps: ex.defaultReps,
          imageAsset: ex.imageAsset,
          muscleGroup: ex.muscleGroup,
          met: ex.met,
        ),
    ];
    final created = await clonePresetToCustomPlan(
      context,
      repository: widget.repository,
      userId: user.id,
      presetName: widget.workout.name,
      category: widget.workout.category,
      intensity: widget.workout.intensity,
      initialExercises: configured,
    );
    if (created != null && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Đã lưu "${created.name}" vào chương trình tự tạo!'),
          ),
        );
    }
  }

  Future<void> _quickComplete() async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final log = await widget.repository.completeWorkout(
      userId: user.id,
      workout: widget.workout,
      userWeightKg: user.weightKg,
      exercisesCompleted: _exercises.length,
      feedback: WorkoutFeedback.justRight,
    );
    await AudioService().playSuccess();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Đã ghi nhận "${log.workoutName}" · ${log.minutes} phút · ${log.caloriesBurned} kcal!',
          ),
        ),
      );
  }

  Future<void> _pickRestTime() async {
    var temp = _restSeconds;
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Thời gian nghỉ giữa các bài'),
        content: StatefulBuilder(
          builder: (_, setD) => Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () {
                  if (temp > 10) setD(() => temp -= 5);
                },
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text(
                '$temp giây',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                onPressed: () {
                  if (temp < 120) setD(() => temp += 5);
                },
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, temp),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    );
    if (chosen != null) setState(() => _restSeconds = chosen);
  }

  void _startSession(List<ExerciseItem> exercises) {
    final exerciseMaps = [
      for (final ex in exercises) ex.toExerciseMap(),
    ];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutScreen(
          repository: widget.repository,
          workout: widget.workout,
          exercises: exerciseMaps,
          initialRestSeconds: _restSeconds,
        ),
      ),
    );
  }

  PopupMenuButton<String> _buildMoreMenu({required Color iconColor}) {
    return PopupMenuButton<String>(
      color: Colors.white,
      icon: Icon(Icons.more_vert, color: iconColor),
      onSelected: (val) {
        if (val == 'customize') _cloneAndCustomize();
        if (val == 'quick_done') _quickComplete();
        if (val == 'reminder') showWorkoutReminderSheet(context);
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'customize',
          child: Row(
            children: [
              Icon(Icons.edit_note_rounded, size: 20),
              SizedBox(width: 10),
              Text('Tùy chỉnh & Lưu thành lộ trình riêng'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'quick_done',
          child: Row(
            children: [
              Icon(Icons.check_circle_outline, size: 20),
              SizedBox(width: 10),
              Text('Đánh dấu đã tập xong ngay'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'reminder',
          child: Row(
            children: [
              Icon(Icons.notifications_active_outlined, size: 20),
              SizedBox(width: 10),
              Text('Đặt lịch nhắc tập hằng ngày'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExerciseRowItem(
    ExerciseItem ex,
    int index,
    double? userWeightKg, {
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
  }) {
    return InkWell(
      onTap: () => showExerciseDetailSheet(
        context,
        exercise: ex,
        userWeightKg: userWeightKg,
      ),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            Text(
              '${index + 1}'.padLeft(2, '0'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                ex.imageAsset,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: 56,
                  height: 56,
                  color: AppTheme.lightGreen,
                  child: const Icon(
                    Icons.fitness_center_rounded,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ex.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${ex.defaultReps} · MET ${ex.met}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.info_outline_rounded,
              color: AppTheme.primary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final exercises = _exercises;
    final kcal = widget.workout.estimateCaloriesForWeight(user?.weightKg);
    final isLandscape = AdaptiveLayout.isLandscape(context);
    final heroAsset = widget.workout.imageAsset ??
        resolveMuscleLevelImage(
          widget.workout.category,
          widget.workout.intensity,
        );

    if (isLandscape) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.black),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            widget.workout.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Chỉnh thời gian nghỉ',
              onPressed: _pickRestTime,
              icon: const Icon(Icons.tune_rounded, color: AppTheme.primary),
            ),
            _buildMoreMenu(iconColor: Colors.black87),
          ],
        ),
        body: SafeArea(
          child: AdaptiveTwoPane(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            leftFlex: 5,
            rightFlex: 6,
            gap: 22,
            left: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 132,
                    width: double.infinity,
                    child: Image.asset(
                      heroAsset,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: AppTheme.primary.withValues(alpha: 0.25),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.fitness_center_rounded,
                          color: AppTheme.primary,
                          size: 48,
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.workout.description.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    widget.workout.description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _detailChip(
                      Icons.schedule_rounded,
                      '${widget.workout.durationMinutes} phút',
                    ),
                    _detailChip(
                      Icons.fitness_center_rounded,
                      '${exercises.length} bài tập',
                    ),
                    _detailChip(
                      Icons.local_fire_department_rounded,
                      '~$kcal kcal',
                    ),
                    _detailChip(
                      Icons.hourglass_bottom_rounded,
                      'Nghỉ ${_restSeconds}s',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () => _startSession(exercises),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text(
                      'Khởi đầu tập luyện',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            right: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Danh sách động tác',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _cloneAndCustomize,
                      child: const Text(
                        'Chỉnh sửa >',
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < exercises.length; i++)
                  _buildExerciseRowItem(
                    exercises[i],
                    i,
                    user?.weightKg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 245,
            pinned: true,
            backgroundColor: Colors.black,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [_buildMoreMenu(iconColor: Colors.white)],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    heroAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: AppTheme.primary.withValues(alpha: 0.35),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.fitness_center_rounded,
                        color: Colors.white70,
                        size: 56,
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black26, Colors.transparent, Color(0x99000000)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.workout.name,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Chỉnh thời gian nghỉ',
                        onPressed: _pickRestTime,
                        icon: const Icon(
                          Icons.tune_rounded,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                  if (widget.workout.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.workout.description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _detailChip(
                        Icons.schedule_rounded,
                        '${widget.workout.durationMinutes} phút',
                      ),
                      _detailChip(
                        Icons.fitness_center_rounded,
                        '${exercises.length} bài tập',
                      ),
                      _detailChip(
                        Icons.local_fire_department_rounded,
                        '~$kcal kcal',
                      ),
                      _detailChip(
                        Icons.hourglass_bottom_rounded,
                        'Nghỉ ${_restSeconds}s',
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () => _startSession(exercises),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text(
                        'Khởi đầu tập luyện',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Danh sách động tác',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _cloneAndCustomize,
                        child: const Text(
                          'Chỉnh sửa >',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _buildExerciseRowItem(
                exercises[index],
                index,
                user?.weightKg,
              ),
              childCount: exercises.length,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  Widget _detailChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppTheme.textSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppTheme.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _WorkoutTile extends StatelessWidget {
  final Workout workout;
  final int estimatedKcal;
  final bool completedToday;
  final VoidCallback onStart;

  const _WorkoutTile({
    required this.workout,
    required this.estimatedKcal,
    required this.completedToday,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final exerciseCount = workout.exerciseCount ??
        (workout.intensity == WorkoutIntensity.light
            ? 4
            : workout.intensity == WorkoutIntensity.moderate
                ? 5
                : 6);

    return GestureDetector(
      onTap: onStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppTheme.softShadow(opacity: 0.04),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                resolveMuscleLevelImage(workout.category, workout.intensity),
                width: 76,
                height: 76,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: 76,
                  height: 76,
                  color: AppTheme.lightGreen,
                  child: const Icon(
                    Icons.fitness_center_rounded,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          workout.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      if (completedToday)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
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
                  const SizedBox(height: 5),
                  Text(
                    '${workout.durationMinutes} phút • $exerciseCount bài tập • ~$estimatedKcal kcal',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: List.generate(
                      3,
                      (index) => Icon(
                        Icons.bolt_rounded,
                        size: 16,
                        color: index < workout.intensity.bolts
                            ? AppTheme.primary
                            : AppTheme.textSecondary.withValues(alpha: 0.22),
                      ),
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
