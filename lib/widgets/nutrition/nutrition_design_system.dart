import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../../data/nutrition_repository.dart';
import '../../data/vietnam_food_source.dart';
import '../../design_system/design_system.dart';
import '../../models/nutrition.dart';

/// Bảng màu và token thiết kế cho module Dinh dưỡng (đồng bộ 100% từ [HFColors]).
class NutritionPalette {
  const NutritionPalette._();

  static const Color background = HFColors.background;
  static const Color mintSurface = HFColors.softMint;
  static const Color cardBorder = HFColors.border;
  static const Color surface = HFColors.surface;

  static const Color emerald = HFColors.emeraldBright;
  static const Color emeraldDeep = HFColors.deepEmerald;
  static const Color emeraldPrimary = HFColors.primary;
  static const Color teal = HFColors.teal;

  // Macro colors (nhất quán 100% với HFColors trên toàn app)
  static const Color protein = HFColors.proteinBright;
  static const Color proteinTint = HFColors.proteinTint;
  static const Color carb = HFColors.carb;
  static const Color carbTint = HFColors.carbTint;
  static const Color fat = HFColors.fat;
  static const Color fatTint = HFColors.fatTint;

  // Hydration & accents
  static const Color hydration = HFColors.hydration;
  static const Color hydrationDeep = HFColors.hydrationDeep;
  static const Color hydrationTint = HFColors.hydrationTint;
  static const Color calorieAccent = HFColors.calorie;
  static const Color calorieTint = HFColors.calorieTint;
  static const Color purple = HFColors.relaxation;
  static const Color purpleTint = HFColors.relaxationTint;

  // Status colors
  static const Color warn = HFColors.warning;
  static const Color warnTint = HFColors.warningTint;
  static const Color overLimit = HFColors.danger;
  static const Color overLimitTint = HFColors.dangerTint;

  // Typography (luôn đảm bảo độ tương phản cao trên nền sáng #F5F9F6)
  static const Color textPrimary = HFColors.textPrimary;
  static const Color textSecondary = HFColors.textSecondary;
  static const Color divider = HFColors.border;

  // Context-aware helpers for seamless Light & Dark Mode
  static bool isDark(BuildContext context) => HFColors.isDark(context);

  static Color backgroundOf(BuildContext context) =>
      HFColors.backgroundOf(context);

  static Color surfaceOf(BuildContext context) => HFColors.surfaceOf(context);

  static Color elevatedOf(BuildContext context) =>
      HFColors.elevatedSurfaceOf(context);

  static Color mintSurfaceOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF1A3027) : mintSurface;

  static Color cardBorderOf(BuildContext context) => HFColors.borderOf(context);

  static Color textPrimaryOf(BuildContext context) =>
      HFColors.textPrimaryOf(context);

  static Color textSecondaryOf(BuildContext context) =>
      HFColors.textSecondaryOf(context);

  static Color dividerOf(BuildContext context) => HFColors.borderOf(context);

  static Color tintOf(BuildContext context, Color lightTint, Color accent) =>
      HFColors.tintOf(context, lightTint, accent);

  static List<BoxShadow> cardShadowOf(BuildContext context) => isDark(context)
      ? const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ]
      : cardShadow;

  static List<BoxShadow> glassShadowOf(BuildContext context) => isDark(context)
      ? const [
          BoxShadow(
            color: Color(0x52000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ]
      : glassShadow;

  static const LinearGradient heroGradient = HFColors.emeraldHeroGradient;

  static const LinearGradient emeraldButtonGradient =
      HFColors.emeraldButtonGradient;

  static List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x0F0F241D),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
        BoxShadow(
          color: Color(0x050F241D),
          blurRadius: 4,
          offset: Offset(0, 1),
        ),
      ];

  static List<BoxShadow> get glassShadow => const [
        BoxShadow(
          color: Color(0x14047857),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ];

  /// Trả về màu trạng thái theo mục tiêu:
  /// - [isMax] = true (giới hạn trên, vd calo/muối/đường):
  ///   <= 85% xanh, 85–100% cam, > 100% đỏ.
  /// - [isMax] = false (mục tiêu tối thiểu, vd chất xơ/protein):
  ///   >= 100% xanh, 70–99% cam, < 70% đỏ.
  static Color statusColor({
    required double value,
    required double target,
    bool isMax = true,
  }) {
    if (target <= 0) return emerald;
    final ratio = value / target;
    if (isMax) {
      if (ratio > 1.0) return overLimit;
      if (ratio >= 0.85) return warn;
      return emerald;
    } else {
      if (ratio >= 1.0) return emerald;
      if (ratio >= 0.70) return warn;
      return overLimit;
    }
  }
}

