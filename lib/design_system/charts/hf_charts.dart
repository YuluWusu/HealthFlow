import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/hf_animations.dart';
import '../tokens/hf_colors.dart';
import '../tokens/hf_spacing.dart';
import '../tokens/hf_typography.dart';

/// Một phân đoạn của [HFDonutChart].
class HFDonutSegment {
  const HFDonutSegment({
    required this.value,
    required this.color,
    this.label,
  });

  final double value;
  final Color color;
  final String? label;
}

/// 1. Biểu đồ Donut đa phân đoạn bo tròn (dùng cho Macro, phân bổ nhóm cơ, chỉ số).
class HFDonutChart extends StatelessWidget {
  const HFDonutChart({
    super.key,
    required this.segments,
    this.size = 96,
    this.strokeWidth = 10,
    this.gapAngle = 0.08,
    this.center,
    this.trackColor,
  });

  final List<HFDonutSegment> segments;
  final double size;
  final double strokeWidth;
  final double gapAngle;
  final Widget? center;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final effectiveTrack = trackColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.09)
            : HFColors.primary.withValues(alpha: 0.10));

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: HFMotion.of(context, HFMotion.chart),
      curve: HFMotion.standard,
      builder: (context, anim, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _HFDonutPainter(
              segments: segments,
              progress: anim,
              strokeWidth: strokeWidth,
              gapAngle: gapAngle,
              trackColor: effectiveTrack,
            ),
            child: center != null ? Center(child: center) : null,
          ),
        );
      },
    );
  }
}

class _HFDonutPainter extends CustomPainter {
  const _HFDonutPainter({
    required this.segments,
    required this.progress,
    required this.strokeWidth,
    required this.gapAngle,
    required this.trackColor,
  });

  final List<HFDonutSegment> segments;
  final double progress;
  final double strokeWidth;
  final double gapAngle;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    final active = segments.where((s) => s.value > 0).toList();
    final total = active.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final totalGap = active.length > 1 ? gapAngle * active.length : 0.0;
    final availableSweep = (2 * math.pi - totalGap).clamp(0.1, 2 * math.pi);

    var start = -math.pi / 2;
    for (final seg in active) {
      final sweep = availableSweep * (seg.value / total) * progress;
      if (sweep > 0.01) {
        canvas.drawArc(
          rect,
          start,
          sweep,
          false,
          Paint()
            ..color = seg.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.round,
        );
      }
      start += availableSweep * (seg.value / total) +
          (active.length > 1 ? gapAngle : 0);
    }
  }

  @override
  bool shouldRepaint(covariant _HFDonutPainter old) =>
      old.progress != progress ||
      old.segments != segments ||
      old.trackColor != trackColor;
}

/// 2 & 3. Biểu đồ đường mượt & vùng diện tích (Line + Area Chart).
class HFSplineAreaChart extends StatelessWidget {
  const HFSplineAreaChart({
    super.key,
    required this.values,
    this.labels = const [],
    this.lineColor = HFColors.primary,
    this.fillColors,
    this.height = 92,
    this.showDots = true,
    this.showArea = true,
    this.highlightLast = true,
    this.onDarkSurface = false,
  });

  final List<double> values;
  final List<String> labels;
  final Color lineColor;
  final List<Color>? fillColors;
  final double height;
  final bool showDots;
  final bool showArea;
  final bool highlightLast;
  final bool onDarkSurface;

