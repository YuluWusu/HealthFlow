import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Khu vực "Hoạt động hôm nay" với nền gradient Emerald–Teal sâu và
/// biểu đồ đường cong mượt (spline) theo dữ liệu đốt năng lượng 7 ngày thực tế.
class ActivityDashboard extends StatelessWidget {
  const ActivityDashboard({
    super.key,
    required this.burnedToday,
    required this.minutesToday,
    required this.todaySteps,
    required this.weeklyCalories,
    this.onViewDetails,
  });

  final int burnedToday;
  final int minutesToday;
  final int todaySteps;

  /// Chuỗi kcal đốt 7 ngày gần nhất (từ cũ đến mới).
  final List<int> weeklyCalories;
  final VoidCallback? onViewDetails;

  @override
  Widget build(BuildContext context) {
    final safeSeries = weeklyCalories.length >= 2
        ? weeklyCalories
        : [0, 0, 0, 0, 0, 0, burnedToday];
    final lastVal = safeSeries.last;
    final intensityLabel = minutesToday >= 45
        ? 'Vận động cao'
        : minutesToday >= 20
            ? 'Vận động vừa'
            : minutesToday > 0
                ? 'Vận động nhẹ'
                : 'Chưa tập hôm nay';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onViewDetails,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0E7454),
                Color(0xFF14916B),
                Color(0xFF2FA889),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0E7454).withValues(alpha: 0.30),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Left stats
              Expanded(
                flex: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Icon(
                            Icons.directions_run_rounded,
                            color: Colors.white,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Hoạt động hôm nay',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '$burnedToday kcal',
                        style: const TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          height: 1.05,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Đốt $burnedToday kcal · ${minutesToday}p',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.90),
                      ),
                    ),
                    Text(
                      '$todaySteps bước · $intensityLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.30),
                        ),
                      ),
                      child: const Text(
                        'Xem chi tiết →',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Right smooth spline chart
              Expanded(
                flex: 10,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$lastVal kcal',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0E7454),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 82,
                      width: double.infinity,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 850),
                        curve: Curves.easeOutCubic,
                        builder: (context, anim, _) {
                          return CustomPaint(
                            painter: _ActivitySplinePainter(
                              values: safeSeries,
                              progress: anim,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final label in const ['T2', 'T4', 'T6', 'CN'])
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                      ],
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

class _ActivitySplinePainter extends CustomPainter {
  const _ActivitySplinePainter({
    required this.values,
    required this.progress,
  });

  final List<int> values;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final n = values.length;
    if (n < 2) return;
    final maxVal = math.max(100, values.fold<int>(0, math.max)).toDouble();
    final padTop = 8.0;
    final padBot = 6.0;
    final usableH = size.height - padTop - padBot;

    final pts = <Offset>[
      for (var i = 0; i < n; i++)
        Offset(
          (i / (n - 1)) * size.width,
          padTop + usableH * (1.0 - (values[i] / maxVal).clamp(0.0, 1.0)),
        ),
    ];

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < n - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, 0, size.width * progress, size.height),
    );

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.34),
            Colors.white.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    final last = pts.last;
    canvas.drawCircle(
      last,
      6.5,
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
    canvas.drawCircle(last, 3.8, Paint()..color = Colors.white);
    canvas.drawCircle(last, 1.8, Paint()..color = const Color(0xFF0E7454));

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ActivitySplinePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.values != values;
}