// ---------------------------------------------------------------------------
// Shared helper functions
// ---------------------------------------------------------------------------

Color nutritionSlotColor(MealSlot slot) {
  switch (slot) {
    case MealSlot.breakfast:
      return NutritionPalette.calorieAccent;
    case MealSlot.lunch:
      return NutritionPalette.emerald;
    case MealSlot.dinner:
      return NutritionPalette.carb;
    case MealSlot.snack:
      return NutritionPalette.purple;
  }
}

Color nutritionSlotTint(MealSlot slot) {
  switch (slot) {
    case MealSlot.breakfast:
      return NutritionPalette.calorieTint;
    case MealSlot.lunch:
      return NutritionPalette.proteinTint;
    case MealSlot.dinner:
      return NutritionPalette.carbTint;
    case MealSlot.snack:
      return NutritionPalette.purpleTint;
  }
}

IconData nutritionSlotIcon(MealSlot slot) {
  switch (slot) {
    case MealSlot.breakfast:
      return Icons.free_breakfast_rounded;
    case MealSlot.lunch:
      return Icons.lunch_dining_rounded;
    case MealSlot.dinner:
      return Icons.dinner_dining_rounded;
    case MealSlot.snack:
      return Icons.icecream_rounded;
  }
}

String nutritionSlotAsset(MealSlot slot) {
  switch (slot) {
    case MealSlot.breakfast:
      return 'assets/images/food/meal_breakfast.jpg';
    case MealSlot.lunch:
      return 'assets/images/food/meal_lunch.jpg';
    case MealSlot.dinner:
      return 'assets/images/food/meal_dinner.jpg';
    case MealSlot.snack:
      return 'assets/images/food/meal_snack.jpg';
  }
}

IconData nutritionFoodIcon(FoodItem food) {
  if (food is CatalogFood) {
    switch (food.group) {
      case 'Món nước':
        return Icons.ramen_dining_rounded;
      case 'Món bánh':
        return Icons.bakery_dining_rounded;
      case 'Món kho/xào':
        return Icons.set_meal_rounded;
      case 'Món chiên/nướng':
        return Icons.outdoor_grill_rounded;
      case 'Món cơm/xôi':
        return Icons.rice_bowl_rounded;
      case 'Món canh/lẩu':
        return Icons.soup_kitchen_rounded;
      case 'Món tráng miệng/chè':
        return Icons.icecream_rounded;
      case 'Món gỏi/nộm':
        return Icons.eco_rounded;
      case 'Món luộc':
        return Icons.egg_alt_rounded;
    }
  }
  if (food.category == FoodCategory.drink) return Icons.local_cafe_rounded;
  return Icons.restaurant_rounded;
}

bool isUsdaFood(FoodItem food) =>
    food is CatalogFood && food.source == FoodSource.usda;

Color nutritionFoodColor(FoodItem food) {
  if (isUsdaFood(food)) return NutritionPalette.carb;
  if (food.category == FoodCategory.vietnamese) {
    return NutritionPalette.calorieAccent;
  }
  return NutritionPalette.emerald;
}

Color nutritionFoodTint(FoodItem food) {
  if (isUsdaFood(food)) return NutritionPalette.carbTint;
  if (food.category == FoodCategory.vietnamese) {
    return NutritionPalette.calorieTint;
  }
  return NutritionPalette.proteinTint;
}

String formatNutritionDay(DateTime d) {
  const days = [
    'Thứ hai',
    'Thứ ba',
    'Thứ tư',
    'Thứ năm',
    'Thứ sáu',
    'Thứ bảy',
    'Chủ nhật',
  ];
  final dd = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  return '${days[d.weekday - 1]}, $dd/$mm';
}

String formatShortDay(DateTime d) {
  final dd = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  return '$dd/$mm';
}

