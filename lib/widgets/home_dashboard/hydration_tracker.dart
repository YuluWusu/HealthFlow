import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/audio_service.dart';
import '../../theme/app_theme.dart';

/// Thẻ theo dõi lượng nước uống với hiệu ứng mực nước dâng sóng bên trong hình tròn.
class HydrationTracker extends StatefulWidget {
  const HydrationTracker({
    super.key,
    required this.waterMl,
    required this.goalMl,
    this.extraWorkoutMl = 0,
    required this.onAddWater,
    this.onTapCard,
  });

  final int waterMl;
  final int goalMl;
  final int extraWorkoutMl;
  final Future<void> Function(int ml) onAddWater;
  final VoidCallback? onTapCard;

  @override
  State<HydrationTracker> createState() => _HydrationTrackerState();
}

class _HydrationTrackerState extends State<HydrationTracker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final textPrimary = AppTheme.textPrimaryOf(context);
    final textSecondary = AppTheme.textSecondaryOf(context);
    final safeGoal = widget.goalMl > 0 ? widget.goalMl : 2000;
    final progress = (widget.waterMl / safeGoal).clamp(0.0, 1.0).toDouble();
    final percent = (progress * 100).round();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: widget.onTapCard,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [Color(0xD913222A), Color(0xC90F1B22)]
                  : const [Color(0xEEFFFFFF), Color(0xDCEBF7FE)],
            ),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF38BDF8).withValues(alpha: 0.22)
                  : Colors.white.withValues(alpha: 0.90),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0EA5E9)
                    .withValues(alpha: isDark ? 0.14 : 0.10),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              // Animated liquid wave circle
              SizedBox(
                width: 68,
                height: 68,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _waveController,
                    builder: (context, _) {
                      return CustomPaint(
                        painter: _LiquidWavePainter(
                          progress: progress,
                          phase: _waveController.value * 2 * math.pi,
                          isDark: isDark,
                        ),
                        child: Center(
                          child: Text(
                            '$percent%',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: progress > 0.48
                                  ? Colors.white
                                  : (isDark
                                      ? const Color(0xFF7DD3FC)
                                      : const Color(0xFF0284C7)),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Water stats
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Nước uống hôm nay',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: RichText(
                        text: TextSpan(
                          style: TextStyle(fontFamily: AppTheme.fontFamily),
                          children: [
                            TextSpan(
                              text: '${widget.waterMl}',
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                color: textPrimary,
                              ),
                            ),
                            TextSpan(
                              text: ' / $safeGoal ml',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.extraWorkoutMl > 0)
                      Text(
                        'Đã cộng bù +${widget.extraWorkoutMl} ml sau tập',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Circular quick-add buttons
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _WaterQuickOrb(
                    label: '+250',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      AudioService().playWater();
                      widget.onAddWater(250);
                    },
                  ),
                  const SizedBox(width: 6),
                  _WaterQuickOrb(
                    label: '+500',
                    primary: true,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      AudioService().playWater();
                      widget.onAddWater(500);
                    },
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

class _WaterQuickOrb extends StatelessWidget {
  const _WaterQuickOrb({
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: primary
              ? const LinearGradient(
                  colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: primary
              ? null
              : const Color(0xFF0EA5E9).withValues(alpha: 0.14),
          boxShadow: primary
              ? [
                  BoxShadow(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.34),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: primary ? Colors.white : const Color(0xFF0284C7),
          ),
        ),
      ),
    );
  }
}

class _LiquidWavePainter extends CustomPainter {
  const _LiquidWavePainter({
    required this.progress,
    required this.phase,
    required this.isDark,
  });

  final double progress;
  final double phase;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 2;
    final clipPath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));

    // Base fill
    canvas.drawPath(
      clipPath,
      Paint()
        ..color = isDark
            ? const Color(0xFF0F2633)
            : const Color(0xFFE0F2FE),
    );

    canvas.save();
    canvas.clipPath(clipPath);

    final waterTop = size.height * (1.0 - progress.clamp(0.06, 0.96));
    final wavePath = Path()..moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += 2) {
      final y = waterTop +
          math.sin((x / size.width) * math.pi * 2 + phase) * 3.5;
      wavePath.lineTo(x, y);
    }
    wavePath
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(
      wavePath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
        ).createShader(Rect.fromLTWH(0, waterTop, size.width, size.height)),
    );
    canvas.restore();

    // Outer glass rim
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _LiquidWavePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.phase != phase ||
      oldDelegate.isDark != isDark;
}
