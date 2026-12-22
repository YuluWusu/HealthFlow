import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../../models/health_metric.dart';
import '../../utils/health_assessor.dart';

/// Biểu đồ xu hướng chỉ số tương tác (hỗ trợ chạm/kéo xem tooltip chi tiết,
/// vùng bình thường tham khảo, vạch ngưỡng huyết áp, và animation nhẹ).
class InteractiveMetricChart extends StatefulWidget {
  const InteractiveMetricChart({
    super.key,
    required this.series,
    required this.type,
    required this.primaryColor,
    required this.fractionDigits,
    this.userHeightCm,
    this.height = 196,
  });

  final List<HealthMetric> series;
  final HealthMetricType type;
  final Color primaryColor;
  final int fractionDigits;
  final double? userHeightCm;
  final double height;

  @override
  State<InteractiveMetricChart> createState() => _InteractiveMetricChartState();
}

class _InteractiveMetricChartState extends State<InteractiveMetricChart> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant InteractiveMetricChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.series.length != widget.series.length ||
        oldWidget.type != widget.type) {
      _selectedIndex = null;
    }
  }

  void _pickAtX(double localX, double width) {
    final s = widget.series;
    if (s.isEmpty) return;
    if (s.length == 1) {
      setState(() => _selectedIndex = 0);
      return;
    }
    const left = _InteractiveChartPainter.leftPad;
    const right = _InteractiveChartPainter.rightPad;
    final plotW = (width - left - right).clamp(1.0, double.infinity);
    final t = ((localX - left) / plotW).clamp(0.0, 1.0);

    final start = s.first.recordedAt;
    final span = s.last.recordedAt.difference(start).inMinutes;
    var bestIdx = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < s.length; i++) {
      final norm = span <= 0
          ? i / (s.length - 1)
          : s[i].recordedAt.difference(start).inMinutes / span;
      final d = (norm - t).abs();
      if (d < bestDist) {
        bestDist = d;
        bestIdx = i;
      }
    }
    if (_selectedIndex != bestIdx) {
      setState(() => _selectedIndex = bestIdx);
    }
  }

  String _fmt(double v) => v.toStringAsFixed(widget.fractionDigits);

  String _fmtDateTime(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  Color _levelColor(HealthLevel level) {
    switch (level) {
      case HealthLevel.normal:
        return HFColors.primary;
      case HealthLevel.caution:
        return HFColors.warning;
      case HealthLevel.alert:
        return HFColors.danger;
      case HealthLevel.unknown:
        return HFColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.series;
    if (s.isEmpty) return const SizedBox.shrink();

    final safeIdx =
        (_selectedIndex != null && _selectedIndex! < s.length)
            ? _selectedIndex!
            : s.length - 1;
    final point = s[safeIdx];
    final isPressure = widget.type == HealthMetricType.bloodPressure;
    final pointStatus = HealthAssessor.assess(point);
    final statusColor = _levelColor(pointStatus.level);
    final valueLabel = isPressure && point.valueSecondary != null
        ? '${_fmt(point.value)}/${_fmt(point.valueSecondary!)} ${widget.type.unit}'
        : '${_fmt(point.value)}${widget.type.unit.isNotEmpty ? ' ${widget.type.unit}' : ''}';

    final isDark = HFColors.isDark(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Floating tooltip bar cho điểm đang chọn
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? HFColors.darkSurfaceElevated : HFColors.softMint,
            borderRadius: HFRadius.small,
            border: Border.all(
              color: widget.primaryColor.withValues(alpha: 0.22),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            valueLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HFTypography.numericMedium(
                              context,
                              color: widget.primaryColor,
                            ).copyWith(fontSize: 15),
                          ),
                        ),
                        if (pointStatus.level != HealthLevel.unknown) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              borderRadius: HFRadius.full,
                            ),
                            child: Text(
                              pointStatus.label,
                              style: TextStyle(
                                fontFamily: HFTypography.fontFamily,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_fmtDateTime(point.recordedAt)} · ${point.sourceLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HFTypography.caption(context).copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.touch_app_rounded,
                size: 16,
                color: HFColors.textSecondaryOf(context).withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) =>
                  _pickAtX(d.localPosition.dx, constraints.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  _pickAtX(d.localPosition.dx, constraints.maxWidth),
              child: SizedBox(
                height: widget.height,
                width: double.infinity,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: HFMotion.of(context, HFMotion.chart),
                  curve: HFMotion.standard,
                  builder: (context, anim, _) => CustomPaint(
                    painter: _InteractiveChartPainter(
                      series: s,
                      isPressure: isPressure,
                      primaryColor: widget.primaryColor,
                      secondaryColor: HFColors.hydration,
                      selectedIndex: safeIdx,
                      anim: anim,
                      band: HealthAssessor.normalRange(
                        widget.type,
                        heightCm: widget.userHeightCm,
                      ),
                      limits: isPressure
                          ? const [
                              HealthAssessor.systolicLimit,
                              HealthAssessor.diastolicLimit,
                            ]
                          : const [],
                      fractionDigits: widget.fractionDigits,
                      textColor: HFColors.textSecondaryOf(context),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _InteractiveChartPainter extends CustomPainter {
  const _InteractiveChartPainter({
    required this.series,
    required this.isPressure,
    required this.primaryColor,
    required this.secondaryColor,
    required this.selectedIndex,
    required this.anim,
    required this.band,
    required this.limits,
    required this.fractionDigits,
    required this.textColor,
  });

  final List<HealthMetric> series;
  final bool isPressure;
  final Color primaryColor;
  final Color secondaryColor;
  final int selectedIndex;
  final double anim;
  final NormalRange? band;
  final List<double> limits;
  final int fractionDigits;
  final Color textColor;

  static const double leftPad = 40;
  static const double rightPad = 14;
  static const double topPad = 10;
  static const double bottomPad = 24;

  TextPainter _tp(String text, double size, Color color) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: HFTypography.fontFamily,
          fontSize: size,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;

    final plot = Rect.fromLTRB(
      leftPad,
      topPad,
      size.width - rightPad,
      size.height - bottomPad,
    );

    final primaryVals = [for (final m in series) m.value];
    final secondaryVals = [
      if (isPressure)
        for (final m in series)
          if (m.valueSecondary != null) m.valueSecondary!,
    ];
    final all = [...primaryVals, ...secondaryVals, ...limits];
    var minV = all.reduce(math.min);
    var maxV = all.reduce(math.max);
    if ((maxV - minV).abs() < 1) {
      minV -= 1;
      maxV += 1;
    } else {
      final pad = (maxV - minV) * 0.16;
      minV -= pad;
      maxV += pad;
    }

    double yOf(double v) => plot.bottom - ((v - minV) / (maxV - minV)) * plot.height;

    final start = series.first.recordedAt;
    final span = series.last.recordedAt.difference(start).inMinutes;
    double xOf(int idx) {
      if (series.length == 1) return plot.center.dx;
      if (span <= 0) return plot.left + (plot.width * idx / (series.length - 1));
      return plot.left +
          (series[idx].recordedAt.difference(start).inMinutes / span) * plot.width;
    }

    // Lưới ngang + nhãn trục Y
    final gridPaint = Paint()
      ..color = textColor.withValues(alpha: 0.14)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = plot.top + plot.height * i / 3;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      final val = maxV - (maxV - minV) * i / 3;
      final label = _tp(val.toStringAsFixed(fractionDigits), 9.5, textColor);
      label.paint(canvas, Offset(plot.left - 6 - label.width, y - label.height / 2));
    }

    // Vùng bình thường tham khảo (xanh emerald dịu)
    final range = band;
    if (range != null) {
      final top = range.max == null
          ? plot.top
          : yOf(range.max!).clamp(plot.top, plot.bottom).toDouble();
      final bottom = range.min == null
          ? plot.bottom
          : yOf(range.min!).clamp(plot.top, plot.bottom).toDouble();
      if (bottom - top > 1) {
        canvas.drawRect(
          Rect.fromLTRB(plot.left, top, plot.right, bottom),
          Paint()..color = HFColors.primary.withValues(alpha: 0.09),
        );
      }
    }

    // Đường ngưỡng huyết áp (nét đứt cam)
    for (final limit in limits) {
      final ly = yOf(limit).clamp(plot.top, plot.bottom).toDouble();
      const dashW = 5.0;
      const gapW = 4.0;
      var x = plot.left;
      final lp = Paint()
        ..color = HFColors.warning.withValues(alpha: 0.65)
        ..strokeWidth = 1.1;
      while (x < plot.right) {
        canvas.drawLine(
          Offset(x, ly),
          Offset(math.min(x + dashW, plot.right), ly),
          lp,
        );
        x += dashW + gapW;
      }
    }

    // Đường gióng dọc cho điểm đang chọn
    final selX = xOf(selectedIndex);
    canvas.drawLine(
      Offset(selX, plot.top),
      Offset(selX, plot.bottom),
      Paint()
        ..color = primaryColor.withValues(alpha: 0.28)
        ..strokeWidth = 1.2,
    );

    // Vẽ đường chính (kèm gradient fill) và đường phụ (nếu huyết áp)
    void drawSeriesLine(List<double> values, Color color, {bool fill = false}) {
      if (values.isEmpty) return;
      final pts = <Offset>[];
      for (var i = 0; i < values.length; i++) {
        final targetY = yOf(values[i]);
        final y = plot.bottom - (plot.bottom - targetY) * anim;
        pts.add(Offset(xOf(i), y));
      }

      if (pts.length > 1) {
        final path = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (var i = 0; i < pts.length - 1; i++) {
          final midX = (pts[i].dx + pts[i + 1].dx) / 2;
          path.cubicTo(midX, pts[i].dy, midX, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
        }
        if (fill) {
          final area = Path.from(path)
            ..lineTo(pts.last.dx, plot.bottom)
            ..lineTo(pts.first.dx, plot.bottom)
            ..close();
          canvas.drawPath(
            area,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  color.withValues(alpha: 0.22),
                  color.withValues(alpha: 0.0),
                ],
              ).createShader(plot),
          );
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..strokeWidth = 2.5
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round,
        );
      }

      for (var i = 0; i < pts.length; i++) {
        final active = i == selectedIndex;
        if (active) {
          canvas.drawCircle(pts[i], 8, Paint()..color = color.withValues(alpha: 0.22));
          canvas.drawCircle(pts[i], 5, Paint()..color = Colors.white);
          canvas.drawCircle(pts[i], 3.2, Paint()..color = color);
        } else {
          canvas.drawCircle(pts[i], 3.1, Paint()..color = color);
        }
      }
    }

    drawSeriesLine(primaryVals, primaryColor, fill: true);
    if (isPressure && secondaryVals.length == primaryVals.length) {
      drawSeriesLine(secondaryVals, secondaryColor);
    }

    // Nhãn ngày đầu / cuối
    String shortDate(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    final firstLabel = _tp(shortDate(series.first.recordedAt), 9.5, textColor);
    firstLabel.paint(canvas, Offset(plot.left, plot.bottom + 6));
    if (series.length > 1) {
      final lastLabel = _tp(shortDate(series.last.recordedAt), 9.5, textColor);
      lastLabel.paint(
        canvas,
        Offset(plot.right - lastLabel.width, plot.bottom + 6),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _InteractiveChartPainter old) =>
      old.selectedIndex != selectedIndex ||
      old.anim != anim ||
      old.series != series ||
      old.primaryColor != primaryColor;
}