String formatGrams(double value) {
  final rounded = (value * 10).round() / 10;
  return rounded == rounded.roundToDouble()
      ? rounded.toStringAsFixed(0)
      : rounded.toStringAsFixed(1);
}

String formatPortionNumber(double p) =>
    p % 1 == 0 ? '${p.toInt()}' : p.toStringAsFixed(1).replaceAll('.', ',');

String formatPortionText(double p) => '${formatPortionNumber(p)} phần';

String formatLiters(int ml) {
  final l = ml / 1000;
  final text = ml % 100 == 0 ? l.toStringAsFixed(1) : l.toStringAsFixed(2);
  return text.replaceAll('.', ',');
}

MealSlot mealSlotForNow() {
  final hour = DateTime.now().hour;
  if (hour < 10) return MealSlot.breakfast;
  if (hour < 14) return MealSlot.lunch;
  if (hour < 17) return MealSlot.snack;
  return MealSlot.dinner;
}

bool isSeasoningMealEntry(NutritionRepository n, MealEntry e) =>
    n.ingredientOfFoodId(e.foodId)?.isSeasoning ?? false;

// ---------------------------------------------------------------------------
// Surfaces & Cards
// ---------------------------------------------------------------------------

class NutritionWhiteCard extends StatelessWidget {
  const NutritionWhiteCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.margin,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final EdgeInsetsGeometry? margin;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final decoration = BoxDecoration(
      color: NutritionPalette.surfaceOf(context),
      borderRadius: borderRadius,
      border: Border.all(
        color: borderColor ?? NutritionPalette.cardBorderOf(context),
        width: 1,
      ),
      boxShadow: NutritionPalette.cardShadowOf(context),
    );

    final content = onTap != null
        ? Material(
            color: Colors.transparent,
            borderRadius: borderRadius,
            child: InkWell(
              onTap: onTap,
              borderRadius: borderRadius,
              splashColor: NutritionPalette.emerald.withValues(alpha: 0.08),
              highlightColor: NutritionPalette.mintSurfaceOf(context),
              child: Padding(padding: padding, child: child),
            ),
          )
        : Padding(padding: padding, child: child);

    return Container(
      margin: margin,
      decoration: decoration,
      child: content,
    );
  }
}

class NutritionGlassCard extends StatelessWidget {
  const NutritionGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.margin,
    this.blur = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final EdgeInsetsGeometry? margin;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final isDark = NutritionPalette.isDark(context);
    final borderRadius = BorderRadius.circular(radius);
    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: isDark
            ? NutritionPalette.elevatedOf(context)
                .withValues(alpha: blur ? 0.80 : 0.92)
            : Colors.white.withValues(alpha: blur ? 0.72 : 0.86),
        borderRadius: borderRadius,
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.85),
          width: 1.2,
        ),
        boxShadow: NutritionPalette.glassShadowOf(context),
      ),
      child: child,
    );

    return Container(
      margin: margin,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: blur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: inner,
              )
            : inner,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Headers & Controls
// ---------------------------------------------------------------------------

