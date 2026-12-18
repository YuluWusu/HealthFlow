import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../models/meal_planner_constants.dart';

/// Bảng màu và biểu tượng minh họa riêng cho từng loại thiết bị nhà bếp.
class _ApplianceVisualStyle {
  final Color accent;
  final Color secondary;
  final Color lightTint;
  final IconData icon;
  final String badgeTag;

  const _ApplianceVisualStyle({
    required this.accent,
    required this.secondary,
    required this.lightTint,
    required this.icon,
    required this.badgeTag,
  });
}

_ApplianceVisualStyle _styleForAppliance(String id) {
  switch (id) {
    case 'stove':
      return const _ApplianceVisualStyle(
        accent: Color(0xFFE85D26),
        secondary: Color(0xFFF59E0B),
        lightTint: Color(0xFFFFF1EB),
        icon: Icons.local_fire_department_rounded,
        badgeTag: 'Xào • Luộc • Canh',
      );
    case 'rice_cooker':
      return const _ApplianceVisualStyle(
        accent: AppTheme.primary,
        secondary: Color(0xFF34B37A),
        lightTint: Color(0xFFE6F5ED),
        icon: Icons.rice_bowl_rounded,
        badgeTag: 'Cơm • Cháo • Hấp',
      );
    case 'air_fryer':
      return const _ApplianceVisualStyle(
        accent: Color(0xFFD97706),
        secondary: Color(0xFFFBBF24),
        lightTint: Color(0xFFFFF6E5),
        icon: Icons.cyclone_rounded,
        badgeTag: 'Giòn ít dầu',
      );
    case 'microwave':
      return const _ApplianceVisualStyle(
        accent: Color(0xFF0284C7),
        secondary: Color(0xFF38BDF8),
        lightTint: Color(0xFFE9F6FE),
        icon: Icons.microwave_rounded,
        badgeTag: 'Siêu tốc 5–10p',
      );
    case 'oven':
      return const _ApplianceVisualStyle(
        accent: Color(0xFFDC2626),
        secondary: Color(0xFFFB7185),
        lightTint: Color(0xFFFEECEC),
        icon: Icons.outdoor_grill_rounded,
        badgeTag: 'Nướng khay • Áp chảo',
      );
    case 'blender':
      return const _ApplianceVisualStyle(
        accent: Color(0xFF7C3AED),
        secondary: Color(0xFFA855F7),
        lightTint: Color(0xFFF3EEFE),
        icon: Icons.blender_rounded,
        badgeTag: 'Sinh tố • Súp mịn',
      );
    case 'no_cook':
    default:
      return const _ApplianceVisualStyle(
        accent: Color(0xFF0D9488),
        secondary: Color(0xFF2DD4BF),
        lightTint: Color(0xFFE6FAF7),
        icon: Icons.eco_rounded,
        badgeTag: 'Ăn liền • Salad',
      );
  }
}

