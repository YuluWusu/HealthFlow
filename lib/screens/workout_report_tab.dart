import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../data/workout_repository.dart';
import '../models/health_metric.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../utils/workout_calculator.dart';
import 'workout_history_sheet.dart';
import 'workout_report_sheet.dart';

enum _ReportPeriod {
  days7('7 ngày'),
  days30('30 ngày'),
  thisMonth('Tháng này'),
  allTime('Tất cả');

  const _ReportPeriod(this.label);
  final String label;

  (DateTime, DateTime) span(DateTime now, WorkoutRepository repo) {
    final today = DateTime(now.year, now.month, now.day);
    switch (this) {
      case _ReportPeriod.days7:
        return (today.subtract(const Duration(days: 6)), today);
      case _ReportPeriod.days30:
        return (today.subtract(const Duration(days: 29)), today);
      case _ReportPeriod.thisMonth:
        return (DateTime(today.year, today.month, 1), today);
      case _ReportPeriod.allTime:
        if (repo.allLogs.isEmpty) {
          return (today.subtract(const Duration(days: 6)), today);
        }
        final oldest = repo.allLogs.last.completedAt;
        final start = DateTime(oldest.year, oldest.month, oldest.day);
        return (
          start.isAfter(today) ? today.subtract(const Duration(days: 6)) : start,
          today,
        );
    }
  }
}

/// Tab 2 "Báo cáo" của màn hình Tập luyện — 100% dữ liệu thực từ SQLite,
/// biểu đồ tương tác, phân bổ nhóm cơ, lời khuyên, huy hiệu và cân nặng thật.
class WorkoutReportTab extends StatefulWidget {
  const WorkoutReportTab({
    super.key,
    required this.workout,
    this.shrinkWrapEmbedded = false,
  });

  final WorkoutRepository workout;

  /// Khi đặt `true` (nhúng trong cột phải của `WorkoutLandscapeView` vốn đã có
  /// `SingleChildScrollView`), trả về `Column` thay vì `ListView` để cuộn mượt.
  final bool shrinkWrapEmbedded;

  @override
  State<WorkoutReportTab> createState() => _WorkoutReportTabState();
}

class _WorkoutReportTabState extends State<WorkoutReportTab> {
  _ReportPeriod _period = _ReportPeriod.days7;
  bool _chartCalories = true;
  int? _selectedBarIndex;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final (from, to) = _period.span(now, widget.workout);
    final summary = widget.workout.summarizePeriod(from: from, to: to);
    final streak = widget.workout.streakInfo;
    final achievements = widget.workout.achievements;

    final children = <Widget>[
      // 1. Thanh chọn kỳ hạn + Xuất báo cáo PDF/CSV
      Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final p in _ReportPeriod.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _period = p;
                          _selectedBarIndex = null;
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: _period == p
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            p.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: _period == p
                                  ? AppTheme.primary
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => showWorkoutReportSheet(context, widget.workout),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.ios_share_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'PDF/CSV',
                    style: TextStyle(
                      fontSize: 12,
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
      const SizedBox(height: 16),

      // 2. Thẻ thống kê nhanh thực tế
      _QuickStatsCard(summary: summary),
      const SizedBox(height: 18),

      // 3. Biểu đồ cột tương tác (Calo đốt / Số phút)
      _buildActivityChartCard(summary),
      const SizedBox(height: 18),

      // 4. Lịch điểm danh tuần thực tế + Streak + Nhật ký gần đây
      _HistoryAndStreakSection(
        workout: widget.workout,
        streak: streak,
      ),
      const SizedBox(height: 18),

      // 5. Phân bổ nhóm cơ & Nhận xét huấn luyện
      _MuscleAndInsightsCard(summary: summary),
      const SizedBox(height: 18),

      // 6. Huy hiệu thành tích tập luyện
      _AchievementsCard(achievements: achievements),
      const SizedBox(height: 18),

      // 7. Theo dõi cân nặng thật liên thông với HealthRepository & Hồ sơ
      const _RealWeightSection(),
    ];

    if (widget.shrinkWrapEmbedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      children: children,
    );
  }