class NutritionSectionHeader extends StatelessWidget {
  const NutritionSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: NutritionPalette.textPrimaryOf(context),
                  letterSpacing: -0.2,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: NutritionPalette.textSecondaryOf(context),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onAction != null && (actionLabel != null || actionIcon != null))
          Material(
            color: NutritionPalette.mintSurfaceOf(context),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: actionLabel != null ? 10 : 7,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (actionIcon != null) ...[
                      Icon(
                        actionIcon,
                        size: 15,
                        color: NutritionPalette.emeraldDeep,
                      ),
                      if (actionLabel != null) const SizedBox(width: 4),
                    ],
                    if (actionLabel != null)
                      Text(
                        actionLabel!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: NutritionPalette.emeraldDeep,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class NutritionSegmentedControl extends StatelessWidget {
  const NutritionSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.icons,
    this.compact = false,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final List<IconData>? icons;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final count = labels.length;
    if (count == 0) return const SizedBox.shrink();
    final safeIndex = selectedIndex.clamp(0, count - 1);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final height = compact ? 36.0 : 44.0;
    final radius = compact ? 14.0 : 16.0;

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: NutritionPalette.mintSurfaceOf(context),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: NutritionPalette.cardBorderOf(context)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / count;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: disableAnim
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: safeIndex * itemWidth,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: NutritionPalette.surfaceOf(context),
                    borderRadius: BorderRadius.circular(radius - 4),
                    border: Border.all(
                      color: NutritionPalette.emerald.withValues(alpha: 0.16),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x12047857),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i != safeIndex) {
                            HapticFeedback.selectionClick();
                            onChanged(i);
                          }
                        },
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (icons != null && i < icons!.length) ...[
                                Icon(
                                  icons![i],
                                  size: compact ? 14 : 16,
                                  color: i == safeIndex
                                      ? NutritionPalette.emeraldDeep
                                      : NutritionPalette.textSecondaryOf(context),
                                ),
                                const SizedBox(width: 4),
                              ],
                              Flexible(
                                child: Text(
                                  labels[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 12 : 13,
                                    fontWeight: i == safeIndex
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: i == safeIndex
                                        ? NutritionPalette.emeraldDeep
                                        : NutritionPalette.textSecondaryOf(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Data Visualizations
// ---------------------------------------------------------------------------

class NutritionCircularRing extends StatelessWidget {
  const NutritionCircularRing({
    super.key,
    required this.progress,
    required this.size,
    this.strokeWidth = 10,
    required this.color,
    this.endColor,
    this.trackColor,
    this.center,
    this.duration = const Duration(milliseconds: 750),
  });

  final double progress;
  final double size;
  final double strokeWidth;
  final Color color;
  final Color? endColor;
  final Color? trackColor;
  final Widget? center;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final target = progress.clamp(0.0, 1.0);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final resolvedTrack = trackColor ?? color.withValues(alpha: 0.14);

    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: disableAnim ? target : 0, end: target),
        duration: disableAnim ? Duration.zero : duration,
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return CustomPaint(
            painter: _CircularRingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              startColor: color,
              endColor: endColor ?? color,
              trackColor: resolvedTrack,
            ),
            child: child,
          );
        },
        child: center != null ? Center(child: center) : null,
      ),
    );
  }
}

class _CircularRingPainter extends CustomPainter {
  const _CircularRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.startColor,
    required this.endColor,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color startColor;
  final Color endColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.001) return;

    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    final fgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    if (startColor != endColor) {
      fgPaint.shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: [startColor, endColor, startColor],
        stops: const [0.0, 0.75, 1.0],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    } else {
      fgPaint.color = startColor;
    }

    canvas.drawArc(rect, -math.pi / 2, sweep, false, fgPaint);
  }

  @override
  bool shouldRepaint(covariant _CircularRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.startColor != startColor ||
        oldDelegate.endColor != endColor ||
        oldDelegate.trackColor != trackColor;
  }
}

class NutritionDonutChart extends StatelessWidget {
  const NutritionDonutChart({
    super.key,
    required this.size,
    this.strokeWidth = 16,
    required this.segments,
    this.center,
    this.duration = const Duration(milliseconds: 750),
  });

  final double size;
  final double strokeWidth;
  final List<({double value, Color color})> segments;
  final Widget? center;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: disableAnim ? 1.0 : 0.0, end: 1.0),
        duration: disableAnim ? Duration.zero : duration,
        curve: Curves.easeOutCubic,
        builder: (context, anim, child) {
          return CustomPaint(
            painter: _DonutChartPainter(
              segments: segments,
              strokeWidth: strokeWidth,
              animFactor: anim,
            ),
            child: child,
          );
        },
        child: center != null ? Center(child: center) : null,
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  const _DonutChartPainter({
    required this.segments,
    required this.strokeWidth,
    required this.animFactor,
  });

  final List<({double value, Color color})> segments;
  final double strokeWidth;
  final double animFactor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = NutritionPalette.cardBorder.withValues(alpha: 0.7);
    canvas.drawCircle(center, radius, trackPaint);

    final active = segments.where((s) => s.value > 0).toList();
    final total = active.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) return;

    final gap = active.length > 1 ? 0.045 : 0.0;
    var startAngle = -math.pi / 2;
    final totalSweep = 2 * math.pi * animFactor;

    for (final seg in active) {
      final rawSweep = (seg.value / total) * totalSweep;
      final drawSweep = math.max(0.0, rawSweep - gap);
      if (drawSweep > 0.002) {
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = seg.color
          ..strokeCap = active.length > 1 ? StrokeCap.butt : StrokeCap.round;
        canvas.drawArc(rect, startAngle + gap / 2, drawSweep, false, paint);
      }
      startAngle += rawSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    if (oldDelegate.animFactor != animFactor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.segments.length != segments.length) {
      return true;
    }
    for (var i = 0; i < segments.length; i++) {
      if (oldDelegate.segments[i].value != segments[i].value ||
          oldDelegate.segments[i].color != segments[i].color) {
        return true;
      }
    }
    return false;
  }
}

