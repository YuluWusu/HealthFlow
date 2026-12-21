import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/nutrition.dart';
import '../../models/nutrition_goals.dart';
import '../../theme/app_theme.dart';

/// Bảng trực quan hóa dinh dưỡng hằng ngày ("Dinh dưỡng hôm nay"):
/// - Trái: Biểu đồ Donut 3 phân đoạn bo tròn (Đạm xanh lá · Bột cam · Béo xanh dương)
/// - Phải: 3 cột chỉ báo gọn gàng theo mục tiêu macro thực tế.
class NutritionVisualization extends StatelessWidget {
  const NutritionVisualization({
    super.key,
    required this.summary,
    required this.calorieGoal,
    required this.targets,
    this.onCustomize,
    this.onTapCard,
  });

  final NutritionSummary summary;
  final int calorieGoal;
  final MacroTargets targets;
  final VoidCallback? onCustomize;
  final VoidCallback? onTapCard;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final safeGoal = calorieGoal > 0 ? calorieGoal : 2000;
    final goalPct = ((summary.calories / safeGoal) * 100).round().clamp(0, 999);

    final pPct = targets.proteinG > 0
        ? (summary.protein / targets.proteinG).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final cPct = targets.carbsG > 0
        ? (summary.carbs / targets.carbsG).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final fPct = targets.fatG > 0
        ? (summary.fat / targets.fatG).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTapCard,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [Color(0xD915221D), Color(0xC9111B17)]
                  : const [Color(0xECFFFFFF), Color(0xDDEAF7F1)],
            ),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : Colors.white.withValues(alpha: 0.90),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0D9488)
                    .withValues(alpha: isDark ? 0.14 : 0.08),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF10B981).withValues(alpha: 0.16),
                    ),
                    child: const Icon(
                      Icons.eco_rounded,
                      color: Color(0xFF10B981),
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dinh dưỡng hôm nay',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          '${summary.calories}/$safeGoal kcal',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onCustomize != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: onCustomize,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : const Color(0xFF10B981)
                                    .withValues(alpha: 0.22),
                          ),
                        ),
                        child: Text(
                          'Tùy chỉnh',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  // Donut Chart
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, anim, _) {
                      return SizedBox(
                        width: 92,
                        height: 92,
                        child: CustomPaint(
                          painter: _MacroDonutPainter(
                            protein: summary.protein * anim,
                            carbs: summary.carbs * anim,
                            fat: summary.fat * anim,
                            isDark: isDark,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$goalPct%',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    height: 1.05,
                                    color: textPrimary,
                                  ),
                                ),
                                Text(
                                  'Mục tiêu',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 16),
                  // 3 Macro Columns
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: _MacroMetricCol(
                            label: 'Đạm',
                            grams: summary.protein.round(),
                            percent: (pPct * 100).round(),
                            progress: pPct,
                            color: const Color(0xFF10B981),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MacroMetricCol(
                            label: 'Bột',
                            grams: summary.carbs.round(),
                            percent: (cPct * 100).round(),
                            progress: cPct,
                            color: const Color(0xFFF59E0B),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MacroMetricCol(
                            label: 'Béo',
                            grams: summary.fat.round(),
                            percent: (fPct * 100).round(),
                            progress: fPct,
                            color: const Color(0xFF3B82F6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MacroMetricCol extends StatelessWidget {
  const _MacroMetricCol({
    required this.label,
    required this.grams,
    required this.percent,
    required this.progress,
    required this.color,
  });

  final String label;
  final int grams;
  final int percent;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final isDark = AppTheme.isDark(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondaryOf(context),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '${grams}g',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '→ $percent%',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, val, _) {
              return LinearProgressIndicator(
                value: val,
                minHeight: 5,
                backgroundColor: color.withValues(alpha: isDark ? 0.18 : 0.15),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MacroDonutPainter extends CustomPainter {
  const _MacroDonutPainter({
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.isDark,
  });

  final double protein;
  final double carbs;
  final double fat;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 11.5;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFF10B981).withValues(alpha: 0.10)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    final total = protein + carbs + fat;
    if (total <= 0.1) return;

    final segments = [
      (protein, const Color(0xFF10B981)),
      (carbs, const Color(0xFFF59E0B)),
      (fat, const Color(0xFF3B82F6)),
    ];

    var angle = -math.pi / 2;
    const gap = 0.08;
    for (final (value, color) in segments) {
      if (value <= 0) continue;
      final fullSweep = (value / total) * math.pi * 2;
      final sweep = math.max(0.06, fullSweep - gap);
      canvas.drawArc(
        rect,
        angle + gap / 2,
        sweep,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
      angle += fullSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _MacroDonutPainter oldDelegate) =>
      oldDelegate.protein != protein ||
      oldDelegate.carbs != carbs ||
      oldDelegate.fat != fat ||
      oldDelegate.isDark != isDark;
}
