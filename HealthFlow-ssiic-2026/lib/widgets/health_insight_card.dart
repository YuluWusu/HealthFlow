import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/health_analyzer.dart';

class HealthInsightCard extends StatelessWidget {
  final HealthInsight insight;

  const HealthInsightCard({super.key, required this.insight});

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    Color bgColor;
    Color borderColor;
    Color textColor;
    IconData icon;

    switch (insight.level) {
      case InsightLevel.danger:
        bgColor = isDark
            ? const Color(0xFF3A1A1D)
            : Colors.red.shade50;
        borderColor = isDark
            ? const Color(0xFFE05252).withValues(alpha: 0.45)
            : Colors.red.shade300;
        textColor = isDark ? const Color(0xFFFFB4B4) : Colors.red.shade900;
        icon = Icons.warning_rounded;
        break;
      case InsightLevel.warning:
        bgColor = isDark
            ? const Color(0xFF362A16)
            : Colors.amber.shade50;
        borderColor = isDark
            ? const Color(0xFFEAA54B).withValues(alpha: 0.45)
            : Colors.amber.shade400;
        textColor = isDark ? const Color(0xFFFFD89B) : Colors.amber.shade900;
        icon = Icons.info_outline_rounded;
        break;
      case InsightLevel.normal:
        bgColor = isDark
            ? const Color(0xFF162E23)
            : Colors.green.shade50;
        borderColor = isDark
            ? const Color(0xFF34B37A).withValues(alpha: 0.45)
            : Colors.green.shade300;
        textColor = isDark ? const Color(0xFFB5F2D6) : Colors.green.shade900;
        icon = Icons.check_circle_outline_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: textColor, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  insight.title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  insight.message,
                  style: TextStyle(
                    fontSize: 13,
                    color: textColor.withValues(alpha: 0.92),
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
