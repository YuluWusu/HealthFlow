// ignore_for_file: prefer_conditional_assignment

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../data/auth_scope.dart';
import '../data/nutrition_repository.dart';
import '../features/meal_planner/screens/meal_plan_result_screen.dart';
import '../features/meal_planner/screens/meal_planner_wizard_screen.dart';
import '../models/nutrition.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../utils/meal_suggester.dart';
import 'add_food_screen.dart';
import 'barcode_scanner_screen.dart';
import 'create_food_sheet.dart';
import 'food_groups_screen.dart';
import 'nutrition_goal_sheet.dart';
import 'recipe_builder_screen.dart';
import 'report_export_sheet.dart';

// Hệ màu đồng bộ Home v2.4.0 Premium Emerald Glassmorphism (tự chứa để không
// phụ thuộc gói lib/widgets/nutrition/* đang phát triển song song).
const Color _kBgMint = Color(0xFFF1F7F4);
const Color _kMintTint = Color(0xFFEAF7F1);
const Color _kCardBorder = Color(0xFFE2EFE9);
const Color _kEmerald = Color(0xFF10B981);
const Color _kEmeraldDeep = Color(0xFF047857);
const Color _kTeal = Color(0xFF0D9488);
const Color _kTealTint = Color(0xFFE6F6F4);

const Color _kProtein = Color(0xFF10B981);
const Color _kProteinEnd = Color(0xFF059669);
const Color _kProteinTint = Color(0xFFE6F7EF);
const Color _kCarb = Color(0xFF0EA5E9);
const Color _kCarbEnd = Color(0xFF0284C7);
const Color _kCarbTint = Color(0xFFE6F4FE);
const Color _kFat = Color(0xFFF59E0B);
const Color _kFatEnd = Color(0xFFD97706);
const Color _kFatTint = Color(0xFFFEF3E2);

const Color _kWarn = Color(0xFFF59E0B);
const Color _kWarnTint = Color(0xFFFEF3E2);
const Color _kWarnDeep = Color(0xFFB45309);
const Color _kOver = Color(0xFFEF4444);
const Color _kOverTint = Color(0xFFFEECEC);
const Color _kOverDeep = Color(0xFFB91C1C);
const Color _kPurple = Color(0xFF8E6CEF);
const Color _kPurpleTint = Color(0xFFF0EAFE);
const Color _kGold = Color(0xFFF59E0B);
const Color _kGoldTint = Color(0xFFFFF7E0);

const Color _kTextPrimary = Color(0xFF0F241D);
const Color _kTextSecondary = Color(0xFF5F736B);

const List<BoxShadow> _shadow = [
  BoxShadow(
    color: Color(0x100D9488),
    blurRadius: 20,
    offset: Offset(0, 8),
  ),
  BoxShadow(
    color: Color(0x0A0F241D),
    blurRadius: 6,
    offset: Offset(0, 2),
  ),
];

/// Khung thẻ trắng bo 22px với viền mảnh #E2EFE9 và bóng mềm ánh teal.
class NutritionCard extends StatelessWidget {
  const NutritionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.bottom = 14,
    this.color,
    this.borderColor,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double bottom;
  final Color? color;
  final Color? borderColor;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: gradient == null ? (color ?? Colors.white) : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: borderColor ?? _kCardBorder,
            width: 1,
          ),
          boxShadow: _shadow,
        ),
        child: child,
      ),
    );
  }
}

String _n(double v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
}

String _thousands(num v) {
  final s = v.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// Buổi nên gợi ý lúc này: xem hôm nay thì theo giờ, ngày khác thì buổi đầu
/// tiên còn trống.
MealSlot suggestedSlot(NutritionRepository nutrition) {
  if (nutrition.isToday) {
    final h = DateTime.now().hour;
    if (h < 10) return MealSlot.breakfast;
    if (h < 14) return MealSlot.lunch;
    if (h < 17) return MealSlot.snack;
    return MealSlot.dinner;
  }
  for (final slot in MealSlot.values) {
    if (!nutrition.todayEntries.any((e) => e.slot == slot)) return slot;
  }
  return MealSlot.breakfast;
}

void _toast(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        persist: false,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _kTextPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text(
          text,
          style: const TextStyle(color: Colors.white, fontSize: 13.5),
        ),
        action: action,
      ),
    );
}

