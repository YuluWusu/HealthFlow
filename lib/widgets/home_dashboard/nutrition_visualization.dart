import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../../models/nutrition.dart';
import '../../models/nutrition_goals.dart';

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
    final isDark = HFColors.isDark(context);
    final textPrimary = HFColors.textPrimaryOf(context);
    final textSecondary = HFColors.textSecondaryOf(context);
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

    return HFGlassCard(
      radius: HFRadius.lg,
      padding: HFSpacing.cardPadding,
      onTap: onTapCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: HFColors.proteinTint.withValues(alpha: isDark ? 0.16 : 1.0),
                ),
                child: const Icon(
                  Icons.eco_rounded,
                  color: HFColors.primary,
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
                      style: HFTypography.subheading(context),
                    ),
                    Text(
                      '${summary.calories}/$safeGoal kcal',
                      style: HFTypography.caption(context),
                    ),
                  ],
                ),
              ),
              if (onCustomize != null)
                InkWell(
                  borderRadius: HFRadius.full,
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
                      borderRadius: HFRadius.full,
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : HFColors.primary.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Text(
                      'Tùy chỉnh',
                      style: HFTypography.caption(context, color: textPrimary)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              // Donut Chart dùng chung từ Design System
              HFDonutChart(
                size: 92,
                strokeWidth: 11,
                segments: [
                  HFDonutSegment(value: summary.protein, color: HFColors.proteinBright),
                  HFDonutSegment(value: summary.carbs, color: HFColors.carb),
                  HFDonutSegment(value: summary.fat, color: HFColors.fat),
                ],
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$goalPct%',
                      style: HFTypography.numericLarge(context)
                          .copyWith(fontSize: 20),
                    ),
                    Text(
                      'Mục tiêu',
                      style: HFTypography.caption(context, color: textSecondary)
                          .copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // 3 Macro Columns (Đạm Emerald · Bột Blue · Béo Amber nhất quán toàn app)
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _MacroMetricCol(
                        label: 'Đạm',
                        grams: summary.protein.round(),
                        percent: (pPct * 100).round(),
                        progress: pPct,
                        color: HFColors.proteinBright,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MacroMetricCol(
                        label: 'Bột',
                        grams: summary.carbs.round(),
                        percent: (cPct * 100).round(),
                        progress: cPct,
                        color: HFColors.carb,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MacroMetricCol(
                        label: 'Béo',
                        grams: summary.fat.round(),
                        percent: (fPct * 100).round(),
                        progress: fPct,
                        color: HFColors.fat,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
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
    final textPrimary = HFColors.textPrimaryOf(context);
    final isDark = HFColors.isDark(context);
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
                style: HFTypography.caption(context)
                    .copyWith(fontSize: 11.5, fontWeight: FontWeight.w600),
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
            style: HFTypography.numericMedium(context, color: textPrimary)
                .copyWith(fontSize: 17, fontWeight: FontWeight.w800),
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
          borderRadius: HFRadius.full,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress),
            duration: HFMotion.of(context, HFMotion.chart),
            curve: HFMotion.standard,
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
