import 'package:flutter/material.dart';

import '../../data/health_repository.dart';
import '../../data/step_accumulator.dart';
import '../../data/step_tracker.dart';
import '../../data/workout_repository.dart';
import '../../design_system/design_system.dart';
import '../../models/user.dart';
import '../../screens/step_tracker_screen.dart';
import '../../utils/steps_summary.dart';

const List<String> _weekdayShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

String _formatSteps(int steps) {
  final s = steps.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buffer.write('.');
    buffer.write(s[i]);
  }
  return buffer.toString();
}

/// Card Hoạt Động Hằng Ngày liên thông cả 2 nguồn dữ liệu thực:
/// - Cảm biến bước chân (`StepTracker` + `HealthRepository`).
/// - Buổi tập đã ghi nhận (`WorkoutRepository`).
class HealthDailyActivityCard extends StatelessWidget {
  const HealthDailyActivityCard({
    super.key,
    required this.tracker,
    required this.health,
    required this.workout,
    required this.user,
  });

  final StepTracker tracker;
  final HealthRepository health;
  final WorkoutRepository workout;
  final User? user;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);

    return ListenableBuilder(
      listenable: Listenable.merge([tracker, health, workout]),
      builder: (context, _) {
        final week = StepsSummary.lastDays(
          health.metrics,
          todaySteps: tracker.todaySteps,
        );
        final todaySteps = week.last;
        final goal = tracker.goal;
        final stats = StepStats(
          heightCm: user?.heightCm ?? 0,
          weightKg: user?.weightKg ?? 0,
        );
        final distanceKm = stats.km(todaySteps);
        final totalBurnedKcal =
            workout.caloriesBurnedToday + stats.kcal(todaySteps).round();
        final totalActiveMin =
            workout.minutesToday + stats.activeMinutes(todaySteps);
        final reached = todaySteps >= goal;

        final now = DateTime.now();
        final dayLabels = [
          for (var i = 6; i >= 0; i--)
            _weekdayShort[now.subtract(Duration(days: i)).weekday - 1],
        ];

        return HFElevatedCard(
          radius: HFRadius.lg,
          padding: const EdgeInsets.all(16),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const StepTrackerScreen(),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  HFCircularMetric(
                    value: todaySteps.toDouble(),
                    target: goal.toDouble(),
                    valueText: _formatSteps(todaySteps),
                    unit: 'bước',
                    label: '',
                    color: reached ? HFColors.primary : HFColors.hydration,
                    gradientColors: reached
                        ? const [HFColors.emeraldBright, HFColors.deepEmerald]
                        : const [Color(0xFF38BDF8), HFColors.hydrationDeep],
                    size: 96,
                    strokeWidth: 9,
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
                                'Hoạt động hằng ngày',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: HFTypography.subheading(context),
                              ),
                            ),
                            if (reached)
                              const Icon(
                                Icons.verified_rounded,
                                size: 18,
                                color: HFColors.primary,
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          reached
                              ? 'Đã đạt mục tiêu ${_formatSteps(goal)} bước hôm nay'
                              : 'Còn ${_formatSteps(goal - todaySteps)} bước để đạt ${_formatSteps(goal)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: HFTypography.caption(
                            context,
                            color: reached
                                ? HFColors.primaryOf(context)
                                : HFColors.textSecondaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _ActivityPill(
                              icon: Icons.route_rounded,
                              color: HFColors.tealDeep,
                              text: '${distanceKm.toStringAsFixed(1)} km',
                            ),
                            _ActivityPill(
                              icon: HFIcons.calories,
                              color: HFColors.calorie,
                              text: '$totalBurnedKcal kcal',
                            ),
                            _ActivityPill(
                              icon: Icons.timer_rounded,
                              color: HFColors.primary,
                              text: '$totalActiveMin phút',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              HFWeeklyActivityChart(
                dailyValues: [for (final v in week) v.toDouble()],
                labels: dayLabels,
                color: isDark ? HFColors.emeraldDarkAccent : HFColors.primary,
                height: 76,
              ),
              if (tracker.status == StepTrackerStatus.permissionDenied ||
                  tracker.status == StepTrackerStatus.unsupported) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: HFColors.tintOf(
                      context,
                      HFColors.warningTint,
                      HFColors.warning,
                    ),
                    borderRadius: HFRadius.small,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: HFColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tracker.status == StepTrackerStatus.permissionDenied
                              ? 'Cần quyền "Hoạt động thể chất" để đếm bước chân.'
                              : 'Thiết bị chưa hỗ trợ cảm biến bước chân.',
                          style: HFTypography.caption(
                            context,
                            color: HFColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                      if (tracker.status == StepTrackerStatus.permissionDenied)
                        TextButton(
                          onPressed: () async {
                            await tracker.retry();
                            if (tracker.status ==
                                StepTrackerStatus.permissionDenied) {
                              await tracker.openSystemSettings();
                            }
                          },
                          child: const Text('Cấp quyền'),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ActivityPill extends StatelessWidget {
  const _ActivityPill({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.11),
        borderRadius: HFRadius.full,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontFamily: HFTypography.fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: HFColors.textPrimaryOf(context),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