/// Biểu tượng nhỏ bo tròn ở đầu thẻ.
class _CardIconBadge extends StatelessWidget {
  const _CardIconBadge({
    required this.icon,
    required this.color,
    required this.backgroundColor,
    this.size = 32,
  });

  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(icon, size: size * 0.56, color: color),
    );
  }
}

// ---------------------------------------------------------------------------
// 1 + 10. Mục tiêu macro và chế độ ăn (3 vòng tròn Donut)
// ---------------------------------------------------------------------------

class MacroGoalsCard extends StatelessWidget {
  const MacroGoalsCard({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context).currentUser;
    final healthGoal = user?.healthGoal ?? 'Giữ dáng';
    final mode = nutrition.effectiveDietMode(healthGoal);
    final targets = nutrition.macroTargets(healthGoal);
    final s = nutrition.summary;
    final custom = nutrition.macroConfig != null;

    return NutritionCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _CardIconBadge(
                icon: Icons.pie_chart_rounded,
                color: _kEmerald,
                backgroundColor: _kMintTint,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Mục tiêu macro',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                fit: FlexFit.loose,
                child: Material(
                  color: _kMintTint,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => showNutritionGoalSheet(context, nutrition),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _kEmerald.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              custom ? '${mode.label} · tự đặt' : mode.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.tune_rounded,
                            size: 13.5,
                            color: AppTheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _MacroRingColumn(
                  label: 'Protein',
                  value: s.protein,
                  target: targets.proteinG.toDouble(),
                  color: _kProtein,
                  endColor: _kProteinEnd,
                  trackTint: _kProteinTint,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroRingColumn(
                  label: 'Carb',
                  value: s.carbs,
                  target: targets.carbsG.toDouble(),
                  color: _kCarb,
                  endColor: _kCarbEnd,
                  trackTint: _kCarbTint,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroRingColumn(
                  label: 'Fat',
                  value: s.fat,
                  target: targets.fatG.toDouble(),
                  color: _kFat,
                  endColor: _kFatEnd,
                  trackTint: _kFatTint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MacroRingColumn extends StatelessWidget {
  const _MacroRingColumn({
    required this.label,
    required this.value,
    required this.target,
    required this.color,
    required this.endColor,
    required this.trackTint,
  });

  final String label;
  final double value;
  final double target;
  final Color color;
  final Color endColor;
  final Color trackTint;

  @override
  Widget build(BuildContext context) {
    final ratio = target <= 0 ? 0.0 : value / target;
    final pct = (ratio * 100).round();
    final isOver115 = ratio > 1.15;
    final clamped = ratio.clamp(0.0, 1.0).toDouble();
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final activeStart = isOver115 ? _kWarn : color;
    final activeEnd = isOver115 ? _kFatEnd : endColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: _kBgMint.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isOver115 ? _kWarn.withValues(alpha: 0.45) : _kCardBorder,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: clamped),
                  duration: disableAnim
                      ? Duration.zero
                      : const Duration(milliseconds: 650),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedProgress, _) {
                    return CustomPaint(
                      painter: _MacroRingPainter(
                        progress: animatedProgress,
                        trackColor: trackTint,
                        startColor: activeStart,
                        endColor: activeEnd,
                        strokeWidth: 7.5,
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$pct%',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: isOver115 ? _kWarnDeep : _kTextPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (isOver115)
                Positioned(
                  top: -3,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: _kWarn,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.priority_high_rounded,
                      size: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${_n(value)}/${_thousands(target)}g',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _kTextSecondary,
              ),
            ),
          ),
          if (isOver115) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: _kWarnTint,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kWarn.withValues(alpha: 0.35)),
              ),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Vượt mức',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: _kWarnDeep,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroRingPainter extends CustomPainter {
  const _MacroRingPainter({
    required this.progress,
    required this.trackColor,
    required this.startColor,
    required this.endColor,
    this.strokeWidth = 7.5,
  });

  final double progress;
  final Color trackColor;
  final Color startColor;
  final Color endColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped <= 0.001) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = clamped * math.pi * 2;
    final activePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 1.5 * math.pi,
        colors: [startColor, endColor],
        transform: const GradientRotation(0),
      ).createShader(rect);

    canvas.drawArc(rect, -math.pi / 2, sweep, false, activePaint);
  }

  @override
  bool shouldRepaint(covariant _MacroRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

// ---------------------------------------------------------------------------
// 2. Chất xơ, đường, natri + cảnh báo thân thiện
// ---------------------------------------------------------------------------

class NutrientBalanceCard extends StatelessWidget {
  const NutrientBalanceCard({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) {
    final s = nutrition.summary;
    if (nutrition.todayEntries.isEmpty) return const SizedBox.shrink();

    final user = AuthScope.of(context).currentUser;
    final limits = nutrition.nutrientLimits(user?.healthGoal ?? 'Giữ dáng');

    final sodiumRatio =
        limits.sodiumMaxMg <= 0 ? 0.0 : s.sodium / limits.sodiumMaxMg;
    final sugarRatio = limits.sugarMaxG <= 0 ? 0.0 : s.sugar / limits.sugarMaxG;

    final sodiumOver = sodiumRatio > 1.0;
    final sugarOver = sugarRatio > 1.0;

    Color semanticColor(double ratio, Color base) {
      if (ratio > 1.0) return _kOver;
      if (ratio >= 0.78) return _kWarn;
      return base;
    }

    Color semanticTint(double ratio, Color baseTint) {
      if (ratio > 1.0) return _kOverTint;
      if (ratio >= 0.78) return _kWarnTint;
      return baseTint;
    }

    String semanticLabel(double ratio) {
      if (ratio > 1.0) return 'Vượt';
      if (ratio >= 0.78) return 'Cận mức';
      return 'Ổn';
    }

    final fiberRatio = limits.fiberMinG <= 0 ? 0.0 : s.fiber / limits.fiberMinG;
    final fiberStatus = fiberRatio >= 1.0
        ? 'Đủ'
        : (fiberRatio >= 0.6 ? 'Khá' : 'Nên thêm');

    return NutritionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              _CardIconBadge(
                icon: Icons.balance_rounded,
                color: _kTeal,
                backgroundColor: _kTealTint,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Chất xơ · Đường · Natri',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _NutrientBarRow(
            icon: Icons.eco_rounded,
            label: 'Chất xơ',
            value: s.fiber,
            target: limits.fiberMinG,
            unit: 'g',
            color: _kEmerald,
            tint: _kMintTint,
            statusText: fiberStatus,
            statusColor: fiberRatio >= 0.6 ? _kEmeraldDeep : _kTextSecondary,
            statusTint: fiberRatio >= 0.6 ? _kMintTint : _kBgMint,
          ),
          const SizedBox(height: 12),
          _NutrientBarRow(
            icon: Icons.icecream_rounded,
            label: 'Đường',
            value: s.sugar,
            target: limits.sugarMaxG,
            unit: 'g',
            isLimit: true,
            color: semanticColor(sugarRatio, _kEmerald),
            tint: semanticTint(sugarRatio, _kMintTint),
            statusText: semanticLabel(sugarRatio),
            statusColor: sugarOver
                ? _kOverDeep
                : (sugarRatio >= 0.78 ? _kWarnDeep : _kEmeraldDeep),
            statusTint: semanticTint(sugarRatio, _kMintTint),
          ),
          const SizedBox(height: 12),
          _NutrientBarRow(
            icon: Icons.grain_rounded,
            label: 'Natri',
            value: s.sodium,
            target: limits.sodiumMaxMg,
            unit: 'mg',
            isLimit: true,
            color: semanticColor(sodiumRatio, _kTeal),
            tint: semanticTint(sodiumRatio, _kTealTint),
            statusText: semanticLabel(sodiumRatio),
            statusColor: sodiumOver
                ? _kOverDeep
                : (sodiumRatio >= 0.78 ? _kWarnDeep : _kTeal),
            statusTint: semanticTint(sodiumRatio, _kTealTint),
          ),
          if (sodiumOver) ...[
            const SizedBox(height: 12),
            _FriendlyNoticeBanner(
              icon: Icons.water_drop_rounded,
              iconColor: _kWarnDeep,
              backgroundColor: _kWarnTint,
              borderColor: _kWarn.withValues(alpha: 0.35),
              message:
                  'Hôm nay hơi mặn một chút (${_thousands(s.sodium)} / ${_thousands(limits.sodiumMaxMg)} mg natri). Bạn nhớ uống thêm nước để cơ thể cân bằng nhé!',
            ),
          ],
          if (sugarOver) ...[
            const SizedBox(height: 8),
            _FriendlyNoticeBanner(
              icon: Icons.spa_rounded,
              iconColor: _kWarnDeep,
              backgroundColor: _kWarnTint,
              borderColor: _kWarn.withValues(alpha: 0.35),
              message:
                  'Lượng đường đã chạm ${_n(s.sugar)} g (khuyến nghị ${_n(limits.sugarMaxG)} g). Bữa sau thử ưu tiên món ít ngọt nhé!',
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'Đường và natri của món Việt là số ước tính từ thành phần.',
            style: TextStyle(fontSize: 10.5, color: _kTextSecondary),
          ),
        ],
      ),
    );
  }
}

class _NutrientBarRow extends StatelessWidget {
  const _NutrientBarRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.target,
    required this.unit,
    required this.color,
    required this.tint,
    required this.statusText,
    required this.statusColor,
    required this.statusTint,
    this.isLimit = false,
  });

  final IconData icon;
  final String label;
  final double value;
  final double target;
  final String unit;
  final Color color;
  final Color tint;
  final String statusText;
  final Color statusColor;
  final Color statusTint;
  final bool isLimit;

  @override
  Widget build(BuildContext context) {
    final ratio = target <= 0 ? 0.0 : value / target;
    final clamped = ratio.clamp(0.0, 1.0).toDouble();
    final over = isLimit && ratio > 1.0;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final valueText =
        '${unit == 'g' ? _n(value) : _thousands(value)} / ${isLimit ? '≤ ' : ''}${_thousands(target)} $unit';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 14, color: color),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _kTextPrimary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: statusTint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                statusText,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    valueText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: over ? _kOverDeep : _kTextSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: clamped),
            duration:
                disableAnim ? Duration.zero : const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 8,
              backgroundColor: color.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
      ],
    );
  }
}

