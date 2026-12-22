import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/hf_animations.dart';
import '../tokens/hf_colors.dart';
import '../tokens/hf_typography.dart';

/// Component vòng tròn chỉ số dùng chung toàn ứng dụng (Calorie, Hydration,
/// Protein, Carb, Fat, BMI, Activity Progress).
///
/// - Hỗ trợ tùy biến kích thước, độ dày nét, màu đơn hoặc dải gradient.
/// - Hỗ trợ trạng thái chưa có dữ liệu ([hasData] = false → hiện `--`).
/// - Hỗ trợ trạng thái vượt mục tiêu ([value] > [target] khi [warnOnOverTarget] = true).
/// - Tự động animate mượt và tôn trọng cài đặt Reduced Motion.
class HFCircularMetric extends StatelessWidget {
  const HFCircularMetric({
    super.key,
    required this.value,
    required this.target,
    required this.label,
    required this.color,
    this.gradientColors,
    this.unit = '',
    this.valueText,
    this.subtitle,
    this.icon,
    this.size = 104,
    this.strokeWidth = 9,
    this.hasData = true,
    this.showPercent = false,
    this.warnOnOverTarget = false,
    this.overTargetColor = HFColors.danger,
    this.onTap,
  });

  final double value;
  final double target;
  final String label;
  final Color color;
  final List<Color>? gradientColors;
  final String unit;
  final String? valueText;
  final String? subtitle;
  final IconData? icon;
  final double size;
  final double strokeWidth;
  final bool hasData;
  final bool showPercent;
  final bool warnOnOverTarget;
  final Color overTargetColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final rawRatio = (hasData && target > 0) ? (value / target) : 0.0;
    final isOver = hasData && target > 0 && rawRatio > 1.0;
    final progress = rawRatio.clamp(0.0, 1.0).toDouble();
    final effectiveColor = (isOver && warnOnOverTarget) ? overTargetColor : color;
    final effectiveGradient = (isOver && warnOnOverTarget)
        ? [HFColors.warning, overTargetColor]
        : (gradientColors ?? [effectiveColor.withValues(alpha: 0.72), effectiveColor]);

    final displayValue = !hasData
        ? '--'
        : (valueText ??
            (showPercent
                ? '${(rawRatio * 100).round()}%'
                : (value == value.roundToDouble()
                    ? '${value.round()}'
                    : value.toStringAsFixed(1))));

    final ring = SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: progress),
        duration: HFMotion.of(context, HFMotion.chart),
        curve: HFMotion.standard,
        builder: (context, animatedProgress, _) {
          return CustomPaint(
            painter: _HFCircularRingPainter(
              progress: animatedProgress,
              strokeWidth: strokeWidth,
              gradientColors: effectiveGradient,
              trackColor: isDark
                  ? Colors.white.withValues(alpha: 0.09)
                  : effectiveColor.withValues(alpha: 0.13),
              isOverTarget: isOver && warnOnOverTarget,
            ),
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(strokeWidth + 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: (size * 0.18).clamp(14, 24), color: effectiveColor),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        displayValue,
                        style: HFTypography.numericLarge(context).copyWith(
                          fontSize: (size * 0.22).clamp(14, 28),
                          color: hasData
                              ? HFColors.textPrimaryOf(context)
                              : HFColors.textSecondaryOf(context),
                        ),
                      ),
                      if (unit.isNotEmpty && hasData)
                        Text(
                          unit,
                          style: HFTypography.caption(context).copyWith(
                            fontSize: (size * 0.105).clamp(9.5, 12),
                          ),
                        ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: HFTypography.caption(context).copyWith(
                            fontSize: (size * 0.10).clamp(9, 11.5),
                            color: isOver && warnOnOverTarget
                                ? overTargetColor
                                : HFColors.textSecondaryOf(context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ring,
        if (label.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: HFTypography.caption(context).copyWith(
              fontWeight: FontWeight.w700,
              color: HFColors.textPrimaryOf(context),
            ),
          ),
        ],
      ],
    );

    if (onTap == null) return content;
    return HFPressScale(onTap: onTap, child: content);
  }
}

class _HFCircularRingPainter extends CustomPainter {
  const _HFCircularRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.gradientColors,
    required this.trackColor,
    required this.isOverTarget,
  });

  final double progress;
  final double strokeWidth;
  final List<Color> gradientColors;
  final Color trackColor;
  final bool isOverTarget;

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

    if (progress <= 0.002) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    const startAngle = -math.pi / 2;
    final sweepAngle = (2 * math.pi * progress).clamp(0.05, 2 * math.pi);

    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + 2 * math.pi,
        colors: [gradientColors.first, gradientColors.last, gradientColors.first],
        stops: const [0.0, 0.72, 1.0],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint);

    // Điểm sáng đầu cung (indicator dot)
    final endAngle = startAngle + sweepAngle;
    final tip = Offset(
      center.dx + radius * math.cos(endAngle),
      center.dy + radius * math.sin(endAngle),
    );
    canvas.drawCircle(
      tip,
      strokeWidth * (isOverTarget ? 0.42 : 0.34),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _HFCircularRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.isOverTarget != isOverTarget;
}
