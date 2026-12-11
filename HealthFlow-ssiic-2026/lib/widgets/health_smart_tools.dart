import 'package:flutter/material.dart';

import '../screens/breathing_screen.dart';
import '../screens/health_coach_screen.dart';
import '../screens/heart_rate_measure_screen.dart';
import '../screens/step_tracker_screen.dart';

class _Tool {
  const _Tool(this.icon, this.title, this.subtitle, this.colors, this.builder);

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final WidgetBuilder builder;
}

/// Hàng "Công cụ thông minh" ở tab Tổng quan: đo nhịp tim bằng camera, trợ lý
/// AI, báo cáo tuần và bài thở thư giãn.
class HealthSmartTools extends StatelessWidget {
  const HealthSmartTools({super.key});

  static final List<_Tool> _tools = [
    _Tool(
      Icons.directions_walk_rounded,
      'Đi bộ & Bước',
      'Đếm bước & bấm giờ đi bộ',
      const [Color(0xFF0D9488), Color(0xFF2BB673)],
      (_) => const StepTrackerScreen(),
    ),
    _Tool(
      Icons.monitor_heart_rounded,
      'Đo nhịp tim',
      'Bằng camera, 30 giây',
      const [Color(0xFFE77D98), Color(0xFFEAA54B)],
      (_) => const HeartRateMeasureScreen(),
    ),
    _Tool(
      Icons.auto_awesome_rounded,
      'Trợ lý AI',
      'Hỏi đáp theo số liệu của bạn',
      const [Color(0xFF23865B), Color(0xFF3FB6A8)],
      (_) => const HealthCoachScreen(),
    ),
    _Tool(
      Icons.insights_rounded,
      'Báo cáo tuần',
      'So sánh với tuần trước',
      const [Color(0xFF8E7CC3), Color(0xFF5C9ED6)],
      (_) => const HealthCoachScreen(initialQuestion: 'Tóm tắt tuần này'),
    ),
    _Tool(
      Icons.self_improvement_rounded,
      'Thở thư giãn',
      'Dịu căng thẳng, hạ nhịp tim',
      const [Color(0xFF5C9ED6), Color(0xFF23865B)],
      (_) => const BreathingScreen(),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 136,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _tools.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final tool = _tools[i];
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: tool.builder),
              ),
              child: Ink(
                width: 150,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: tool.colors,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(tool.icon, color: Colors.white, size: 28),
                    const Spacer(),
                    Text(
                      tool.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tool.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
