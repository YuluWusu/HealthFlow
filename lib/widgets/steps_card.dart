import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/health_repository.dart';
import '../data/step_accumulator.dart';
import '../data/step_tracker.dart';
import '../models/user.dart';
import '../screens/step_tracker_screen.dart';
import '../theme/app_theme.dart';
import '../utils/steps_summary.dart';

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

/// Thẻ bước chân ở tab Tổng quan: số bước hôm nay từ cảm biến thật, vòng tiến
/// độ theo mục tiêu, quãng đường, năng lượng và 7 ngày gần nhất.
class StepsCard extends StatelessWidget {
  const StepsCard({
    super.key,
    required this.tracker,
    required this.health,
    required this.user,
  });

  final StepTracker tracker;
  final HealthRepository health;
  final User? user;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([tracker, health]),
      builder: (context, _) {
        final week = StepsSummary.lastDays(
          health.metrics,
          todaySteps: tracker.todaySteps,
        );
        final today = week.last;
        final goal = tracker.goal;
        final stats = StepStats(
          heightCm: user?.heightCm ?? 0,
          weightKg: user?.weightKg ?? 0,
        );
        final progress = (today / goal).clamp(0.0, 1.0).toDouble();
        final reached = today >= goal;

        return Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceOf(context),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const StepTrackerScreen(),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _Ring(progress: progress, steps: today, reached: reached),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Bước chân hôm nay',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                reached
                                    ? '🎉 Đã đạt mục tiêu ${_formatSteps(goal)} bước'
                                    : 'Còn ${_formatSteps(goal - today)} bước nữa là đạt ${_formatSteps(goal)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: reached ? AppTheme.primary : AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                children: [
                                  _Stat(Icons.route_rounded,
                                      '${stats.km(today).toStringAsFixed(1)} km'),
                                  _Stat(Icons.local_fire_department_rounded,
                                      '${stats.kcal(today).round()} kcal'),
                                  _Stat(Icons.timer_outlined,
                                      '${stats.activeMinutes(today)} phút'),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _WeekBars(values: week, goal: goal, height: 46),
                    if (tracker.status == StepTrackerStatus.permissionDenied ||
                        tracker.status == StepTrackerStatus.unsupported)
                      _StatusBanner(tracker: tracker),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.tracker});

  final StepTracker tracker;

  @override
  Widget build(BuildContext context) {
    final denied = tracker.status == StepTrackerStatus.permissionDenied;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.lightOrange,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.orange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                denied
                    ? 'Cần quyền "Hoạt động thể chất" để đếm bước chân.'
                    : 'Thiết bị này không có cảm biến bước chân (máy ảo?). '
                        'Hãy chạy trên điện thoại thật.',
                style: const TextStyle(fontSize: 12, color: AppTheme.textPrimary),
              ),
            ),
            if (denied)
              TextButton(
                onPressed: () async {
                  await tracker.retry();
                  if (tracker.status == StepTrackerStatus.permissionDenied) {
                    await tracker.openSystemSettings();
                  }
                },
                child: const Text('Cấp quyền'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppTheme.primary),
        const SizedBox(width: 3),
        Text(
          text,
          style: const TextStyle(fontSize: 12, color: AppTheme.textPrimary),
        ),
      ],
    );
  }
}

/// Vòng tiến độ có hoạt họa và số bước ở giữa.
class _Ring extends StatelessWidget {
  const _Ring({required this.progress, required this.steps, required this.reached});

  final double progress;
  final int steps;
  final bool reached;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: progress),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: 96,
          height: 96,
          child: CustomPaint(
            painter: _RingPainter(value, reached ? AppTheme.primary : AppTheme.blue),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatSteps(steps),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const Text(
                    'bước',
                    style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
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

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = color.withValues(alpha: 0.15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color;
}

/// Các cột số bước 7 ngày gần nhất; cột đạt mục tiêu tô xanh lá.
class _WeekBars extends StatelessWidget {
  const _WeekBars({required this.values, required this.goal, required this.height});

  final List<int> values;
  final int goal;
  final double height;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final peak = math.max(goal, values.fold<int>(0, math.max));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: height,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      width: 14,
                      height: math.max(4.0, values[i] / peak * height),
                      decoration: BoxDecoration(
                        color: values[i] >= goal
                            ? AppTheme.primary
                            : (i == values.length - 1
                                ? AppTheme.blue
                                : AppTheme.blue.withValues(alpha: 0.35)),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _weekdayShort[DateTime(today.year, today.month,
                              today.day - (values.length - 1 - i))
                          .weekday -
                      1],
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: i == values.length - 1 ? FontWeight.bold : FontWeight.normal,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Chi tiết bước chân: đổi mục tiêu, chuỗi ngày đạt, biểu đồ 7 ngày.
Future<void> showStepsDetail(
  BuildContext context, {
  required StepTracker tracker,
  required HealthRepository health,
  required User? user,
}) {
  // Ghi ngay số bước hiện tại để lịch sử/biểu đồ khớp với màn hình này.
  tracker.flush().ignore();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _StepsDetail(tracker: tracker, health: health, user: user),
  );
}

class _StepsDetail extends StatelessWidget {
  const _StepsDetail({required this.tracker, required this.health, required this.user});

  final StepTracker tracker;
  final HealthRepository health;
  final User? user;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([tracker, health]),
      builder: (context, _) {
        final goal = tracker.goal;
        final month = StepsSummary.lastDays(
          health.metrics,
          todaySteps: tracker.todaySteps,
          days: 30,
        );
        final week = month.sublist(month.length - 7);
        final streak = StepsSummary.streak(month, goal);
        final best = month.fold<int>(0, math.max);
        final nonZero = week.where((v) => v > 0).toList();
        final avg = nonZero.isEmpty
            ? 0
            : (nonZero.reduce((a, b) => a + b) / nonZero.length).round();

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Bước chân',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _Tile('🔥', '$streak', 'ngày liên tiếp\nđạt mục tiêu'),
                    const SizedBox(width: 10),
                    _Tile('📈', _formatSteps(avg), 'trung bình\n7 ngày'),
                    const SizedBox(width: 10),
                    _Tile('🏆', _formatSteps(best), 'ngày cao nhất\n30 ngày'),
                  ],
                ),
                const SizedBox(height: 18),
                _WeekBars(values: week, goal: goal, height: 90),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Mục tiêu mỗi ngày',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    Text(
                      '${_formatSteps(goal)} bước',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: goal.toDouble().clamp(2000, 20000).toDouble(),
                  min: 2000,
                  max: 20000,
                  divisions: 36,
                  activeColor: AppTheme.primary,
                  onChanged: (v) => tracker.setGoal((v / 500).round() * 500),
                ),
                const Text(
                  'Khuyến nghị chung cho người lớn khoảng 7.000–10.000 bước mỗi ngày. '
                  'Số bước lấy từ cảm biến của điện thoại, nên đeo hoặc mang máy bên người '
                  'để đếm đủ.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.emoji, this.value, this.caption);

  final String emoji;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: AppTheme.lightGreen,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 2),
            Text(value,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            const SizedBox(height: 2),
            Text(
              caption,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10.5, color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
