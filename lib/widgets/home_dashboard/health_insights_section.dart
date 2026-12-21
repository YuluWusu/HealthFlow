import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/health_metric.dart';
import '../../services/cross_module_intelligence.dart';
import '../../theme/app_theme.dart';

/// Khu vực cuối Trang chủ theo bố cục concept gồm 2 thẻ trực quan:
/// 1. Gợi ý sức khỏe cá nhân ("Liên kết hôm nay") dựa trên dữ liệu thực tế.
/// 2. Biểu đồ xu hướng cân nặng ("So sánh cơ thể") dạng đường cong spline.
class HealthInsightsSection extends StatelessWidget {
  const HealthInsightsSection({
    super.key,
    required this.snapshot,
    required this.weightPoints,
    this.onOpenInsightAction,
    this.onOpenHealth,
    this.onOpenMealPlanner,
    this.onOpenWater,
    this.onOpenCoach,
    this.onOpenBreathing,
    this.onNavigateTab,
  });

  final HolisticProfileSnapshot snapshot;
  final List<HealthMetric> weightPoints;
  final VoidCallback? onOpenInsightAction;
  final VoidCallback? onOpenHealth;
  final VoidCallback? onOpenMealPlanner;
  final VoidCallback? onOpenWater;
  final VoidCallback? onOpenCoach;
  final VoidCallback? onOpenBreathing;
  final ValueChanged<int>? onNavigateTab;

  void _handleAction(HolisticActionType type) {
    switch (type) {
      case HolisticActionType.openMealPlanner:
        (onOpenMealPlanner ?? () => onNavigateTab?.call(3))();
      case HolisticActionType.logMeal:
        onNavigateTab?.call(3);
      case HolisticActionType.logWater:
        (onOpenWater ?? () => onNavigateTab?.call(3))();
      case HolisticActionType.openWorkout:
        onNavigateTab?.call(2);
      case HolisticActionType.startRecoveryWorkout:
        (onOpenBreathing ?? () => onNavigateTab?.call(2))();
      case HolisticActionType.openHealthMetrics:
        (onOpenHealth ?? () => onNavigateTab?.call(1))();
      case HolisticActionType.openBreathing:
        (onOpenBreathing ?? () => onNavigateTab?.call(1))();
      case HolisticActionType.openCoach:
        onOpenCoach?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = snapshot.insights.isNotEmpty ? snapshot.insights.first : null;
    final secondary =
        snapshot.insights.length > 1 ? snapshot.insights[1] : null;

    final statusColor = switch (snapshot.workoutReadiness.level) {
      ReadinessLevel.high => const Color(0xFF10B981),
      ReadinessLevel.moderate => const Color(0xFFF59E0B),
      ReadinessLevel.recovery => const Color(0xFFEF4444),
    };

    final statusHeadline = switch (snapshot.workoutReadiness.level) {
      ReadinessLevel.high => 'Cơ thể bạn đang ở trạng thái tốt!',
      ReadinessLevel.moderate => 'Nên tập vừa phải hôm nay',
      ReadinessLevel.recovery => 'Ưu tiên nghỉ ngơi & phục hồi',
    };

    final statusCard = _StatusInsightCard(
      headline: top?.title ?? statusHeadline,
      subtitle: top?.reason ??
          'Theo dõi chỉ số hằng ngày để nhận gợi ý sát thể trạng.',
      secondaryTitle: secondary?.title,
      accent: statusColor,
      actionLabel: top?.actionLabel ?? 'Xem sức khỏe',
      onTap: () {
        if (top != null) {
          _handleAction(top.actionType);
        } else {
          onOpenHealth?.call();
        }
      },
    );

    final weightCard = _BodyWeightSplineCard(
      points: weightPoints,
      onTap: onOpenHealth,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 520) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: statusCard),
              const SizedBox(width: 12),
              Expanded(child: weightCard),
            ],
          );
        }
        return Column(
          children: [
            statusCard,
            const SizedBox(height: 12),
            weightCard,
          ],
        );
      },
    );
  }
}

class _StatusInsightCard extends StatelessWidget {
  const _StatusInsightCard({
    required this.headline,
    required this.subtitle,
    this.secondaryTitle,
    required this.accent,
    required this.actionLabel,
    required this.onTap,
  });

  final String headline;
  final String subtitle;
  final String? secondaryTitle;
  final Color accent;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [Color(0xD915221D), Color(0xC9101A16)]
                  : const [Color(0xEEFFFFFF), Color(0xDCEAF8F1)],
            ),
            border: Border.all(
              color: isDark
                  ? accent.withValues(alpha: 0.25)
                  : Colors.white.withValues(alpha: 0.90),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: isDark ? 0.14 : 0.10),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  // Glowing status orb
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          accent.withValues(alpha: 0.55),
                          accent,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.sentiment_satisfied_alt_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Liên kết hôm nay',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          headline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: textSecondary,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: textSecondary,
                ),
              ),
              if (secondaryTitle != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppTheme.blue,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        secondaryTitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BodyWeightSplineCard extends StatelessWidget {
  const _BodyWeightSplineCard({
    required this.points,
    this.onTap,
  });

  final List<HealthMetric> points;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    final sorted = [...points]
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    final recent = sorted.length <= 7
        ? sorted
        : sorted.sublist(sorted.length - 7);
    final latestWeight = recent.isNotEmpty ? recent.last.value : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [Color(0xD915221D), Color(0xC9101A16)]
                  : const [Color(0xEEFFFFFF), Color(0xDCF1FBF6)],
            ),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : Colors.white.withValues(alpha: 0.90),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF10B981)
                    .withValues(alpha: isDark ? 0.12 : 0.08),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.bar_chart_rounded,
                    color: Color(0xFF0D9488),
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'So sánh cơ thể',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  if (latestWeight != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${latestWeight.toStringAsFixed(1)} kg',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (recent.length < 2)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    latestWeight != null
                        ? 'Cân nặng gần nhất: ${latestWeight.toStringAsFixed(1)} kg. Ghi thêm lần nữa để xem biểu đồ xu hướng.'
                        : 'Chưa có dữ liệu cân nặng. Chạm để cập nhật chỉ số.',
                    style: TextStyle(fontSize: 11.5, color: textSecondary),
                  ),
                )
              else ...[
                SizedBox(
                  height: 62,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _WeightSplinePainter(
                      values: recent.map((m) => m.value).toList(),
                      isDark: isDark,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final m in [
                      recent.first,
                      if (recent.length > 2) recent[recent.length ~/ 2],
                      recent.last,
                    ])
                      Text(
                        '${m.recordedAt.day}/${m.recordedAt.month}',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WeightSplinePainter extends CustomPainter {
  const _WeightSplinePainter({
    required this.values,
    required this.isDark,
  });

  final List<double> values;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final n = values.length;
    if (n < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = math.max(0.8, maxV - minV);
    final pad = 6.0;
    final usableH = size.height - pad * 2;

    final pts = <Offset>[
      for (var i = 0; i < n; i++)
        Offset(
          (i / (n - 1)) * size.width,
          pad + usableH * (1.0 - (values[i] - minV) / span),
        ),
    ];

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < n - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF10B981).withValues(alpha: isDark ? 0.30 : 0.24),
            const Color(0xFF10B981).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF10B981)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    final last = pts.last;
    canvas.drawCircle(
      last,
      5.5,
      Paint()..color = const Color(0xFF10B981).withValues(alpha: 0.28),
    );
    canvas.drawCircle(last, 3.4, Paint()..color = const Color(0xFF10B981));
    canvas.drawCircle(last, 1.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _WeightSplinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.isDark != isDark;
}
