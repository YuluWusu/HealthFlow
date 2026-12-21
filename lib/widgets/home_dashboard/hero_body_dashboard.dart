import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/health_assessor.dart';
import 'body_composition_estimator.dart';

/// Khu vực Hero trung tâm trên Trang chủ theo ngôn ngữ Premium Glassmorphism:
/// - Trái: Vòng tròn tiến độ Calo lớn (CircularCalorieTracker)
/// - Giữa: Mô hình cơ thể người 3D + quỹ đạo vòng sáng chuyển động nhẹ
/// - Phải: 4 chỉ số cơ thể nổi gọn (Cân nặng, Mỡ cơ thể, Cơ bắp, BMI)
class HeroBodyDashboard extends StatefulWidget {
  const HeroBodyDashboard({
    super.key,
    required this.consumedCalories,
    required this.calorieGoal,
    required this.burnedCalories,
    required this.body,
    required this.dateLabel,
    this.onTapDatePill,
    this.onTapCalories,
    this.onTapWeight,
    this.onTapBody,
    this.onViewDetails,
  });

  final int consumedCalories;
  final int calorieGoal;
  final int burnedCalories;
  final BodyCompositionSnapshot body;
  final String dateLabel;
  final VoidCallback? onTapDatePill;
  final VoidCallback? onTapCalories;
  final VoidCallback? onTapWeight;
  final VoidCallback? onTapBody;
  final VoidCallback? onViewDetails;

  @override
  State<HeroBodyDashboard> createState() => _HeroBodyDashboardState();
}

