import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/cross_module_intelligence.dart';
import '../theme/app_theme.dart';

/// Thẻ "Vòng Tuần Hoàn Sức Khỏe Hôm Nay" kết nối trực quan 3 module
/// Sức khỏe ↔ Dinh dưỡng ↔ Tập luyện cùng 1–2 thẻ hành động ưu tiên.
class HolisticLoopCard extends StatelessWidget {
  const HolisticLoopCard({
    super.key,
    required this.snapshot,
    this.onNavigateTab,
    this.onOpenMealPlanner,
    this.onOpenWater,
    this.onOpenCoach,
    this.onOpenBreathing,
  });

  final HolisticProfileSnapshot snapshot;
  final ValueChanged<int>? onNavigateTab;
  final VoidCallback? onOpenMealPlanner;
  final VoidCallback? onOpenWater;
  final VoidCallback? onOpenCoach;
  final VoidCallback? onOpenBreathing;

  @override
  Widget build(BuildContext context) {
    final surface = AppTheme.surfaceOf(context);
    final elevated = AppTheme.elevatedSurfaceOf(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final borderColor = AppTheme.borderColorOf(context);
    final isDark = AppTheme.isDark(context);

    final readiness = snapshot.workoutReadiness;
    final topInsights = snapshot.insights.take(2).toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor),
        boxShadow: AppTheme.softShadow(opacity: 0.05, blur: 14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppTheme.tintOf(
                    context,
                    AppTheme.lightGreen,
                    AppTheme.primary,
                  ),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.hub_rounded,
                  color: AppTheme.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Vòng Tuần Hoàn Sức Khỏe Hôm Nay',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.tintOf(
                    context,
                    AppTheme.lightGreen,
                    AppTheme.primary,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  '100% Offline AI',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          CustomPaint(
            painter: _HolisticLoopPainter(
              lineColor: isDark
                  ? AppTheme.primary.withValues(alpha: 0.55)
                  : AppTheme.primary.withValues(alpha: 0.42),
              ringColor: borderColor,
            ),
            child: Column(
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 210),
                    child: _LoopNodeTile(
                      icon: Icons.favorite_rounded,
                      accent: _readinessColor(readiness.level),
                      title: 'Sức khỏe',
                      subtitle:
                          'Độ sẵn sàng ${readiness.score}/100 · ${readiness.level.label}',
                      background: elevated,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      borderColor: borderColor,
                      onTap: () => onNavigateTab?.call(1),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _LoopNodeTile(
                        icon: Icons.restaurant_rounded,
                        accent: AppTheme.orange,
                        title: 'Dinh dưỡng',
                        subtitle:
                            '${snapshot.caloriesConsumedToday}/${snapshot.calorieGoal} kcal',
                        background: elevated,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        borderColor: borderColor,
                        onTap: () => onNavigateTab?.call(3),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _LoopNodeTile(
                        icon: Icons.fitness_center_rounded,
                        accent: AppTheme.blue,
                        title: 'Tập luyện',
                        subtitle:
                            'Đốt ${snapshot.caloriesBurnedToday} kcal · ${snapshot.workoutMinutesToday}p',
                        background: elevated,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        borderColor: borderColor,
                        onTap: () => onNavigateTab?.call(2),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (topInsights.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (var i = 0; i < topInsights.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _InsightActionTile(
                insight: topInsights[i],
                onAction: () => _handleInsightAction(topInsights[i].actionType),
              ),
            ],
          ],
        ],
      ),
    );
  }

  static Color _readinessColor(ReadinessLevel level) => switch (level) {
        ReadinessLevel.high => AppTheme.primary,
        ReadinessLevel.moderate => AppTheme.orange,
        ReadinessLevel.recovery => AppTheme.danger,
      };

  void _handleInsightAction(HolisticActionType type) {
    switch (type) {
      case HolisticActionType.openMealPlanner:
        if (onOpenMealPlanner != null) {
          onOpenMealPlanner!();
        } else {
          onNavigateTab?.call(3);
        }
      case HolisticActionType.logMeal:
        onNavigateTab?.call(3);
      case HolisticActionType.logWater:
        if (onOpenWater != null) {
          onOpenWater!();
        } else {
          onNavigateTab?.call(3);
        }
      case HolisticActionType.openWorkout:
        onNavigateTab?.call(2);
      case HolisticActionType.startRecoveryWorkout:
        if (onOpenBreathing != null) {
          onOpenBreathing!();
        } else {
          onNavigateTab?.call(2);
        }
      case HolisticActionType.openHealthMetrics:
        onNavigateTab?.call(1);
      case HolisticActionType.openBreathing:
        if (onOpenBreathing != null) {
          onOpenBreathing!();
        } else {
          onNavigateTab?.call(1);
        }
      case HolisticActionType.openCoach:
        onOpenCoach?.call();
    }
  }
}

class _LoopNodeTile extends StatelessWidget {
  const _LoopNodeTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.background,
    required this.textPrimary,
    required this.textSecondary,
    required this.borderColor,
    this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final Color background;
  final Color textPrimary;
  final Color textSecondary;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: accent.withValues(alpha: 0.35),
              width: 1.1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InsightActionTile extends StatelessWidget {
  const _InsightActionTile({
    required this.insight,
    required this.onAction,
  });

  final HolisticInsight insight;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final accent = switch (insight.severity) {
      InsightSeverity.alert => AppTheme.danger,
      InsightSeverity.caution => AppTheme.orange,
      InsightSeverity.info => AppTheme.blue,
      InsightSeverity.positive => AppTheme.primary,
    };
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: AppTheme.isDark(context) ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${insight.sourceModule.label} ↔ ${insight.targetModule.label}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  insight.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            insight.reason,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 7),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: accent,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 15),
              label: Text(
                insight.actionLabel,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Vẽ vòng khép kín tam giác bo góc nối 3 module Sức khỏe – Dinh dưỡng – Tập luyện.
class _HolisticLoopPainter extends CustomPainter {
  const _HolisticLoopPainter({
    required this.lineColor,
    required this.ringColor,
  });

  final Color lineColor;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final top = Offset(size.width * 0.50, 24);
    final bottomLeft = Offset(size.width * 0.25, size.height - 24);
    final bottomRight = Offset(size.width * 0.75, size.height - 24);

    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final center = Offset(size.width * 0.5, size.height * 0.54);
    final radius = math.min(size.width * 0.26, size.height * 0.44);
    canvas.drawCircle(center, radius, ringPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    _drawCurvedEdge(canvas, strokePaint, top, bottomLeft, -18);
    _drawCurvedEdge(canvas, strokePaint, bottomLeft, bottomRight, 10);
    _drawCurvedEdge(canvas, strokePaint, bottomRight, top, -18);
  }

  void _drawCurvedEdge(
    Canvas canvas,
    Paint paint,
    Offset start,
    Offset end,
    double bend,
  ) {
    final mid = Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2);
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 1) return;
    final nx = -dy / len;
    final ny = dx / len;
    final ctrl = Offset(mid.dx + nx * bend, mid.dy + ny * bend);

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _HolisticLoopPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor || oldDelegate.ringColor != ringColor;
}
