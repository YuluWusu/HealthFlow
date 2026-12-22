import 'package:flutter/material.dart';

import 'hf_colors.dart';

/// Hệ thống khoảng cách thống nhất: 4, 8, 12, 16, 24, 32px.
class HFSpacing {
  const HFSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 40;

  static const EdgeInsets pagePadding = EdgeInsets.symmetric(horizontal: md);
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets compactCardPadding = EdgeInsets.all(sm);
  static const EdgeInsets sectionGap = EdgeInsets.only(bottom: lg);
}

/// Hệ thống bo góc thống nhất: Small 12 · Medium 18 · Large 24 · XL 32 · Pill 999.
class HFRadius {
  const HFRadius._();

  static const double sm = 12;
  static const double md = 18;
  static const double lg = 24;
  static const double xl = 32;
  static const double pill = 999;

  static final BorderRadius small = BorderRadius.circular(sm);
  static final BorderRadius medium = BorderRadius.circular(md);
  static final BorderRadius large = BorderRadius.circular(lg);
  static final BorderRadius extraLarge = BorderRadius.circular(xl);
  static final BorderRadius full = BorderRadius.circular(pill);
}

/// Hệ thống bóng đổ nhẹ & hiệu ứng phát sáng tinh tế (không viền dày/shadow gắt).
class HFShadows {
  const HFShadows._();

  static List<BoxShadow> soft({bool isDark = false}) => [
        BoxShadow(
          color: (isDark ? Colors.black : HFColors.deepEmerald)
              .withValues(alpha: isDark ? 0.28 : 0.06),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.025),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ];

  static List<BoxShadow> elevated({bool isDark = false}) => [
        BoxShadow(
          color: (isDark ? Colors.black : HFColors.deepEmerald)
              .withValues(alpha: isDark ? 0.36 : 0.09),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: HFColors.teal.withValues(alpha: isDark ? 0.08 : 0.04),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ];

  static List<BoxShadow> floating({bool isDark = false}) => [
        BoxShadow(
          color: (isDark ? Colors.black : HFColors.deepEmerald)
              .withValues(alpha: isDark ? 0.48 : 0.14),
          blurRadius: 28,
          offset: const Offset(0, 12),
        ),
      ];

  static List<BoxShadow> glow(
    Color color, {
    bool isDark = false,
    double spread = 0,
    double blur = 18,
  }) =>
      [
        BoxShadow(
          color: color.withValues(alpha: isDark ? 0.36 : 0.26),
          blurRadius: blur,
          spreadRadius: spread,
          offset: const Offset(0, 6),
        ),
      ];
}