/// Thẻ chọn thiết bị bếp dạng lưới có hình minh họa riêng, chuyển động chọn
/// rõ ràng và thích ứng tự động Sáng/Tối.
class ApplianceGridCard extends StatelessWidget {
  const ApplianceGridCard({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final OptionMeta option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = _styleForAppliance(option.id);
    final isDark = AppTheme.isDark(context);
    final baseSurface = selected
        ? AppTheme.elevatedSurfaceOf(context)
        : AppTheme.surfaceOf(context);

    final selectedTopTint =
        style.accent.withValues(alpha: isDark ? 0.24 : 0.12);
    final selectedBottomTint =
        style.secondary.withValues(alpha: isDark ? 0.12 : 0.06);
    final idleTopTint =
        style.lightTint.withValues(alpha: isDark ? 0.08 : 0.55);

    final borderColor =
        selected ? style.accent : AppTheme.borderColorOf(context);
    final borderWidth = selected ? 2.5 : 1.2;

    return Semantics(
      button: true,
      selected: selected,
      label: '${option.label}. ${option.subtitle}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: selected
                ? [
                    Color.alphaBlend(selectedTopTint, baseSurface),
                    Color.alphaBlend(selectedBottomTint, baseSurface),
                  ]
                : [
                    Color.alphaBlend(idleTopTint, baseSurface),
                    baseSurface,
                  ],
          ),
          border: Border.all(color: borderColor, width: borderWidth),
          boxShadow: [
            if (selected)
              BoxShadow(
                color: style.accent.withValues(alpha: isDark ? 0.28 : 0.18),
                blurRadius: 16,
                offset: const Offset(0, 6),
              )
            else
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(19),
          child: InkWell(
            borderRadius: BorderRadius.circular(19),
            onTap: onTap,
            splashColor: style.accent.withValues(alpha: 0.14),
            highlightColor: style.accent.withValues(alpha: 0.07),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Stack(
                children: [
                  // Dấu tích chọn ở góc trên bên phải.
                  Positioned(
                    top: 0,
                    right: 0,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutBack,
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? style.accent
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.04)),
                        border: Border.all(
                          color: selected
                              ? style.accent
                              : AppTheme.borderColorOf(context),
                          width: 1.5,
                        ),
                      ),
                      child: AnimatedScale(
                        scale: selected ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutBack,
                        child: const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),

                  // Nội dung chính: minh họa lớp CustomPaint + icon + tiêu đề + mô tả.
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _ApplianceIllustrationBadge(
                              applianceId: option.id,
                              style: style,
                              selected: selected,
                              isDark: isDark,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        option.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: AppTheme.textPrimaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        option.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          height: 1.28,
                          color: AppTheme.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lưới thiết bị bếp responsive dùng `GridView.builder`, tránh tràn chữ trên mọi
/// kích thước màn hình (từ 360px dọc đến 960px ngang).
class ApplianceSelectionGrid extends StatelessWidget {
  const ApplianceSelectionGrid({
    super.key,
    required this.options,
    required this.selectedIds,
    required this.onToggle,
  });

  final List<OptionMeta> options;
  final Set<String> selectedIds;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 840
            ? 4
            : width >= 560
                ? 3
                : 2;
        final childAspectRatio = width < 380
            ? 0.86
            : width < 560
                ? 0.94
                : 0.98;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: options.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: childAspectRatio,
          ),
          itemBuilder: (context, index) {
            final option = options[index];
            return ApplianceGridCard(
              key: ValueKey('appliance_card_${option.id}'),
              option: option,
              selected: selectedIds.contains(option.id),
              onTap: () => onToggle(option.id),
            );
          },
        );
      },
    );
  }
}

class _ApplianceIllustrationBadge extends StatelessWidget {
  const _ApplianceIllustrationBadge({
    required this.applianceId,
    required this.style,
    required this.selected,
    required this.isDark,
  });

  final String applianceId;
  final _ApplianceVisualStyle style;
  final bool selected;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 78,
          height: 74,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(78, 74),
                painter: _ApplianceBadgePainter(
                  applianceId: applianceId,
                  accent: style.accent,
                  secondary: style.secondary,
                  selected: selected,
                  isDark: isDark,
                ),
              ),
              AnimatedScale(
                scale: selected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: Icon(
                  style.icon,
                  size: 38,
                  color: style.accent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: style.accent.withValues(
              alpha: selected ? (isDark ? 0.28 : 0.16) : (isDark ? 0.16 : 0.09),
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            style.badgeTag,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: isDark ? style.secondary : style.accent,
            ),
          ),
        ),
      ],
    );
  }
}

/// Vẽ vòng hào quang nền, nét đặc trưng của thiết bị và điểm sáng trang trí.
class _ApplianceBadgePainter extends CustomPainter {
  final String applianceId;
  final Color accent;
  final Color secondary;
  final bool selected;
  final bool isDark;

