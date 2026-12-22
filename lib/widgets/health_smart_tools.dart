import 'package:flutter/material.dart';

import '../data/app_scope.dart';
import '../design_system/design_system.dart';
import '../screens/breathing_screen.dart';
import '../screens/health_coach_screen.dart';
import '../screens/health_standardized_screen.dart';
import '../screens/heart_rate_measure_screen.dart';
import '../screens/step_tracker_screen.dart';
import '../widgets/health_dashboard/bmi_calculator_sheet.dart';

class _Tool {
  const _Tool({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final void Function(BuildContext context) onTap;
}

/// Hàng "Công cụ thông minh" gồm 6 công cụ hoạt động thực tế:
/// Đi bộ & Bước · Đo nhịp tim · Giấc ngủ · Tính BMI · Đánh giá chuẩn · Trợ lý AI.
class HealthSmartTools extends StatelessWidget {
  const HealthSmartTools({
    super.key,
    this.onLogSleep,
  });

  final VoidCallback? onLogSleep;

  @override
  Widget build(BuildContext context) {
    final tools = <_Tool>[
      _Tool(
        icon: Icons.directions_walk_rounded,
        title: 'Đi bộ & Bước',
        subtitle: 'Cảm biến & bấm giờ',
        colors: const [HFColors.deepEmerald, HFColors.teal],
        onTap: (ctx) => Navigator.of(ctx).push(
          MaterialPageRoute<void>(builder: (_) => const StepTrackerScreen()),
        ),
      ),
      _Tool(
        icon: Icons.monitor_heart_rounded,
        title: 'Đo nhịp tim',
        subtitle: 'Đo qua camera, 30 giây',
        colors: const [Color(0xFFC04868), HFColors.calorie],
        onTap: (ctx) => Navigator.of(ctx).push(
          MaterialPageRoute<void>(
            builder: (_) => const HeartRateMeasureScreen(),
          ),
        ),
      ),
      _Tool(
        icon: Icons.bedtime_rounded,
        title: 'Giấc ngủ',
        subtitle: 'Ghi & theo dõi đêm',
        colors: const [Color(0xFF4C3F91), HFColors.relaxation],
        onTap: (ctx) {
          if (onLogSleep != null) {
            onLogSleep!();
          } else {
            Navigator.of(ctx).push(
              MaterialPageRoute<void>(builder: (_) => const BreathingScreen()),
            );
          }
        },
      ),
      _Tool(
        icon: Icons.calculate_rounded,
        title: 'Tính BMI',
        subtitle: 'Theo chiều cao & cân nặng',
        colors: const [HFColors.hydrationDeep, HFColors.teal],
        onTap: (ctx) => showBmiCalculatorSheet(ctx),
      ),
      _Tool(
        icon: Icons.fact_check_rounded,
        title: 'Đánh giá chuẩn',
        subtitle: 'Đối chiếu tham chiếu',
        colors: const [HFColors.primary, HFColors.emeraldBright],
        onTap: (ctx) {
          final app = AppScope.of(ctx);
          Navigator.of(ctx).push(
            MaterialPageRoute<void>(
              builder: (_) => HealthStandardizedScreen(
                metrics: app.health.metrics,
              ),
            ),
          );
        },
      ),
      _Tool(
        icon: Icons.auto_awesome_rounded,
        title: 'Trợ lý sức khỏe',
        subtitle: 'Tóm tắt & hỏi đáp',
        colors: const [HFColors.deepEmerald, HFColors.primary],
        onTap: (ctx) => Navigator.of(ctx).push(
          MaterialPageRoute<void>(builder: (_) => const HealthCoachScreen()),
        ),
      ),
    ];

    return SizedBox(
      height: 128,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: tools.length,
        separatorBuilder: (_, _) => const SizedBox(width: 11),
        itemBuilder: (context, i) {
          final tool = tools[i];
          return HFPressScale(
            pressedScale: 0.95,
            onTap: () => tool.onTap(context),
            child: Container(
              width: 138,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: tool.colors,
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.18),
                ),
                boxShadow: HFShadows.soft(isDark: true),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.20),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(tool.icon, color: Colors.white, size: 20),
                  ),
                  const Spacer(),
                  Text(
                    tool.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: HFTypography.fontFamily,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tool.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: HFTypography.fontFamily,
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
