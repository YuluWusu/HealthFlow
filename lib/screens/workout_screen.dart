import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/calisthenics_catalog.dart';
import '../data/exercise_catalog_source.dart';
import '../data/workout_repository.dart';
import '../models/workout.dart';
import '../services/audio_service.dart';
import '../services/cross_module_intelligence.dart';
import '../services/workout_reminder_service.dart';
import '../theme/app_theme.dart';
import '../utils/workout_calculator.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/calisthenics_hub_sections.dart';
import '../widgets/workout_readiness_banner.dart';
import 'active_workout_screen.dart';
import 'calisthenics_skill_screen.dart';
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
              'Bài tập',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: 20,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Kỷ lục cá nhân',
                icon: const Icon(
                  Icons.emoji_events_outlined,
                  color: Colors.white,
                ),
                onPressed: () =>
                    showCalisthenicsPrBoardSheet(context, app.workout),
              ),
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
            listenable: Listenable.merge([
              app.workout,
              app.health,
              app.nutrition,
              auth,
            ]),
            builder: (context, _) {
              final holistic = CrossModuleIntelligenceEngine.fromScope(
                user: auth.currentUser,
                appData: app,
              );
              return TabBarView(
                children: [
                  _OverviewTab(
                    workout: app.workout,
                    readiness: holistic.workoutReadiness,
                  ),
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
    final isDark = AppTheme.isDark(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: const [0.0, 0.35, 0.72, 1.0],
              colors: isDark
                  ? const [
                      AppTheme.darkBackground,
                      Color(0xFF0E1814),
                      Color(0xFF101916),
                      AppTheme.darkBackground,
                    ]
                  : const [
                      Color(0xFFD7EEF8),
                      Color(0xFFE4F6ED),
                      Color(0xFFEBEFF9),
                      Color(0xFFF6F8FC),
                    ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(30),
            ),
            child: SizedBox(
              height: 258,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/exercise/bg_cali_park_hero.png',
                    fit: BoxFit.cover,
                    cacheWidth: 960,
                    alignment: Alignment.topCenter,
                    errorBuilder: (_, _, _) =>
                        const ColoredBox(color: Color(0xFF0E7490)),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xA60F172A),
                          Color(0x990D9488),
                          Color(0xCC0284C7),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  TAB 1 – TỔNG QUAN (TÁCH BIỆT NHÓM CƠ BASIC & TẠ · KỸ NĂNG TĨNH/ĐỘNG & BỔ TRỢ)
// ═══════════════════════════════════════════════════════════════════════════════

class _OverviewTab extends StatelessWidget {
  final WorkoutRepository workout;
  final WorkoutReadiness readiness;

  const _OverviewTab({
    required this.workout,
    required this.readiness,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const ValueKey('workout_overview_scroll'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        WorkoutReadinessBanner(readiness: readiness),
        const SizedBox(height: 16),
        const AiPoseCoachBannerCard(),
        const SizedBox(height: 18),
        _WeeklyGoalSection(workout: workout),
        const SizedBox(height: 18),
        CalisthenicsModesStrip(workout: workout),
        const SizedBox(height: 22),
        _MuscleGroupSection(workout: workout),
        const SizedBox(height: 22),
        _SkillAndDrillSection(workout: workout),
        const SizedBox(height: 20),
        UnifiedCustomWorkoutCard(workout: workout),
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
    final isDark = AppTheme.isDark(context);
    final surface = AppTheme.surfaceOf(context);
    final innerBg = AppTheme.backgroundOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: isDark
            ? Border.all(color: AppTheme.borderColorOf(context))
            : null,
        boxShadow: AppTheme.softShadow(opacity: isDark ? 0.16 : 0.07),
      ),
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
        Row(
          children: [
            Expanded(
              child: Text(
                'Nhóm cơ',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Basic & Tạ',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0284C7),
                ),
              ),
            ),
          ],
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
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF0284C7) : surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF0284C7)
                            : AppTheme.borderColorOf(context),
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
      (key: 'static', label: 'Skill Tĩnh', color: Color(0xFF4F46E5)),
      (key: 'dynamic', label: 'Skill Động', color: Color(0xFF0284C7)),
      (key: 'supp', label: 'Bổ trợ Skill', color: Color(0xFF7C3AED)),
    ];
    final surface = AppTheme.surfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);

    return Column(
      key: const ValueKey('workout_skill_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Kỹ năng',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Tĩnh · Động · Bổ trợ',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4F46E5),
                ),
              ),
            ),
          ],
        ),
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
    final matchingBasic = CalisthenicsCatalog.basicWorkouts
        .where((b) => b.id == widget.workout.id)
        .firstOrNull;
    if (matchingBasic != null) {
      return [
        for (final ce in matchingBasic.exercises)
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
            selectedColor: const Color(0xFF0284C7),
            backgroundColor: AppTheme.background,
            showCheckmark: false,
            side: BorderSide.none,
            visualDensity: VisualDensity.compact,
            labelStyle: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: _addedWeightKg == w ? Colors.white : AppTheme.textPrimary,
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
                    color: Color(0xFF0284C7),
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
      backgroundColor: Colors.white,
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
                      color: Color(0xFF0284C7),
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