class NutritionLiquidDrop extends StatefulWidget {
  const NutritionLiquidDrop({
    super.key,
    required this.progress,
    this.size = 76,
    this.center,
  });

  final double progress;
  final double size;
  final Widget? center;

  @override
  State<NutritionLiquidDrop> createState() => _NutritionLiquidDropState();
}

class _NutritionLiquidDropState extends State<NutritionLiquidDrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  bool _animDisabled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled != _animDisabled) {
      _animDisabled = disabled;
      if (_animDisabled) {
        _waveCtrl.stop();
        _waveCtrl.value = 0.25;
      } else {
        _waveCtrl.repeat();
      }
    } else if (!_animDisabled && !_waveCtrl.isAnimating) {
      _waveCtrl.repeat();
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.progress.clamp(0.0, 1.0);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: _animDisabled ? target : 0, end: target),
        duration:
            _animDisabled ? Duration.zero : const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (context, fill, child) {
          return AnimatedBuilder(
            animation: _waveCtrl,
            builder: (_, _) {
              return CustomPaint(
                painter: _LiquidDropPainter(
                  progress: fill,
                  phase: _waveCtrl.value * 2 * math.pi,
                ),
                child: child,
              );
            },
          );
        },
        child: widget.center != null ? Center(child: widget.center) : null,
      ),
    );
  }
}

class _LiquidDropPainter extends CustomPainter {
  const _LiquidDropPainter({
    required this.progress,
    required this.phase,
  });

  final double progress;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final radius = math.min(size.width, size.height) / 2;
    final center = Offset(size.width / 2, size.height / 2);

    // Outer glass sphere fill
    final bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.3, -0.4),
        radius: 1.0,
        colors: [
          Color(0xFFF0F9FF),
          NutritionPalette.hydrationTint,
        ],
      ).createShader(rect);
    canvas.drawCircle(center, radius, bgPaint);

    // Wave clip
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: radius - 2)),
    );

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped > 0.005) {
      final baseHeight = size.height * (1.0 - clamped);
      final amplitude = math.max(1.8, size.height * 0.045) *
          (clamped > 0.96 || clamped < 0.04 ? 0.45 : 1.0);

      // Back wave
      final backPath = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += 2) {
        final y = baseHeight +
            math.sin((x / size.width) * 2 * math.pi + phase + 1.4) *
                amplitude *
                0.85;
        backPath.lineTo(x, y);
      }
      backPath
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(
        backPath,
        Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.42),
      );

      // Front wave
      final frontPath = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += 2) {
        final y = baseHeight +
            math.sin((x / size.width) * 2 * math.pi + phase) * amplitude;
        frontPath.lineTo(x, y);
      }
      frontPath
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(
        frontPath,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              NutritionPalette.hydration,
              NutritionPalette.hydrationDeep,
            ],
          ).createShader(rect),
      );
    }

    // Specular highlight
    final glossPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.32, size.height * 0.24),
        width: size.width * 0.24,
        height: size.height * 0.12,
      ),
      glossPaint,
    );

    canvas.restore();

    // Rim border
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = NutritionPalette.hydration.withValues(alpha: 0.28),
    );
  }

  @override
  bool shouldRepaint(covariant _LiquidDropPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.phase != phase;
  }
}

// ---------------------------------------------------------------------------
// Chips & Numbers
// ---------------------------------------------------------------------------

class NutritionMacroChip extends StatelessWidget {
  const NutritionMacroChip({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    this.compact = true,
  });