  @override
  Widget build(BuildContext context) {
    final textColor = onDarkSurface
        ? Colors.white.withValues(alpha: 0.78)
        : HFColors.textSecondaryOf(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: HFMotion.of(context, HFMotion.chart),
            curve: HFMotion.standard,
            builder: (context, anim, _) => CustomPaint(
              painter: _HFSplineAreaPainter(
                values: values,
                progress: anim,
                lineColor: lineColor,
                fillColors: fillColors ??
                    [
                      lineColor.withValues(alpha: onDarkSurface ? 0.34 : 0.24),
                      lineColor.withValues(alpha: 0.0),
                    ],
                showDots: showDots,
                showArea: showArea,
                highlightLast: highlightLast,
              ),
            ),
          ),
        ),
        if (labels.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final l in labels)
                Flexible(
                  child: Text(
                    l,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HFTypography.caption(context, color: textColor)
                        .copyWith(fontSize: 10.5),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _HFSplineAreaPainter extends CustomPainter {
  const _HFSplineAreaPainter({
    required this.values,
    required this.progress,
    required this.lineColor,
    required this.fillColors,
    required this.showDots,
    required this.showArea,
    required this.highlightLast,
  });

  final List<double> values;
  final double progress;
  final Color lineColor;
  final List<Color> fillColors;
  final bool showDots;
  final bool showArea;
  final bool highlightLast;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    const topPad = 10.0;
    const bottomPad = 8.0;
    const hPad = 8.0;
    final usableW = (size.width - hPad * 2).clamp(1.0, double.infinity);
    final usableH = (size.height - topPad - bottomPad).clamp(1.0, double.infinity);

    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV).abs() < 0.001 ? 1.0 : (maxV - minV);

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? size.width / 2
          : hPad + (usableW * i / (values.length - 1));
      final norm = ((values[i] - minV) / range).clamp(0.0, 1.0);
      final targetY = topPad + usableH * (1 - norm);
      final baseY = topPad + usableH;
      final y = baseY - (baseY - targetY) * progress;
      points.add(Offset(x, y));
    }

    if (points.length == 1) {
      canvas.drawCircle(points.first, 5, Paint()..color = lineColor);
      return;
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    if (showArea) {
      final areaPath = Path.from(linePath)
        ..lineTo(points.last.dx, size.height)
        ..lineTo(points.first.dx, size.height)
        ..close();

      canvas.drawPath(
        areaPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: fillColors,
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );
    }

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    if (showDots) {
      for (var i = 0; i < points.length; i++) {
        final isLast = highlightLast && i == points.length - 1;
        if (isLast) {
          canvas.drawCircle(
            points[i],
            7.5,
            Paint()..color = lineColor.withValues(alpha: 0.24),
          );
          canvas.drawCircle(points[i], 4.6, Paint()..color = Colors.white);
          canvas.drawCircle(points[i], 2.8, Paint()..color = lineColor);
        } else {
          canvas.drawCircle(points[i], 2.6, Paint()..color = lineColor);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HFSplineAreaPainter old) =>
      old.progress != progress || old.values != values || old.lineColor != lineColor;
}

/// 4 & 5. Biểu đồ cột có animation & biểu đồ hoạt động 7 ngày [HFWeeklyActivityChart].
class HFBarChart extends StatelessWidget {
  const HFBarChart({
    super.key,
    required this.values,
    required this.labels,
    this.color = HFColors.activity,
    this.selectedIndex,
    this.onSelectBar,
    this.targetValue,
    this.height = 120,
    this.onDarkSurface = false,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;
  final int? selectedIndex;
  final ValueChanged<int>? onSelectBar;
  final double? targetValue;
  final double height;
  final bool onDarkSurface;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final rawMax = values.isEmpty ? 1.0 : values.reduce(math.max);
    final maxVal = math.max(rawMax, targetValue ?? 0).clamp(1.0, double.infinity);
    final labelColor = onDarkSurface
        ? Colors.white.withValues(alpha: 0.8)
        : HFColors.textSecondaryOf(context);
    final trackColor = onDarkSurface
        ? Colors.white.withValues(alpha: 0.14)
        : (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : color.withValues(alpha: 0.12));

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(values.length, (i) {
          final ratio = (values[i] / maxVal).clamp(0.0, 1.0).toDouble();
          final isSelected = selectedIndex == i;
          final label = i < labels.length ? labels[i] : '';

          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSelectBar != null ? () => onSelectBar!(i) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: 14,
                          decoration: BoxDecoration(
                            color: trackColor,
                            borderRadius: HFRadius.full,
                          ),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(begin: 0, end: ratio),
                              duration: HFMotion.of(context, HFMotion.chart),
                              curve: HFMotion.standard,
                              builder: (context, animRatio, _) => FractionallySizedBox(
                                heightFactor: animRatio == 0 ? 0.0 : animRatio.clamp(0.08, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: [
                                        color.withValues(alpha: isSelected ? 1.0 : 0.78),
                                        isSelected ? HFColors.emeraldBright : color,
                                      ],
                                    ),
                                    borderRadius: HFRadius.full,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HFTypography.caption(context, color: labelColor).copyWith(
                        fontSize: 10.5,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Biểu đồ hoạt động theo tuần chuẩn (T2 → CN) tái sử dụng ở Trang chủ & Tập luyện.
class HFWeeklyActivityChart extends StatelessWidget {
  const HFWeeklyActivityChart({
    super.key,
    required this.dailyValues,
    this.labels = const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'],
    this.color = HFColors.activity,
    this.selectedIndex,
    this.onSelectDay,
    this.height = 112,
    this.onDarkSurface = false,
  });

  final List<double> dailyValues;
  final List<String> labels;
  final Color color;
  final int? selectedIndex;
  final ValueChanged<int>? onSelectDay;
  final double height;
  final bool onDarkSurface;

  @override
  Widget build(BuildContext context) {
    final normalized = List<double>.generate(
      7,
      (i) => i < dailyValues.length ? dailyValues[i] : 0.0,
    );
    return HFBarChart(
      values: normalized,
      labels: labels,
      color: color,
      selectedIndex: selectedIndex,
      onSelectBar: onSelectDay,
      height: height,
      onDarkSurface: onDarkSurface,
    );
  }
}