class _FriendlyNoticeBanner extends StatelessWidget {
  const _FriendlyNoticeBanner({
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.message,
  });

  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  final Color borderColor;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: _kTextPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 5. Gợi ý bữa theo calo còn lại + Smart Meal Planner 7 ngày
// ---------------------------------------------------------------------------

/// Trả về màn hình Smart Meal Planner phù hợp (Kết quả nếu đã có hồ sơ, ngược lại Wizard).
Widget _resolveMealPlannerTarget(
  BuildContext context,
  NutritionRepository nutrition,
) {
  final userId = AuthScope.of(context, listen: false).currentUser?.id;
  final saved = nutrition.loadMealPlannerProfile(userId: userId);
  if (saved != null) {
    return MealPlanResultScreen(initialProfile: saved);
  }
  return const MealPlannerWizardScreen();
}

void _openMealPlanner(BuildContext context, NutritionRepository nutrition) {
  AudioService().playTap();
  final target = _resolveMealPlannerTarget(context, nutrition);
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => target),
  );
}

class MealSuggestionCard extends StatelessWidget {
  const MealSuggestionCard({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  Future<void> _add(
    BuildContext context,
    MealSuggestion suggestion,
    MealSlot slot,
  ) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.of(context);
    await nutrition.addFoods(
      userId: user.id,
      items: suggestion.items,
      slot: slot,
      calorieGoal: nutrition.summary.calorieGoal,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _kTextPrimary,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(
            'Đã thêm ${suggestion.title} vào ${slot.label.toLowerCase()}.',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context).currentUser;
    final healthGoal = user?.healthGoal ?? 'Giữ dáng';
    final s = nutrition.summary;
    final remaining = s.remainingCalories;

    const accentGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Colors.white, _kMintTint],
    );
    final accentBorder = _kEmerald.withValues(alpha: 0.24);

    if (remaining <= 0 && nutrition.todayEntries.isNotEmpty) {
      return NutritionCard(
        gradient: accentGradient,
        borderColor: accentBorder,
        child: Row(
          children: [
            const _CardIconBadge(
              icon: Icons.check_circle_rounded,
              color: _kEmerald,
              backgroundColor: _kProteinTint,
              size: 38,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                nutrition.isToday
                    ? 'Bạn đã đủ calo hôm nay. Nghỉ ngơi nhé!'
                    : 'Ngày này đã đủ calo.',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: _kTextPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _PlannerPillButton(
              label: 'Thực đơn',
              onTap: () => _openMealPlanner(context, nutrition),
            ),
          ],
        ),
      );
    }

    final suggestions = nutrition.mealSuggestions(healthGoal);
    if (suggestions.isEmpty) return const SizedBox.shrink();

    final slot = suggestedSlot(nutrition);
    final proteinGap = nutrition.macroTargets(healthGoal).proteinG - s.protein;

    return NutritionCard(
      gradient: accentGradient,
      borderColor: accentBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _CardIconBadge(
                icon: Icons.auto_awesome_rounded,
                color: Colors.white,
                backgroundColor: _kEmerald,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Gợi ý cho ${slot.label.toLowerCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _PlannerPillButton(
                label: 'Lập 7 ngày',
                onTap: () => _openMealPlanner(context, nutrition),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _InfoBadge(
                label: 'Còn ${_thousands(remaining)} kcal',
                color: _kEmeraldDeep,
                backgroundColor: Colors.white,
                borderColor: _kEmerald.withValues(alpha: 0.25),
              ),
              if (proteinGap >= 10)
                _InfoBadge(
                  label: 'Thiếu ${proteinGap.round()} g đạm',
                  color: _kWarnDeep,
                  backgroundColor: _kWarnTint,
                  borderColor: _kWarn.withValues(alpha: 0.35),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < suggestions.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _SuggestionTile(
              suggestion: suggestions[i],
              onAdd: () => _add(context, suggestions[i], slot),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlannerPillButton extends StatelessWidget {
  const _PlannerPillButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.primary,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calendar_view_week_rounded,
                size: 13.5,
                color: Colors.white,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.label,
    required this.color,
    required this.backgroundColor,
    required this.borderColor,
  });

  final String label;
  final Color color;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.suggestion,
    required this.onAdd,
  });

  final MealSuggestion suggestion;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kCardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _kMintTint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.restaurant_rounded,
              size: 17,
              color: _kEmerald,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  suggestion.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  suggestion.reason,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: _kTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: _kMintTint,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onAdd,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Text(
                  '+ Thêm',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Thêm nhanh: Yêu thích / Gần đây / Hay ăn + Quét mã vạch + Tạo món
// ---------------------------------------------------------------------------

class QuickAddCard extends StatefulWidget {
  const QuickAddCard({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  State<QuickAddCard> createState() => _QuickAddCardState();
}

class _QuickAddCardState extends State<QuickAddCard> {
  // 0 = Yêu thích, 1 = Gần đây, 2 = Hay ăn. null: tự chọn tab đầu có dữ liệu.
  int? _tab;

  /// Mặc định chỉ hiện vài món; bấm "Xem thêm" để mở hết.
  static const int _previewCount = 4;
  bool _expanded = false;

  List<FoodItem> _foods(int tab) {
    final n = widget.nutrition;
    switch (tab) {
      case 0:
        return n.favoriteFoods;
      case 1:
        return n.recentFoods;
      default:
        return n.frequentFoods;
    }
  }

  Future<void> _add(FoodItem food) async {
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final n = widget.nutrition;
    final slot = suggestedSlot(n);
    final goal = n.summary.calorieGoal;
    HapticFeedback.selectionClick();
    final entry = await n.addFood(
      userId: user.id,
      food: food,
      slot: slot,
      calorieGoal: goal,
    );
    if (!mounted) return;
    _toast(
      context,
      'Đã thêm ${food.name} vào ${slot.label.toLowerCase()}.',
      action: SnackBarAction(
        label: 'Hoàn tác',
        textColor: const Color(0xFF6EE7B7),
        onPressed: () => n.removeEntry(
          userId: user.id,
          entryId: entry.id,
          calorieGoal: goal,
        ),
      ),
    );
  }

  Future<void> _openCreateFood() async {
    AudioService().playTap();
    final result = await showCreateFoodSheet(context, widget.nutrition);
    if (result != null && mounted) {
      _toast(context, 'Đã lưu "${result.food.name}".');
    }
  }

  void _openBarcode() {
    AudioService().playTap();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BarcodeScannerScreen(nutrition: widget.nutrition),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.nutrition;
    var tab = _tab;
    if (tab == null) {
      tab = n.favoriteFoods.isNotEmpty
          ? 0
          : (n.recentFoods.isNotEmpty ? 1 : 2);
    }
    final foods = _foods(tab);
    const labels = ['Yêu thích', 'Gần đây', 'Hay ăn'];

    return NutritionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _CardIconBadge(
                icon: Icons.bolt_rounded,
                color: _kEmerald,
                backgroundColor: _kMintTint,
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'Thêm nhanh',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Quét mã vạch',
                child: Material(
                  color: _kTealTint,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _openBarcode,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _kTeal.withValues(alpha: 0.22),
                        ),
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 18,
                        color: _kTeal,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Material(
                color: _kMintTint,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _openCreateFood,
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _kEmerald.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: 16,
                          color: AppTheme.primary,
                        ),
                        SizedBox(width: 2),
                        Text(
                          'Tạo món',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _kBgMint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kCardBorder),
            ),
            child: Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _tab = i;
                        _expanded = false;
                      }),
                      child: AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: tab == i ? _kEmerald : Colors.transparent,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: tab == i
                              ? const [
                                  BoxShadow(
                                    color: Color(0x2810B981),
                                    blurRadius: 8,
                                    offset: Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: tab == i
                                    ? Colors.white
                                    : _kTextSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (foods.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _kBgMint.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _kCardBorder),
              ),
              child: Text(
                tab == 0
                    ? 'Chưa có món yêu thích. Mở một món và bấm ♥ để lưu.'
                    : 'Chưa có dữ liệu. Thêm bữa ăn hoặc quét mã vạch ở trên.',
                style: const TextStyle(
                  fontSize: 12,
                  color: _kTextSecondary,
                ),
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final food
                    in _expanded ? foods : foods.take(_previewCount))
                  _QuickChip(
                    food: food,
                    favorite: n.isFavorite(food.id),
                    onAdd: () => _add(food),
                    onToggleFavorite: () => n.toggleFavorite(food),
                  ),
              ],
            ),
            if (foods.length > _previewCount)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    icon: Icon(
                      _expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 19,
                    ),
                    label: Text(
                      _expanded
                          ? 'Thu gọn'
                          : 'Xem thêm ${foods.length - _previewCount} món',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.food,
    required this.favorite,
    required this.onAdd,
    required this.onToggleFavorite,
  });

  final FoodItem food;
  final bool favorite;
  final VoidCallback onAdd;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: favorite ? _kMintTint : _kBgMint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: favorite ? _kEmerald.withValues(alpha: 0.3) : _kCardBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius:
                const BorderRadius.horizontal(left: Radius.circular(18)),
            onTap: onAdd,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 205),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: _kEmerald.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        size: 13.5,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        food.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _kTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${food.calories} kcal',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _kEmeraldDeep,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          InkResponse(
            onTap: onToggleFavorite,
            radius: 17,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 6, 9, 6),
              child: Icon(
                favorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 16.5,
                color: favorite ? _kOver : _kTextSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 6. Chuỗi ngày, huy hiệu và chúc mừng khi đạt mục tiêu
// ---------------------------------------------------------------------------

class StreakCard extends StatelessWidget {
  const StreakCard({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) {
    final a = nutrition.achievements;
    if (a.badges.isEmpty) return const SizedBox.shrink();

    final hasStreak = a.currentStreak > 0;
    final streakText = hasStreak
        ? '${a.currentStreak} ngày liên tiếp'
        : 'Ghi một bữa hôm nay để bắt đầu chuỗi';

    return NutritionCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: hasStreak
            ? const [Colors.white, Color(0xFFFFFBF0)]
            : const [Colors.white, _kMintTint],
      ),
      borderColor: hasStreak ? _kGold.withValues(alpha: 0.28) : _kCardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: hasStreak
                        ? const [Color(0xFFFFF3C7), Color(0xFFFDE68A)]
                        : const [_kMintTint, Color(0xFFD1FAE5)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: hasStreak
                        ? _kGold.withValues(alpha: 0.35)
                        : _kEmerald.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  hasStreak ? '🔥' : '🌱',
                  style: const TextStyle(fontSize: 24),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      streakText,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _kTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Kỷ lục ${a.bestStreak} ngày · đạt mục tiêu ${a.goalDays} ngày',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: _kTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasStreak)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _kGoldTint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _kGold.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    '${a.badges.where((b) => b.unlocked).length}/${a.badges.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _kWarnDeep,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final b in a.badges)
                GestureDetector(
                  onTap: () => _toast(
                    context,
                    b.unlocked
                        ? '${b.title}: ${b.description} ✓'
                        : '${b.title}: ${b.description} (${(b.progress * 100).round()}%)',
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Opacity(
                        opacity: b.unlocked ? 1 : 0.48,
                        child: Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: b.unlocked
                                ? const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [_kGoldTint, Color(0xFFFDE68A)],
                                  )
                                : null,
                            color: b.unlocked ? null : _kBgMint,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: b.unlocked
                                  ? _kGold.withValues(alpha: 0.55)
                                  : _kCardBorder,
                              width: b.unlocked ? 1.5 : 1,
                            ),
                          ),
                          child: Text(
                            b.emoji,
                            style: const TextStyle(fontSize: 22),
                          ),
                        ),
                      ),
                      if (b.unlocked)
                        Positioned(
                          right: -1,
                          bottom: -1,
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: _kEmerald,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 10,
                              color: Colors.white,
                            ),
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

/// Không vẽ gì, chỉ lắng nghe: khi hôm nay vừa đạt mục tiêu calo thì phát âm
/// thanh thành công và hiện lời chúc mừng đúng một lần.
class GoalCelebrationListener extends StatefulWidget {
  const GoalCelebrationListener({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  State<GoalCelebrationListener> createState() =>
      _GoalCelebrationListenerState();
}

class _GoalCelebrationListenerState extends State<GoalCelebrationListener> {
  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.nutrition.takePendingCelebration()) {
        AudioService().playSuccess();
        HapticFeedback.mediumImpact();
        _toast(context, '🎉 Tuyệt vời! Bạn đã đạt mục tiêu calo hôm nay.');
      }
    });
    return const SizedBox.shrink();
  }
}

// ---------------------------------------------------------------------------
// Ngăn kéo chức năng dinh dưỡng
// ---------------------------------------------------------------------------

class NutritionDrawer extends StatelessWidget {
  const NutritionDrawer({super.key, required this.nutrition});

  final NutritionRepository nutrition;

  @override
  Widget build(BuildContext context) {
    void go(Widget page) {
      Navigator.of(context).pop();
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    }

    final summary = nutrition.summary;
    final user = AuthScope.of(context).currentUser;

    Widget section(String title, List<Widget> items) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 6),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: _kTextSecondary,
                ),
              ),
            ),
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: _kCardBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    items[i],
                    if (i < items.length - 1)
                      const Divider(
                        height: 1,
                        indent: 58,
                        endIndent: 14,
                        color: _kCardBorder,
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget item({
      required IconData icon,
      required Color iconColor,
      required Color iconBg,
      required String label,
      String? subtitle,
      required VoidCallback onTap,
    }) {
      return ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 19, color: iconColor),
        ),
        title: Text(
          label,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: _kTextPrimary,
          ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: const TextStyle(fontSize: 11.5, color: _kTextSecondary),
              ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          size: 19,
          color: _kTextSecondary,
        ),
        onTap: onTap,
      );
    }