  final String label;
  final String value;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 11,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(compact ? 10 : 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 6 : 7,
            height: compact ? 6 : 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            compact ? '$label $value' : '$label: $value',
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: NutritionPalette.textPrimaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

class NutritionAnimatedInt extends StatelessWidget {
  const NutritionAnimatedInt({
    super.key,
    required this.value,
    required this.style,
    this.suffix = '',
  });

  final int value;
  final TextStyle style;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(
        begin: disableAnim ? value.toDouble() : 0,
        end: value.toDouble(),
      ),
      duration:
          disableAnim ? Duration.zero : const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) {
        return Text('${animated.round()}$suffix', style: style);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Micro-interactions & List Helpers
// ---------------------------------------------------------------------------

class NutritionPressScale extends StatefulWidget {
  const NutritionPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;

  @override
  State<NutritionPressScale> createState() => _NutritionPressScaleState();
}

class _NutritionPressScaleState extends State<NutritionPressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final interactive = widget.onTap != null || widget.onLongPress != null;
    final content = AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration:
          disableAnim ? Duration.zero : const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: widget.child,
    );

    if (!interactive) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: widget.borderRadius != null
          ? ClipRRect(borderRadius: widget.borderRadius!, child: content)
          : content,
    );
  }
}

class NutritionStaggerItem extends StatefulWidget {
  const NutritionStaggerItem({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  State<NutritionStaggerItem> createState() => _NutritionStaggerItemState();
}

class _NutritionStaggerItemState extends State<NutritionStaggerItem>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.08),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  bool _started = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else {
      final delayMs = math.min(widget.index, 8) * 45;
      if (delayMs == 0) {
        _controller.forward();
      } else {
        Future<void>.delayed(Duration(milliseconds: delayMs), () {
          if (mounted) _controller.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Skeletons & Scroll Wrapper
// ---------------------------------------------------------------------------

class NutritionSkeletonBox extends StatefulWidget {
  const NutritionSkeletonBox({
    super.key,
    this.width = double.infinity,
    this.height = 64,
    this.radius = 18,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<NutritionSkeletonBox> createState() => _NutritionSkeletonBoxState();
}

class _NutritionSkeletonBoxState extends State<NutritionSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _animDisabled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled != _animDisabled) {
      _animDisabled = disabled;
      if (_animDisabled) {
        _controller.stop();
        _controller.value = 0.5;
      } else {
        _controller.repeat(reverse: true);
      }
    } else if (!_animDisabled && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        final color = Color.lerp(
          NutritionPalette.cardBorderOf(context),
          NutritionPalette.mintSurfaceOf(context),
          _controller.value,
        );
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

class NutritionSkeletonList extends StatelessWidget {
  const NutritionSkeletonList({
    super.key,
    this.count = 3,
    this.itemHeight = 76,
  });

  final int count;
  final double itemHeight;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          NutritionSkeletonBox(height: itemHeight),
        ],
      ],
    );
  }
}

class NutritionScrollTopWrapper extends StatefulWidget {
  const NutritionScrollTopWrapper({
    super.key,
    required this.builder,
    this.bottomOffset = 16,
  });

  final Widget Function(ScrollController controller) builder;
  final double bottomOffset;

  @override
  State<NutritionScrollTopWrapper> createState() =>
      _NutritionScrollTopWrapperState();
}

class _NutritionScrollTopWrapperState extends State<NutritionScrollTopWrapper> {
  final ScrollController _scroll = ScrollController();
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_handleScroll);
  }

  void _handleScroll() {
    final show = _scroll.hasClients && _scroll.offset > 360;
    if (show != _show && mounted) {
      setState(() => _show = show);
    }
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return Stack(
      children: [
        widget.builder(_scroll),
        Positioned(
          right: 16,
          bottom: widget.bottomOffset,
          child: IgnorePointer(
            ignoring: !_show,
            child: AnimatedScale(
              scale: _show ? 1.0 : 0.0,
              duration: disableAnim
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: FloatingActionButton.small(
                heroTag: null,
                tooltip: 'Lên đầu trang',
                backgroundColor: NutritionPalette.emeraldDeep,
                foregroundColor: Colors.white,
                elevation: 3,
                onPressed: () {
                  if (!_scroll.hasClients) return;
                  if (disableAnim) {
                    _scroll.jumpTo(0);
                  } else {
                    _scroll.animateTo(
                      0,
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutCubic,
                    );
                  }
                },
                child: const Icon(Icons.keyboard_arrow_up_rounded),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