  const _ApplianceBadgePainter({
    required this.applianceId,
    required this.accent,
    required this.secondary,
    required this.selected,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 2);
    final radius = math.min(size.width, size.height) * 0.38;

    // Vòng nền mềm nhiều lớp.
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(alpha: selected ? 0.28 : (isDark ? 0.18 : 0.14)),
          secondary.withValues(alpha: selected ? 0.12 : 0.04),
          Colors.transparent,
        ],
        stops: const [0.0, 0.7, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.35));
    canvas.drawCircle(center, radius * 1.32, haloPaint);

    // Huy hiệu tròn trung tâm.
    final medallionPaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.18 : 0.12)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, medallionPaint);

    final ringPaint = Paint()
      ..color = accent.withValues(alpha: selected ? 0.55 : 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 1.8 : 1.1;
    canvas.drawCircle(center, radius, ringPaint);

    // Họa tiết vector riêng theo từng loại thiết bị.
    final motifPaint = Paint()
      ..color = secondary.withValues(alpha: selected ? 0.85 : 0.55)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;

    switch (applianceId) {
      case 'stove':
        // Vòng kiềng bếp & tia lửa dưới đáy.
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius + 5),
          math.pi * 0.15,
          math.pi * 0.7,
          false,
          motifPaint,
        );
        break;
      case 'rice_cooker':
        // Làn hơi ấm bay nhẹ phía trên nắp nồi.
        for (final dx in const [-8.0, 0.0, 8.0]) {
          final path = Path()
            ..moveTo(center.dx + dx, center.dy - radius - 2)
            ..quadraticBezierTo(
              center.dx + dx - 3,
              center.dy - radius - 7,
              center.dx + dx + 1,
              center.dy - radius - 11,
            );
          canvas.drawPath(path, motifPaint);
        }
        break;
      case 'air_fryer':
        // Hai cung đối lưu khí nóng xoay tròn.
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius + 5),
          -math.pi * 0.85,
          math.pi * 0.55,
          false,
          motifPaint,
        );
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius + 5),
          math.pi * 0.15,
          math.pi * 0.55,
          false,
          motifPaint,
        );
        break;
      case 'microwave':
        // Sóng vi ba 2 bên.
        for (final sign in const [-1.0, 1.0]) {
          canvas.drawArc(
            Rect.fromCircle(
              center: Offset(center.dx + sign * (radius + 2), center.dy),
              radius: 8,
            ),
            sign > 0 ? -math.pi * 0.35 : math.pi * 0.65,
            math.pi * 0.7,
            false,
            motifPaint,
          );
        }
        break;
      case 'oven':
        // Thanh nhiệt trên & dưới lò nướng.
        canvas.drawLine(
          Offset(center.dx - 16, center.dy - radius - 4),
          Offset(center.dx + 16, center.dy - radius - 4),
          motifPaint,
        );
        canvas.drawLine(
          Offset(center.dx - 16, center.dy + radius + 4),
          Offset(center.dx + 16, center.dy + radius + 4),
          motifPaint,
        );
        break;
      case 'blender':
        // Chấm tròn trái cây trang trí quanh cối xay.
        final dotPaint = Paint()..color = secondary.withValues(alpha: 0.75);
        canvas.drawCircle(Offset(center.dx - radius - 4, center.dy - 8), 2.5, dotPaint);
        canvas.drawCircle(Offset(center.dx + radius + 5, center.dy + 6), 3.0, dotPaint);
        break;
      case 'no_cook':
        // Vòng lá tươi & lấp lánh nhẹ.
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius + 5),
          -math.pi * 0.7,
          math.pi * 0.45,
          false,
          motifPaint,
        );
        break;
    }

    // Hạt sáng (sparkle) 4 cánh trang trí phía trên trái.
    _drawSparkle(
      canvas,
      Offset(center.dx - radius + 2, center.dy - radius + 2),
      selected ? 5.5 : 4.2,
      secondary.withValues(alpha: selected ? 0.95 : 0.6),
    );
    _drawSparkle(
      canvas,
      Offset(center.dx + radius + 4, center.dy - 10),
      selected ? 4.0 : 3.0,
      accent.withValues(alpha: selected ? 0.85 : 0.45),
    );
  }

  void _drawSparkle(Canvas canvas, Offset center, double r, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ApplianceBadgePainter oldDelegate) {
    return oldDelegate.applianceId != applianceId ||
        oldDelegate.accent != accent ||
        oldDelegate.selected != selected ||
        oldDelegate.isDark != isDark;
  }
}
