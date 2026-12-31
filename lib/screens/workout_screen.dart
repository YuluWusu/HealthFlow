import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/calisthenics_catalog.dart';
import '../data/exercise_catalog_source.dart';
import '../data/workout_repository.dart';
import '../design_system/design_system.dart';
import '../models/calisthenics_models.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../services/workout_reminder_service.dart';
import '../theme/app_theme.dart';
import '../utils/workout_calculator.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/calisthenics_hub_sections.dart';
import '../widgets/workout_dashboard/recommended_workouts_carousel.dart';
import '../widgets/workout_dashboard/workout_activity_card.dart';
import '../widgets/workout_dashboard/workout_category_strip.dart';
import '../widgets/workout_dashboard/workout_hero_header.dart';
import '../widgets/workout_dashboard/workout_quick_actions.dart';
import 'active_workout_screen.dart';
import 'calisthenics_level_test_sheet.dart';
import 'calisthenics_skill_screen.dart';
import 'custom_workout_screens.dart';
import 'exercise_detail_sheet.dart';
import 'leverage_roadmap_screen.dart';
import 'workout_history_sheet.dart';
import 'workout_report_tab.dart';

class WorkoutScreen extends StatelessWidget {
  const WorkoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = AuthScope.of(context).currentUser;

    return DefaultTabController(
      length: 2,
      child: HFModuleBackdrop(
        accentColor: HFColors.primary,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              WorkoutHeroHeader(workout: app.workout, user: user),
              Expanded(
                child: ListenableBuilder(
                  listenable: app.workout,
                  builder: (context, _) {
                    return TabBarView(
                      children: [
                        _OverviewTab(
                          workout: app.workout,
                          app: app,
                        ),
                        WorkoutReportTab(workout: app.workout),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  TAB 1 – TỔNG QUAN (PREMIUM EMERALD DASHBOARD · NHÓM CƠ · KỸ NĂNG)
// ═══════════════════════════════════════════════════════════════════════════════

class _OverviewTab extends StatefulWidget {
  final WorkoutRepository workout;
  final AppData app;

  const _OverviewTab({
    required this.workout,
    required this.app,
  });

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  WorkoutFilterCategory _selectedCategory = WorkoutFilterCategory.all;

  void _startRecommended() {
    final user = AuthScope.of(context, listen: false).currentUser;
    final personal = CalisthenicsCatalog.personalLevelWorkoutsFor(
      widget.workout.calisthenicsRecords,
    );
    final w = personal.isNotEmpty
        ? personal.first.toWorkout(weightKg: user?.weightKg)
        : widget.workout.catalog.isNotEmpty
            ? widget.workout.catalog.first
            : CalisthenicsCatalog.basicWorkouts.first
                .toWorkout(weightKg: user?.weightKg);
    _openWorkoutDetail(
      context,
      widget.workout,
      w,
      presetExercises: personal.isNotEmpty ? personal.first.exercises : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context).currentUser;

    return ListView(
      key: const ValueKey('workout_overview_scroll'),
      // Đặt cacheExtent lớn để các mục chính (như Bấm giờ tập) luôn sẵn sàng mượt mà.
      cacheExtent: 1400,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      children: [
        HFEntrance(
          delay: Duration.zero,
          child: WorkoutActivityDashboardCard(
            workout: widget.workout,
            steps: widget.app.steps,
            user: user,
            onTapDetails: () =>
                DefaultTabController.maybeOf(context)?.animateTo(1),
          ),
        ),
        const SizedBox(height: 14),
        HFEntrance(
          delay: const Duration(milliseconds: 50),
          child: WorkoutQuickActionsRow(
            onStartWorkout: _startRecommended,
            onOpenPlans: () => openCustomWorkoutListScreen(context),
            onOpenSchedule: () =>
                editWeeklyGoalSettings(context, widget.workout),
            onOpenHistory: () =>
                openWorkoutHistoryScreen(context, widget.workout),
          ),
        ),
        const SizedBox(height: 16),
        CalisthenicsModesStrip(workout: widget.workout),
        const SizedBox(height: 20),
        HFEntrance(
          delay: const Duration(milliseconds: 90),
          child: WorkoutCategoryStrip(
            selected: _selectedCategory,
            onSelected: (cat) => setState(() => _selectedCategory = cat),
          ),
        ),
        const SizedBox(height: 18),
        HFEntrance(
          delay: const Duration(milliseconds: 120),
          child: RecommendedWorkoutsCarousel(
            workout: widget.workout,
            user: user,
            category: _selectedCategory,
            onOpenWorkout: (w) =>
                _openWorkoutDetail(context, widget.workout, w),
            onQuickLog: () => showQuickLogWorkoutSheet(context, widget.workout),
          ),
        ),
        const SizedBox(height: 20),
        _WeeklyGoalSection(workout: widget.workout),
        const SizedBox(height: 22),
        _MuscleGroupSection(workout: widget.workout),
        const SizedBox(height: 22),
        _SkillAndDrillSection(workout: widget.workout),
        const SizedBox(height: 20),
        UnifiedCustomWorkoutCard(workout: widget.workout),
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
    backgroundColor: AppTheme.surfaceOf(context),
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
            Icon(Icons.track_changes_rounded, size: 17, color: HFColors.primary),
            SizedBox(width: 6),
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
                  color: isSelected
                      ? AppTheme.primary
                      : AppTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.primary
                        : HFColors.borderOf(context),
                  ),
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? Colors.white
                        : AppTheme.textPrimaryOf(context),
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
              child: Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 16, color: HFColors.primary),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Mục tiêu mỗi ngày',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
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
        const Row(
          children: [
            Icon(Icons.calendar_today_rounded, size: 15, color: HFColors.primary),
            SizedBox(width: 6),
            Text(
              'Ngày bắt đầu tuần',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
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
              dropdownColor: AppTheme.surfaceOf(context),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimaryOf(context),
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

    final bg = AppTheme.backgroundOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: isLandscape
            ? Text(
                'Cài đặt mục tiêu tập luyện',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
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
                              Divider(color: HFColors.borderOf(context)),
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
    final innerBg = AppTheme.backgroundOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);

    return HFGlassCard(
      radius: HFRadius.lg,
      padding: HFSpacing.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => editWeeklyGoalSettings(context, workout),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Mục tiêu hàng tuần',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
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
                                color: AppTheme.orange.withValues(alpha: 0.12),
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
                                  const SizedBox(width: 2),
                                  Text(
                                    '${streak.currentStreak} ngày',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: HFColors.calorie,
                                    ),
                                  ),
                                ],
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
                        const Icon(
                          Icons.edit_rounded,
                          size: 14,
                          color: AppTheme.textSecondary,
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
                            fontWeight: FontWeight.w700,
                            color: isToday
                                ? AppTheme.primary
                                : AppTheme.textSecondary,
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
                              Icons.check_rounded,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: innerBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            size: 17,
                            color: AppTheme.orange,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${workout.caloriesBurnedToday} kcal',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 16,
                                  color: AppTheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '${workout.minutesToday}/${workout.effectiveDailyMinuteGoal} phút hôm nay',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: textPrimary,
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
                          backgroundColor:
                              AppTheme.primary.withValues(alpha: 0.12),
                          valueColor: const AlwaysStoppedAnimation(
                            AppTheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: InkWell(
                  key: const ValueKey('open_pr_board_button'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => showCalisthenicsPrBoardSheet(context, workout),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.emoji_events_rounded,
                          size: 16,
                          color: AppTheme.orange,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Kỷ lục',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => openWorkoutHistoryScreen(context, workout),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    'Nhật ký >',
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
        ],
      ),
    );
  }
}

// ── KHU VỰC 1: NHÓM CƠ (BASIC & TẠ STREET-LIFTING) ───────────────────────────

class _MuscleGroupSection extends StatefulWidget {
  final WorkoutRepository workout;
  const _MuscleGroupSection({required this.workout});

  @override
  State<_MuscleGroupSection> createState() => _MuscleGroupSectionState();
}

class _MuscleGroupSectionState extends State<_MuscleGroupSection> {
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

  int _selectedIndex = 0;
  double _streetLiftingKg = 0.0;

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context, listen: false).currentUser;
    final selected = _filters[_selectedIndex];
    final isEndurance = selected == 'Sức bền';

    final matchingBasic = CalisthenicsCatalog.basicWorkouts
        .where((p) => p.category == selected)
        .toList();

    final List<Workout> workouts;
    if (isEndurance) {
      workouts = [
        for (final w in widget.workout.catalog)
          w.copyWith(addedWeightKg: _streetLiftingKg),
      ];
    } else {
      workouts = [
        for (final p in matchingBasic)
          p.toWorkout(
            weightKg: user?.weightKg,
            addedWeightKg: _streetLiftingKg,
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
          addedWeightKg: _streetLiftingKg,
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
          addedWeightKg: _streetLiftingKg,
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
          addedWeightKg: _streetLiftingKg,
        ),
      ];
    }

    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);

    return Column(
      key: const ValueKey('workout_muscle_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Nhóm cơ',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        StreetLiftingWeightCard(
          addedWeightKg: _streetLiftingKg,
          onChanged: (w) => setState(() => _streetLiftingKg = w),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 38,
          child: ListView.separated(
            key: const ValueKey('workout_filter_scroll'),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final isSelected = index == _selectedIndex;
              final label = _filters[index];
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  key: ValueKey('workout_filter_$label'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedIndex = index);
                  },
                  child: AnimatedContainer(
                    duration: HFMotion.of(context, HFMotion.instant),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? HFColors.primary : surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? HFColors.primary
                            : HFColors.borderOf(context),
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w600,
                        color: isSelected ? Colors.white : textPrimary,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        for (final item in workouts)
          _WorkoutTile(
            workout: item,
            estimatedKcal: item.estimateCaloriesForWeight(
              user?.weightKg,
              extraWeightKg: _streetLiftingKg,
            ),
            completedToday: widget.workout.isCompletedToday(item.id),
            onStart: () => _openWorkoutDetail(context, widget.workout, item),
          ),
      ],
    );
  }
}

// ── KHU VỰC 2: KỸ NĂNG (SKILL TĨNH · SKILL ĐỘNG · BỔ TRỢ SKILL) ──────────────

class _SkillAndDrillSection extends StatefulWidget {
  final WorkoutRepository workout;
  const _SkillAndDrillSection({required this.workout});

  @override
  State<_SkillAndDrillSection> createState() => _SkillAndDrillSectionState();
}

class _SkillAndDrillSectionState extends State<_SkillAndDrillSection> {
  int _tabIndex = 0; // 0: Skill Tĩnh | 1: Skill Động | 2: Bổ trợ Skill

  @override
  Widget build(BuildContext context) {
    const tabs = [
      (key: 'static', label: 'Skill Tĩnh', color: HFColors.primary),
      (key: 'dynamic', label: 'Skill Động', color: HFColors.tealDeep),
      (key: 'supp', label: 'Bổ trợ Skill', color: HFColors.deepEmerald),
    ];
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);

    return Column(
      key: const ValueKey('workout_skill_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kỹ năng',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        const AiPoseCoachBannerCard(),
        const SizedBox(height: 10),
        _LeverageHubCard(workout: widget.workout),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: ValueKey('skill_subtab_${tabs[i].key}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _tabIndex = i);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _tabIndex == i ? tabs[i].color : surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _tabIndex == i
                              ? tabs[i].color
                              : AppTheme.borderColorOf(context),
                        ),
                      ),
                      child: Text(
                        tabs[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: _tabIndex == i ? Colors.white : textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (_tabIndex == 0)
          UnifiedSkillCardsList(workout: widget.workout, isDynamic: false)
        else if (_tabIndex == 1)
          UnifiedSkillCardsList(workout: widget.workout, isDynamic: true)
        else
          UnifiedSupplementaryWorkoutsList(workout: widget.workout),
      ],
    );
  }
}

/// Thẻ định vị cấp độ 4 trụ cột (`A` → `H+`) & mở nhanh Sơ đồ Chuỗi Tiến Trình.
class _LeverageHubCard extends StatelessWidget {
  const _LeverageHubCard({required this.workout});

  final WorkoutRepository workout;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final surface = AppTheme.surfaceOf(context);

    return ListenableBuilder(
      listenable: workout,
      builder: (context, _) {
        final records = workout.calisthenicsRecords;
        final overall = records.overallLeverageGrade;
        final overallColor = Color(overall.colorValue);

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: HFColors.glassGradientColorsOf(context),
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: HFColors.primary.withValues(alpha: isDark ? 0.30 : 0.18),
            ),
            boxShadow: HFShadows.soft(isDark: isDark),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: overallColor,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Text(
                      overall.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cây kỹ năng & Mốc hiện tại',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          records.hasCompletedLevelTest
                              ? 'Hạng ${overall.label} · Đã đồng bộ giáo án'
                              : 'Chọn mốc để mở khóa bài vừa sức',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.8,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final p in LeveragePillar.values)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: p == LeveragePillar.legs ? 0 : 6,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: surface.withValues(alpha: isDark ? 0.55 : 0.78),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              Text(
                                p.shortLabelVi,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                records.effectiveGradeFor(p).label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(
                                    records.effectiveGradeFor(p).colorValue,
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
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('open_level_test_btn'),
                      onPressed: () {
                        AudioService().playTap();
                        showCalisthenicsLevelTestSheet(context, workout);
                      },
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: const Text(
                        'Chọn mốc',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HFColors.primaryOf(context),
                        side: BorderSide(
                          color: HFColors.primary.withValues(alpha: 0.35),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      key: const ValueKey('open_leverage_roadmap_btn'),
                      onPressed: () =>
                          openLeverageRoadmapScreen(context, workout),
                      icon: const Icon(Icons.account_tree_rounded, size: 16),
                      label: const Text(
                        'Sơ đồ cây',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HFColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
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
  Workout workout, {
  List<ConfiguredExercise>? presetExercises,
}) {
  return Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => _WorkoutDetailScreen(
        repository: repository,
        workout: workout,
        presetExercises: presetExercises,
      ),
    ),
  );
}

void _openWorkoutDetail(
  BuildContext context,
  WorkoutRepository repository,
  Workout workout, {
  List<ConfiguredExercise>? presetExercises,
}) {
  openWorkoutDetailScreen(
    context,
    repository,
    workout,
    presetExercises: presetExercises,
  );
}

class _WorkoutDetailScreen extends StatefulWidget {
  final WorkoutRepository repository;
  final Workout workout;
  final List<ConfiguredExercise>? presetExercises;

  const _WorkoutDetailScreen({
    required this.repository,
    required this.workout,
    this.presetExercises,
  });

  @override
  State<_WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<_WorkoutDetailScreen> {
  late int _restSeconds;
  late double _addedWeightKg;

  @override
  void initState() {
    super.initState();
    _restSeconds = widget.repository.goalSettings.defaultRestSeconds;
    _addedWeightKg = widget.workout.addedWeightKg;
  }

  List<ExerciseItem> get _exercises {
    final preset = widget.presetExercises;
    if (preset != null && preset.isNotEmpty) {
      return [
        for (final ce in preset)
          ExerciseCatalogSource.instance.findByNameOrId(ce.exerciseId) ??
              ExerciseItem(
                id: ce.exerciseId,
                name: ce.name,
                muscleGroup: ce.muscleGroup,
                defaultReps: ce.reps,
                met: ce.met,
                imageAsset: ce.imageAsset,
              ),
      ];
    }
    final matchingPreset = CalisthenicsCatalog.findPresetById(
      widget.workout.id,
      records: widget.repository.calisthenicsRecords,
    );
    if (matchingPreset != null) {
      return [
        for (final ce in matchingPreset.exercises)
          ExerciseCatalogSource.instance.findByNameOrId(ce.exerciseId) ??
              ExerciseItem(
                id: ce.exerciseId,
                name: ce.name,
                muscleGroup: ce.muscleGroup,
                defaultReps: ce.reps,
                met: ce.met,
                imageAsset: ce.imageAsset,
              ),
      ];
    }
    return ExerciseCatalogSource.instance.forWorkout(
      widget.workout.category,
      widget.workout.intensity,
      count: widget.workout.exerciseCount,
    );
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
        backgroundColor: AppTheme.surfaceOf(ctx),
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
      for (final ex in exercises)
        {
          ...ex.toExerciseMap(),
          'addedWeightKg': _addedWeightKg,
        },
    ];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutScreen(
          repository: widget.repository,
          workout: widget.workout.copyWith(addedWeightKg: _addedWeightKg),
          exercises: exerciseMaps,
          initialRestSeconds: _restSeconds,
          addedWeightKg: _addedWeightKg,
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
                    '${ex.defaultReps} · ${ex.difficulty.label}',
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
    final kcal = widget.workout.estimateCaloriesForWeight(
      user?.weightKg,
      extraWeightKg: _addedWeightKg,
    );
    final scienceNote = WorkoutCalculator.calorieScienceSummary(
      bodyWeightKg: user?.weightKg ?? 65.0,
      addedWeightKg: _addedWeightKg,
      met: widget.workout.effectiveMet,
    );
    final weightSelectorRow = Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Tạ Street-Lifting:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        for (final w in const <double>[0, 5, 10, 15, 20])
          ChoiceChip(
            label: Text(w == 0 ? '0kg' : '+${w.round()}kg'),
            selected: _addedWeightKg == w,
            onSelected: (_) => setState(() => _addedWeightKg = w),
            selectedColor: HFColors.primary,
            backgroundColor: HFColors.isDark(context)
                ? HFColors.darkSurfaceElevated
                : HFColors.softMint,
            showCheckmark: false,
            side: BorderSide.none,
            visualDensity: VisualDensity.compact,
            labelStyle: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: _addedWeightKg == w
                  ? Colors.white
                  : HFColors.textPrimaryOf(context),
            ),
          ),
      ],
    );
    final isLandscape = AdaptiveLayout.isLandscape(context);
    final heroAsset = widget.workout.imageAsset ??
        resolveMuscleLevelImage(
          widget.workout.category,
          widget.workout.intensity,
        );

    if (isLandscape) {
      final bg = AppTheme.backgroundOf(context);
      final textPrimary = AppTheme.textPrimaryOf(context);
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            widget.workout.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Chỉnh thời gian nghỉ',
              onPressed: _pickRestTime,
              icon: const Icon(Icons.tune_rounded, color: AppTheme.primary),
            ),
            _buildMoreMenu(iconColor: textPrimary),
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
                    height: 108,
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
                  const SizedBox(height: 8),
                  Text(
                    widget.workout.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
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
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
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
                const SizedBox(height: 10),
                Text(
                  scienceNote,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: HFColors.tealDeep,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                weightSelectorRow,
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
      backgroundColor: AppTheme.backgroundOf(context),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: AppTheme.primary,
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
                        colors: [
                          Color(0x551E9162),
                          Colors.transparent,
                          Color(0x44000000),
                        ],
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
                  const SizedBox(height: 8),
                  Text(
                    scienceNote,
                    style: const TextStyle(
                      fontSize: 12,
                      color: HFColors.tealDeep,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  weightSelectorRow,
                  const SizedBox(height: 18),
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
    final isDark = AppTheme.isDark(context);
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final exerciseCount = workout.exerciseCount ??
        (workout.intensity == WorkoutIntensity.light
            ? 4
            : workout.intensity == WorkoutIntensity.moderate
                ? 5
                : 6);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            HapticFeedback.selectionClick();
            onStart();
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: isDark
                  ? Border.all(color: AppTheme.borderColorOf(context))
                  : null,
              boxShadow: AppTheme.softShadow(opacity: isDark ? 0.14 : 0.04),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    workout.imageAsset ??
                        resolveMuscleLevelImage(
                          workout.category,
                          workout.intensity,
                        ),
                    width: 66,
                    height: 66,
                    cacheWidth: 160,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 66,
                      height: 66,
                      color: AppTheme.tintOf(
                        context,
                        AppTheme.lightGreen,
                        AppTheme.primary,
                      ),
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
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
                                color: AppTheme.tintOf(
                                  context,
                                  AppTheme.lightGreen,
                                  AppTheme.primary,
                                ),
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
                        '${workout.durationMinutes} phút · $exerciseCount bài · ~$estimatedKcal kcal',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: List.generate(
                          3,
                          (index) => Icon(
                            Icons.bolt_rounded,
                            size: 15,
                            color: index < workout.intensity.bolts
                                ? AppTheme.primary
                                : (isDark ? Colors.white24 : Colors.black12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  color: textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