  Widget _buildActivityChartCard(WorkoutPeriodSummary summary) {
    // Lấy tối đa 14 cột gần nhất để biểu đồ luôn thoáng và dễ chạm
    final rawSeries = summary.dailySeries;
    final series = rawSeries.length <= 14
        ? rawSeries
        : rawSeries.sublist(rawSeries.length - 14);

    final maxVal = series.fold<int>(
      1,
      (m, d) => math.max(m, _chartCalories ? d.calories : d.minutes),
    );
    final selectedIdx =
        (_selectedBarIndex != null && _selectedBarIndex! < series.length)
            ? _selectedBarIndex!
            : (series.isNotEmpty ? series.length - 1 : null);
    final selectedDay = selectedIdx != null ? series[selectedIdx] : null;

    return Container(
      padding: const EdgeInsets.all(18),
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
                  'Biểu đồ vận động',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _modeChip('Kcal', _chartCalories, () {
                      setState(() => _chartCalories = true);
                    }),
                    _modeChip('Phút', !_chartCalories, () {
                      setState(() => _chartCalories = false);
                    }),
                  ],
                ),
              ),
            ],
          ),
          if (selectedDay != null) ...[
            const SizedBox(height: 8),
            Text(
              'Ngày ${selectedDay.date.day.toString().padLeft(2, '0')}/${selectedDay.date.month.toString().padLeft(2, '0')}: '
              '${selectedDay.sessions} buổi · ${selectedDay.minutes} phút · ${selectedDay.calories} kcal',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 152,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(series.length, (i) {
                final item = series[i];
                final val = _chartCalories ? item.calories : item.minutes;
                final ratio = (val / maxVal).clamp(0.0, 1.0);
                final isSel = i == selectedIdx;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _selectedBarIndex = i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (val > 0 && series.length <= 8)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$val',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isSel
                                      ? AppTheme.primary
                                      : AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          height: val == 0 ? 6 : (16 + ratio * 82),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: val == 0
                                ? AppTheme.background
                                : (isSel
                                    ? AppTheme.primary
                                    : AppTheme.primary.withValues(alpha: 0.45)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            series.length <= 7
                                ? '${item.date.day}/${item.date.month}'
                                : '${item.date.day}',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight:
                                  isSel ? FontWeight.bold : FontWeight.w500,
                              color: isSel
                                  ? AppTheme.primary
                                  : AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: active ? AppTheme.primary : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _QuickStatsCard extends StatelessWidget {
  const _QuickStatsCard({required this.summary});

  final WorkoutPeriodSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      child: Row(
        children: [
          _kpiItem(
            Icons.fitness_center_rounded,
            AppTheme.primary,
            '${summary.totalSessions}',
            'Buổi tập',
          ),
          _kpiItem(
            Icons.local_fire_department_rounded,
            AppTheme.orange,
            '${summary.totalCalories}',
            'Kcal đốt',
          ),
          _kpiItem(
            Icons.schedule_rounded,
            AppTheme.blue,
            '${summary.totalMinutes}',
            'Phút tập',
          ),
          _kpiItem(
            Icons.event_available_rounded,
            AppTheme.primary,
            '${summary.activeDays}',
            'Ngày tập',
          ),
        ],
      ),
    );
  }

  Widget _kpiItem(IconData icon, Color color, String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _HistoryAndStreakSection extends StatelessWidget {
  const _HistoryAndStreakSection({
    required this.workout,
    required this.streak,
  });

  final WorkoutRepository workout;
  final WorkoutStreakInfo streak;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final labels = WorkoutCalculator.weekdayShortLabels(
      workout.goalSettings.firstDayOfWeek,
    );
    final recent = workout.allLogs.take(3).toList();

    return Container(
      padding: const EdgeInsets.all(18),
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
                  'Lịch sử & Chuỗi ngày tập',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: InkWell(
                  onTap: () => openWorkoutHistoryScreen(context, workout),
                  child: const Text(
                    'Tất cả bản ghi >',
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
          const SizedBox(height: 16),

          // Lịch tuần THẬT từ SQLite (không còn giả lập isPast)
          LayoutBuilder(
            builder: (context, constraints) {
              final circleSize =
                  ((constraints.maxWidth / 7) - 4).clamp(20.0, 34.0);
              return Row(
                children: List.generate(7, (i) {
                  final item = streak.weekDays[i];
                  final isToday = item.date.year == now.year &&
                      item.date.month == now.month &&
                      item.date.day == now.day;

                  return Expanded(
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            labels[i],
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color:
                                  AppTheme.textSecondary.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 7),
                        if (item.workedOut)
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
                              size: (circleSize * 0.54).clamp(12.0, 18.0),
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
                                width: 2,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${item.date.day}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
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
                                  '${item.date.day}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.textSecondary
                                        .withValues(alpha: 0.65),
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

          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),

          // Streak thực tế
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ngày liên tiếp hiện tại',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '🔥 ${streak.currentStreak} ngày',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Kỷ lục cá nhân',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '🏆 ${streak.bestStreak} ngày',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (recent.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 12),
            const Text(
              'Buổi tập gần nhất',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            for (final log in recent)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        log.workoutName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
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
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],

          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => showQuickLogWorkoutSheet(context, workout),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Ghi thêm hoạt động ngoài trời / thể thao'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primary,
                side: BorderSide(
                  color: AppTheme.primary.withValues(alpha: 0.35),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MuscleAndInsightsCard extends StatelessWidget {
  const _MuscleAndInsightsCard({required this.summary});

  final WorkoutPeriodSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Phân bổ nhóm cơ & Huấn luyện viên gợi ý',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          if (summary.muscleBreakdown.isEmpty)
            const Text(
              'Hoàn thành buổi tập đầu tiên để xem tỷ trọng phát triển từng nhóm cơ.',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            )
          else
            for (final m in summary.muscleBreakdown.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${m.sessions} buổi · ${m.minutes} phút (${(m.ratio * 100).round()}%)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: m.ratio,
                        minHeight: 7,
                        backgroundColor: AppTheme.background,
                        valueColor:
                            const AlwaysStoppedAnimation(AppTheme.primary),
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 10),
          for (final insight in summary.insights)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: switch (insight.tone) {
                  WorkoutInsightTone.positive =>
                    AppTheme.primary.withValues(alpha: 0.08),
                  WorkoutInsightTone.warning =>
                    AppTheme.orange.withValues(alpha: 0.10),
                  WorkoutInsightTone.info => AppTheme.background,
                },
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    switch (insight.tone) {
                      WorkoutInsightTone.positive => Icons.verified_rounded,
                      WorkoutInsightTone.warning => Icons.tips_and_updates_rounded,
                      WorkoutInsightTone.info => Icons.lightbulb_outline_rounded,
                    },
                    size: 19,
                    color: switch (insight.tone) {
                      WorkoutInsightTone.positive => AppTheme.primary,
                      WorkoutInsightTone.warning => AppTheme.orange,
                      WorkoutInsightTone.info => AppTheme.blue,
                    },
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          insight.title,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          insight.message,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.38,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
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

class _AchievementsCard extends StatelessWidget {
  const _AchievementsCard({required this.achievements});

  final WorkoutAchievements achievements;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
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
                  'Huy hiệu thành tích',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${achievements.unlockedCount}/${achievements.badges.length} đã mở',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 116,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: achievements.badges.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, idx) {
                final b = achievements.badges[idx];
                return Container(
                  width: 126,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: b.unlocked
                        ? AppTheme.primary.withValues(alpha: 0.09)
                        : AppTheme.background,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: b.unlocked
                          ? AppTheme.primary.withValues(alpha: 0.4)
                          : Colors.transparent,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Opacity(
                        opacity: b.unlocked ? 1.0 : 0.4,
                        child: Text(
                          b.emoji,
                          style: const TextStyle(fontSize: 26),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        b.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: b.unlocked
                              ? AppTheme.textPrimary
                              : AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: b.progress,
                          minHeight: 4,
                          backgroundColor: Colors.black12,
                          valueColor: AlwaysStoppedAnimation(
                            b.unlocked ? AppTheme.primary : AppTheme.orange,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Thẻ Cân nặng liên thông 2 chiều với `HealthRepository` & `AuthRepository`.
class _RealWeightSection extends StatelessWidget {
  const _RealWeightSection();

  Future<void> _showLogWeightDialog(BuildContext context) async {
    final auth = AuthScope.of(context, listen: false);
    final app = AppScope.of(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;

    final latest = app.health.latestOf(HealthMetricType.weight)?.value ??
        user.weightKg;
    final ctrl = TextEditingController(
      text: latest > 0 ? latest.toStringAsFixed(1) : '',
    );

    final nextWeight = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Ghi nhận cân nặng mới',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Cân nặng (kg)',
            suffixText: 'kg',
            filled: true,
            fillColor: AppTheme.background,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Hủy',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final parsed =
                  double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
              if (parsed == null || parsed < 20 || parsed > 300) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Vui lòng nhập cân nặng hợp lệ (20–300 kg).'),
                  ),
                );
                return;
              }
              Navigator.pop(ctx, parsed);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );

    if (nextWeight == null) return;
    await auth.updateProfile(weightKg: nextWeight);
    await app.health.load(
      user.id,
      heightCm: user.heightCm,
      seedIfEmpty: false,
    );
    await AudioService().playSuccess();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Đã cập nhật cân nặng ${nextWeight.toStringAsFixed(1)} kg và đồng bộ BMI!',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = AuthScope.of(context).currentUser;

    return ListenableBuilder(
      listenable: app.health,
      builder: (context, _) {
        final weightMetrics = app.health.metrics
            .where((m) => m.type == HealthMetricType.weight)
            .toList()
          ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));

        final recentPoints = weightMetrics.length <= 8
            ? weightMetrics
            : weightMetrics.sublist(weightMetrics.length - 8);

        final currentWeight = recentPoints.isNotEmpty
            ? recentPoints.last.value
            : (user?.weightKg ?? 0);
        final maxWeight = recentPoints.isNotEmpty
            ? recentPoints.map((m) => m.value).reduce(math.max)
            : currentWeight;
        final minWeight = recentPoints.isNotEmpty
            ? recentPoints.map((m) => m.value).reduce(math.min)
            : currentWeight;

        return Container(
          padding: const EdgeInsets.all(20),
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
                      'Theo dõi cân nặng',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => _showLogWeightDialog(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Ghi lại',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Hiện tại',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          currentWeight > 0
                              ? '${currentWeight.toStringAsFixed(1)} kg'
                              : '-- kg',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        if (user != null && user.bmi > 0)
                          Text(
                            'BMI ${user.bmi.toStringAsFixed(1)} · ${user.bmiLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Cao nhất: ${maxWeight > 0 ? maxWeight.toStringAsFixed(1) : '--'} kg',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Thấp nhất: ${minWeight > 0 ? minWeight.toStringAsFixed(1) : '--'} kg',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 155,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _RealWeightChartPainter(
                    points: recentPoints,
                    fallbackWeight: currentWeight,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
          ),
        );
      },
    );
  }
}

class _RealWeightChartPainter extends CustomPainter {
  _RealWeightChartPainter({
    required this.points,
    required this.fallbackWeight,
  });

  final List<HealthMetric> points;
  final double fallbackWeight;

  @override
  void paint(Canvas canvas, Size size) {
    final values = points.isNotEmpty
        ? [for (final p in points) p.value]
        : (fallbackWeight > 0 ? [fallbackWeight] : [55.0]);
    final dates = points.isNotEmpty
        ? [for (final p in points) p.recordedAt]
        : [DateTime.now()];

    var minY = values.reduce(math.min) - 1.0;
    var maxY = values.reduce(math.max) + 1.0;
    if ((maxY - minY).abs() < 1.5) {
      minY -= 1.0;
      maxY += 1.0;
    }

    const leftPad = 42.0;
    final chartW = size.width - leftPad - 8;
    final chartH = size.height - 20;

    final gridPaint = Paint()
      ..color = AppTheme.textSecondary.withValues(alpha: 0.14)
      ..strokeWidth = 1;

    const steps = 4;
    for (var i = 0; i <= steps; i++) {
      final y = (chartH / steps) * i;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      final labelVal = maxY - ((maxY - minY) / steps) * i;
      final tp = TextPainter(
        text: TextSpan(
          text: labelVal.toStringAsFixed(1),
          style: TextStyle(
            fontSize: 10,
            color: AppTheme.textSecondary.withValues(alpha: 0.75),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - 6));
    }

    final coords = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? leftPad + chartW / 2
          : leftPad + (chartW / (values.length - 1)) * i;
      final norm = (values[i] - minY) / (maxY - minY);
      final y = chartH - (norm * chartH);
      coords.add(Offset(x, y));

      final d = dates[i];
      final dateLabel = TextPainter(
        text: TextSpan(
          text: '${d.day}/${d.month}',
          style: TextStyle(
            fontSize: 9.5,
            color: AppTheme.textSecondary.withValues(alpha: 0.75),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      dateLabel.paint(canvas, Offset(x - dateLabel.width / 2, chartH + 5));
    }

    if (coords.length >= 2) {
      final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
      for (var i = 1; i < coords.length; i++) {
        linePath.lineTo(coords[i].dx, coords[i].dy);
      }

      final fillPath = Path.from(linePath)
        ..lineTo(coords.last.dx, chartH)
        ..lineTo(coords.first.dx, chartH)
        ..close();

      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.primary.withValues(alpha: 0.22),
              AppTheme.primary.withValues(alpha: 0.01),
            ],
          ).createShader(Rect.fromLTWH(leftPad, 0, chartW, chartH)),
      );

      canvas.drawPath(
        linePath,
        Paint()
          ..color = AppTheme.primary
          ..strokeWidth = 2.6
          ..style = PaintingStyle.stroke,
      );
    }

    final dotPaint = Paint()..color = AppTheme.primary;
    for (final pt in coords) {
      canvas.drawCircle(pt, 4.5, dotPaint);
      canvas.drawCircle(pt, 2.2, Paint()..color = Colors.white);
    }

    final lastPt = coords.last;
    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: lastPt.translate(0, -18), width: 46, height: 21),
      const Radius.circular(10),
    );
    canvas.drawRRect(badgeRect, Paint()..color = AppTheme.textPrimary);
    final badgeTp = TextPainter(
      text: TextSpan(
        text: values.last.toStringAsFixed(1),
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    badgeTp.paint(
      canvas,
      Offset(lastPt.dx - badgeTp.width / 2, lastPt.dy - 25),
    );
  }

  @override
  bool shouldRepaint(covariant _RealWeightChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.fallbackWeight != fallbackWeight;
  }
}
