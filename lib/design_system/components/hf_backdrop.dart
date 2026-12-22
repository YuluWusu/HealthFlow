import 'package:flutter/material.dart';

import '../tokens/hf_colors.dart';

/// Nền không gian Emerald Glassmorphism dùng chung cho các module (Sức khỏe,
/// Tập luyện, Cài đặt, Trang chủ) giúp toàn bộ ứng dụng chung ngôn ngữ thị giác
/// nhưng mỗi module vẫn giữ được điểm nhấn riêng qua [accentColor] và [topBannerHeight].
class HFModuleBackdrop extends StatelessWidget {
  const HFModuleBackdrop({
    super.key,
    required this.child,
    this.topBannerHeight = 0,
    this.topBannerGradient,
    this.topBannerAsset,
    this.accentColor = HFColors.primary,
  });

  final Widget child;
  final double topBannerHeight;
  final Gradient? topBannerGradient;
  final String? topBannerAsset;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final isDark = HFColors.isDark(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Lớp nền gradient dịu mắt Light / True Dark
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: HFColors.backdropColorsOf(context),
            ),
          ),
        ),
        // Đốm sáng mềm góc trên tạo chiều sâu Glassmorphism
        Positioned(
          top: -70,
          right: -50,
          child: IgnorePointer(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accentColor.withValues(alpha: isDark ? 0.16 : 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        // Banner đỉnh tùy chọn (dùng cho Tập luyện / Sức khỏe / Hồ sơ)
        if (topBannerHeight > 0)
          Align(
            alignment: Alignment.topCenter,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(30),
              ),
              child: SizedBox(
                height: topBannerHeight,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (topBannerAsset != null)
                      Image.asset(
                        topBannerAsset!,
                        fit: BoxFit.cover,
                        cacheWidth: 960,
                        alignment: Alignment.topCenter,
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: HFColors.deepEmerald),
                      ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: topBannerGradient ??
                            LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDark
                                  ? const [
                                      Color(0xD6052E21),
                                      Color(0xC2075A40),
                                      Color(0xCC0D9488),
                                    ]
                                  : const [
                                      Color(0xB8075A40),
                                      Color(0xAD16865B),
                                      Color(0xBA38A995),
                                    ],
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}