class _HeroBodyDashboardState extends State<HeroBodyDashboard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbitController;

  @override
  void initState() {
    super.initState();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _orbitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    final glassStart = isDark
        ? const Color(0xD915221D)
        : const Color(0xECFFFFFF);
    final glassEnd = isDark
        ? const Color(0xC9101A16)
        : const Color(0xDCEAF6F1);
    final borderColor = isDark
        ? const Color(0xFF4ADE80).withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.90);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [glassStart, glassEnd],
        ),
        border: Border.all(color: borderColor, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0D9488).withValues(
              alpha: isDark ? 0.20 : 0.14,
            ),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            // Soft ambient glow behind the 3D body character
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0.05, -0.05),
                      radius: 0.65,
                      colors: [
                        const Color(0xFF2DD4BF).withValues(
                          alpha: isDark ? 0.16 : 0.18,
                        ),
                        const Color(0xFF10B981).withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 340;
                  final bodyHeight = compact ? 190.0 : 218.0;
                  final ringSize = compact ? 108.0 : 124.0;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Top row inside card: date/goal pill
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: InkWell(
                              key: const ValueKey('home_goal_switcher_pill'),
                              borderRadius: BorderRadius.circular(999),
                              onTap: widget.onTapDatePill,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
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
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.calendar_today_rounded,
                                        size: 12.5,
                                        color: isDark
                                            ? const Color(0xFF6EE7B7)
                                            : AppTheme.primary,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        widget.dateLabel,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 15,
                                        color: textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: InkWell(
                              onTap: widget.onViewDetails,
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF10B981)
                                          .withValues(alpha: 0.16)
                                      : Colors.white.withValues(alpha: 0.82),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(0xFF10B981)
                                        .withValues(alpha: 0.26),
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Xem chi tiết →',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFF6EE7B7)
                                          : AppTheme.primaryDark,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Center 3-column layout: Calorie Ring | 3D Body | Metrics
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // LEFT: Circular Calorie Tracker
                          Expanded(
                            flex: 11,
                            child: CircularCalorieTracker(
                              consumed: widget.consumedCalories,
                              goal: widget.calorieGoal,
                              burned: widget.burnedCalories,
                              size: ringSize,
                              onTap: widget.onTapCalories,
                            ),
                          ),
                          // CENTER: 3D Body Figure with animated orbital rings
                          Expanded(
                            flex: 11,
                            child: GestureDetector(
                              onTap: widget.onTapBody,
                              child: SizedBox(
                                height: bodyHeight,
                                child: RepaintBoundary(
                                  child: AnimatedBuilder(
                                    animation: _orbitController,
                                    builder: (context, child) {
                                      final phase =
                                          _orbitController.value * 2 * math.pi;
                                      return Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          CustomPaint(
                                            size: Size.infinite,
                                            painter: _BodyOrbitalPainter(
                                              phase: phase,
                                              isDark: isDark,
                                            ),
                                          ),
                                          Transform.translate(
                                            offset: Offset(
                                              0,
                                              math.sin(phase) * 2.0,
                                            ),
                                            child: child,
                                          ),
                                        ],
                                      );
                                    },
                                    child: _BodyCharacterImage(
                                      isMale: widget.body.isMale,
                                      height: bodyHeight - 10,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // RIGHT: 4 Floating Body Metric Rows
                          Expanded(
                            flex: 12,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _FloatingMetricRow(
                                  icon: Icons.monitor_weight_rounded,
                                  accent: const Color(0xFF10B981),
                                  label: 'Cân nặng',
                                  value: widget.body.weightKg != null
                                      ? '${widget.body.weightKg!.toStringAsFixed(1)} kg'
                                      : '--',
                                  delta: widget.body.weightDeltaKg,
                                  onTap: widget.onTapWeight,
                                ),
                                const SizedBox(height: 8),
                                _FloatingMetricRow(
                                  icon: Icons.water_drop_rounded,
                                  accent: const Color(0xFF14B8A6),
                                  label: 'Mỡ cơ thể',
                                  value:
                                      widget.body.estimatedBodyFatPct != null
                                          ? '${widget.body.estimatedBodyFatPct!.toStringAsFixed(1)}%'
                                          : 'Chưa có',
                                  onTap: widget.onTapBody,
                                ),
                                const SizedBox(height: 8),
                                _FloatingMetricRow(
                                  icon: Icons.fitness_center_rounded,
                                  accent: const Color(0xFF0EA5E9),
                                  label: 'Cơ bắp',
                                  value: widget.body.estimatedMusclePct != null
                                      ? '${widget.body.estimatedMusclePct!.toStringAsFixed(1)}%'
                                      : 'Chưa có',
                                  onTap: widget.onTapBody,
                                ),
                                const SizedBox(height: 8),
                                _FloatingMetricRow(
                                  icon: Icons.accessibility_new_rounded,
                                  accent: const Color(0xFF059669),
                                  label: 'BMI',
                                  value: widget.body.bmi != null
                                      ? widget.body.bmi!.toStringAsFixed(1)
                                      : '--',
                                  statusBadge: widget.body.bmi != null
                                      ? widget.body.bmiStatus.label
                                      : null,
                                  statusColor: _bmiColor(widget.body.bmiStatus),
                                  onTap: widget.onTapBody,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _bmiColor(HealthStatus status) {
    return switch (status.level) {
      HealthLevel.normal => const Color(0xFF10B981),
      HealthLevel.caution => const Color(0xFFF59E0B),
      HealthLevel.alert => const Color(0xFFEF4444),
      HealthLevel.unknown => const Color(0xFF64748B),
    };
  }
}

/// Vòng tròn tiến độ Calo nổi bật ở bên trái Hero Dashboard.
class CircularCalorieTracker extends StatelessWidget {
  const CircularCalorieTracker({
    super.key,
    required this.consumed,
    required this.goal,
    required this.burned,
    this.size = 122,
    this.onTap,
  });

  final int consumed;
  final int goal;
  final int burned;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final safeGoal = goal > 0 ? goal : 2000;
    final progress = (consumed / safeGoal).clamp(0.0, 1.0).toDouble();
    final remaining = math.max(0, safeGoal - consumed);
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, animatedProgress, _) {
              return SizedBox(
                width: size,
                height: size,
                child: CustomPaint(
                  painter: _CalorieRingPainter(
                    progress: animatedProgress,
                    isDark: isDark,
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ShaderMask(
                              shaderCallback: (bounds) => const LinearGradient(
                                colors: [
                                  Color(0xFFFFA94D),
                                  Color(0xFFFF6B35),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ).createShader(bounds),
                              child: const Icon(
                                Icons.local_fire_department_rounded,
                                size: 22,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '$consumed',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                height: 1.05,
                                color: textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Text(
                              '/ $safeGoal kcal',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF10B981).withValues(alpha: 0.16)
                  : const Color(0xFFDDF6EA),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: const Color(0xFF10B981).withValues(alpha: 0.25),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                burned > 0 ? '↑ +$burned kcal' : 'Còn $remaining kcal',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? const Color(0xFF6EE7B7)
                      : AppTheme.primaryDark,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalorieRingPainter extends CustomPainter {
  const _CalorieRingPainter({
    required this.progress,
    required this.isDark,
  });

  final double progress;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = 10.5;
    final radius = (math.min(size.width, size.height) - stroke) / 2 - 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Subtle soft glowing inner disc
    canvas.drawCircle(
      center,
      radius - stroke / 2 - 1,
      Paint()
        ..color = (isDark ? const Color(0xFF192923) : Colors.white)
            .withValues(alpha: isDark ? 0.72 : 0.76),
    );

    // Track ring
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.10)
            : const Color(0xFF10B981).withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (progress <= 0.001) return;

    const startAngle = -math.pi / 2;
    final sweep = (math.pi * 2 * progress).clamp(0.02, math.pi * 2);

    // Soft outer glow
    canvas.drawArc(
      rect,
      startAngle,
      sweep,
      false,
      Paint()
        ..color = const Color(0xFF10B981).withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke + 4
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    final gradientPaint = Paint()
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [
          Color(0xFF6EE7B7),
          Color(0xFF10B981),
          Color(0xFF0D9488),
        ],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweep, false, gradientPaint);
  }

  @override
  bool shouldRepaint(covariant _CalorieRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isDark != isDark;
}

class _BodyCharacterImage extends StatelessWidget {
  const _BodyCharacterImage({
    required this.isMale,
    required this.height,
  });

  final bool isMale;
  final double height;

  @override
  Widget build(BuildContext context) {
    final asset = isMale
        ? 'assets/images/home/body_model_male.png'
        : 'assets/images/home/body_model_female.png';

    return Image.asset(
      asset,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => Icon(
        Icons.accessibility_new_rounded,
        size: height * 0.6,
        color: const Color(0xFF10B981).withValues(alpha: 0.7),
      ),
    );
  }
}

class _BodyOrbitalPainter extends CustomPainter {
  const _BodyOrbitalPainter({
    required this.phase,
    required this.isDark,
  });

  final double phase;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;

    // Platform glow halo at feet
    final baseGlow = Rect.fromCenter(
      center: Offset(cx, size.height * 0.90),
      width: size.width * 0.78,
      height: 18,
    );
    canvas.drawOval(
      baseGlow,
      Paint()
        ..color = const Color(0xFF2DD4BF).withValues(alpha: isDark ? 0.25 : 0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    final ringColor = isDark
        ? const Color(0xFF5EEAD4)
        : const Color(0xFF14B8A6);

    // 2 glowing orbital rings tilting smoothly around the 3D body
    void drawOrbit(double yRatio, double rxFactor, double ry, double speed) {
      final rect = Rect.fromCenter(
        center: Offset(cx, size.height * yRatio),
        width: size.width * rxFactor,
        height: ry,
      );
      canvas.drawOval(
        rect,
        Paint()
          ..color = ringColor.withValues(alpha: isDark ? 0.34 : 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
      final angle = phase * speed;
      final dot = Offset(
        cx + math.cos(angle) * (rect.width / 2),
        rect.center.dy + math.sin(angle) * (rect.height / 2),
      );
      canvas.drawCircle(
        dot,
        3.2,
        Paint()
          ..color = ringColor.withValues(alpha: 0.90)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
      canvas.drawCircle(dot, 1.8, Paint()..color = Colors.white);
    }

    drawOrbit(0.38, 0.94, 24, 1.0);
    drawOrbit(0.62, 0.88, 22, -0.75);
  }

  @override
  bool shouldRepaint(covariant _BodyOrbitalPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.isDark != isDark;
}

class _FloatingMetricRow extends StatelessWidget {
  const _FloatingMetricRow({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    this.delta,
    this.statusBadge,
    this.statusColor,
    this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final String value;
  final double? delta;
  final String? statusBadge;
  final Color? statusColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final isDark = AppTheme.isDark(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      accent.withValues(alpha: isDark ? 0.30 : 0.22),
                      accent.withValues(alpha: isDark ? 0.14 : 0.10),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Icon(icon, size: 15, color: accent),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              value,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (delta != null) ...[
                          const SizedBox(width: 3),
                          Text(
                            '${delta! <= 0 ? '↓' : '↑'}${delta!.abs().toStringAsFixed(1)}',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: delta! <= 0
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFF59E0B),
                            ),
                          ),
                        ],
                        if (statusBadge != null) ...[
                          const SizedBox(width: 4),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: (statusColor ?? const Color(0xFF10B981))
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                statusBadge!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  color: statusColor ?? const Color(0xFF10B981),
                                ),
                              ),
                            ),
                          ),
                        ],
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
