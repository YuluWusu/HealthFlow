import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../tokens/hf_colors.dart';
import '../tokens/hf_spacing.dart';

/// Hệ thống 5 loại thẻ (Card) chuẩn hóa cho toàn bộ HealthFlow:
/// 1. [HFGlassCard]    – Thẻ kính mờ Emerald Glassmorphism (Hero, Dashboard, Overlay)
/// 2. [HFElevatedCard] – Thẻ nền sạch nổi nhẹ (Form, Danh sách chính, Thống kê)
/// 3. [HFGradientCard] – Thẻ nền gradient Emerald/Teal nổi bật (Activity, Profile Hero)
/// 4. [HFCompactCard]  – Thẻ nhỏ gọn mật độ cao (Chỉ số nhanh, Mini-stat)
/// 5. [HFFloatingCard] – Thẻ nổi dạng floating pill/sheet với bóng đổ sâu dịu.

/// 1. Thẻ kính mờ Emerald Glassmorphism (tự thích ứng Light/Dark Mode).
class HFGlassCard extends StatelessWidget {
  const HFGlassCard({
    super.key,
    required this.child,
    this.padding = HFSpacing.cardPadding,
    this.margin,
    this.radius = HFRadius.lg,
    this.blur = false,
    this.blurSigma = 12,
    this.gradientColors,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final bool blur;
  final double blurSigma;
  final List<Color>? gradientColors;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final br = BorderRadius.circular(radius);

    final decoration = BoxDecoration(
      borderRadius: br,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradientColors ?? HFColors.glassGradientColorsOf(context),
      ),
      border: Border.all(
        color: borderColor ?? HFColors.glassBorderOf(context),
        width: 1.2,
      ),
      boxShadow: HFShadows.elevated(isDark: isDark),
    );

    Widget body = onTap != null
        ? Material(
            color: Colors.transparent,
            borderRadius: br,
            child: InkWell(
              onTap: onTap,
              borderRadius: br,
              splashColor: HFColors.primary.withValues(alpha: 0.08),
              highlightColor: HFColors.mint.withValues(alpha: isDark ? 0.08 : 0.4),
              child: Padding(padding: padding, child: child),
            ),
          )
        : Padding(padding: padding, child: child);

    Widget surface = Container(decoration: decoration, child: body);

    if (blur) {
      surface = ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: surface,
        ),
      );
    }

    if (margin != null) {
      return Padding(padding: margin!, child: surface);
    }
    return surface;
  }
}

/// 2. Thẻ nền sạch nổi nhẹ (mặc định cho nội dung cấu trúc, danh sách, cài đặt).
class HFElevatedCard extends StatelessWidget {
  const HFElevatedCard({
    super.key,
    required this.child,
    this.padding = HFSpacing.cardPadding,
    this.margin,
    this.radius = HFRadius.md,
    this.color,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final br = BorderRadius.circular(radius);

    final decoration = BoxDecoration(
      color: color ?? HFColors.surfaceOf(context),
      borderRadius: br,
      border: Border.all(
        color: borderColor ?? HFColors.borderOf(context),
        width: 1,
      ),
      boxShadow: HFShadows.soft(isDark: isDark),
    );

    final body = onTap != null
        ? Material(
            color: Colors.transparent,
            borderRadius: br,
            child: InkWell(
              onTap: onTap,
              borderRadius: br,
              splashColor: HFColors.primary.withValues(alpha: 0.08),
              highlightColor: HFColors.softMint.withValues(alpha: isDark ? 0.06 : 0.6),
              child: Padding(padding: padding, child: child),
            ),
          )
        : Padding(padding: padding, child: child);

    return Container(margin: margin, decoration: decoration, child: body);
  }
}

/// 3. Thẻ Gradient Emerald / Teal nổi bật cho khối trọng tâm (Hoạt động, Hồ sơ, CTA).
class HFGradientCard extends StatelessWidget {
  const HFGradientCard({
    super.key,
    required this.child,
    this.gradient = HFColors.emeraldHeroGradient,
    this.padding = HFSpacing.cardPadding,
    this.margin,
    this.radius = HFRadius.lg,
    this.glowColor,
    this.onTap,
  });

  final Widget child;
  final Gradient gradient;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? glowColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final br = BorderRadius.circular(radius);

    final decoration = BoxDecoration(
      gradient: gradient,
      borderRadius: br,
      border: Border.all(
        color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.24),
        width: 1,
      ),
      boxShadow: HFShadows.glow(
        glowColor ?? HFColors.primary,
        isDark: isDark,
        blur: 22,
      ),
    );

    final body = onTap != null
        ? Material(
            color: Colors.transparent,
            borderRadius: br,
            child: InkWell(
              onTap: onTap,
              borderRadius: br,
              splashColor: Colors.white.withValues(alpha: 0.14),
              highlightColor: Colors.white.withValues(alpha: 0.08),
              child: Padding(padding: padding, child: child),
            ),
          )
        : Padding(padding: padding, child: child);

    return Container(margin: margin, decoration: decoration, child: body);
  }
}

/// 4. Thẻ Compact nhỏ gọn cho ô chỉ số nhanh / lưới 2-4 cột.
class HFCompactCard extends StatelessWidget {
  const HFCompactCard({
    super.key,
    required this.child,
    this.padding = HFSpacing.compactCardPadding,
    this.margin,
    this.radius = HFRadius.md,
    this.tintColor,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? tintColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final br = BorderRadius.circular(radius);

    final decoration = BoxDecoration(
      color: tintColor ??
          (isDark
              ? HFColors.darkSurfaceElevated
              : HFColors.softMint.withValues(alpha: 0.85)),
      borderRadius: br,
      border: Border.all(
        color: borderColor ?? HFColors.borderOf(context),
        width: 1,
      ),
    );

    final body = onTap != null
        ? Material(
            color: Colors.transparent,
            borderRadius: br,
            child: InkWell(
              onTap: onTap,
              borderRadius: br,
              child: Padding(padding: padding, child: child),
            ),
          )
        : Padding(padding: padding, child: child);

    return Container(margin: margin, decoration: decoration, child: body);
  }
}

/// 5. Thẻ Floating nổi dạng pill/bar với bóng đổ mềm (Quick bar, Banner nổi).
class HFFloatingCard extends StatelessWidget {
  const HFFloatingCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.margin,
    this.radius = HFRadius.xl,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);
    final br = BorderRadius.circular(radius);

    final decoration = BoxDecoration(
      color: isDark
          ? HFColors.darkSurfaceElevated.withValues(alpha: 0.94)
          : Colors.white.withValues(alpha: 0.94),
      borderRadius: br,
      border: Border.all(
        color: isDark
            ? Colors.white.withValues(alpha: 0.12)
            : HFColors.primary.withValues(alpha: 0.12),
        width: 1.1,
      ),
      boxShadow: HFShadows.floating(isDark: isDark),
    );

    final body = onTap != null
        ? Material(
            color: Colors.transparent,
            borderRadius: br,
            child: InkWell(
              onTap: onTap,
              borderRadius: br,
              child: Padding(padding: padding, child: child),
            ),
          )
        : Padding(padding: padding, child: child);

    return Container(margin: margin, decoration: decoration, child: body);
  }
}
