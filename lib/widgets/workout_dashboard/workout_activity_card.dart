import 'package:flutter/material.dart';

import '../../data/step_tracker.dart';
import '../../data/workout_repository.dart';
import '../../design_system/design_system.dart';
import '../../models/user.dart';
import '../../utils/workout_calculator.dart';

/// Card tổng hợp hoạt động trong ngày (Workout Activity Dashboard):
/// - Trái: Vòng tròn tiến độ Calo đốt lớn (animation + gradient Emerald).
/// - Phải: 3 chỉ số phụ thực tế (Thời gian tập, Mục tiêu ngày, Bước chân).
class WorkoutActivityDashboardCard extends StatelessWidget {
  const WorkoutActivityDashboardCard({
    super.key,
    required this.workout,
    required this.steps,
    required this.user,
    this.onTapDetails,
  });

  final WorkoutRepository workout;
  final StepTracker steps;
  final User? user;
  final VoidCallback? onTapDetails;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final weightKg =
        (user != null && user!.weightKg > 0) ? user!.weightKg : 60.0;

    return ListenableBuilder(
      listenable: Listenable.merge([workout, steps]),
      builder: (context, _) {
        final burned = workout.caloriesBurnedToday;
        final minuteGoal = workout.effectiveDailyMinuteGoal;
        final targetKcal = WorkoutCalculator.estimateCalisthenicsCalories(
          baseMet: 5.5,
          bodyWeightKg: weightKg,
          durationSeconds: minuteGoal * 60,
        ).toDouble().clamp(150.0, 1200.0);

        final stepsText =
            steps.todaySteps > 0 ? '${steps.todaySteps} bước' : 'Chưa ghi bước';

        return HFGlassCard(
          radius: 26,
          padding: const EdgeInsets.all(16),
          onTap: onTapDetails,
          child: Row(
            children: [
              // Vòng tròn Calories lớn
              HFCircularMetric(
                value: burned.toDouble(),
                target: targetKcal,
                label: '',
                unit: 'kcal',
                icon: HFIcons.calories,
                color: HFColors.primary,
                gradientColors: const [
                  HFColors.emeraldBright,
                  HFColors.deepEmerald,
                ],
                size: 108,
                strokeWidth: 10,
                hasData: true,
              ),
              const SizedBox(width: 16),
              // 3 chỉ số phụ bố trí gọn gàng
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hoạt động hôm nay',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HFTypography.subheading(context),
                    ),
                    const SizedBox(height: 10),
                    _MiniMetricRow(
                      icon: Icons.timer_rounded,
                      iconColor: HFColors.primary,
                      tintColor: isDark
                          ? HFColors.primary.withValues(alpha: 0.18)
                          : HFColors.mint,
                      label: 'Thời gian',
                      value: '${workout.minutesToday}/$minuteGoal phút',
                    ),
                    const SizedBox(height: 8),
                    _MiniMetricRow(
                      icon: Icons.flag_rounded,
                      iconColor: HFColors.calorie,
                      tintColor: isDark
                          ? HFColors.calorie.withValues(alpha: 0.18)
                          : HFColors.calorieTint,
                      label: 'Mục tiêu ngày',
                      value: '${workout.goalPercent}% hoàn thành',
                    ),
                    const SizedBox(height: 8),
                    _MiniMetricRow(
                      icon: Icons.directions_walk_rounded,
                      iconColor: HFColors.tealDeep,
                      tintColor: isDark
                          ? HFColors.teal.withValues(alpha: 0.18)
                          : HFColors.activityTint,
                      label: 'Bước chân',
                      value: stepsText,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MiniMetricRow extends StatelessWidget {
  const _MiniMetricRow({
    required this.icon,
    required this.iconColor,
    required this.tintColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final Color tintColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: tintColor,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: iconColor),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HFTypography.caption(context).copyWith(fontSize: 10.5),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HFTypography.numericSmall(context).copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