    return Drawer(
      backgroundColor: _kBgMint,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_kEmeraldDeep, AppTheme.primary, _kTeal],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -28,
                  top: -28,
                  child: Container(
                    width: 116,
                    height: 116,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Positioned(
                  left: -18,
                  bottom: -36,
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                              child: const Icon(
                                Icons.spa_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Chức năng dinh dưỡng',
                                    style: TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Ghi món · Mục tiêu · Công cụ',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFFD9F7EA),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.local_fire_department_rounded,
                                size: 17,
                                color: Color(0xFFFDE68A),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${_thousands(summary.calories)} / ${_thousands(summary.calorieGoal)} kcal',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              if (user != null)
                                Text(
                                  nutrition
                                      .effectiveDietMode(user.healthGoal)
                                      .label,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFD9F7EA),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                section('GHI MÓN', [
                  item(
                    icon: Icons.auto_awesome_rounded,
                    iconColor: _kEmerald,
                    iconBg: _kMintTint,
                    label: 'Lập thực đơn thông minh',
                    subtitle: 'Kế hoạch 7 ngày theo mục tiêu',
                    onTap: () => go(_resolveMealPlannerTarget(context, nutrition)),
                  ),
                  item(
                    icon: Icons.restaurant_menu_rounded,
                    iconColor: _kCarb,
                    iconBg: _kCarbTint,
                    label: 'Thêm món ăn vào bữa',
                    onTap: () => go(const AddFoodScreen()),
                  ),
                  item(
                    icon: Icons.soup_kitchen_rounded,
                    iconColor: _kFat,
                    iconBg: _kFatTint,
                    label: 'Thêm món tự nấu',
                    onTap: () => go(RecipeBuilderScreen(nutrition: nutrition)),
                  ),
                  item(
                    icon: Icons.add_circle_outline_rounded,
                    iconColor: _kEmeraldDeep,
                    iconBg: _kProteinTint,
                    label: 'Tạo món mới',
                    onTap: () async {
                      final nav = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);
                      nav.pop();
                      final r =
                          await showCreateFoodSheet(nav.context, nutrition);
                      if (r != null) {
                        messenger.showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: _kTextPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            content: Text('Đã lưu "${r.food.name}"'),
                          ),
                        );
                      }
                    },
                  ),
                  item(
                    icon: Icons.folder_copy_rounded,
                    iconColor: _kPurple,
                    iconBg: _kPurpleTint,
                    label: 'Danh mục món',
                    onTap: () => go(FoodGroupsScreen(nutrition: nutrition)),
                  ),
                ]),
                section('MỤC TIÊU', [
                  item(
                    icon: Icons.flag_rounded,
                    iconColor: _kEmerald,
                    iconBg: _kMintTint,
                    label: 'Mục tiêu & chế độ ăn',
                    onTap: () {
                      Navigator.of(context).pop();
                      showNutritionGoalSheet(context, nutrition);
                    },
                  ),
                ]),
                section('CÔNG CỤ', [
                  item(
                    icon: Icons.qr_code_scanner_rounded,
                    iconColor: _kTeal,
                    iconBg: _kTealTint,
                    label: 'Quét mã vạch',
                    onTap: () => go(BarcodeScannerScreen(nutrition: nutrition)),
                  ),
                  item(
                    icon: Icons.ios_share_rounded,
                    iconColor: _kCarb,
                    iconBg: _kCarbTint,
                    label: 'Xuất báo cáo PDF / CSV',
                    onTap: () {
                      Navigator.of(context).pop();
                      showReportExportSheet(context, nutrition);
                    },
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
